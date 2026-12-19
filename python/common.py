import json
from pathlib import Path
import re

from dotenv import load_dotenv
import psycopg

ROOT = Path(__file__).resolve().parents[1]
PERF = ROOT / "docs" / "performance"
load_dotenv(ROOT / ".env")


def connect():
    return psycopg.connect(options="-c search_path=credit,pg_catalog -c client_encoding=UTF8")


def script(name):
    return (ROOT / "sql" / (name + ".sql")).read_text(encoding="utf-8")


def queries():
    sections = re.split(r"^-- (Q[1-8])\. (.+)\n", script("queries"), flags=re.M)
    items = {key: (title, query.strip()) for key, title, query
             in zip(sections[1::3], sections[2::3], sections[3::3])}
    if len(items) != 8:
        raise ValueError("Нарушена нумерация Q1-Q8")
    return sections[0], items


def save_json(filename, data):
    PERF.mkdir(exist_ok=True, parents=True)
    (PERF / filename).write_text(json.dumps(data, ensure_ascii=False, indent=2, default=str) + "\n",
                                 encoding="utf-8")
