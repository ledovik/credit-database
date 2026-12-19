"""Перенос Home Credit в пустую схему credit. Управление транзакцией у build.py."""
import time

import pandas as pd
import psycopg
from psycopg import sql

from download import RAW

BATCH = 100_000


def copy_batch(conn, table, frame):
    if frame.empty:
        return
    statement = sql.SQL("COPY credit.{} ({}) FROM STDIN WITH (FORMAT CSV)").format(
        sql.Identifier(table), sql.SQL(", ").join(map(sql.Identifier, frame.columns))
    )
    data = frame.to_csv(index=False, header=False, lineterminator="\n")
    for attempt in range(3):
        try:
            # Внутри общей транзакции каждая попытка получает свою точку сохранения.
            with conn.transaction(), conn.cursor() as cur, cur.copy(statement) as stream:
                stream.write(data)
            return
        except (psycopg.errors.LockNotAvailable, psycopg.errors.DeadlockDetected):
            if attempt == 2:
                raise
            time.sleep(0.5 * 2 ** attempt)


def read_source(name, columns):
    return pd.read_csv(RAW / (name + ".csv"), usecols=columns.split(), chunksize=BATCH)


def load_data(conn):
    counts = {}

    def record(name, total, kept):
        counts[name] = dict(source=int(total), loaded=int(kept), excluded=int(total - kept))
        print(name, counts[name], flush=True)

    def products(frame):
        for name in sorted(frame.NAME_CONTRACT_TYPE.unique()):
            conn.execute("INSERT INTO credit.products(name) VALUES (%s) ON CONFLICT DO NOTHING", (name,))
        lookup = dict(conn.execute("SELECT name, product_id FROM credit.products"))
        return frame.NAME_CONTRACT_TYPE.map(lookup)

    owners = []
    for frame in read_source("application_train",
                             "SK_ID_CURR NAME_INCOME_TYPE CNT_CHILDREN NAME_CONTRACT_TYPE "
                             "AMT_INCOME_TOTAL AMT_CREDIT TARGET"):
        copy_batch(conn, "borrowers", pd.DataFrame({
            "borrower_id": frame.SK_ID_CURR, "income_type": frame.NAME_INCOME_TYPE,
            "children": frame.CNT_CHILDREN,
        }))
        copy_batch(conn, "applications", pd.DataFrame({
            "application_id": frame.SK_ID_CURR, "borrower_id": frame.SK_ID_CURR,
            "product_id": products(frame), "income": frame.AMT_INCOME_TOTAL,
            "credit_amount": frame.AMT_CREDIT, "target": frame.TARGET,
        }))
        owners.append(frame.SK_ID_CURR)
    clients = pd.Index(pd.concat(owners))
    record("application_train", len(clients), len(clients))

    total = 0
    links = []
    for frame in read_source("previous_application",
                             "SK_ID_PREV SK_ID_CURR NAME_CONTRACT_TYPE NAME_CONTRACT_STATUS "
                             "DAYS_DECISION AMT_APPLICATION"):
        total += len(frame)
        part = frame[frame.SK_ID_CURR.isin(clients)]
        copy_batch(conn, "previous_applications", pd.DataFrame({
            "previous_id": part.SK_ID_PREV, "borrower_id": part.SK_ID_CURR,
            "product_id": products(part), "decision": part.NAME_CONTRACT_STATUS,
            "decision_day": part.DAYS_DECISION, "requested": part.AMT_APPLICATION,
        }))
        links.append(part.set_index("SK_ID_PREV").SK_ID_CURR)
    previous_owner = pd.concat(links, verify_integrity=True)
    record("previous_application", total, len(previous_owner))

    total = kept = 0
    for frame in read_source("bureau", "SK_ID_BUREAU SK_ID_CURR CREDIT_ACTIVE CREDIT_CURRENCY "
                             "CREDIT_TYPE CREDIT_DAY_OVERDUE AMT_CREDIT_SUM_DEBT"):
        total += len(frame)
        part = frame[frame.SK_ID_CURR.isin(clients)]
        kept += len(part)
        copy_batch(conn, "bureau_loans", pd.DataFrame({
            "bureau_id": part.SK_ID_BUREAU, "borrower_id": part.SK_ID_CURR,
            "status": part.CREDIT_ACTIVE, "currency": part.CREDIT_CURRENCY,
            "loan_type": part.CREDIT_TYPE, "overdue_days": part.CREDIT_DAY_OVERDUE,
            "debt": part.AMT_CREDIT_SUM_DEBT,
        }))
    record("bureau", total, kept)

    total = kept = outside = 0
    for frame in read_source("installments_payments",
                             "SK_ID_PREV SK_ID_CURR NUM_INSTALMENT_VERSION NUM_INSTALMENT_NUMBER "
                             "DAYS_INSTALMENT DAYS_ENTRY_PAYMENT AMT_INSTALMENT AMT_PAYMENT"):
        total += len(frame)
        outside += int((~frame.SK_ID_CURR.isin(clients)).sum())
        part = frame[frame.SK_ID_PREV.map(previous_owner) == frame.SK_ID_CURR]
        kept += len(part)
        copy_batch(conn, "payments", pd.DataFrame({
            "source_row": part.index + 1, "previous_id": part.SK_ID_PREV,
            "schedule_version": part.NUM_INSTALMENT_VERSION.astype("Int64"),
            "installment_no": part.NUM_INSTALMENT_NUMBER.astype("Int64"),
            "due_day": part.DAYS_INSTALMENT.astype("Int64"),
            "paid_day": part.DAYS_ENTRY_PAYMENT.astype("Int64"),
            "due_amount": part.AMT_INSTALMENT, "paid_amount": part.AMT_PAYMENT,
        }))
    record("installments_payments", total, kept)
    counts["installments_payments"].update(outside_train=outside, unmatched=total - kept - outside)
    if sum(c["loaded"] for c in counts.values()) < 1_000_000:
        raise ValueError("После отбора осталось менее миллиона исходных строк")
    return counts
