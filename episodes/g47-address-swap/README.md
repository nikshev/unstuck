# g47 — Crypto Clipper Malware: How Your Wallet Address Gets Swapped (and How to Catch It)

The address you send to can be swapped in **three places**: at the **source** (a web page, a QR code,
a fake app), **on the way** (the clipboard — clipper malware), and in **memory** (your transaction
history — address poisoning). This folder holds only **detection and measurement** tools: arithmetic,
a checksum experiment, a QR checker, an identicon comparison and one local-chain test.

> ⚠️ **Nothing here touches the clipboard, generates addresses or looks for look-alikes.** The only
> look-alike pair used is the **public** one from the documented 1,155 WBTC address-poisoning case
> (3 May 2024, SlowMist via ChainCatcher). The two QR posters are ready-made PNGs holding Anvil's
> **public test accounts** #0 and #1 — never send real money to either address. The poster generator is
> deliberately not published; only the checker is.

## Install

```bash
python3 -m venv .venv && .venv/bin/pip install -r requirements.txt   # eth-utils, eth-hash, opencv
npm install                                                           # ethers 6.13.4, ethereum-blockies-base64 1.0.2
# Foundry (cast + anvil) for reproduce_anvil.sh: https://book.getfoundry.sh
```

## Run it (everything is local, no RPC, no key, no network)

```bash
.venv/bin/python swap_math.py
.venv/bin/python checksum_experiment.py
.venv/bin/python qr_check.py poster_honest.png   0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266
.venv/bin/python qr_check.py poster_mismatch.png 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266; echo "exit code: $?"
.venv/bin/python qr_check.py qr_uri.png          0x70997970C51812dc3A010C7d01b50e0d17dc79C8
node ethers_checksum.cjs
mkdir -p icons && node identicons.cjs icons
./reproduce_anvil.sh          # starts its own Anvil on :8546 and stops only that process
```

What you get (2026-12-07, identical to the pilot run):

| tool | real output |
|---|---|
| `swap_math.py` — price list | 4 chars `65,536` tries · 8 chars hex `4,294,967,296` (~4.3 billion) vs base58 `128,063,081,718,016` (~128.1 trillion) · 10 chars `1,099,511,627,776` |
| `swap_math.py` — the real pair | `0xd9A1b0B1e1aE382DbDc898Ea68012FfcB2853a91` vs `0xd9A1C3788D81257612E2581A6ea0aDa244853a91`: first **4** + last **6** match, **27 of 40** differ, cost `16^10` (~1.1 trillion), EIP-55 `True True`, short display `0xd9A1...3a91` twice → `True` |
| `checksum_experiment.py` (100,000 samples, seed 47) | **A** typo: `27` pass (0.027 %) → caught **99.973 %** · **B** different valid address (what a clipper pastes): caught **0.000 %** · **C** all-lowercase: accepted as an address **100,000 / 100,000**, only `22` count as checksummed |
| `qr_check.py` | honest poster → `MATCH` · other poster → QR holds `0x70997970C51812dc3A010C7d01b50e0d17dc79C8` → `MISMATCH - do not send` (exit code 1) · `qr_uri.png` → `ethereum:0x70997970C51812dc3A010C7d01b50e0d17dc79C8@1?value=1e18` (EIP-681 payment link: chain 1, 1 ether in wei) |
| `ethers_checksum.cjs` (ethers 6.13.4) | correct → accepted · one letter re-cased → `REJECTED: bad address checksum` · all lowercase → accepted and converted |
| `identicons.cjs` | same icon for the lowercase form `true` (both) · `icons identical: false` |
| `reproduce_anvil.sh` (cast 1.5.1-stable, local Anvil) | `cast to-check-sum-address <bad>` silently prints the correct form · `cast send <bad>` → `"status": "0x1"`, `"to": "0x70997970c51812dc3a010c7d01b50e0d17dc79c8"` (lowercase) · balance `10001.000000000000000000` |

What this does **not** show: how a specific wallet app behaves. `cast` 1.5.1 accepting a bad checksum is
one version of one tool — test your own wallet before you generalise.

## Which check catches which swap

| check | typo | clipper look-alike | poisoned history | lying source |
|---|---|---|---|---|
| first 4 + last 4 | only on the edges | no | no | no |
| whole address: pasted = source | yes | yes | no | no |
| EIP-55 checksum | yes (99.973 %) | no (0 %) | no | no |
| identicon | if you remember it | if you remember it | if you remember it | no |
| hardware-wallet screen | if you compare | if you compare | no | no |
| test transfer | yes* | yes* | yes* | yes* |
| address book filled via a 2nd channel | yes | yes | yes | yes |
| read the MIDDLE aloud on a 2nd channel | yes | yes | yes | yes |

\* only if the recipient confirms on a second channel **and you do not paste again** for the main transfer.

## The 30-second check

1. A new recipient: only through a **second channel** (call, another messenger) — read the **middle**.
2. Save it in your **address book**; from then on send only from there.
3. QR code: check the address your **wallet decoded** on its confirmation screen, never the sticker.
4. Big transfer: test → confirmation on another channel → main transfer **without a new paste**.
5. A seed phrase never goes into the clipboard; suspect a clipper → move funds from a **clean** device.

## If you run a website

The Optimizely incident (16 Nov 2026, Report URI): a third-party script is your script. Use a
**Content Security Policy** that limits where scripts load from and where they send data, and
**Subresource Integrity** (`integrity="sha384-..."`) for static third-party files.

## Sources

- Report URI, *World's Largest Brands Infected With Malware Via Optimizely* (16–17 Nov 2026): https://blog.report-uri.com/worlds-largest-brands-infected-with-malware-via-optimizely/
- Decrypt (17 Nov 2026): https://decrypt.co/383414/optimizely-hack-hijacked-ledger-bbc-and-176-other-sites-to-swap-crypto-wallet-addresses
- Scott Helme (17 Nov 2026): https://scotthelme.co.uk/reflecting-on-the-optimizely-incident-and-why-we-keep-failing/
- Microsoft Security (17 Jun 2026), CryptoBandits: https://www.microsoft.com/en-us/security/blog/2026/06/17/crypto-clipper-uses-tor-worm-like-propagation-for-persistence-control/
- ESET (8 Feb 2019), Android/Clipper.C: https://www.eset.com/blog/en/research/first-clipper-malware-google-play
- Cyble (2 Nov 2022), Laplas Clipper: https://cyble.com/blog/new-laplas-clipper-distributed-by-smokeloader/
- Bitdefender (31 Mar 2020), fake QR generators: https://www.bitdefender.com/en-us/blog/hotforsecurity/bitcoin-thieves-use-malicious-qr-code-readers-to-steal-45000-this-month
- The 1,155 WBTC pair: https://www.chaincatcher.com/en/article/2123449
- EIP-55: https://eips.ethereum.org/EIPS/eip-55 · EIP-681: https://eips.ethereum.org/EIPS/eip-681
