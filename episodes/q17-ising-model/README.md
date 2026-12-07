# q17 — Can Physics Predict Crypto Crashes? The Ising Model and the Order Book, Backtested

**The video is this notebook.** `q17_ising.ipynb` is what you see on screen, with its real outputs.

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q17-ising-model/q17_ising.ipynb)

## Run it
Python 3.13 with `numpy pandas pyarrow matplotlib requests` (all preinstalled on Colab). The notebook downloads
the three data files below from this folder if they are not next to it, one day of Bitcoin's order book live
(section 6), and Bitcoin's daily candles and funding (section 13). Section 2 runs 50,000 sweeps of the spin model
in pure Python — about half a minute.

## What is in this folder
| file | what it is |
|---|---|
| `q17_ising.ipynb` | the notebook from the video, executed |
| `book_1h.parquet` | hourly order book per coin, 2023-01-01 … 2026-10-31: money (USD) within ±0.2 % (from 2025), ±1 % and ±5 % on each side, and the number of snapshots in the hour; frozen snapshots already dropped |
| `close_1h.parquet` | hourly close and quote volume of the same coins (Binance futures klines) |
| `book_manifest.csv.gz` | one line per coin-day: status, the archive URL, its SHA-256, snapshots and frozen snapshots |
| `members.csv.gz` | which 30 perpetuals were the most traded each day (chosen with data up to the day before) |
| [`../quant-lib`](../quant-lib) | shared code the notebook downloads: the data loader with SHA-256 checks (q00) |
| `server/` | the scripts that built the parquet files (below) |

## How the order-book files were built
Binance publishes `bookDepth` for every USDT-margined perpetual (data.binance.vision, one zip per coin per day, a
snapshot every ~30 s). We need every coin on the days it was in the top 30, plus 11 large coins every day —
48,151 coin-days, too much for a notebook — so `server/build.py` ran them on a build machine:
download the zip and its `.CHECKSUM`, compare SHA-256, drop frozen snapshots (a side's ±1 % money unchanged for
≥ 120 snapshots in a row), average per hour. `server/klines.py` fetches the hourly closes, `server/finalize.py`
writes the three files. To rebuild: `gunzip server/jobs.csv.gz`, put `jobs.csv` next to the scripts, then
`python build.py 20 && python klines.py && python finalize.py` (needs `pandas pyarrow requests`; ~25 minutes with
48 workers on a fast connection).

Result: 47,419 files, 732 coin-days not in the archive (mostly EOS after its delisting), 0 hash mismatches;
133.8 million snapshots, 4.5 million (3.38 %) frozen — 60 % of May 2025 and 48 % of April 2025.

The top-30 list (`members.csv.gz`) comes from a scan of all 918 USDT-margined perpetuals; the notebook also leaves
out the stock and fund perpetuals Binance marks `EQUITY` (INTC, MU, SOXL …).

## Sources
Ising (1925) Z. Physik 31, 253–258 · Bornholdt (2001) Int. J. Mod. Phys. C 12(5), 667–674 · Binance bookDepth
archive, data.binance.vision.

Education, not financial advice. Backtested results do not predict future returns.
