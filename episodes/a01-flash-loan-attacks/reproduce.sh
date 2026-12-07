#!/usr/bin/env bash
# a01 — Flash Loan Attacks: 3 Bugs, Every Audit Tool. Every command from the video, on a fresh
# Damn Vulnerable DeFi v4.1.0 checkout. Needs: git and Foundry 1.9 or newer (`forge`); for the tool
# steps Slither, Echidna, Medusa and Halmos. The notebook step needs JupyterLab (pip install jupyterlab).
#
#   bash reproduce.sh            # every tool step (not the notebook)
#   bash reproduce.sh slither    # one step: slither | foundry | echidna | medusa | halmos | claude |
#                                #           exploits | fix | notebook
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$HERE/work/damn-vulnerable-defi}"
STEP="${1:-all}"

need() { command -v "$1" >/dev/null || { echo "missing: $1 ($2)"; exit 1; }; }
need git "https://git-scm.com"; need forge "https://getfoundry.sh"
run()  { echo; echo "\$ $*"; bash -c "$*"; }
want() { [[ "$STEP" == all || "$STEP" == "$1" ]]; }

# Foundry before 1.9.0 does not replay a fuzz seed: the same --fuzz-seed gives a different
# campaign every run (foundry-rs/foundry#17928, fixed by #17931). Every number in the video is 1.10.1.
ver="$(forge --version | head -1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+' | head -1)"
IFS=. read -r major minor _ <<< "$ver"
if (( major < 1 || (major == 1 && minor < 9) )); then
  echo "Foundry $ver is too old: seeds do not reproduce before 1.9.0. Run: foundryup --install v1.10.1"
  exit 1
fi

if [[ ! -d "$WORK" ]]; then
  git clone --quiet --branch v4.1.0 --recurse-submodules https://github.com/theredguild/damn-vulnerable-defi "$WORK"
fi
cp -R "$HERE/test/." "$WORK/test/"            # our harnesses, the three solutions, the fixes, saved Claude answers
cp "$HERE/audit_view.py" "$HERE/a01_audit.ipynb" "$WORK/"
grep -q '^\[lint\]' "$WORK/foundry.toml" || printf '\n[lint]\nlint_on_build = false\n' >> "$WORK/foundry.toml"
cd "$WORK"
SL='--solc-remaps "$(forge remappings)" --exclude-dependencies'
seeds() { for s in 1 2 3 4 5 6 7 8 9 10; do rm -rf cache/invariant
          forge test --match-contract "^$1\$" --fuzz-seed $s 2>&1 | grep -E '^\[(PASS|FAIL)|runs:' || true; done; }
# Halmos runs `forge build --ast`; Foundry 1.10's dynamic test linking breaks that build here
HALMOS='FOUNDRY_DYNAMIC_TEST_LINKING=false halmos'

if [[ "$STEP" == notebook ]]; then need jupyter "pip install jupyterlab"; exec jupyter lab a01_audit.ipynb; fi

if want slither; then need slither "pip install slither-analyzer"
  for f in src/side-entrance/SideEntranceLenderPool.sol src/truster/TrusterLenderPool.sol \
           src/naive-receiver/NaiveReceiverPool.sol; do
    run "slither $f $SL 2>&1 | grep -E 'Detector:|analyzed'"; done; fi
if want foundry; then
  for c in SideNaive SideStructured TrusterNaive TrusterStructured NRNaive NRStructured; do
    echo; echo "== $c, seeds 1-10"; seeds "$c"; done; fi
if want echidna; then need echidna "https://github.com/crytic/echidna"
  E='--config test/audit/echidna/echidna.yaml --format text'
  run "echidna test/audit/echidna/SideEntranceEchidna.sol --contract SideStructuredE $E --seed 1 || true"
  run "echidna test/audit/echidna/TrusterEchidna.sol --contract TrusterEchidna $E --seed 1 || true"
  run "echidna test/audit/echidna/NaiveReceiverEchidna.sol --contract NRStructuredE $E --seed 1 || true"; fi
if want medusa; then need medusa "https://github.com/crytic/medusa"
  for c in medusa_SideStructuredE.json medusa_truster.json medusa_NRStructuredE_nostop.json; do
    run "cd test/audit/echidna && medusa fuzz --config $c --no-color 2>&1 | grep -E 'PASSED|FAILED|^[0-9]+\)' || true"; done; fi
if want halmos; then need halmos "pip install halmos"
  run "forge clean && $HALMOS --contract HalmosSideOriginal --function check_ || true"
  run "forge clean && $HALMOS --contract HalmosTruster --default-bytes-lengths 68 || true"
  run "forge clean && $HALMOS --contract HalmosNROriginal --function check_ || true"; fi
if want claude; then
  run "python3 -c 'from audit_view import claude; claude(\"side_entrance\"); claude(\"truster\"); claude(\"naive_receiver\", top=2)'"
  echo "(to ask Claude yourself: python3 test/audit/claude/ask_claude_a01.py side_entrance --anon — needs the claude CLI)"; fi
if want exploits; then
  run "forge test --match-contract 'SideEntranceChallenge|TrusterChallenge|NaiveReceiverChallenge' --match-test '^test_' -vv"
  run "forge test --match-test test_steps -vv"; fi
if want fix; then
  run "forge test --match-contract 'SideFixedUnit|NRFixedUnit|NRHalmosReplay|NaiveReceiverClaudeFindings' --match-test '^test_' -vv"
  for c in SideFixedStructured NRFixedStructured; do echo; echo "== $c, seeds 1-10"; seeds "$c"; done
  run "slither test/audit/fix/SideEntranceLenderPoolFixed.sol $SL 2>&1 | grep -E 'Detector:|analyzed'"
fi
