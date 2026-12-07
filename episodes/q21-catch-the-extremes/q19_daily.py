"""Episode 19's daily signals, as functions (the same lines as q19's notebook, sections 5-8, built and explained
there). Episode 21 uses them ONE DAY LATE on 4-hour candles: a candle of day d sees the row of day d-1.

    metrics_5m(start, end)  Binance futures metrics, 5-minute rows, every daily file checked against its SHA-256
    daily_table(px, vol, fund, m)  54 signals: 27 technical, 11 futures market, 13 on-chain, 3 Fear & Greed
"""
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import pandas as pd
import requests
from binance_vision import verified_zip

M = "https://data.binance.vision/data/futures/um/daily/metrics/BTCUSDT"
CM = "https://community-api.coinmetrics.io/v4/timeseries/asset-metrics"


def metrics_day(d):
    z = verified_zip(f"{M}/BTCUSDT-metrics-{d:%Y-%m-%d}.zip")
    return pd.read_csv(z.open(z.namelist()[0]))


def metrics_5m(start, end):
    with ThreadPoolExecutor(16) as pool:
        parts = list(pool.map(metrics_day, pd.date_range(start, end)))
    m = pd.concat(parts)
    m.index = pd.to_datetime(m.pop("create_time"), utc=True)
    return m[~m.index.duplicated()].select_dtypes("number").sort_index()


def rsi(c, n):
    d = c.diff()
    up = d.clip(lower=0).ewm(alpha=1 / n, adjust=False).mean()
    down = (-d.clip(upper=0)).ewm(alpha=1 / n, adjust=False).mean()
    return 100 - 100 / (1 + up / down)


def technical(px, vol):                                  # q19 section 5
    c, ret, T = px, px.pct_change(), {}
    for n in (1, 3, 5, 10, 20, 60, 120):
        T[f"return {n}d"] = c.pct_change(n)
    for n in (10, 20, 50, 100, 200):
        T[f"price vs SMA{n}"] = c / c.rolling(n).mean() - 1
    for a, b in ((10, 50), (20, 100), (50, 200)):
        T[f"SMA{a} vs SMA{b}"] = c.rolling(a).mean() / c.rolling(b).mean() - 1
    T["RSI 2"], T["RSI 14"] = rsi(c, 2), rsi(c, 14)
    ema = lambda n: c.ewm(span=n, adjust=False).mean()
    macd = ema(12) - ema(26)
    T["MACD minus signal"] = (macd - macd.ewm(span=9, adjust=False).mean()) / c
    mid, sd = c.rolling(20).mean(), c.rolling(20).std()
    T["Bollinger %B"] = (c - mid + 2 * sd) / (4 * sd)
    T["volatility 10d"] = ret.rolling(10).std()
    T["volatility 30d"] = ret.rolling(30).std()
    T["volatility 10d / 60d"] = T["volatility 10d"] / ret.rolling(60).std()
    T["volume z 20d"] = (vol - vol.rolling(20).mean()) / vol.rolling(20).std()
    T["volume 5d / 60d"] = vol.rolling(5).mean() / vol.rolling(60).mean()
    year = c.rolling(365, min_periods=60)
    T["distance to 365d high"] = c / year.max() - 1
    T["distance to 365d low"] = c / year.min() - 1
    lo, hi = c.rolling(20).min(), c.rolling(20).max()
    T["Donchian 20 position"] = (c - lo) / (hi - lo)
    return pd.DataFrame(T).add_prefix("tech: ")


def futures(fund, m):                                    # q19 section 6
    day = m.resample("1D")
    last, mean = day.last(), day.mean()
    oi = last["sum_open_interest_value"]
    F = {"funding today": fund, "funding 7d mean": fund.rolling(7).mean(),
         "funding 30d mean": fund.rolling(30).mean()}
    for n in (1, 7, 30):
        F[f"OI change {n}d"] = oi.pct_change(n, fill_method=None)
    F["top traders long/short (accounts)"] = mean["count_toptrader_long_short_ratio"]
    F["top traders long/short (positions)"] = mean["sum_toptrader_long_short_ratio"]
    F["all accounts long/short"] = mean["count_long_short_ratio"]
    F["taker buy/sell volume"] = mean["sum_taker_long_short_vol_ratio"]
    F["taker buy/sell 7d"] = F["taker buy/sell volume"].rolling(7).mean()
    return pd.DataFrame(F).add_prefix("fund: ")


def coinmetrics(asset, metrics):                         # q19 section 7
    rows, url = [], CM
    args = {"assets": asset, "metrics": ",".join(metrics), "start_time": "2019-06-01",
            "end_time": "2026-10-31", "page_size": 10000}
    while url:
        page = requests.get(url, params=args, timeout=60).json()
        rows += page["data"]
        url, args = page.get("next_page_url"), None
    d = pd.DataFrame(rows)
    d.index = pd.to_datetime(d.pop("time"), utc=True)
    return d[metrics].astype(float)


def chain():
    b = coinmetrics("btc", ["AdrActCnt", "TxCnt", "FlowInExNtv", "FlowOutExNtv", "SplyExNtv", "CapMVRVCur",
                            "HashRate", "FeeTotNtv", "AdrBalCnt"]).shift(1)       # one day late
    stable = (coinmetrics("usdt", ["SplyCur"]) + coinmetrics("usdc", ["SplyCur"]))["SplyCur"].shift(1)
    week = lambda s: s.rolling(7).mean()
    net = b["FlowInExNtv"] - b["FlowOutExNtv"]
    O = {"active addresses change 7d": week(b["AdrActCnt"]).pct_change(7),
         "active addresses change 30d": week(b["AdrActCnt"]).pct_change(30),
         "transactions change 30d": week(b["TxCnt"]).pct_change(30),
         "exchange net inflow 7d": net.rolling(7).sum() / b["SplyExNtv"],
         "exchange net inflow 30d": net.rolling(30).sum() / b["SplyExNtv"],
         "coins on exchanges change 30d": b["SplyExNtv"].pct_change(30),
         "MVRV": b["CapMVRVCur"],
         "MVRV change 30d": b["CapMVRVCur"].pct_change(30),
         "hash rate change 30d": week(b["HashRate"]).pct_change(30),
         "fees change 30d": week(b["FeeTotNtv"]).pct_change(30),
         "addresses with balance change 30d": b["AdrBalCnt"].pct_change(30),
         "stablecoin supply change 7d": stable.pct_change(7),
         "stablecoin supply change 30d": stable.pct_change(30)}
    return pd.DataFrame(O).add_prefix("chain: ")


def fear_greed():                                        # q19 section 8
    g = requests.get("https://api.alternative.me/fng/?limit=0", timeout=60).json()["data"]
    fng = pd.Series({pd.Timestamp(int(x["timestamp"]), unit="s", tz="UTC"): float(x["value"])
                     for x in g}).sort_index()
    S = {"fear & greed": fng, "fear & greed change 7d": fng.diff(7),
         "fear & greed 30d mean": fng.rolling(30).mean()}
    return pd.DataFrame(S).add_prefix("sent: ")


def daily_table(px, vol, fund, m):
    """row d = known at the close of day d (on-chain: one day later still)"""
    days = px.index
    X = pd.concat([technical(px, vol), futures(fund, m), chain(), fear_greed()], axis=1, sort=True)
    return X.reindex(days)
