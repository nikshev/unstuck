# q19 — Trading Indicators vs a Perfect Trader: 500 USDT a Month, Backtested

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q19-oracle-signals/q19_signals.ipynb)

The target is episode 18's hindsight oracle on a fixed stake (a deposit of 500 USDT, never more than 500 in a trade,
leverage 1, the profit taken out every month; 150 trades, 182 USDT a month over 2020 – October 2026). 62 signals in five
families — technical, futures market (Binance metrics), on-chain (CoinMetrics community API), sentiment (Fear & Greed,
FinBERT on Hacker News headlines) and Bitcoin's order book (Binance bookDepth) — become rules fixed on 2020–2022 (the order
book, which starts in 2023: on 2023) and judged on the later years, against 1,000 random rules, as agreement and as USDT a
month on the same 500 USDT account, and the two best in freqtrade.

| file | what |
|---|---|
| `q19_signals.ipynb` | the notebook from the video, executed — every number on screen comes from it |
| `Rules.py` | the freqtrade strategy: reads tomorrow's position from `user_data/rules.csv`, never stakes more than 500 USDT (section 19) |
| `btc_book_1h.csv.gz` | Bitcoin's order book, hour by hour, 2023-01 … 2026-10: buy/sell notional within 1% and 5% of the price (section 10) |
| `btc_book_manifest.csv.gz` | the per-day log of that build: status, the file's SHA-256, snapshots, frozen snapshots dropped |
| `orderbook_build/` | `build.py` (download bookDepth zips, check SHA-256, drop frozen snapshots, average per hour) and `finalize.py` |
| `headline_scores.csv` | 17,194 headlines with FinBERT scores — put it in `user_data/` to skip the slow scoring in section 9 |
| [`../quant-lib`](../quant-lib) | shared code the notebook downloads: data loader with SHA-256 checks (q00) and freqtrade helpers (q01) |

Run it: open the Colab badge (cell 1 installs freqtrade and transformers), or locally
`pip install freqtrade==2026.10 transformers jupyterlab`. Section 5 downloads 2,252 daily files from data.binance.vision;
section 9 fetches ~360 weeks of headlines and runs FinBERT (several minutes on a CPU) unless `user_data/headline_scores.csv` exists.

Licences: FinBERT (`ProsusAI/finbert`) is CC BY-NC-SA 4.0. Source: Araci (2019), arXiv:1908.10063.

Education, not financial advice. Backtested results do not predict future returns.
