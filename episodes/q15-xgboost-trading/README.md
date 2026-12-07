# q15 — XGBoost Trading Strategy: 41 Indicators, Grid Search and Martingale, Backtested

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q15-xgboost-trading/q15_xgboost.ipynb)

XGBoost (extreme gradient boosting) on Bitcoin. It gets 41 facts about every day in five families of
indicators — trend (SMA/EMA distances, MACD, ADX), momentum (ROC, RSI, stochastic), volatility (standard
deviations, EWMA, realised volatility, ATR, Bollinger bands), volume (z-score, USDT turnover, OBV, taker-buy
share) and futures (funding, premium index) — plus the weekday, and answers one question: did the next day
close higher? The model is walked forward one year at a time: every 1 January it learns from all the days
whose answer was already known (the last 2 days are left out). 2020–2022 are for choosing; 2023 to October
2026 is the test, opened once. The notebook then:

- shows the version that looks perfect, where one `rolling(20, center=True)` reaches 9 days into the future,
  and then the honest version;
- sets the money rule of the series: a 500 USDT deposit, a fixed stake, no leverage, profit taken out every
  month, answered in USDT a month against holding 500 USDT of Bitcoin;
- runs a grid search honestly (144 combinations scored on 2020–2022 only), then the way most videos do it
  (the best combination on the test years), and the same grid on shuffled labels as the luck yardstick;
- asks which families matter: gain against shuffling a family on the test days;
- adds martingale (episode q04) on the model's trades, against a fixed stake of the same average size;
- runs the fixed stake and the martingale in freqtrade.

| file | what |
|---|---|
| `q15_xgboost.ipynb` | the notebook from the video, executed — every number on screen comes from it |
| `XGB.py` | the freqtrade strategies: they only READ the signal (section 21) |
| [`../quant-lib`](../quant-lib) | shared code the notebook downloads: data loader with SHA-256 checks (q00) and freqtrade helpers (q01) |

## Run it
On Colab, open the badge above. Cell 1 installs `xgboost==3.4.1` and `freqtrade==2026.10`.

Locally:
```bash
pip install xgboost==3.4.1 freqtrade==2026.10 scikit-learn scipy jupyterlab
jupyter lab q15_xgboost.ipynb
```
The notebook downloads about 230 monthly files from data.binance.vision, each one checked against its SHA-256.
A full run takes about 10 minutes on a laptop (the shuffled-label grid in section 17 is most of it), and every
rerun gives the same numbers: one CPU thread and a fixed seed.

**Never train the model inside freqtrade's `populate_indicators`.** It receives the whole history at once,
the future included. Walk forward outside the backtest and let the strategy read the signal made at each close.

**Binance's limits are real:** the smallest BTCUSDT perpetual order is 100 USDT and Bitcoin is sold in steps
of 0.001, so a 500 USDT stake buys a little less than 500, and a martingale base under 100 USDT cannot be
placed — freqtrade runs it with n = 2.

Education, not financial advice. Backtested results do not predict future returns.
