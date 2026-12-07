import pandas as pd
from TSMOM import TSMOM
class FromFile(TSMOM):
    FILE = None                             # set by each class below
    def populate_indicators(self, df, metadata):
        df = super().populate_indicators(df, metadata)
        coin = metadata["pair"].split("/")[0]
        s = pd.read_csv(f"user_data/sigma_{self.FILE}.csv", index_col=0,
                        parse_dates=True)[coin]
        df["sigma"] = df["date"].map(s)     # made at that day's close
        return df
class Daily:
    def adjust_trade_position(self, trade, current_time, current_rate,
                              current_profit, min_stake, max_stake,
                              *args, **kwargs):
        if trade.has_open_orders or \
                trade.open_date_utc.date() == current_time.date():
            return None                     # any day, not only the 1st
        target = self.target_margin(trade.pair)
        now = trade.amount * current_rate / trade.leverage
        change = target - now
        if abs(change) < 0.1 * target:
            return None
        if change > 0:
            return min(change, max_stake)
        return max(change, -0.999 * now)
class GarchMonthly(FromFile):           # GARCH σ, next 30 days
    FILE = "garch_30d"
class Rolling30Monthly(FromFile):       # rolling 30-day σ
    FILE = "rolling_30d"
class GarchDaily(Daily, FromFile):      # GARCH σ, next day
    FILE = "garch_1d"
class Rolling30Daily(Daily, FromFile):  # rolling 30-day σ
    FILE = "rolling_30d"
class LongOrCash(TSMOM):
    SHORTS = False                          # q02's long-or-cash version
class LongOrCashGarch(GarchMonthly):
    SHORTS = False                          # the same, GARCH's sigma
