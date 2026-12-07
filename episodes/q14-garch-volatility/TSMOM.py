import numpy as np
import pandas as pd
from freqtrade.strategy import IStrategy
class TSMOM(IStrategy):
    # q02: 12-month lookback, 40% target volatility; leverage 1; shorts on
    LOOKBACK, TARGET, LEV, SHORTS, MONEY = 365, 0.40, 1, True, 500
    timeframe = "1d"
    can_short = True
    minimal_roi = {"0": 100}
    stoploss = -0.99
    position_adjustment_enable = True
    startup_candle_count = 366
    def populate_indicators(self, df, metadata):
        returns = df["close"].pct_change()
        df["sigma"] = returns.ewm(com=60).std() * np.sqrt(365)  # q02
        df["mom"] = df["close"] / df["close"].shift(self.LOOKBACK) - 1
        df["month_end"] = (df["date"] + pd.Timedelta(days=1)).dt.day == 1
        return df
    def populate_entry_trend(self, df, metadata):
        df.loc[df["month_end"] & (df["mom"] > 0), "enter_long"] = 1
        if self.SHORTS:
            df.loc[df["month_end"] & (df["mom"] < 0), "enter_short"] = 1
        return df
    def populate_exit_trend(self, df, metadata):
        df.loc[df["month_end"] & (df["mom"] < 0), "exit_long"] = 1
        df.loc[df["month_end"] & (df["mom"] > 0), "exit_short"] = 1
        return df
    def leverage(self, pair, **kwargs):
        return self.LEV
    def target_margin(self, pair):
        df, _ = self.dp.get_analyzed_dataframe(pair, self.timeframe)
        coins = len(self.dp.current_whitelist())
        weight = self.TARGET / float(df["sigma"].iloc[-1]) / coins
        return weight * self.MONEY / self.LEV        # a fixed 500
    def custom_stake_amount(self, pair, current_time, current_rate,
                            proposed_stake, min_stake, max_stake, leverage,
                            entry_tag, side, **kwargs):
        return min(self.target_margin(pair), max_stake)
    def adjust_trade_position(self, trade, current_time, current_rate,
                              current_profit, min_stake, max_stake,
                              current_entry_rate, current_exit_rate,
                              current_entry_profit, current_exit_profit,
                              **kwargs):
        if current_time.day != 1 or trade.has_open_orders:
            return None
        if trade.open_date_utc.date() == current_time.date():
            return None
        target = self.target_margin(trade.pair)
        now = trade.amount * current_rate / trade.leverage
        change = target - now
        if abs(change) < 0.1 * target:
            return None
        if change > 0:
            return min(change, max_stake)
        return max(change, -0.999 * now)
