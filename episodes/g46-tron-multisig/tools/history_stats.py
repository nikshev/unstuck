"""The "gas" story in numbers: TRX that came INTO the bait, and how fast TRX left again.
usage: history_stats.py data/all_tx.json <bait hex> <scam-side hex,hex>"""
import json, sys, statistics
from collections import Counter
from datetime import datetime, timezone

txs = json.load(open(sys.argv[1]))
bait, scam_side = sys.argv[2], set(sys.argv[3].split(","))   # first funder + controlling key
when = lambda s: datetime.fromtimestamp(s, timezone.utc).strftime("%Y-%m-%d %H:%M:%S")

ins, outs = [], []                                     # (time, other address, amount in sun)
for t in txs:
    c = t["raw_data"]["contract"][0]
    if c["type"] != "TransferContract": continue       # plain TRX transfers only
    v, ts = c["parameter"]["value"], t["block_timestamp"] / 1000
    if v["to_address"] == bait and v["owner_address"] != bait:
        ins.append((ts, v["owner_address"], v["amount"]))
    elif v["owner_address"] == bait:
        outs.append((ts, v["to_address"], v["amount"]))

paid_by_bait = {o[1] for o in outs}
dust = [i for i in ins if i[2] < 1_000_000]            # under 1 TRX
# CONSERVATIVE: drop the scam side AND anyone who ever received money from the bait
dep = [i for i in ins if i[2] >= 1_000_000 and i[1] not in scam_side and i[1] not in paid_by_bait]

print(f"incoming TRX transfers: {len(ins)}  (dust < 1 TRX: {len(dust)})")
senders = Counter(i[1] for i in dep)
print(f"deposits >= 1 TRX from outside (conservative): {len(dep)} from {len(senders)} addresses"
      f" = {sum(i[2] for i in dep) / 1e6:,.6f} TRX")
print(f"  addresses that paid more than once: {sum(1 for n in senders.values() if n > 1)}")
size = sorted(i[2] / 1e6 for i in dep)
print(f"  deposit size: median {statistics.median(size):.6f} TRX, max {size[-1]:.6f} TRX")

gaps = []                                              # deposit -> the NEXT outgoing transfer
for ts, _, _ in dep:
    nxt = [o[0] for o in outs if o[0] >= ts]
    if nxt: gaps.append(nxt[0] - ts)
print(f"  next outgoing transfer after a deposit: median {statistics.median(gaps):.0f} s;"
      f" within 120 s in {sum(g <= 120 for g in gaps)} of {len(gaps)} cases")
print(f"outgoing TRX transfers: {len(outs)}, total {sum(o[2] for o in outs) / 1e6:,.6f} TRX")
print(f"first deposit {when(dep[0][0])} | last deposit {when(dep[-1][0])}")
