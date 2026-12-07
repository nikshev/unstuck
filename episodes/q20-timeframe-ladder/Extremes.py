import os
import pandas as pd
from freqtrade.strategy import IStrategy
class Extremes(IStrategy):
    timeframe = "1m"
    can_short = True
    minimal_roi = {"0": 1e9}                # never take profit by itself
    stoploss = -0.99                        # never stop out by itself
    order_types = {"entry": "limit", "exit": "limit",
                   "stoploss": "market", "stoploss_on_exchange": False}
    def bot_start(self, **kwargs):
        run = os.environ["RUN"]
        self.plan = pd.read_csv(f"user_data/{run}.csv",
                                parse_dates=["time"]).set_index("time")
        self.side = run.split("_")[1]       # long or short
    def populate_indicators(self, df, metadata):
        nxt = df["date"] + pd.Timedelta(minutes=1)
        df["act"] = nxt.map(self.plan["act"])   # the next minute's order
        return df
    def populate_entry_trend(self, df, metadata):
        df.loc[df["act"] == "enter", f"enter_{self.side}"] = 1
        return df
    def populate_exit_trend(self, df, metadata):
        df.loc[df["act"] == "exit", f"exit_{self.side}"] = 1
        return df
    def custom_entry_price(self, current_time, **kwargs):
        return self.plan["price"][current_time]   # the low or the high
    def custom_exit_price(self, current_time, **kwargs):
        return self.plan["price"][current_time]
    def custom_stake_amount(self, max_stake, **kwargs):
        return min(500.0, max_stake)          # never more than 500
