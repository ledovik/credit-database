"""Сборка в пустой БД. Ошибка до завершения транзакции отменяет весь импорт."""
from common import connect, queries, save_json, script
from load_data import load_data


def build():
    with connect() as conn:
        if conn.execute("SELECT to_regnamespace('credit')").fetchone()[0]:
            raise RuntimeError("Схема credit уже есть. Укажите пустую БД через PGDATABASE.")
        conn.execute(script("schema"))
        conn.execute("SET LOCAL lock_timeout='10s'")
        counts = load_data(conn)
        print("Создание учебных данных, индексов, функций и витрины", flush=True)
        for name in ("seed", "indexes", "triggers_functions"):
            conn.execute(script(name))
        conn.execute(queries()[0])
        conn.execute(script("roles"))
        wrong = conn.execute("""
            SELECT count(*) FROM contracts c JOIN applications a USING (application_id)
            LEFT JOIN financial_reports f ON f.borrower_id = a.borrower_id
                 AND f.report_year = extract(year FROM issued_on) - 1
            WHERE f.revenue IS NULL OR c.principal * 2 > f.revenue
        """).fetchone()[0]
        if wrong:
            raise ValueError(f"Договоров с нарушением лимита {wrong}")
    save_json("source_counts.json", counts)
    print("Схема credit загружена. Обновление статистики.", flush=True)
    with connect() as conn:
        conn.autocommit = True
        conn.execute("VACUUM (ANALYZE) " + ", ".join(
            "credit." + name for name, in conn.execute(
                "SELECT quote_ident(relname) FROM pg_class WHERE relnamespace='credit'::regnamespace "
                "AND relkind IN ('r','m')")))
    print("Готово")


if __name__ == "__main__":
    build()
