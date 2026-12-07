#!/usr/bin/env bash
# Re-run the whole notebook from raw Binance data (no cached files needed).
# Section 2 downloads 82 monthly files of 1-minute candles from data.binance.vision and checks each SHA-256 hash;
# section 13 downloads them once more for freqtrade; section 15 runs freqtrade four times (about 10 minutes).
# Needs Python 3.11+ and about 3 GB of free memory.
set -euo pipefail
cd "$(dirname "$0")"
python -m pip install -q "freqtrade==2026.10" jupyterlab matplotlib
jupyter nbconvert --to notebook --execute --ExecutePreprocessor.timeout=-1 \
  q20_ladder.ipynb --output q20_ladder.rerun.ipynb
echo "done: q20_ladder.rerun.ipynb — compare its outputs with q20_ladder.ipynb"
