import pandas as pd
from freqtrade.persistence import Trade
from freqtrade.strategy import IStrategy
class XGBFixed(IStrategy):
    timeframe = "1d"
    minimal_roi = {"0": 100}
    stoploss = -0.99
    def populate_indicators(self, df, metadata):
        s = pd.read_csv("user_data/signal.csv", index_col=0,
                        parse_dates=True)["long"]
        df["long"] = df["date"].map(s)          # read, never trained here
        return df
    def populate_entry_trend(self, df, metadata):
        df.loc[df["long"] == 1, "enter_long"] = 1
        return df
    def populate_exit_trend(self, df, metadata):
        df.loc[df["long"] == 0, "exit_long"] = 1
        return df
class XGBMartingale(XGBFixed):
    N = 2                          # base 167: Binance's minimum is 100
    def custom_stake_amount(self, pair, current_time, current_rate,
                            proposed_stake, min_stake, max_stake, leverage,
                            entry_tag, side, **kwargs):
        k = 0
        done = Trade.get_trades_proxy(is_open=False)
        for t in sorted(done, key=lambda t: t.close_date_utc):
            k = k + 1 if t.close_profit_abs < 0 else 0
            k = 0 if k == self.N else k
        return min(500 / (2 ** self.N - 1) * 2 ** k, max_stake)
