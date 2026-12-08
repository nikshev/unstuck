# g45 — What Is Flash USDT? I Made One to Show You It's Worth $0

A token's **name and symbol are free text** typed by whoever deploys it. Its **contract address** is
its identity. This folder builds a token that calls itself `USDT`, prints a million of it, sends ten
thousand to a "seller", and then shows every way to tell it apart from the real thing.

> ⚠️ **Educational demo, testnet only.** `DemoFakeUSDT` reverts with `testnet demo only` on any chain
> except Sepolia (`11155111`) and a local Anvil (`31337`); its name is `"Tether USD (FAKE DEMO)"`.
> There is no price, no logo, no liquidity pool and no "expiry" timer — `vanish()` is a manual action
> of the issuer, here only to explain the "it disappears after 90 days" story. Nothing in this folder
> sends anything to anyone.

## Run it locally (no RPC, no real key, no network)

```bash
anvil --port 8545 &
RPC=http://127.0.0.1:8545 \
PK=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \
SELLER=0x70997970C51812dc3A010C7d01b50e0d17dc79C8 \
./reproduce.sh
```

The `PK` above is Anvil's **published** dev key — never use it anywhere real.

What you get (local Anvil, 2026-12-07):

| step | real output |
|---|---|
| `name()` / `symbol()` / `decimals()` | `"Tether USD (FAKE DEMO)"` / `"USDT"` / `6` |
| `mint` 1,000,000 to me, `transfer` 10,000 to the seller | `"status": "0x1"` twice |
| `balanceOf(seller)` | `10000000000 [1e10]` → `cast format-units … 6` = `10000` |
| `totalSupply()` | `1000000000000 [1e12]` — all of it printed by me, nothing paid in |
| who wrote the `Transfer` log? | `logs[].address` = **the fake's address**; `topics[0]` = `0xddf252ad…b3ef` = `cast sig-event "Transfer(address,address,uint256)"` — the same fingerprint real USDT uses |
| `vanish(seller)` | `balanceOf(seller)` = `0`, `totalSupply` = `990000000000 [9.9e11]` |

## Run it on Sepolia

```bash
export RPC=<your Sepolia RPC>          # keep it off-screen / out of git
export PK=<a funded TEST key>          # never a key that holds real funds
export SELLER=<a second test wallet>   # e.g. a separate MetaMask test profile
./reproduce.sh
```

On Sepolia the script also asks the **real Uniswap V2 factory** for a pool:

```
$ cast call $FACTORY "getPair(address,address)(address)" $USDC $WETH   ->  0x72e46e15ef83c896de44B1874B4AF7dDAB5b4F74   (a real pool)
$ cast call $FACTORY "getPair(address,address)(address)" $FAKE $WETH   ->  0x0000000000000000000000000000000000000000   (no pool: nothing to sell into)
```

Deployed on Sepolia on 2026-12-07 (source verified on Etherscan, Exact Match):

- **Fake token** `DemoFakeUSDT`: [`0x1A5bf538821E66f377426321c33Bd720eAdc1289`](https://sepolia.etherscan.io/address/0x1A5bf538821E66f377426321c33Bd720eAdc1289#code)
  (compare: real USDT on Ethereum is `0xdAC17F958D2ee523a2206206994597C13D831ec7`)
1. Deploy: [`0x3fd2…11a1`](https://sepolia.etherscan.io/tx/0x3fd2afe57ce253a4ae6f64ba6be5a38aba5f426b526ee155abcbd178e72411a1)
2. Mint 1,000,000 "USDT" to the issuer: [`0x5f40…dcdc`](https://sepolia.etherscan.io/tx/0x5f40c274ee1e22576e3efb17dbe24b40ddea5223b5fbcad380e837463951dcdc)
3. Transfer 10,000 to the seller's test wallet: [`0x89b0…c14d`](https://sepolia.etherscan.io/tx/0x89b064e92af5b6e08f177d13406beb64634ee6e6d40452634e6de11c6074c14d)
4. `vanish(seller)`, the "expires after 90 days" story: [`0xcee9…36ee`](https://sepolia.etherscan.io/tx/0xcee96c693c104f94e54b31403f01b6fb6c91a9985b7d0ce9ea077caba6dc36ee): seller balance 10,000 → 0, total supply 1,000,000 → 990,000

An earlier, unused deployment of the same contract (`0x72d49af8…8f42`, never minted) exists from an aborted first take.

## The chain lock, proven

```bash
anvil --port 8545 --chain-id 1 &                      # a local chain that CLAIMS to be mainnet
forge create src/DemoFakeUSDT.sol:DemoFakeUSDT --rpc-url http://127.0.0.1:8545 \
  --unlocked --from 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 --broadcast
# Error: ... execution reverted: testnet demo only
```

## The real USDT, read-only (nothing is sent)

```bash
export MAINNET=https://ethereum-rpc.publicnode.com USDT=0xdAC17F958D2ee523a2206206994597C13D831ec7
cast call $USDT "name()(string)"          --rpc-url $MAINNET   # "Tether USD"
cast call $USDT "symbol()(string)"        --rpc-url $MAINNET   # "USDT"
cast call $USDT "decimals()(uint8)"       --rpc-url $MAINNET   # 6
cast call $USDT "totalSupply()(uint256)"  --rpc-url $MAINNET   # 80281676136944737 on 2026-12-07
cast call $USDT "owner()(address)"        --rpc-url $MAINNET   # 0xC6CDE7C39eB2f0F0095F41570af89eFC2C1Ea828

# eth_call SIMULATIONS of issue() — the function that prints real USDT:
cast call $USDT "issue(uint256)" 1000000 --from 0x26201027D4Fd2908c9fd6Dac8Ef4c0cc1f11cd92 --rpc-url $MAINNET
# Error: ... execution reverted            <- anyone but the owner
cast call $USDT "issue(uint256)" 1000000 --from 0xC6CDE7C39eB2f0F0095F41570af89eFC2C1Ea828 --rpc-url $MAINNET
# 0x                                       <- the owner: goes through
```

TRON — the real USDT is `TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t`, read through TronGrid's public API:

```bash
export TRON=https://api.trongrid.io/wallet/triggerconstantcontract TUSDT=TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t
ask() { curl -s $TRON -d '{"contract_address":"'$TUSDT'","owner_address":"'$TUSDT'","function_selector":"'$1'","visible":true}' | jq -r '.constant_result[0]'; }
cast abi-decode "name()(string)"         0x$(ask "name()")          # "Tether USD"
cast abi-decode "symbol()(string)"       0x$(ask "symbol()")        # "USDT"
cast abi-decode "decimals()(uint8)"      0x$(ask "decimals()")      # 6
cast abi-decode "totalSupply()(uint256)" 0x$(ask "totalSupply()")   # 94205844856303527 on 2026-12-07
```

## The 30-second check

1. **The contract address** — from Tether's own site or the explorer's verified label, never from a
   chat; compare all of it, not just the first and last characters.
2. **The token's explorer page** — holders, issuer, verified label.
3. **Try to price it** — a real exchange quote, or a deposit to an exchange you use. No route = not money.
4. **Who wrote the `Transfer` log?** If it is not the real USDT contract, nothing was paid.
5. **P2P:** release only when the platform shows the funds in its escrow — never on a screenshot, a
   transaction hash or a push notification.
