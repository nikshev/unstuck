"""TRON addresses: 21 bytes (0x41 + 20) <-> Base58Check text that starts with T."""
import hashlib, sys

ALPHABET = "123456789ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz"   # no 0, O, I, l

def checksum(raw):                     # first 4 bytes of a double SHA-256
    return hashlib.sha256(hashlib.sha256(raw).digest()).digest()[:4]

def to_b58(hex21):                     # 41 + 20 bytes  ->  T...
    raw = bytes.fromhex(hex21)
    n = int.from_bytes(raw + checksum(raw), "big")
    s = ""
    while n:
        n, r = divmod(n, 58)
        s = ALPHABET[r] + s
    return s

def to_hex(addr):                      # T...  ->  41 + 20 bytes
    n = 0
    for ch in addr:
        n = n * 58 + ALPHABET.index(ch)
    raw = n.to_bytes(25, "big")
    assert checksum(raw[:21]) == raw[21:], "bad checksum: a typo in the address"
    return raw[:21].hex()

if __name__ == "__main__":
    for x in sys.argv[1:]:
        print(x, "->", to_b58(x) if x.startswith("41") else to_hex(x))
