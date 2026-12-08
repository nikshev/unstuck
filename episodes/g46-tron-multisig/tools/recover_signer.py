"""Who SIGNED a TRON transaction? Public math only: tx hash + signature -> public key -> address.
No private key is involved, and none can be derived from this."""
import hashlib, json, subprocess, sys
sys.path.insert(0, __file__.rsplit("/", 1)[0])          # find b58.py next to this file
from b58 import to_b58

# secp256k1: the curve Bitcoin, Ethereum and TRON all sign with
P = 2**256 - 2**32 - 977
N = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFEBAAEDCE6AF48A03BBFD25E8CD0364141
G = (0x79BE667EF9DCBBAC55A06295CE870B07029BFCDB2DCE28D959F2815B16F81798,
     0x483ADA7726A3C4655DA4FBFC0E1108A8FD17B448A68554199C47D08FFB10D4B8)

def add(a, b):                                          # add two points on the curve
    if a is None: return b
    if b is None: return a
    if a[0] == b[0] and (a[1] + b[1]) % P == 0: return None
    if a == b: k = 3 * a[0] * a[0] * pow(2 * a[1], -1, P)
    else:      k = (b[1] - a[1]) * pow(b[0] - a[0], -1, P)
    x = (k * k - a[0] - b[0]) % P
    return (x, (k * (a[0] - x) - a[1]) % P)

def mul(n, pt):                                         # n * point, by doubling
    r = None
    while n:
        if n & 1: r = add(r, pt)
        pt = add(pt, pt); n >>= 1
    return r

def recover(z, sig):                                    # z = the tx hash, as a number
    r, s = int(sig[:64], 16), int(sig[64:128], 16)      # the signature is (r, s, v)
    v = int(sig[128:130], 16); v = v - 27 if v >= 27 else v
    y = pow((r**3 + 7) % P, (P + 1) // 4, P)            # rebuild the point R from r ...
    if y % 2 != v: y = P - y                            # ... v says which of its two y
    rinv = pow(r, -1, N)
    Q = add(mul(s * rinv % N, (r, y)), mul(-z * rinv % N, G))   # Q = the signer's PUBLIC key
    pub = Q[0].to_bytes(32, "big") + Q[1].to_bytes(32, "big")
    h = subprocess.check_output(["cast", "keccak", "0x" + pub.hex()]).decode().strip()
    return to_b58("41" + h[-40:])                       # last 20 bytes + 0x41 -> T...

if __name__ == "__main__":
    tx = json.load(open(sys.argv[1]))
    txid = hashlib.sha256(bytes.fromhex(tx["raw_data_hex"])).hexdigest()
    assert txid == tx["txID"], "txID mismatch"          # the hash we check IS the tx id
    for sig in tx["signature"]:
        print(recover(int(txid, 16), sig))
