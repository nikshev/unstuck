#!/usr/bin/env bash
# Run q21's notebook headless and print the numbers the video quotes.
# Needs: python 3.13, pip install freqtrade==2026.10 arch==9.0.0 jupyterlab
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p user_data/strategies
jupyter nbconvert --to notebook --execute --ExecutePreprocessor.timeout=7200 \
  q21_extremes.ipynb --output q21_extremes.run.ipynb
python - <<'PY'
import json
nb = json.load(open("q21_extremes.run.ipynb"))
for i, c in enumerate([c for c in nb["cells"] if c["cell_type"] == "code"], 1):
    out = "".join("".join(o.get("text", "")) for o in c.get("outputs", []) if o.get("name") != "stderr")
    if out.strip():
        print(f"--- section {i}\n{out.rstrip()}")
PY
