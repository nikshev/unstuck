"""combine the per-day hourly CSVs into compact files + manifests"""
import glob, os, io
import pandas as pd
ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "out"); os.makedirs(OUT, exist_ok=True)
COLS = ["time", "bid0.2", "ask0.2", "bid1", "ask1", "bid5", "ask5", "n"]
rows, man = [], []
for f in sorted(glob.glob(os.path.join(ROOT, "hourly", "*", "*.csv"))):
    sym = os.path.basename(os.path.dirname(f)); day = os.path.basename(f)[:-4]
    txt = open(f).read().splitlines()
    head = txt[0].split(",")
    if head[0] == "ok":
        man.append((sym, day, "ok", head[1], head[2], int(head[3]), int(head[4])))
        if len(txt) > 1:
            d = pd.read_csv(io.StringIO("\n".join(txt[1:])), header=None, names=COLS)
            d["symbol"] = sym; rows.append(d)
    else:
        man.append((sym, day, head[0], head[1], "", 0, 0))
b = pd.concat(rows, ignore_index=True)
b["time"] = pd.to_datetime(b["time"])
for c in COLS[1:-1]:
    b[c] = b[c].astype("float32")
b["n"] = b["n"].astype("int16")
b["symbol"] = b["symbol"].str.replace("USDT", "", regex=False)
b = b[["symbol"] + COLS].sort_values(["symbol", "time"]).reset_index(drop=True)
b.to_parquet(os.path.join(OUT, "book_1h.parquet"), compression="zstd")
m = pd.DataFrame(man, columns=["symbol", "date", "status", "url", "sha256", "snapshots", "stuck"])
m.to_csv(os.path.join(OUT, "book_manifest.csv.gz"), index=False)
k = []
for f in sorted(glob.glob(os.path.join(ROOT, "klines1h", "*.csv"))):
    sym = os.path.basename(f)[:-12]
    txt = open(f).read().splitlines()
    if txt[0].startswith("#ok") and len(txt) > 1:
        d = pd.read_csv(io.StringIO("\n".join(txt[1:])), header=None, names=["time", "close", "quote_volume"])
        d["symbol"] = sym.replace("USDT", ""); k.append(d)
k = pd.concat(k, ignore_index=True)
k["time"] = pd.to_datetime(k["time"], unit="ms")
k = k.drop_duplicates(["symbol", "time"]).sort_values(["symbol", "time"])
k["close"] = k["close"].astype("float64"); k["quote_volume"] = k["quote_volume"].astype("float32")
k[["symbol", "time", "close", "quote_volume"]].reset_index(drop=True).to_parquet(os.path.join(OUT, "close_1h.parquet"), compression="zstd")
print("book rows", len(b), "symbols", b.symbol.nunique(), "| manifest", m.status.value_counts().to_dict(),
      "| snapshots", int(m.snapshots.sum()), "stuck", int(m.stuck.sum()), "| klines rows", len(k), k.symbol.nunique())
for f in sorted(glob.glob(os.path.join(OUT, "*"))):
    print(os.path.basename(f), os.path.getsize(f))
