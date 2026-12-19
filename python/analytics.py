"""Исполняет восемь SELECT и сохраняет по пять первых строк для сверки."""
from common import connect, queries, save_json


def analytics():
    _, items = queries()
    results = {}
    with connect() as conn:
        conn.execute("SET LOCAL ROLE hc_risk")
        for key, (title, statement) in items.items():
            with conn.cursor(name="analytics_rows") as cursor:
                cursor.execute(statement)
                columns = [field.name for field in cursor.description]
                sample = cursor.fetchmany(5)
                count = len(sample)
                while block := cursor.fetchmany(5000):
                    count += len(block)
                results[key] = dict(title=title, columns=columns, rows=count, sample=sample)
                print(key, count, sample[:1], flush=True)
    save_json("analytics.json", results)


if __name__ == "__main__":
    analytics()
