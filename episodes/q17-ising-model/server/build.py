"""q17 v2 - Binance USDT-perp order books (bookDepth) -> hourly rows, on the build box.
One job = one symbol-day. Download zip + .CHECKSUM, verify SHA-256, aggregate, delete raw.
Stuck snapshots: a side's +-1 % notional unchanged for >= 120 snapshots in a row (~1 h) -> dropped."""
import csv, hashlib, io, os, sys, time, zipfile
from concurrent.futures import ProcessPoolExecutor
import numpy as np, pandas as pd, requests

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(ROOT, "hourly"); os.makedirs(OUT, exist_ok=True)
BASE = "https://data.binance.vision/data/futures/um/daily/bookDepth"
LEVELS = [0.2, 1.0, 5.0]
RUN = 120
_s = None

def get(url):
    global _s
    if _s is None: _s = requests.Session()
    err = None
    for a in range(6):
        try:
            r = _s.get(url, timeout=30)
            if r.status_code == 404: return None
            r.raise_for_status(); return r.content
        except requests.RequestException as e:
            err = e; time.sleep(2 * (a + 1))
    raise err

def stuck_mask(x):
    """True where the value equals the previous one inside a run of >= RUN equal values"""
    x = np.asarray(x); n = len(x); m = np.zeros(n, bool)
    if n == 0: return m
    start = 0
    for i in range(1, n + 1):
        if i == n or x[i] != x[start]:
            if i - start >= RUN: m[start:i] = True
            start = i
    return m

def job(arg):
    sym, day = arg
    d = os.path.join(OUT, sym); os.makedirs(d, exist_ok=True)
    f = os.path.join(d, day + ".csv")
    if os.path.exists(f): return
    url = f"{BASE}/{sym}/{sym}-bookDepth-{day}.zip"
    blob = get(url)
    if blob is None:
        open(f, "w").write("missing," + url + "\n"); return
    exp = get(url + ".CHECKSUM").decode().split()[0]
    act = hashlib.sha256(blob).hexdigest()
    if act != exp:
        open(f, "w").write(f"badsha,{url},{exp},{act}\n"); return
    raw = pd.read_csv(zipfile.ZipFile(io.BytesIO(blob)).open(zipfile.ZipFile(io.BytesIO(blob)).namelist()[0]))
    raw["timestamp"] = pd.to_datetime(raw["timestamp"])
    p = raw.pivot_table(index="timestamp", columns="percentage", values="notional", aggfunc="last").sort_index()
    cols = {}
    for lv in LEVELS:
        cols[f"bid{lv:g}"] = p[-lv] if -lv in p else np.nan
        cols[f"ask{lv:g}"] = p[lv] if lv in p else np.nan
    q = pd.DataFrame(cols, index=p.index)
    bad = stuck_mask(q["bid1"].values) | stuck_mask(q["ask1"].values)
    n_all, n_bad = len(q), int(bad.sum())
    q = q[~bad]
    h = q.resample("1h").mean()
    h["n"] = q["bid1"].resample("1h").count()
    h = h[h["n"] > 0]
    with open(f, "w") as fh:
        fh.write(f"ok,{url},{exp},{n_all},{n_bad}\n")
        h.to_csv(fh, header=False, float_format="%.6g")

if __name__ == "__main__":
    jobs = list(csv.reader(open(os.path.join(ROOT, "jobs.csv"))))[1:]
    # one symbol stays in one worker's batch order: sort by symbol, then date
    jobs.sort()
    done = 0; t0 = time.time()
    with ProcessPoolExecutor(int(sys.argv[1]) if len(sys.argv) > 1 else 8) as ex:
        for _ in ex.map(job, [tuple(j) for j in jobs], chunksize=20):
            done += 1
            if done % 1000 == 0:
                print(done, "of", len(jobs), round(time.time() - t0), "s", flush=True)
    print("DONE", done, flush=True)
