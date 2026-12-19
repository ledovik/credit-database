"""Команды демонстрации для защиты. Для изменения остатка нужен явный --commit."""
import argparse
from decimal import Decimal
from pathlib import Path

import pandas as pd
import psycopg
from psycopg import sql

from common import ROOT, connect, save_json


def borrower(conn, borrower_id):
    return conn.execute("""
        SELECT borrower_id, report_year, revenue, net_profit, debt, risk_level
        FROM credit.mv_risk WHERE borrower_id = %s
    """, (borrower_id,)).fetchone()


def update_balance(conn, contract_id, value, commit=False):
    with conn.transaction(force_rollback=not commit):
        row = conn.execute("""
            UPDATE credit.contracts SET outstanding = %s WHERE contract_id = %s
            RETURNING contract_id, outstanding
        """, (value, contract_id)).fetchone()
        if row is None:
            raise ValueError("Такого договора нет")
        return row


def transaction_demo(conn):
    conn.autocommit = True
    with conn.transaction(force_rollback=True):
        row = conn.execute("""
            SELECT contract_id, outstanding FROM credit.contracts
            ORDER BY contract_id LIMIT 1 FOR UPDATE
        """).fetchone()
        contract_id, original = row
        try:
            with conn.transaction():
                update_balance(conn, contract_id, Decimal("0"), commit=True)
                update_balance(conn, contract_id, Decimal("-1"), commit=True)
        except psycopg.errors.CheckViolation as exc:
            print("Получена ожидаемая ошибка CHECK", exc.sqlstate)
        else:
            raise AssertionError("Принят отрицательный остаток")
        restored = conn.execute("SELECT outstanding FROM credit.contracts WHERE contract_id=%s",
                                (contract_id,)).fetchone()[0]
        if restored != original:
            raise AssertionError("Остаток не восстановлен")
        print("ROLLBACK", contract_id, original, restored)


def export_mart(conn, path):
    with conn.cursor() as cur:
        cur.execute("SELECT * FROM credit.mv_risk ORDER BY borrower_id")
        columns = [field.name for field in cur.description]
        data = pd.DataFrame.from_records(cur.fetchall(), columns=columns)
    path.parent.mkdir(parents=True, exist_ok=True)
    data.to_csv(path, index=False, encoding="utf-8-sig")
    print("Выгружено", len(data), path.name)
    return data


def quality(conn):
    tables = conn.execute("""
        SELECT c.relname, array_agg(a.attname ORDER BY a.attnum),
               array_agg(a.attname ORDER BY a.attnum) FILTER (WHERE a.attnum = ANY(i.indkey))
        FROM pg_class c JOIN pg_index i ON i.indrelid = c.oid AND i.indisprimary
        JOIN pg_attribute a ON a.attrelid=c.oid AND a.attnum>0 AND NOT a.attisdropped
        WHERE c.relnamespace = 'credit'::regnamespace
        GROUP BY c.relname ORDER BY c.relname
    """).fetchall()
    results = {}
    for table, columns, key in tables:
        missing = sql.SQL(", ").join(sql.SQL("count(*) - count({})").format(sql.Identifier(col))
                                     for col in columns)
        relation = sql.Identifier("credit", table)
        stats = conn.execute(sql.SQL("SELECT count(*), {} FROM {}").format(missing, relation)).fetchone()
        keys = sql.SQL(", ").join(map(sql.Identifier, key))
        dup = conn.execute(sql.SQL("""
            SELECT count(*) FROM (SELECT {} FROM {} GROUP BY {} HAVING count(*) > 1) d
        """).format(keys, relation, keys)).fetchone()[0]
        results[table] = {"rows": stats[0], "duplicate_keys": dup,
                          "missing": dict(zip(columns, stats[1:]))}
        print(table, stats[0], "дубли PK", dup, "NULL",
              {k: v for k, v in results[table]["missing"].items() if v})
    # Повторный номер взноса допустим при частичной оплате.
    results["payment_check"] = dict(zip(["repeated_installments", "extra_rows"], conn.execute("""
        SELECT count(*), coalesce(sum(n-1),0)::bigint FROM (
            SELECT count(*) AS n FROM credit.payments
            GROUP BY previous_id, schedule_version, installment_no HAVING count(*) > 1
        ) grouped
    """).fetchone()))
    save_json("quality.json", results)
    print(results["payment_check"])


def main():
    parser = argparse.ArgumentParser()
    modes = parser.add_subparsers(dest="action", required=True)
    modes.add_parser("borrower").add_argument("id", type=int)
    update = modes.add_parser("balance")
    update.add_argument("contract", type=int)
    update.add_argument("amount", type=Decimal)
    update.add_argument("--commit", action="store_true")
    modes.add_parser("tx-demo")
    modes.add_parser("quality")
    modes.add_parser("refresh")
    modes.add_parser("export").add_argument("--out", type=Path, default=ROOT / "exports" / "risk.csv")
    args = parser.parse_args()
    with connect() as conn:
        if args.action == "borrower":
            print(borrower(conn, args.id) or "Заёмщик отсутствует")
        elif args.action == "balance":
            conn.autocommit = True
            try:
                print(update_balance(conn, args.contract, args.amount, args.commit))
            except (psycopg.Error, ValueError) as error:
                raise SystemExit(f"Откат транзакции. {error}") from error
            print("COMMIT" if args.commit else "Пробное изменение отменено")
        elif args.action == "tx-demo":
            transaction_demo(conn)
        elif args.action == "export":
            export_mart(conn, args.out)
        elif args.action == "refresh":
            conn.execute("SELECT credit.refresh_mart()")
        elif args.action == "quality":
            quality(conn)


if __name__ == "__main__":
    main()
