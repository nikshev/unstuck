"""g47 — what the EIP-55 checksum catches, and what it can't.

Random 20-byte values (NOT keys, nobody owns them) are written in checksummed form, then:
  A. one-character typo      -> does the mixed-case string still pass EIP-55?
  B. a completely different valid address (what a clipper pastes) -> does it pass?
  C. the same address written all-lowercase -> is it checksummed? is it still accepted as an address?
Fixed seed, so every number is reproducible.
"""
import random

from eth_utils import is_address, is_checksum_address, to_checksum_address

N = 100_000
rng = random.Random(47)
HEX = "0123456789abcdef"


def rand_addr():
    return to_checksum_address("0x" + rng.randbytes(20).hex())


def typo(a: str) -> str:
    body = list(a[2:])
    i = rng.randrange(40)
    old = body[i].lower()
    new = rng.choice([c for c in HEX if c != old])
    if new.isalpha() and rng.random() < 0.5:
        new = new.upper()
    body[i] = new
    return "0x" + "".join(body)


typo_pass = sum(is_checksum_address(typo(rand_addr())) for _ in range(N))
swap_pass = sum(is_checksum_address(rand_addr()) for _ in range(N))
low = [rand_addr().lower() for _ in range(N)]
low_checksummed = sum(is_checksum_address(a) for a in low)
low_accepted = sum(is_address(a) for a in low)

print(f"samples per test: {N:,}  (seed 47)")
print()
print("A. one-character typo in a checksummed address")
pct = lambda k: f"{100 * k / N:.3f} %"
caught = N - typo_pass
print(f"   still passes EIP-55: {typo_pass:,} = {pct(typo_pass)}  -> caught {caught:,} = {pct(caught)}")
print("B. a different, valid address pasted instead (clipper swap)")
print(f"   passes EIP-55:       {swap_pass:,}  -> caught {N - swap_pass:,} = {pct(N - swap_pass)}")
print("C. the same address written all-lowercase")
print(f"   is a checksummed address: {low_checksummed:,}")
print(f"   still accepted as an address: {low_accepted:,} = {pct(low_accepted)}")
