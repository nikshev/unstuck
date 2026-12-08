"""The bait's USDT balance over time, rebuilt from its public TRC-20 transfers.
Prints every move of 100 USDT or more.
usage: usdt_balance_timeline.py data/all_trc20.json <bait T-address>"""
import json, sys
from datetime import datetime, timezone

USDT = "TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t"                  # the REAL USDT contract on TRON
bait = sys.argv[2]
rows = [t for t in json.load(open(sys.argv[1])) if t["token_info"]["address"] == USDT]
rows.sort(key=lambda t: t["block_timestamp"])

balance = 0                                                  # in millionths of a USDT
for t in rows:
    amount = int(t["value"]) * (1 if t["to"] == bait else -1)
    balance += amount
    if abs(amount) >= 100_000_000:
        when = datetime.fromtimestamp(t["block_timestamp"] / 1000, timezone.utc)
        print(when.strftime("%Y-%m-%d %H:%M"),
              f"{amount / 1e6:+10,.2f} USDT -> balance {balance / 1e6:,.6f}")
print(f"rebuilt balance now: {balance / 1e6:,.6f} USDT  ({len(rows)} USDT transfers)")
