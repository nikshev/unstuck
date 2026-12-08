#!/usr/bin/env bash
# g46 — "Free USDT Seed Phrase? Why You Can't Withdraw It (TRON Multisig Scam)" — reproduce every number.
#
# READ-ONLY. TRON mainnet through the public TronGrid API: no API key, no wallet, no private key,
# nothing is signed and nothing is broadcast. The one "transaction" built below is an UNSIGNED
# 1 TRX transfer that is only shown to the network to ask "who would have to sign this?".
#
# Subject: TAy4omTf7uENvTm2QrT22ZY8BvdrjXUKzC — the bait wallet publicly reported by the
# SANS Internet Storm Center (diary 31646, Feb 2025). Its seed phrase is NOT used anywhere:
# everything below follows from public chain data. DO NOT SEND ANYTHING TO THESE ADDRESSES.
#
# needs: bash, curl, jq, python3, and `cast` (Foundry) for keccak in tools/recover_signer.py
# run:   ./reproduce_reads.sh | tee transcript.txt
set -euo pipefail
cd "$(dirname "$0")"; mkdir -p data
API=https://api.trongrid.io
BAIT=TAy4omTf7uENvTm2QrT22ZY8BvdrjXUKzC          # the address the leaked phrase opens
BAIT_HEX=410af149034bfe56a378f5ba91b010fb29565c9131
KEY=TGk7y7ujGF2WZhpmwvrLP1YaBeM9pcKuk5           # the key that actually signs for it (step 1)
KEY_HEX=414a4f4572fa90469b466d00fadd9e61995a9200d1
FUNDER_HEX=41e07466e9a9faf48351f2d93ebd9d4a139a54ae8b # sent the first 4,002 TRX that created the account
USDT=TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t           # the REAL USDT contract on TRON
# keyless TronGrid allows a short burst, then pauses you for a few seconds -> pace every call, retry
post() { local r; for _ in 1 2 3 4 5; do sleep 1.5; r=$(curl -s -X POST "$API/wallet/$1" -H 'content-type: application/json' -d "$2"); case "$r" in *"rate exceeded"*) sleep 3;; *) echo "$r"; return;; esac; done; echo "$r"; }
say()  { echo; echo "### $*"; }

echo "# read-only, TRON mainnet via TronGrid, $(date -u +%Y-%m-%dT%H:%M:%SZ)"
post getnowblock '{}' | jq -c '{block: .block_header.raw_data.number, time: (.block_header.raw_data.timestamp/1000|todate)}'

say "1. who may sign for the bait address? (getaccount)"
post getaccount "{\"address\":\"$BAIT\",\"visible\":true}" > data/bait.json
jq '{address, balance, owner_permission}' data/bait.json
jq '.active_permission[] | {id, permission_name, threshold, keys}' data/bait.json

say "2. what is in it: the REAL USDT contract, balanceOf(bait) (triggerconstantcontract = a read)"
PARAM=$(printf '%064s' "${BAIT_HEX#41}" | tr ' ' 0)
post triggerconstantcontract "{\"owner_address\":\"$BAIT\",\"contract_address\":\"$USDT\",\"function_selector\":\"balanceOf(address)\",\"parameter\":\"$PARAM\",\"visible\":true}" |
  jq -r '.constant_result[0]' | xargs -I{} cast to-dec 0x{} | xargs -I{} cast format-units {} 6

say "3. the controlling key is an ordinary wallet: its own key signs for itself"
post getaccount "{\"address\":\"$KEY\",\"visible\":true}" | jq -c '{address, balance, owner: .owner_permission.keys, threshold: .owner_permission.threshold}'

say "4. ask the network: who must sign a 1 TRX transfer OUT of the bait? (UNSIGNED, never broadcast)"
post createtransaction "{\"owner_address\":\"$BAIT\",\"to_address\":\"T9yD14Nj9j7xAB4dbGeiX9h8unkKHxuWwb\",\"amount\":1000000,\"visible\":true}" > data/unsigned.json
jq -c '{txID, signed: has("signature")}' data/unsigned.json
post getsignweight "$(cat data/unsigned.json)" | jq '{permission: {threshold: .permission.threshold, keys: .permission.keys}, result}'

say "5. price of handing a wallet away: chain parameter #22 (and the multi-signature surcharge #23)"
post getchainparameters '{}' | jq -c '.chainParameter[] | select(.key=="getUpdateAccountPermissionFee" or .key=="getMultiSignFee" or .key=="getEnergyFee")'

say "6. full public history of the bait (TronGrid v1, 200 per page)"
tools/fetch_history.sh $BAIT

say "7. the moment the wallet was handed over (AccountPermissionUpdateContract)"
jq '.[] | select(.raw_data.contract[0].type=="AccountPermissionUpdateContract") | {txID, time: (.block_timestamp/1000|todate), fee_sun: .ret[0].fee, new_owner: .raw_data.contract[0].parameter.value.owner.keys, new_active: [.raw_data.contract[0].parameter.value.actives[].keys[]]}' data/all_tx.json
python3 tools/b58.py $KEY_HEX
echo "first 4 transactions of the account's life:"
jq -r '.[0:4][] | [(.block_timestamp/1000|todate), .raw_data.contract[0].type, (.raw_data.contract[0].parameter.value.amount // "-"), (.ret[0].fee // 0)] | @tsv' data/all_tx.json

say "8. who SIGNED them? (public-key recovery from the signature: no private key involved)"
PERM_TX=$(jq -r '.[] | select(.raw_data.contract[0].type=="AccountPermissionUpdateContract") | .txID' data/all_tx.json)
post gettransactionbyid "{\"value\":\"$PERM_TX\"}" > data/perm_update_tx.json
echo "permission update $PERM_TX signed by: $(python3 tools/recover_signer.py data/perm_update_tx.json)"
python3 tools/signer_audit.py data/all_tx.json $BAIT_HEX

say "9. the 'gas' story in numbers: TRX that came in, and how fast it left"
python3 tools/history_stats.py data/all_tx.json $BAIT_HEX $FUNDER_HEX,$KEY_HEX

say "10. the bait itself: USDT balance over time (rebuilt from public transfers)"
python3 tools/usdt_balance_timeline.py data/all_trc20.json $BAIT

say "11. what moving 5,000 USDT out actually cost (energy burned as TRX, Feb 2025 prices)"
post gettransactioninfobyid '{"value":"a96d217c5aa3bcaf45c89f08dc7d984edaca4a780e1ec7821920eabf37850556"}' | jq -c '{time: (.blockTimeStamp/1000|todate), fee_sun: .fee, energy: .receipt.energy_usage_total, result: .receipt.result}'

say "12. same trick, 2022: TBwhuNzoB1iMGPWALMDcutMMjQMpgaGT9h (publicly shown in a 2022 YouTube explainer)"
post getaccount '{"address":"TBwhuNzoB1iMGPWALMDcutMMjQMpgaGT9h","visible":true}' | jq -c '{address, owner: .owner_permission.keys, active: [.active_permission[].keys[]]}'
sleep 1.5; curl -s "$API/v1/accounts/TBwhuNzoB1iMGPWALMDcutMMjQMpgaGT9h/transactions?limit=2&order_by=block_timestamp,asc&only_from=true" | jq -r '.data[] | [(.block_timestamp/1000|todate), .raw_data.contract[0].type, .ret[0].fee] | @tsv'

say "13. aside: even the bait gets address-poisoned (look-alike senders right after a real transfer)"
jq -r '[.[] | select(.token_info.address=="TR7NHqjeKQxGTCi8q8ZY4pL8otSzgjLj6t")] | sort_by(.block_timestamp) | .[]
  | select(.transaction_id|test("^(cbb61331|1ffed64a|160844517|c73bec9e|bc6697ba)"))
  | [(.block_timestamp/1000|todate), .from, "->", .to, ((.value|tonumber)/1e6|tostring) + " USDT"] | @tsv' data/all_trc20.json
