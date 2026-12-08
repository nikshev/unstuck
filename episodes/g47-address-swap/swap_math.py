"""g47 — what a look-alike address costs, and what one REAL look-alike pair looks like.

Pure arithmetic + one PUBLIC pair from a documented incident.
No keys, no address generation, no search of any kind.
"""
from eth_utils import is_checksum_address

# 1. the price of a look-alike: random tries to match n characters of ONE target
print("### 1. cost of a look-alike = expected random tries for ONE target")
print(f"{'chars matched':>13} | {'hex (ETH), 16^n':>26} | {'base58 (BTC/TRON), ~58^n':>32}")
for n in (4, 6, 8, 10, 12):
    print(f"{n:>13} | {16 ** n:>26,} | {58 ** n:>32,}")
print(f"8 chars: hex ~{16 ** 8 / 1e9:.1f} billion tries, base58 ~{58 ** 8 / 1e12:.1f} trillion tries")
print(f"all 40 hex chars: 16^40 = {16 ** 40:.3e} tries (that is the SAME address)")
print()

# 2. the real pair: 1,155 WBTC address poisoning, 3 May 2024 (SlowMist via ChainCatcher)
print("### 2. a REAL look-alike: 1,155 WBTC, 3 May 2024 (SlowMist / ChainCatcher)")
genuine = "0xd9A1b0B1e1aE382DbDc898Ea68012FfcB2853a91"
lookalike = "0xd9A1C3788D81257612E2581A6ea0aDa244853a91"
print("genuine   ", genuine)
print("look-alike", lookalike)

g, l = genuine[2:].lower(), lookalike[2:].lower()   # the 40 hex characters, case ignored
pre = 0
while pre < 40 and g[pre] == l[pre]:
    pre += 1
suf = 0
while suf < 40 and g[-1 - suf] == l[-1 - suf]:
    suf += 1
differ = sum(a != b for a, b in zip(g, l))
print(f"matching first chars: {pre}    matching last chars: {suf}")
print(f"characters that differ: {differ} of 40")
cost = 16 ** (pre + suf)
print(f"cost of matching {pre}+{suf}: 16^{pre + suf} = {cost:,} tries (~{cost / 1e12:.1f} trillion)")
print("both pass the EIP-55 checksum:", is_checksum_address(genuine), is_checksum_address(lookalike))
print()

# 3. what a short display shows: first 4 + last 4 hex characters
print("### 3. the short display many wallets use")
for name, a in (("genuine", genuine), ("look-alike", lookalike)):
    print(f"{name:>10}: {a[:6]}...{a[-4:]}")
print("identical in the short display:", genuine[:6] + genuine[-4:] == lookalike[:6] + lookalike[-4:])
