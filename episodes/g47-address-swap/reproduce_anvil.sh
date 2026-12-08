#!/usr/bin/env bash
# g47 — local Anvil on :8546 only. No keys: Anvil's dev accounts are unlocked test accounts.
# Shows: the chain stores 20 bytes (no upper/lower case); whether a tool checks EIP-55 is up to the tool.
set -euo pipefail
PORT=8546
RPC=http://127.0.0.1:$PORT
if lsof -iTCP:$PORT -sTCP:LISTEN >/dev/null 2>&1; then echo "port $PORT is busy - stop that first"; exit 1; fi
anvil --port $PORT --silent & ANVIL=$!
trap 'kill $ANVIL' EXIT          # stop ONLY the Anvil this script started
sleep 2
run() { echo "\$ $*"; "$@"; echo; }
FROM=0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266   # Anvil test account #0 (public)
GOOD=0x70997970C51812dc3A010C7d01b50e0d17dc79C8   # Anvil test account #1, correct EIP-55 form
BAD=0x70997970c51812dc3A010C7d01b50e0d17dc79C8    # the 'C' after 0x70997970 re-cased to 'c' -> invalid checksum

echo "### 0. versions"
cast --version | head -1; echo

echo "### 1. ask cast for the checksummed form of the BAD string"
run cast to-check-sum-address $BAD
echo "(cast prints the CORRECT form; it does not say the input was wrong)"; echo

echo "### 2. send 1 ether to the BAD string"
echo "\$ cast send $BAD --value 1ether --unlocked --from $FROM --rpc-url $RPC --json | jq '{status, to}'"
cast send $BAD --value 1ether --unlocked --from $FROM --rpc-url $RPC --json | jq '{status, to}'; echo

echo "### 3. the balance of the correct address (10,000 test ether + our 1)"
run cast balance $GOOD --ether --rpc-url $RPC
echo "(the receipt's 'to' is all lowercase: the chain keeps 20 bytes; capital letters are only a display check)"
