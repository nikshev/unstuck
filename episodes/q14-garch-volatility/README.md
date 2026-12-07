# q14 — GARCH Model: Forecasting Bitcoin Volatility, Backtested

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q14-garch-volatility/q14_garch.ipynb)

GARCH(1,1) on Bitcoin, walked forward from 2019 to October 2026 (refitted on the 1st of every month on
the past only): what it forecasts (the size of tomorrow's move, not its direction), how well (scored
against hourly realised variance, against rolling averages and RiskMetrics' EWMA), and whether a better
volatility forecast is worth anything in money — volatility targeting on the BTCUSDT perpetual with fees
and real funding, and episode q02's time-series momentum in freqtrade with only its sigma replaced (long and short, and long
or cash). Plus a freqtrade trap: the stop is a share of the margin, so `stoploss = -0.99` at leverage 2 fires
at a −49.5% price move (sections 26–27).

Money as in the rest of the series (v2, 2026-12-04): a deposit of 500 USDT (Tether, a dollar stablecoin), never
more than 500 in a position and never more than the balance, leverage 1, nothing reinvested (everything above 500
taken out at each month's end). Results are USDT a month against holding the same 500 over the same days, with
the Sharpe ratio for every run. Funding is booked when it is paid — every day in the Bitcoin account (section 11),
every 8-hourly payment in the freqtrade accounts (section 22) — not all on the day a trade closes. With leverage 1,
volatility targeting can only shrink the position from 500, never grow it.

| file | what |
|---|---|
| `q14_garch.ipynb` | the notebook from the video, executed — every number on screen comes from it |
| `TSMOM.py` | episode q02's strategy on a fixed 500 USDT (written by section 20) |
| `TSMOMVol.py` | the four versions that replace only `sigma` (section 21) + two long-or-cash versions (section 24) |
| `Hold.py` | buy Bitcoin and hold, at leverage 1 and 2, with q02's −99% stop (section 26) |
| [`../quant-lib`](../quant-lib) | shared code the notebook downloads: data loader with SHA-256 checks (q00) and freqtrade helpers (q01) |

Run it: open the Colab badge (cell 1 installs `arch` 9.0.0 — PyPI has a Python 3.13 manylinux wheel, so
nothing compiles — and freqtrade), or locally `pip install arch==9.0.0 freqtrade==2026.10 jupyterlab` and run
all cells (downloads ~3,700 monthly files from data.binance.vision; GARCH refits take a few minutes; the whole
notebook ran in about 22 minutes from an empty folder). Section 19 creates `user_data/strategies` itself — on a
fresh Colab that folder does not exist, and the strategy files of sections 20, 21 and 26 are written into it.

Never fit GARCH inside freqtrade's `populate_indicators`: it receives the whole history at once, the
future included. Walk forward outside (section 18) and let the strategy read the number made at each close.

Sources: Engle (1982) Econometrica 50(4) · Bollerslev (1986) J. Econometrics 31(3) · RiskMetrics Technical
Document (1996) · Patton (2011) J. Econometrics 160(1) · Diebold & Mariano (1995) JBES 13(3) ·
Moskowitz, Ooi & Pedersen (2012) JFE 104(2) · Glosten, Jagannathan & Runkle (1993) J. Finance 48(5) ·
Moreira & Muir (2017) J. Finance 72(4).

Education, not financial advice. Backtested results do not predict future returns.
