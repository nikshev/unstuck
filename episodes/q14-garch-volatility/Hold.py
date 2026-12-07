from freqtrade.strategy import IStrategy
class Hold1x(IStrategy):
    LEV = 1
    timeframe = "1d"
    minimal_roi = {"0": 100}
    stoploss = -0.99                        # the same stop as q02
    def populate_indicators(self, df, metadata):
        return df
    def populate_entry_trend(self, df, metadata):
        df["enter_long"] = 1                # buy whenever not holding
        return df
    def populate_exit_trend(self, df, metadata):
        return df                           # and never sell
    def leverage(self, pair, **kwargs):
        return self.LEV
class Hold2x(Hold1x):
    LEV = 2
