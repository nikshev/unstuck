# a00 — How to Audit a Smart Contract in 2026: Every Tool on One Bug

One deliberately vulnerable vault — **Unstoppable** from [Damn Vulnerable DeFi v4.1.0](https://github.com/theredguild/damn-vulnerable-defi)
(MIT) — and every audit tool run on it: Slither, Foundry invariant fuzzing, Echidna, Medusa, Halmos and Claude.
Then both bugs drawn step by step, the proof, the fix, and a re-run of every tool on the fixed code.

**The video is this notebook.** `a00_audit.ipynb` is exactly what you see on screen, with its real outputs.
Every helper in `audit_view.py` runs the actual tool and only reformats its answer (addresses → names, wei → tokens).

## Run it

```bash
bash reproduce.sh              # clones DVD v4.1.0 into ./work, copies our files in, runs every tool
bash reproduce.sh echidna      # one step: slither | foundry | echidna | medusa | halmos | claude |
                               #           bug1 | poc | property | fix | notebook
```

Needs: git, Foundry 1.5 (`forge`), and for the tool steps Slither 0.11.6, Echidna 2.4.0, Medusa 1.5.1, Halmos 0.3.3.
`bash reproduce.sh notebook` copies everything into the checkout and starts JupyterLab there
(the notebook must run from the root of the Damn Vulnerable DeFi checkout).

The Claude step reads the **saved** answers in `test/audit/claude/answers.json` (what the video shows).
To ask Claude yourself: `python3 test/audit/claude/ask_claude.py --anon` (needs the `claude` CLI, about $0.06 a run).

## What is in this folder

| file | what it is |
|---|---|
| `a00_audit.ipynb` | the notebook from the video, executed |
| `audit_view.py` | runs each tool and prints its answer as a short table |
| `test/audit/Loans.t.sol` | a healthy flash loan (the trace) + **bug 1**: one 10-token gift pauses the vault |
| `test/audit/UnstoppableInvariant.t.sol` | Foundry invariant fuzzing: the handler (every button the player can press) + the promise |
| `test/audit/echidna/` | Echidna / Medusa harnesses and configs |
| `test/audit/HalmosChecks.t.sol` | Halmos: the narrow check and the funded invariant (after the two test mistakes) |
| `test/audit/DepositInLoan.t.sol` | **bug 2** proof: a deposit inside the flash loan |
| `test/audit/AuditProperties.t.sol`, `HalmosProperties.t.sol` | the right promise: the depositor keeps the money |
| `test/audit/fix/` | the fixed vault, one test per change, and the test for Claude's finding on the fix |
| `test/audit/claude/` | the prompt script and the saved answers |
| `test/unstoppable/Unstoppable.t.sol` | the challenge's own test, solved in one line |
| `results/unstoppable_foundry_seeds.txt` | Foundry on 20 seeds: 14 fail (found it), 6 pass (missed it) |

## Who found the bug

| tool | bug 1 — a gift stops every loan | bug 2 — theft, with the right promise | fixed code |
|---|---|---|---|
| Slither 0.11.6 | missed (7 detectors, 12 results, none about it) | missed | the same 12 results |
| Foundry 1.5 invariant | 14 of 20 seeds | — | — |
| Echidna 2.4.0 | found, shrunk to one `transfer` | found, shrunk to one call | passes (100,000 calls) |
| Medusa 1.5.1 | found, one call | — | — |
| Halmos 0.3.3 | found in seconds **after two fixes to the test** | found in about a second | passes |
| Claude (Opus 5.5) | 12 of 12 answers | pointed at it (anonymised code) | flagged a side effect of the fix |

## The two bugs, with the line that causes each

**Bug 1 — denial of service by a gift (Medium).**
`UnstoppableVault.sol` line 85: `if (convertToShares(totalSupply) != balanceBefore) revert InvalidBalance();`
It requires tokens in the box to equal the shares, as if nobody could ever add tokens without getting shares.
But an ERC-20 transfer never asks the receiver: `token.transfer(vault, 10)` adds 10 tokens and no shares,
1,000,000 × 1,000,000 ÷ 1,000,010 ≈ 999,990 ≠ 1,000,010, and every loan reverts forever. The monitor then pauses the vault.

**Bug 2 — a deposit made inside the flash loan (High).**
Line 72: `totalAssets()` is `asset.balanceOf(address(this))` — it counts only the tokens *in the box right now*.
`flashLoan()` has no reentrancy lock, so the borrower can call `deposit()` from inside the loan:

1. Vault: 1,000,000 tokens, 1,000,000 shares, one share = 1 token.
2. The attacker borrows 500,000 − 1 wei (lines 88 and 91). The box holds 500,000 + 1 wei, the shares are still 1,000,000 → one share ≈ 0.5 (line 72).
3. Inside the loan the attacker deposits its own 500,000 and gets about **1,000,000 shares** for them (ERC-4626 line 127).
4. It repays the loan (line 100). The box: 1,500,000 tokens, 2,000,000 shares → one share = 0.75.
5. Each side redeems 1,000,000 shares → **750,000 each** (ERC-4626 line 133). The attacker turned 500,000 into 750,000; the depositor lost 250,000.
   The test prints 749,999 for the attacker: one wei is rounded down.

We did not find this route in the public write-ups we checked (they describe the intended transfer) — we do not claim to be the first.

## The fix (`test/audit/fix/UnstoppableVaultFixed.sol`)
- **FIX 1** drop the tokens == shares check; after repayment require `balance >= before + fee`.
- **FIX 2** `nonReentrant` on `flashLoan()` (deposit already holds the same lock).
- **FIX 3** decide the fee from the balance *before* the tokens leave.

Side effect (found by Claude on the fixed code, confirmed by `test_viewsRevertInsideLoan_fixedOnly`): the vault's
views revert inside a loan. Kept on purpose — inside the loan the vault is half empty, and a view that answered
would give other protocols a wrong share price.

## Pitfalls we hit (all in the video)
- Foundry replays saved counterexamples from `cache/invariant/failures` — clear it before every seed.
- Echidna and Halmos move the clock: after 30 days the loan costs 5%, so an unfunded test borrower = false alarm.
- In Halmos, `makeAddr()` is symbolic and may alias the vault → an empty counterexample. Use a concrete address.
- Slither runs `forge clean`; Echidna/Medusa/Halmos read `out/` — run these tools one at a time.
- After a plain `forge build`, Halmos may skip compilation and fail on a missing AST → `forge clean` first.

Educational. Everything runs on a local test chain — no real users or funds.
