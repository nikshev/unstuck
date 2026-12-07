# Position Sizing: Which Rule Actually Works?

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q09-position-sizing/q09_position_sizing.ipynb)

A question that comes up again and again: should a trend follower shrink positions after losses, or keep equal risk because nobody can predict the next big winning trade — and is "switch the system off 20% below its peak" all you need? We test both, and the alternatives, on ONE trend-following signal (the Turtle breakout: 55-day entry, 20-day exit, 2N stop) on 11 Binance perpetuals, daily candles, January 2021 to October 2026, with fees and real funding. Only the size of each position changes: fixed 10%, equal risk 1% (ATR), volatility targeting, Faith's "shrink after losses" rule, a 20% kill switch with three ways back, and 2 coins vs 11.

The result: equal risk beat fixed size (+11.0% a year vs −2.0%) with the same exposure. The outliers are real: 308 trades, 36% won, and the five best made 64% of all the profit; shrinking after losses cut the deepest fall from 65% to 48% and the money from 18,390 to 15,491. The 20% kill switch fired on 22 January 2021, three weeks in, and missed all five of the best trades if it never came back; back after 90 days it made 21,787, back on a "shadow" new high it lost money (6,858) — the way back mattered more than the 20%. The same total risk on 11 coins instead of 2: a 65% fall instead of 81%. No sizing rule beat holding the coins' Sharpe ratio of 0.63.

- Notebook: `q09_position_sizing.ipynb` — every cell has a title and one sentence above it; run it top to bottom.
- Backtest: a plain pandas account in the notebook (no backtester), daily candles, fees and real funding.
- Data: [data.binance.vision](https://data.binance.vision), each monthly file checked against Binance's own SHA-256.
- Shared code: [`../quant-lib`](../quant-lib) (the notebook downloads it in its first cell).

Education, not financial advice. Backtested results do not predict future returns.
