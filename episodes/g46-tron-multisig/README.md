# g46 — Free USDT Seed Phrase? Why You Can't Withdraw It (TRON Multisig Scam)

A seed phrase gives you a **private key** and an **address**. On TRON, *who may sign* for that address is
decided by the account's **permission table** (owner / active), not by the phrase. One
`AccountPermissionUpdate` transaction — 100 TRX — rewrites the table, and the phrase is left with an
address it can no longer control. This folder proves it on a real bait wallet using **public data only**.

> ⚠️ **Read-only.** Every command reads TRON mainnet through the public TronGrid API — no API key, no
> wallet, no private key. Nothing is signed and nothing is broadcast. The one transaction built
> (`createtransaction`) is an **unsigned** 1 TRX transfer that is only shown to the network to ask
> *"who would have to sign this?"*. **No seed phrase is used, shown or needed anywhere.**
>
> **Do not send anything to the addresses below.** They are a scam.

The subject, `TAy4omTf7uENvTm2QrT22ZY8BvdrjXUKzC`, is the bait wallet publicly reported by the
SANS Internet Storm Center ([diary 31646](https://isc.sans.edu/diary/31646), Feb 2025).

## Run it

```bash
./reproduce_reads.sh | tee transcript.txt
```

Needs `bash`, `curl`, `jq`, `python3` (standard library only) and `cast` from
[Foundry](https://book.getfoundry.sh/) (used for Keccak-256 in `tools/recover_signer.py`). About 2 minutes:
keyless TronGrid rate-limits bursts, so every call is paced and retried.

## What you get (TRON mainnet, 2026-12-07, block 88,659,263)

| step | real output |
|---|---|
| 1. `getaccount` of the bait | owner permission `"Ofjdhdiith"`, threshold `1`, keys = **`TGk7y7ujGF2WZhpmwvrLP1YaBeM9pcKuk5`** weight `1`; active id `2` `"Jrjrjrhhru"`: the same single key. The bait's own address is **not** in the table. Balance `1000001` sun |
| 2. `balanceOf(bait)` on the **real** USDT `TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t` | `3.791984` USDT |
| 3. `getaccount` of `TGk7y7…` | an ordinary wallet: its own address, weight 1, threshold 1 |
| 4. unsigned 1 TRX transfer → `getsignweight` | threshold `1`, keys `[TGk7y7…]`, result **`NOT_ENOUGH_PERMISSION`** |
| 5. chain parameters | `getUpdateAccountPermissionFee` = `100000000` sun (100 TRX), `getMultiSignFee` = `1000000` (1 TRX), `getEnergyFee` = `100` |
| 6. full history (`tools/fetch_history.sh`) | 1,731 transactions · 139 TRC-20 transfers |
| 7. the hand-over | tx `731bf76dabf4c2d4b08e6405f0fe8302db99644b95d1b0d0ac77e4627d7e88d9`, `2025-01-09T09:47:33Z`, fee `100000000`, new owner + active = `414a4f…00d1` = `TGk7y7…` |
| 8. who signed (`tools/recover_signer.py`, `tools/signer_audit.py`) | the hand-over: **`TAy4…` itself** (the phrase's key). Of **538** transactions authorised from the bait, **537** were signed by `TGk7y7…` (474 TRX transfers + 63 contract calls), **1** by the phrase's key — the hand-over |
| 9. the "gas" money (`tools/history_stats.py`) | 1,080 incoming TRX transfers (532 dust < 1 TRX); counted conservatively, **517 deposits from 200 addresses = 17,840.474068 TRX**; 68 addresses paid more than once; median 29.878154 TRX, max 323.21; next transfer out after a deposit: median **63 s**, within 120 s in 458 of 517 cases; 474 transfers out = 22,353.123302 TRX |
| 10. USDT balance over time (`tools/usdt_balance_timeline.py`) | peak 5,917.011992 (2025-01-10); 5,654.411984 (01-30); −5,000 on 02-06; 0.791984 (02-25); now 3.791984 — matches step 2 |
| 11. the scammer's own 5,000 USDT move | 64,285 energy, fee 13,142,220 sun = 13.14222 TRX (Feb 2025 prices) |
| 12. same trick in 2022: `TBwhuNzoB1iMGPWALMDcutMMjQMpgaGT9h` | owner/active = `TWYwbCfYGzzpPha7xvoCXD2hDVPMHsw19C`; two `AccountPermissionUpdateContract` on 2022-06-12, 100 TRX each |
| 13. the bait gets address-poisoned too | look-alike senders 15 s and 99 s after its own transfers |

**"Conservative"** = incoming transfers from the first funder, the controlling key, and *any address that
ever received money from the bait* are excluded, so the scammer's own wallets are not counted as victims.

## What the numbers do NOT say

- **200 addresses ≠ 200 people.** One person can have several addresses; some senders may be bots or the scammer.
- **63 s is a match in time**, not a signed link between a victim's TRX and the next transfer out.
- **Failed attempts are invisible:** a transaction without enough signature weight is rejected and never reaches the chain.
- **Energy prices change:** 13.14222 TRX was the price of *that* transaction in Feb 2025.

## The tools

| file | what it does |
|---|---|
| `tools/b58.py` | TRON address ⇄ 21 bytes (`0x41` + 20), Base58Check with the double-SHA-256 checksum |
| `tools/recover_signer.py` | recovers the signer's **address** from a transaction's hash + ECDSA signature (secp256k1, pure Python + `cast keccak`). Public math only: it cannot produce a private key |
| `tools/signer_audit.py` | runs that recovery over every transaction the bait ever authorised |
| `tools/fetch_history.sh` | downloads the full public history (TRX transactions + TRC-20 transfers) from TronGrid, 200 per page |
| `tools/history_stats.py` | the incoming/outgoing TRX statistics above |
| `tools/usdt_balance_timeline.py` | rebuilds the USDT balance from the public TRC-20 transfers |

## Check your own wallet in 10 seconds

Open your address on [Tronscan](https://tronscan.org) → **Permission** tab. Healthy = owner **and** active
list exactly **one key, your own address, weight 1, threshold 1**. Anything else, and you did not set up a
shared wallet yourself → stop depositing to that address.

1. A phrase you did not create is **not your wallet**. Send nothing to it, not even "gas".
2. Never sign anything that mentions **Account Permission Update**, **owner permission** or **active
   permission** unless you are deliberately setting up a shared wallet.
3. "Services" that promise to remove a multisig for a fee are scams too.

## Sources

- TRON docs — [Multi-signature](https://developers.tron.network/docs/multi-signature) ·
  [Accounts and keys](https://developers.tron.network/docs/account) ·
  [Signature validation](https://developers.tron.network/docs/transaction-signature-validation)
- SANS ISC diary 31646 — [Crypto Wallet Scam](https://isc.sans.edu/diary/31646) (Feb 2025)
- Kaspersky — [free seed phrase scam](https://www.kaspersky.com/blog/cryptowallet-free-seed-phrase-scam/52810/) (2024-12-23)
- Cointelegraph / AMLBot — [TRON addresses at risk of silent hijacking](https://cointelegraph.com/news/tron-addresses-risk-silent-hijacking) (2025-01-21)
- SlowMist — [Risk of wallet being maliciously multi-signed](https://slowmist.medium.com/beginners-guide-to-web3-security-risk-of-wallet-being-maliciously-multi-signed-fb5a9269ed87)
- The Block / Wintermute — [EIP-7702 sweepers](https://www.theblock.co/post/356481)
