import pandas as pd
from TSMOM import TSMOM
class Regime(TSMOM):
    def populate_indicators(self, df, metadata):
        df = super().populate_indicators(df, metadata)
        s = pd.read_csv("user_data/turbulent.csv", index_col=0,
                        parse_dates=True)["wild"]
        df["wild"] = df["date"].map(s).fillna(0)    # that evening's call
        df["mom_me"] = df["mom"].where(df["month_end"]).ffill()
        df["back"] = (df["wild"] == 0) & (df["wild"].shift(1) == 1)
        return df
    def populate_entry_trend(self, df, metadata):
        go = (df["wild"] == 0) & (df["month_end"] | df["back"])
        sign = df["mom"].where(df["month_end"], df["mom_me"])
        df.loc[go & (sign > 0), "enter_long"] = 1
        df.loc[go & (sign < 0), "enter_short"] = 1
        return df
    def populate_exit_trend(self, df, metadata):
        df = super().populate_exit_trend(df, metadata)
        df.loc[df["wild"] == 1, ["exit_long", "exit_short"]] = 1
        return df
class Smaller(TSMOM):
    TARGET = 0.40 * 0.53                   # q02, no filter, less money in
