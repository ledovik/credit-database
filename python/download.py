"""Загрузка четырёх исходных CSV Home Credit с проверкой SHA-256."""
import hashlib
from pathlib import Path
import shutil
import urllib.request

RAW = Path(__file__).resolve().parents[1] / "data" / "raw"
BASE = "https://huggingface.co/datasets/Rohanerk/home-credit-default-risk/resolve/main/"
FILES = {
    "application_train.csv": "52e96b895b1112e1c853f670e58372719c8441c5ed1c57ac2f7fad559d784f5f",
    "previous_application.csv": "5046cd657ee04df2eaa6dc8308ae86be6b3b1763674a3f63574886a2f2896505",
    "bureau.csv": "9d799143423f280720cf51c1bfbbab2a0422da8ff2763335bb30bf43155494f7",
    "installments_payments.csv": "428c2e2496e4d6d697ee8270e98497e5213c41be16d882eed1bc95b133726797",
}


def verify(path, expected):
    with path.open("rb") as stream:
        actual = hashlib.file_digest(stream, "sha256").hexdigest()
    if actual != expected:
        raise ValueError(f"Другая версия или неполный файл {path.name}, SHA-256 {actual}")


def download():
    RAW.mkdir(parents=True, exist_ok=True)
    for name, digest in FILES.items():
        path = RAW / name
        if path.exists():
            verify(path, digest)
        else:
            tmp = path.with_suffix(".csv.part")
            with urllib.request.urlopen(BASE + name, timeout=180) as src, tmp.open("wb") as dst:
                shutil.copyfileobj(src, dst, length=1024 * 1024)
            verify(tmp, digest)
            tmp.replace(path)
        print(name, path.stat().st_size, "OK")


if __name__ == "__main__":
    download()
