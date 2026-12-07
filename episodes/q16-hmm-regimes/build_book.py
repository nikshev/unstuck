"""Rebuild btc_book_1h.parquet + btc_book_manifest.csv (the order-book files of q16) from data.binance.vision.

Binance's bookDepth archive: one zip a day per symbol (from 2023-01-01), a snapshot every ~30 s with the dollars
(notional) resting within ±0.2/1/2/3/4/5 % of the price. For every day: download, check the zip against Binance's
own SHA-256 (.CHECKSUM), keep the ±0.2/±1/±5 % levels, drop FROZEN snapshots (a side's ±1 % value unchanged for
120 snapshots in a row, about an hour — a recording fault), average by the hour, delete the raw file.

    python build_book.py                 # BTCUSDT, 2023-01-01 .. 2026-10-31, ~1,400 files, ~0.6 GB downloaded
    python build_book.py ETHUSDT 2024-01-01 2024-12-31

Same rules as the episode's build (the series' order-book pipeline, run on all coins); only this one symbol here.
"""
import hashlib
import io
import sys
import zipfile
from concurrent.futures import ThreadPoolExecutor
from urllib.request import urlopen

import numpy as np
import pandas as pd

BASE = "https://data.binance.vision/data/futures/um/daily/bookDepth"
LEVELS = [0.2, 1.0, 5.0]
RUN = 120                                   # snapshots in a row = about one hour


def get(url, tries=5):
    for a in range(tries):
        try:
            with urlopen(url, timeout=60) as r:
                return r.read()
        except OSError as e:
            if getattr(e, "code", None) == 404:
                return None
            if a == tries - 1:
                raise


def frozen(x):
    """True inside every run of >= RUN equal values."""
    x = np.asarray(x)
    m = np.zeros(len(x), bool)
    start = 0
    for i in range(1, len(x) + 1):
        if i == len(x) or x[i] != x[start]:
            if i - start >= RUN:
                m[start:i] = True
            start = i
    return m


def one_day(sym, day):
    url = f"{BASE}/{sym}/{sym}-bookDepth-{day}.zip"
    blob = get(url)
    if blob is None:
        return (sym, day, "missing", url, "", 0, 0), None
    expected = get(url + ".CHECKSUM").decode().split()[0]
    if hashlib.sha256(blob).hexdigest() != expected:
        return (sym, day, "badsha", url, expected, 0, 0), None
    z = zipfile.ZipFile(io.BytesIO(blob))
    raw = pd.read_csv(z.open(z.namelist()[0]), parse_dates=["timestamp"])
    p = raw.pivot_table(index="timestamp", columns="percentage", values="notional", aggfunc="last").sort_index()
    q = pd.DataFrame({f"{side}{lv:g}": p.get(sign * lv, np.nan)
                      for lv in LEVELS for side, sign in (("bid", -1), ("ask", 1))}, index=p.index)
    bad = frozen(q["bid1"].values) | frozen(q["ask1"].values)
    h = q[~bad].resample("1h").mean()
    h["n"] = q[~bad]["bid1"].resample("1h").count()
    return (sym, day, "ok", url, expected, len(q), int(bad.sum())), h[h["n"] > 0]


if __name__ == "__main__":
    sym = sys.argv[1] if len(sys.argv) > 1 else "BTCUSDT"
    start, end = (sys.argv[2], sys.argv[3]) if len(sys.argv) > 3 else ("2023-01-01", "2026-10-31")
    days = [d.strftime("%Y-%m-%d") for d in pd.date_range(start, end)]
    with ThreadPoolExecutor(8) as pool:
        done = list(pool.map(lambda d: one_day(sym, d), days))
    man = pd.DataFrame([m for m, _ in done], columns=["symbol", "date", "status", "url", "sha256", "snapshots", "stuck"])
    book = pd.concat([h for _, h in done if h is not None]).rename_axis("time").reset_index()
    cols = ["bid0.2", "ask0.2", "bid1", "ask1", "bid5", "ask5"]
    book[cols] = book[cols].astype("float32")
    book["n"] = book["n"].astype("int16")
    name = sym.replace("USDT", "").lower()
    book[["time"] + cols + ["n"]].to_parquet(f"{name}_book_1h.parquet", compression="zstd", index=False)
    man.to_csv(f"{name}_book_manifest.csv", index=False)
    print(man.status.value_counts().to_dict(), f"{man.snapshots.sum():,} snapshots, {man.stuck.sum():,} frozen,",
          f"{len(book):,} hours")
