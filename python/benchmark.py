"""Сравнение одного и того же SQL до и после создания шести индексов."""
import argparse
import csv
import re
from statistics import median

from psycopg import sql

from common import PERF, connect, queries, save_json, script

TESTS = ["Q1", "Q2", "Q4", "Q6", "Q7"]


def scans(node):
    if "Scan" in node["Node Type"]:
        yield node["Node Type"] + " " + node.get("Relation Name", "") + " " + node.get("Index Name", "")
    for child in node.get("Plans", []):
        yield from scans(child)


def measure(conn, query):
    def explain():
        return conn.execute("EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) " + query).fetchone()[0][0]

    first = explain()
    plans = [explain() for _ in range(5)]
    elapsed = [plan["Execution Time"] for plan in plans]
    current = plans[elapsed.index(median(elapsed))]
    root = current["Plan"]
    record = {
        "median_ms": current["Execution Time"],
        "hit": root["Shared Hit Blocks"], "read": root["Shared Read Blocks"],
        "temp_read": root["Temp Read Blocks"], "temp_written": root["Temp Written Blocks"],
        "rows": root["Actual Rows"], "scan": " | ".join(s.strip() for s in scans(root))
    }
    return record, {"first": first, "repeats": plans}


def first_pass(key):
    _, items = queries()
    names = re.findall(r"^CREATE INDEX (\w+)", script("indexes"), re.M)
    with connect() as conn:
        conn.execute("SET LOCAL max_parallel_workers_per_gather=0")
        conn.execute("SET LOCAL jit=off")
        conn.execute("SET LOCAL work_mem='64MB'")
        found = conn.execute("""
            SELECT count(*) FROM pg_indexes WHERE schemaname='credit' AND indexname=ANY(%s)
        """, (names,)).fetchone()[0]
        if found not in (0, len(names)):
            raise ValueError("Неполный комплект индексов")
        phase = "after" if found else "before"
        plan = conn.execute("EXPLAIN (ANALYZE, BUFFERS, FORMAT JSON) " + items[key][1]).fetchone()[0][0]
        save_json(f"initial_{key}_{phase}.json", plan)
        print(key, phase, plan["Execution Time"], plan["Plan"]["Shared Read Blocks"])


def benchmark():
    _, items = queries()
    names = re.findall(r"^CREATE INDEX (\w+)", script("indexes"), re.M)
    rows = []
    measurements = {}
    with connect() as conn, conn.transaction(force_rollback=True):
        conn.execute("SET LOCAL lock_timeout='10s'")
        conn.execute("SET LOCAL max_parallel_workers_per_gather=0")
        conn.execute("SET LOCAL jit=off")
        conn.execute("SET LOCAL work_mem='64MB'")
        settings = conn.execute("""
            SELECT name, setting, unit FROM pg_settings WHERE name IN
            ('server_version','shared_buffers','work_mem','jit','max_parallel_workers_per_gather',
             'track_io_timing','effective_cache_size','random_page_cost','block_size')
            ORDER BY name
        """).fetchall()
        for name in names:
            conn.execute(sql.SQL("DROP INDEX IF EXISTS credit.{}").format(sql.Identifier(name)))
        for phase in ["before", "after"]:
            if phase == "after":
                conn.execute(script("indexes"))
            for key in TESTS:
                record, plans = measure(conn, items[key][1])
                print(phase, key, record, flush=True)
                rows.append(dict(query=key, phase=phase, **record))
                measurements[f"{key}_{phase}.json"] = plans
    for key in TESTS:
        if len({r["rows"] for r in rows if r["query"] == key}) != 1:
            raise RuntimeError(f"Изменилась мощность результата {key}")
    save_json("settings.json", {name: [value, unit] for name, value, unit in settings})
    for name, plans in measurements.items():
        save_json(name, plans)
    with (PERF / "summary.csv").open("w", newline="", encoding="utf-8") as file:
        writer = csv.DictWriter(file, fieldnames=rows[0].keys())
        writer.writeheader()
        writer.writerows(rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--first", choices=TESTS, help="Один запуск в текущем состоянии базы")
    args = parser.parse_args()
    if args.first:
        first_pass(args.first)
    else:
        benchmark()
