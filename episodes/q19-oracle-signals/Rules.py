import os
import pandas as pd
from freqtrade.strategy import IStrategy
class Rules(IStrategy):
    timeframe = "1d"
    can_short = True
    minimal_roi = {"0": 1e9}                # never take profit by itself
    stoploss = -0.99                        # never stop out by itself
    def populate_indicators(self, df, metadata):
        pos = pd.read_csv("user_data/rules.csv", index_col=0,
                          parse_dates=True)[os.environ["RULE"]]
        df["want"] = df["date"].map(pos)       # known at this close
        return df
    def populate_entry_trend(self, df, metadata):
        df.loc[df["want"] == 1, "enter_long"] = 1
        df.loc[df["want"] == -1, "enter_short"] = 1
        return df
    def populate_exit_trend(self, df, metadata):
        df.loc[df["want"] != 1, "exit_long"] = 1
        df.loc[df["want"] != -1, "exit_short"] = 1
        return df
    def custom_stake_amount(self, max_stake, **kwargs):
        return min(500.0, max_stake)          # never more than 500
    def adjust_trade_position(self, trade, current_time,
                              current_rate, **kwargs):
        if current_time.hour != 0 or trade.has_open_orders:
            return None                       # once a day
        if trade.open_date_utc == current_time:
            return None
        now = trade.amount * current_rate     # the position's worth
        if abs(now - 500.0) < 50.0:
            return None                       # within 10%: leave it
        return max(500.0 - now, -0.999 * now) # back to 500
