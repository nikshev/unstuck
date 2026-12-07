# Reinforcement Learning Trading Bot: Does It Work?

[![Open in Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/nikshev/unstuck/blob/main/episodes/q13-rl-trading-bot/q13_rl_trading_bot.ipynb)

Reinforcement learning (RL) teaches an agent by trial and reward instead of by examples. We turn Bitcoin into a gymnasium game — the agent sees the last 30 daily returns and its own position, picks short, flat or long, and is rewarded with the log of the day's money after fees and real funding — train a PPO (proximal policy optimization) agent from Stable-Baselines3 on 2021–2023, and test it on January 2024 to October 2026, which it never saw, on the BTCUSDT perpetual. Then the traps: training longer, a one-day look-ahead bug, four other random seeds, and 1,000 coin flips that switch as often. And the same idea through FreqAI, freqtrade's built-in machine learning, with every default kept — once with its own example reward, once with ours.

The result: on the years it trained on, the agent turned 10,000 into 5.4 billion — memory, not trading (100,000 steps = 274 games of a year cut from the same three years). On the years it never saw: 8,173, while holding the perpetual made 15,043. Training longer made the past better and the future worse: 28,290 → 4.7 million → 5.4 billion → 422 billion on the training years, 6,372 → 8,081 → 8,173 → 1,766 on the new ones. A single off-by-one in the observation window (it ends WITH the day being traded) produced 110 billion on the never-seen years. Five seeds ended between 4,802 and 11,956, agreeing with seed 0 on only 52–58% of days, and none reached holding. The agent beat 84% of coin flips — mostly by leaning long — with a Sharpe ratio of 0.01 against 0.51 for holding. FreqAI with its example reward (+25 for every opened trade) learned to open trades, not to make money: 253 trades, all long, 2.1 days each, 10,000 → 6,772 (Sharpe −0.23). With our reward it kept a model that never trades (10,000 → 10,000): it picks the best model on ~110 held-back days, where doing nothing scored 0. Note: FreqAI ends every training game at a 2% loss by default — the code's fallback says 80%, but freqtrade's config schema fills in 0.02 first.

- Notebook: `q13_rl_trading_bot.ipynb` — every cell has a title and one sentence above it; run it top to bottom.
- Agent: PPO from Stable-Baselines3 in a gymnasium environment, plus FreqAI (freqtrade 2026.10) with its own example reward and ours.
- Data: [data.binance.vision](https://data.binance.vision), each monthly file checked against Binance's own SHA-256.
- Shared code: [`../quant-lib`](../quant-lib) (the notebook downloads it in its first cell).

Education, not financial advice. Backtested results do not predict future returns.
