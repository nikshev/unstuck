from datetime import timedelta
import pandas as pd
from freqtrade.strategy import IStrategy
PLAN = pd.read_csv("user_data/plan.csv", index_col=0, parse_dates=True)
class Levels(IStrategy):
    timeframe = "4h"
    can_short = True
    minimal_roi = {"0": 100}                # only custom_roi below
    use_custom_roi = True
    stoploss = -0.99
    def populate_indicators(self, df, metadata):
        nxt = df["date"] + timedelta(hours=4)   # the candle traded
        df["side"] = nxt.map(PLAN["side"]).fillna(0)
        return df
    def populate_entry_trend(self, df, metadata):
        df.loc[df["side"] == 1, "enter_long"] = 1
        df.loc[df["side"] == -1, "enter_short"] = 1
        return df
    def populate_exit_trend(self, df, metadata):
        return df
    def confirm_trade_entry(self, pair, order_type, amount, rate,
                            time_in_force, current_time, **kwargs):
        return current_time.minute == 0 and current_time.hour % 4 == 0
    def custom_entry_price(self, pair, trade, current_time,
                           proposed_rate, entry_tag, side, **kwargs):
        p = PLAN.loc[pd.Timestamp(current_time).floor("4h")]
        return p["buy"] if side == "long" else p["sell"]
    def custom_roi(self, pair, trade, current_time, trade_duration,
                   entry_tag, side, **kwargs):
        start = pd.Timestamp(trade.open_date_utc).floor("4h")
        p = PLAN.loc[start]                     # this candle's plan
        target = p["sell"] if side == "long" else p["buy"]
        return trade.calc_profit_ratio(target)
    def custom_exit(self, pair, trade, current_time, **kwargs):
        if current_time.minute == 59 and current_time.hour % 4 == 3:
            return "candle end"
