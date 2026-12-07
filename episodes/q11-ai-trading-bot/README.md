# AI Trading Bot: Can Claude Trade Bitcoin?

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q11-ai-trading-bot/q11_ai_trading_bot.ipynb)

An AI trading bot, tested honestly. Every day Claude (Opus 5.5) gets what ARIMA got in episode 10 — the last 30 daily returns of Bitcoin — plus trend, momentum, volatility, RSI, volume and funding, and forecasts tomorrow's return; the side is its sign. Asked through claude -p (no API key), every answer saved, scored like ARIMA, traded on the BTCUSDT perpetual with fees and funding.

The trap: it remembers history (Bitcoin's close on 10 Nov 2021 from memory: 64,995, real 64,920; "UNKNOWN" after its June 2026 cutoff). Sep–Dec 2021 with dates: 64.8% direction, 10,000 → 51,027 while holding lost 6.2%. Dates hidden (Glasserman & Lin, 2023): 51.6%, 9,398 — just holding.

After the cutoff (Jul–Oct 2026, 123 days): 52.8% direction, R² −0.030, like ARIMA; +3.3% vs +29.2% holding; beat 57% of coin flips; the same side in 5 asks on 9 of 10 days.

Then 20 chart patterns: 16 candlesticks as TA-Lib defines them (hammer, doji, engulfing, harami, morning star…) and 4 chart patterns after Lo, Mamaysky & Wang (2000) (double top/bottom, head and shoulders). On Bitcoin 2020–2026: engulfing (465×) and harami (245×) called the next day 46% and 47% of the time — a coin; only marubozu fell outside the coin band, the wrong way; four gap patterns never appear (Bitcoin trades 24/7). Following every pattern: 10,000 → 1,658 vs 43,572 holding. In Claude's prompt: 50.4% direction, −10.4% instead of +3.3%.

- Notebook: `q11_ai_trading_bot.ipynb` — every cell has a title and one sentence above it; run it top to bottom.
- `answers.json`: every answer Claude gave, saved, so the notebook re-runs without asking again (asking needs the `claude` CLI).
- Data: [data.binance.vision](https://data.binance.vision), each monthly file checked against Binance's own SHA-256.
- Shared code: [`../quant-lib`](../quant-lib) (the notebook downloads it in its first cell).

Education, not financial advice. Backtested results do not predict future returns.
