# q21 — Can the Order Book Tell You Where Bitcoin's Low Is? (Backtested)

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q21-catch-the-extremes/q21_extremes.ipynb)

The target is episode 20's hindsight oracle on 4-hour candles: it buys every 4-hour low of Bitcoin's perpetual and
shorts every high, in time order, 500 USDT a trade, leverage 1 — 1,676.7 USDT a month over January 2024 – October 2026.
Three questions per candle: SIZE (how deep the low, how high the high — GARCH(1,1) from episode 14, refitted monthly on the
past only), ORDER (which comes first — Bitcoin's order book and 113 signals: the futures market every 5 minutes, episode 19's
54 daily signals one day late, time of day, yesterday's high/low, round numbers, the last candle's shape), and MONEY
(limit orders at open ± k·sigma-hat, filled only when a minute trades through the level by one tick, maker 0.02% / taker
0.05%, funding when paid). Everything is chosen on 2023 and judged on 2024-01 … 2026-10, against family-wise luck lines
(the best of 113 shuffled signals). freqtrade with 1-minute detail checks the engine.

| file | what |
|---|---|
| `q21_extremes.ipynb` | the notebook from the video, executed — every number on screen comes from it |
| `q19_daily.py` | episode 19's 54 daily signals as functions (the same lines as q19's sections 5–8) + the 5-minute futures metrics loader |
| `Levels.py` | the freqtrade strategy of section 19: a limit order at the planned level, take-profit via `custom_roi`, out in the candle's last minute |
| `reproduce.sh` | runs the notebook headless and prints the key lines |
| [`../quant-lib`](../quant-lib) | shared code the notebook downloads: data loader with SHA-256 checks (q00) and freqtrade's newest result (q01) |

The order book is episode 19's hourly file (`episodes/q19-oracle-signals/btc_book_1h.csv.gz`, built from Binance bookDepth
snapshots, SHA-256 checked, frozen snapshots dropped); cell 1 downloads it.

Run it: open the Colab badge, or locally `pip install freqtrade==2026.10 arch==9.0.0 jupyterlab` and `bash reproduce.sh`.
Section 7 downloads ~1,460 daily metrics files from data.binance.vision (several minutes); section 2 downloads 48 months of
1-minute candles.

Education, not financial advice. Backtested results do not predict future returns.
