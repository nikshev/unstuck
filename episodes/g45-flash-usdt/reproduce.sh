#!/usr/bin/env bash
# g45 — "What Is Flash USDT? I Made One to Show You It's Worth $0" — reproduce the on-screen demo.
#
# TESTNET ONLY. DemoFakeUSDT refuses to deploy on any chain except Sepolia (11155111) and a local
# Anvil (31337) — see the first line of its constructor. Its name says "(FAKE DEMO)" on purpose.
#
#   local : anvil --port 8545 &
#           RPC=http://127.0.0.1:8545 \
#           PK=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 \  # Anvil's PUBLIC dev key
#           SELLER=0x70997970C51812dc3A010C7d01b50e0d17dc79C8 ./reproduce.sh
#   sepolia: RPC=<your Sepolia RPC> PK=<a funded TEST key, never a real one> SELLER=<a 2nd test wallet> ./reproduce.sh
#
# Every command is echoed with its real output — the transcript IS the proof.
set -euo pipefail
cd "$(dirname "$0")"
: "${RPC:?set RPC}" "${PK:?set PK}" "${SELLER:?set SELLER (the wallet that receives the fake)}"
run() { echo "\$ $*"; eval "$*"; echo; }

FACTORY=0xF62c03E08ada871A0bEb309762E260a7a6a880E6   # Uniswap V2 factory on Sepolia
WETH=0xfFf9976782d46CC05630D1f6eBAb18b2324d6B14      # WETH on Sepolia
USDC=0x1c7D4B196Cb0C7B01d743Fbc6116a902379C7238      # Circle's test USDC on Sepolia (has a real pool)

echo "### 0. which chain?"
run 'cast chain-id --rpc-url $RPC'
CHAIN=$(cast chain-id --rpc-url $RPC)
ME=$(cast wallet address --private-key $PK); echo "ME=$ME  SELLER=$SELLER"; echo

echo "### 1. deploy: name and symbol are just strings in the source"
forge create src/DemoFakeUSDT.sol:DemoFakeUSDT --rpc-url $RPC --private-key $PK --broadcast --json | tee deploy.json; echo
FAKE=$(jq -r .deployedTo deploy.json); echo "FAKE=$FAKE"; echo
run 'cast call $FAKE "name()(string)" --rpc-url $RPC'
run 'cast call $FAKE "symbol()(string)" --rpc-url $RPC'
run 'cast call $FAKE "decimals()(uint8)" --rpc-url $RPC'

echo "### 2. print 1,000,000 out of nothing, send 10,000 to the seller"
run 'cast send $FAKE "mint(address,uint256)" $ME 1000000000000 --rpc-url $RPC --private-key $PK --json | jq "{status, transactionHash}"'
run 'cast send $FAKE "transfer(address,uint256)" $SELLER 10000000000 --rpc-url $RPC --private-key $PK --json > transfer.json; jq "{status, transactionHash}" transfer.json'
run 'cast call $FAKE "balanceOf(address)(uint256)" $SELLER --rpc-url $RPC'
run 'cast format-units 10000000000 6'
run 'cast call $FAKE "totalSupply()(uint256)" --rpc-url $RPC'

echo "### 3. can it be sold? (Uniswap V2 on Sepolia)"
if [ "$CHAIN" = "11155111" ]; then
  run 'cast call $FACTORY "getPair(address,address)(address)" $USDC $WETH --rpc-url $RPC'
  run 'cast call $FACTORY "getPair(address,address)(address)" $FAKE $WETH --rpc-url $RPC'
else
  echo "(skipped: Uniswap's factory exists on Sepolia, not on a bare local chain)"; echo
fi

echo "### 4. the check: WHO wrote the Transfer log?"
TX=$(jq -r .transactionHash transfer.json); echo "TX=$TX"; echo
run 'cast receipt $TX --rpc-url $RPC --json | jq ".logs[] | {address, topics}"'
run 'cast sig-event "Transfer(address,address,uint256)"'

echo "### 5. 'it expires in 90 days' = the issuer takes it back"
run 'cast send $FAKE "vanish(address)" $SELLER --rpc-url $RPC --private-key $PK --json | jq "{status, transactionHash}"'
run 'cast call $FAKE "balanceOf(address)(uint256)" $SELLER --rpc-url $RPC'
run 'cast call $FAKE "totalSupply()(uint256)" --rpc-url $RPC'

rm -f deploy.json transfer.json
