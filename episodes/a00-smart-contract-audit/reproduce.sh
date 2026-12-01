#!/usr/bin/env bash
# a00 — How to Audit a Smart Contract in 2026: every command from the video, on a fresh
# Damn Vulnerable DeFi v4.1.0 checkout. Needs: git, foundry (forge), and for the tool steps
# slither, echidna, medusa, halmos. The notebook step needs JupyterLab (pip install jupyterlab).
#
#   bash reproduce.sh            # every tool step (not the notebook)
#   bash reproduce.sh slither    # one step: slither | foundry | echidna | medusa | halmos | claude |
#                                #           bug1 | poc | property | fix | notebook
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$HERE/work/damn-vulnerable-defi}"
STEP="${1:-all}"

need() { command -v "$1" >/dev/null || { echo "missing: $1 ($2)"; exit 1; }; }
need git "https://git-scm.com"; need forge "https://getfoundry.sh"
run()  { echo; echo "\$ $*"; bash -c "$*"; }
want() { [[ "$STEP" == all || "$STEP" == "$1" ]]; }

if [[ ! -d "$WORK" ]]; then
  git clone --quiet --branch v4.1.0 --recurse-submodules https://github.com/theredguild/damn-vulnerable-defi "$WORK"
fi
cp -R "$HERE/test/." "$WORK/test/"                  # our harnesses, both bug tests, the fix, the saved Claude answers
mkdir -p "$WORK/results" && cp "$HERE/results/"* "$WORK/results/"
cp "$HERE/audit_view.py" "$HERE/a00_audit.ipynb" "$WORK/"
grep -q '^\[lint\]' "$WORK/foundry.toml" || printf '\n[lint]\nlint_on_build = false\n' >> "$WORK/foundry.toml"
cd "$WORK"
SL='--solc-remaps "$(forge remappings)" --exclude-dependencies'

if [[ "$STEP" == notebook ]]; then need jupyter "pip install jupyterlab"; exec jupyter lab a00_audit.ipynb; fi

if want slither; then need slither "pip install slither-analyzer"
  run "slither src/unstoppable/UnstoppableVault.sol $SL 2>&1 | grep -E 'Detector:|analyzed'"; fi
if want foundry; then
  run "forge test --match-test test_healthyLoan -vvvv"                                                        # the healthy loan, traced
  run "rm -rf cache/invariant && forge test --match-contract 'UnstoppableInvariant$' --fuzz-seed 4 || true"   # FAIL: found it
  run "rm -rf cache/invariant && forge test --match-contract 'UnstoppableInvariant$' --fuzz-seed 1"           # PASS: missed it
fi
if want echidna; then need echidna "https://github.com/crytic/echidna"
  run "echidna test/audit/echidna/UnstoppableEchidna.sol --contract UnstoppableEchidna --config test/audit/echidna/echidna.yaml --format text --seed 1 || true"; fi
if want medusa; then need medusa "https://github.com/crytic/medusa"
  run "cd test/audit/echidna && medusa fuzz --config medusa.json || true"; fi
if want halmos; then need halmos "pip install halmos"
  run "forge clean && halmos --contract HalmosUnstoppable || true"
  run "halmos --contract HalmosInvariantFunded --invariant-depth 2 --early-exit || true"; fi
if want claude; then
  run "python3 test/audit/claude/show_answer.py unstoppable 0"      # the saved answer from the video
  echo "(to ask Claude yourself: python3 test/audit/claude/ask_claude.py --anon — needs the claude CLI)"; fi
if want bug1;  then run "forge test --match-test test_oneTransferStopsLoans -vv"
                    run "forge test --match-path test/unstoppable/Unstoppable.t.sol"; fi
if want poc;   then run "forge test --match-contract DepositInLoan -vv"; fi
if want property; then need echidna "https://github.com/crytic/echidna"; need halmos "pip install halmos"
  run "echidna test/audit/echidna/AuditPropertiesEchidna.sol --contract TheftOriginalE --config test/audit/echidna/echidna.yaml --format text --seed 1 || true"
  run "forge clean && halmos --contract HalmosTheftOriginal || true"
fi
if want fix; then
  run "forge test --match-contract 'UnstoppableFixed|ClaudeFindingsOnFix' -vv"
  run "echidna test/audit/echidna/AuditPropertiesEchidna.sol --contract FixedBothE --config test/audit/echidna/echidna.yaml --format text --seed 1"
  run "forge clean && halmos --contract HalmosFixed"
  run "slither test/audit/fix/UnstoppableVaultFixed.sol $SL 2>&1 | grep -E 'Detector:|analyzed'"
fi
