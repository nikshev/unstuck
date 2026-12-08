#!/usr/bin/env bash
# Download the FULL public history of one TRON address from TronGrid (read-only, 200 per page).
# usage: tools/fetch_history.sh <T-address>   ->   data/all_tx.json  +  data/all_trc20.json
set -euo pipefail
API=https://api.trongrid.io/v1/accounts/$1; mkdir -p data
for kind in transactions transactions/trc20; do
  url="$API/$kind?limit=200&order_by=block_timestamp,asc"; i=0; rm -f data/page_*.json
  while [ -n "$url" ]; do
    sleep 1                                           # keyless TronGrid: stay under its rate limit
    page=data/page_$(printf %03d $i).json
    curl -s "$url" > $page
    if grep -q "rate exceeded" $page; then sleep 3; continue; fi
    url=$(jq -r '.meta.links.next // empty' $page); i=$((i+1))
  done
  out=data/all_tx.json; [ $kind = transactions ] || out=data/all_trc20.json
  jq -s '[.[].data[]]' data/page_*.json > $out; rm -f data/page_*.json
done
echo "transactions: $(jq length data/all_tx.json)"
echo "TRC-20 transfers: $(jq length data/all_trc20.json)"
