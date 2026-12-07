# Can an LSTM Predict Bitcoin? Backtested

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q12-lstm/q12_lstm.ipynb)

LSTM (long short-term memory) is the neural network behind most "AI predicts Bitcoin" videos, and they all show the same chart: the forecast follows the price almost perfectly. We rebuild that chart in PyTorch and take it apart, then do it honestly: forecast tomorrow's return with one model per year that only ever saw earlier years (2021 to October 2026), trade the sign on the BTCUSDT perpetual with fees and real funding, and compare with holding, with 1,000 coin flips that switch as often, and with the same model under four other random seeds.

The result: the famous chart misses by 2,741 USDT a day on average — 2.1 times as much as "tomorrow = today" (1,290) — and it sits closest to the close of three days earlier: a smoothed copy of the past. The scaling leak everyone warns about is real but not the cause: fixing it gives 2,670. Honestly, on returns, the direction was right 51.2% of the time with an out-of-sample R² of +0.001 — the same place ARIMA landed in episode 10. Inside, the network learned two habits: say "up" on 82% of days, and bet against yesterday (correlation −0.61, the short-term reversal Fischer & Krauss found in stocks). Traded long and short it ended at 9,532 from 10,000; with no fees it would have been 14,784 — 438 switches ate 36%. It beat 85% of coin flips, mostly by being long, and all five seeds (4,810 to 9,532) ended below simply holding the perpetual (14,354). Sharpe ratio 0.27 vs 0.39 for holding the perpetual. Why holding looks small: spot Bitcoin made 26,777 (Sharpe 0.58), but a long on the perpetual paid funding worth 62% of the position over 2021–26.

- Notebook: `q12_lstm.ipynb` — every cell has a title and one sentence above it; run it top to bottom.
- Model: PyTorch LSTM, one model per year trained only on earlier years; five random seeds.
- Data: [data.binance.vision](https://data.binance.vision), each monthly file checked against Binance's own SHA-256.
- Shared code: [`../quant-lib`](../quant-lib) (the notebook downloads it in its first cell).

Education, not financial advice. Backtested results do not predict future returns.
