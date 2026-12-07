# q18 — The Perfect Trading Strategy, Backtested: How Much Can $500 Make a Month?

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q18-perfect-trading-strategy/q18_oracle.ipynb)

A hindsight oracle — on purpose — with honest money. Knowing Bitcoin's whole history (BTCUSDT perpetual, January 2020 –
October 2026), the Viterbi algorithm chooses long, cash or short for every day. The account is a deposit of 500 USDT:
never more than 500 in a trade (leverage 1), resized back to 500 when the position drifts 10%, 0.05% per order, real
funding, and everything above 500 taken out at every month's end — no compounding. A penalty λ (lambda, in USDT) on
every switch makes the oracle trade less. The same positions are then executed in freqtrade (stake = min(500,
available), resized back to 500 once a day), with the account marked every hour and funding booked on the hour it is
paid (freqtrade itself books a trade's funding at its close).

| file | what |
|---|---|
| `q18_oracle.ipynb` | the notebook from the video, executed — every number on screen comes from it |
| `Oracle.py` | the freqtrade strategy: reads tomorrow's position from `user_data/oracle.csv`, stakes at most 500 and resizes back to 500 (section 9) |
| `oracle.csv` | the oracle's position for every day (+1 long, 0 cash, −1 short), one column per λ in USDT — the target for any signal is column `37.5` (150 trades, 178 USDT a month in freqtrade) |
| [`../quant-lib`](../quant-lib) | shared code the notebook downloads: data loader with SHA-256 checks (q00) and freqtrade helpers (q01) |

Results (500 USDT, 82 months): perfect every day 299 USDT a month in freqtrade (311 in our account), no losing month ·
150 trades 178 a month · 3 trades 34.7 · holding 11.7, 38 losing months. Bitcoin trades in steps of 0.001 BTC, so a
stake is the largest step at or below 500.

Run it: open the Colab badge (cell 1 installs freqtrade), or locally `pip install freqtrade==2026.10 jupyterlab`
and run all cells (downloads ~250 monthly files from data.binance.vision; the five freqtrade runs take a few minutes).

Source: Viterbi (1967), IEEE Transactions on Information Theory 13(2), 260–269.

Education, not financial advice. Hindsight on purpose: nobody can trade these results.
