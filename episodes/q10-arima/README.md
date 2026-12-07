# ARIMA Models on Bitcoin: Do They Actually Work?

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q10-arima/q10_arima.ipynb)

ARIMA (autoregressive integrated moving average) is the classic forecasting model of Box & Jenkins (1970), and online it comes with a chart where the forecast follows the Bitcoin price almost perfectly. We take that chart apart, then do it honestly: forecast tomorrow's return from the past only, every day from January 2021 to October 2026 (order chosen every month by AIC, the Akaike information criterion, on the previous 365 days), and trade the sign on the BTCUSDT perpetual with fees and real funding — against holding (the perpetual, and spot Bitcoin), against 1,000 coin flips with the same number of switches, against the simplest trend rule, and with a martingale on top.

The result: the famous chart misses by 1,153 USDT a day on average — exactly as much as "tomorrow = today", because the forecast is yesterday's price. Bitcoin's daily returns show no usable pattern (every autocorrelation inside the noise band, Ljung–Box p = 0.12), and in 53 of 70 months the best model was ARIMA(0,0,0): no model at all. Walked forward, the forecasts got the direction right 51.6% of the time, with an out-of-sample R² of −0.008. Traded long and short it made 10,951 from 10,000 and beat 84% of coin flips — but it agreed with "last year's sign" on 92% of days, and that plain trend rule made 28,706 with 7 switches instead of 183. A martingale on top (12.5% of the account, doubled after every losing day up to 100%) made 14,599 with a 35% fall — the same signal at a flat 29% made 12,453 with 23%, the same martingale on coin flips lost money 85% of the time, and the result only matched holding the perpetual (Sharpe 0.39 each). Why holding looks small here: spot Bitcoin made 26,777, but a long on the perpetual paid funding worth 62% of the position over 2021–26, leaving 14,354. Sharpe ratio: 0.31 for ARIMA, 0.60 for last year's sign.

- Notebook: `q10_arima.ipynb` — every cell has a title and one sentence above it; run it top to bottom.
- Model: statsmodels ARIMA, order chosen every month by AIC on the previous 365 days; forecasts made from the past only.
- Data: [data.binance.vision](https://data.binance.vision), each monthly file checked against Binance's own SHA-256.
- Shared code: [`../quant-lib`](../quant-lib) (the notebook downloads it in its first cell).

Education, not financial advice. Backtested results do not predict future returns.
