# q20 — Buy Low, Sell High: How Much a Perfect Trader Makes on Every Timeframe (Backtested)

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q20-timeframe-ladder/q20_ladder.ipynb)

A viewer's idea, tested literally: buy every low and short every high of a candle — on 1-day, 4-hour, 1-hour, 15-, 5-
and 1-minute candles. The trader is episode 18's hindsight oracle (the Viterbi algorithm over long / cash / short), on
episode 18's account: a deposit of 500 USDT, never more than 500 in a trade, leverage 1, 0.05% per order, funding when
it is paid, everything above 500 taken out at each month's end. Bitcoin's perpetual (BTCUSDT), 1-minute candles,
January 2020 – October 2026 (82 months, 3,594,240 minutes, no gaps). The 1-day and 4-hour rows are then executed in
freqtrade with limit orders.

| file | what |
|---|---|
| `q20_ladder.ipynb` | the notebook from the video, executed — every number on screen comes from it |
| `Extremes.py` | the freqtrade strategy (section 14): reads the oracle's planned orders, a limit order at each low and high, never more than 500 USDT |
| [`../quant-lib`](../quant-lib) | shared code the notebook downloads: data loader with SHA-256 checks (q00) and freqtrade's newest result (q01) |
| `reproduce.sh` | installs freqtrade and re-runs the whole notebook from raw Binance data |

## Data
No data file is shipped: section 2 downloads the 82 monthly files of 1-minute candles and the funding rates from
data.binance.vision and checks every file against Binance's SHA-256 hash (about 100 MB in memory, 1–2 minutes);
section 13 saves them once more where freqtrade looks for them.

## Read the numbers honestly
- It is hindsight: the oracle knows the future. It measures how much was on the table, it is not a strategy.
- The order of a candle's low and high is read from its minutes. When both fall in the same minute it is a guess
  (a green minute: low first) — 3 of 14,976 four-hour candles, 4.1% of 5-minute candles, and every 1-minute candle.
  So the 1-minute low/high row is an **estimate**.
- Touched is not filled: a limit order at the exact low fills only if it was waiting at the front of the queue.
  freqtrade, too, fills a limit order when the minute touches its price. Slippage acts like a bigger fee: see the
  0.1% and 0.2% rows of section 11.
- freqtrade opens at most one trade per pair per candle, so the check runs on 1-minute candles (not 4-hour candles
  with 1-minute detail), longs and shorts in two runs that never overlap in time. It buys Bitcoin in steps of
  0.001 BTC, so each trade is scaled to a full 500 USDT for the comparison. 12 of 43,505 four-hour orders (6 trades)
  enter and exit in one minute and are skipped.

Run it: open the Colab badge, or `./reproduce.sh` (section 15 runs freqtrade four times, about 10 minutes).

Source: Viterbi (1967), IEEE Transactions on Information Theory 13(2). Data: data.binance.vision.

Education, not financial advice. Backtested results do not predict future returns.
