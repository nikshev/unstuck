"""For EVERY transaction the bait address ever authorised, recover who actually signed it.
Public math only (recover_signer.py). usage: signer_audit.py data/all_tx.json <bait hex>"""
import hashlib, json, sys, time, urllib.request
from collections import Counter
sys.path.insert(0, __file__.rsplit("/", 1)[0])
from recover_signer import recover

def by_id(txid):                       # the listing sometimes re-encodes raw_data: refetch it
    req = urllib.request.Request("https://api.trongrid.io/wallet/gettransactionbyid",
                                 data=json.dumps({"value": txid}).encode(),
                                 headers={"content-type": "application/json"})
    for _ in range(5):
        time.sleep(1)                  # keyless TronGrid: stay under its rate limit
        t = json.load(urllib.request.urlopen(req))
        if "raw_data_hex" in t: return t
    sys.exit(f"could not refetch {txid}")

bait = sys.argv[2]
txs = json.load(open(sys.argv[1]))
mine = [t for t in txs if t["raw_data"]["contract"][0]["parameter"]["value"]
        .get("owner_address") == bait]                  # authorised FROM the bait
signed, per_type = Counter(), Counter()
for t in mine:
    txid = t["txID"]
    if hashlib.sha256(bytes.fromhex(t.get("raw_data_hex", ""))).hexdigest() != txid:
        t = by_id(txid)
    who = tuple(recover(int(txid, 16), s) for s in t["signature"])
    signed[who] += 1
    per_type[(t["raw_data"]["contract"][0]["type"], who)] += 1

print(f"transactions authorised FROM the bait address: {len(mine)}")
for who, n in signed.most_common():
    print(f"  {n:4d} signed by {', '.join(who)}")
for (kind, who), n in sorted(per_type.items()):
    print(f"       {kind:32s} {', '.join(who)}  x{n}")
