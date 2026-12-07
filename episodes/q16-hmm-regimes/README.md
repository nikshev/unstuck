# q16 — Hidden Markov Model Trading: Bitcoin Order Book Regimes, Backtested

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q16-hmm-regimes/q16_hmm_regimes.ipynb)

A 2-state Gaussian hidden Markov model (HMM) on Bitcoin, three ways: on prices (the daily return and the log
realised variance), on Binance's order book (the ±1 % bid/ask imbalance and how thin the book is against its
own last 30 days), and on both. Binance's order-book archive (bookDepth) starts in January 2023, so 2023 is the
first training year and the honest monthly walk-forward runs January 2024 – October 2026.

The forward pass (Hamilton's filter) is written out by hand; the two look-ahead traps of most HMM trading
tutorials — forward-backward ("smoothed") states, and trading a day by its own state — are shown with real
money. Money follows the series' rules: a deposit of 500 USDT, one fixed 500-USDT position on the BTCUSDT
perpetual at 1× (or cash), nothing reinvested, fees 0.05 % per order and real funding — the answer in USDT a
month. Then episode q02's time-series momentum in freqtrade with the book-regime filter, sized on a fixed 500,
funding booked at the hour it is paid.

| file | what |
|---|---|
| `q16_hmm_regimes.ipynb` | the notebook from the video, executed — every number on screen comes from it |
| `data/btc_book_1h.parquet` | BTCUSDT order book within ±0.2/1/5 % of the price, hourly averages, Jan 2023 – Oct 2026 |
| `data/btc_book_manifest.csv` | every daily bookDepth file used: URL, Binance's SHA-256, snapshots, frozen snapshots dropped |
| `build_book.py` | rebuilds both files from data.binance.vision (SHA-256 checked) — `python build_book.py` |
| `TSMOM.py` | episode q02's strategy, sized on a fixed 500 USDT (written by section 16) |
| `Regime.py` | the regime filter as a child of q02's file, and the "smaller q02" yardstick (section 17) |
| [`../quant-lib`](../quant-lib) | shared code the notebook downloads: data loader with SHA-256 checks (q00) and freqtrade helpers (q01) |

Run it: open the Colab badge — cell 1 installs what Colab lacks:

```
!pip install -q hmmlearn==0.3.3 freqtrade==2026.10
```

The notebook fetches the two order-book files from this folder if they are not next to it. `build_book.py`
downloads ~1,400 daily archives (~0.6 GB) and takes a while; the result is the same file.

How the book was cleaned:
- a side whose ±1 % value stays exactly the same for 120 snapshots in a row (about an hour) is a recording
  fault — those snapshots are dropped (`build_book.py`);
- in the notebook, an hour where one side shows less than a tenth of its own 30-day median is a fault too;
- a day without any book carries the last book forward (what you knew that evening).

Two traps to avoid in your own code:
- `GaussianHMM.predict` / `predict_proba` are forward-backward: day t's answer uses every later day. Use the
  forward pass (section 6) for anything you would trade.
- Decide at the close of day t for day t+1. Holding day t because day t's state is calm uses day t's own move.

Sources: Hamilton (1989) Econometrica 57(2):357–384 · Rabiner (1989) Proc. IEEE 77(2):257–286 · Kim (1994)
J. Econometrics 60(1–2):1–22 · Moskowitz, Ooi & Pedersen (2012) JFE 104(2) · Binance bookDepth archive
(data.binance.vision).

Education, not financial advice. Backtested results do not predict future returns.
