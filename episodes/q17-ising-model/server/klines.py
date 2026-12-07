"""hourly closes of every symbol in jobs.csv, for the months it is needed (monthly 1h klines, SHA-256 checked)"""
import csv, hashlib, io, os, zipfile
from concurrent.futures import ThreadPoolExecutor
import pandas as pd
from build import get
ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "klines1h"); os.makedirs(OUT, exist_ok=True)
B = "https://data.binance.vision/data/futures/um/monthly/klines"
j = pd.read_csv(os.path.join(ROOT, "jobs.csv"))
j["m"] = j["date"].str[:7]
need = sorted(set(zip(j.symbol, j.m)))
def one(a):
    s, m = a
    f = os.path.join(OUT, f"{s}-{m}.csv")
    if os.path.exists(f): return
    url = f"{B}/{s}/1h/{s}-1h-{m}.zip"
    blob = get(url)
    if blob is None:
        open(f, "w").write(f"#missing,{url}\n"); return
    exp = get(url + ".CHECKSUM").decode().split()[0]; act = hashlib.sha256(blob).hexdigest()
    if exp != act:
        open(f, "w").write(f"#badsha,{url}\n"); return
    z = zipfile.ZipFile(io.BytesIO(blob)); raw = z.open(z.namelist()[0]).read().decode()
    rows = [l.split(",") for l in raw.strip().splitlines() if l[:1].isdigit()]
    with open(f, "w") as fh:
        fh.write(f"#ok,{url},{exp}\n")
        for r in rows:
            fh.write(f"{r[0]},{r[4]},{r[7]}\n")      # open time ms, close, quote volume
with ThreadPoolExecutor(6) as ex:
    list(ex.map(one, need))
print("DONE", len(need))
