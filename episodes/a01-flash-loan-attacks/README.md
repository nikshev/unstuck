# a01 — 3 Flash Loan Bugs: Which Smart Contract Audit Tool Actually Finds Them?

Three deliberately vulnerable flash-loan pools from [Damn Vulnerable DeFi v4.1.0](https://github.com/theredguild/damn-vulnerable-defi)
(MIT): **Side Entrance**, **Truster** and **Naive Receiver**. For each one: the code, Slither, a naive and a structured
Foundry invariant harness, Echidna, Medusa, Halmos and Claude, then the exploit, the fix, and every tool again on the fix.

**The video is this notebook.** `a01_audit.ipynb` is exactly what you see on screen, with its real outputs.
Every helper in `audit_view.py` runs the actual tool and only reformats its answer (addresses → names, wei → ether/tokens).

## Run it

```bash
bash reproduce.sh              # clones DVD v4.1.0 into ./work, copies our files in, runs every tool
bash reproduce.sh foundry      # one step: slither | foundry | echidna | medusa | halmos | claude |
                               #           exploits | fix | notebook
```

Needs: git, **Foundry 1.9 or newer** (the video uses 1.10.1), and for the tool steps Slither 0.11.6, Echidna 2.4.0,
Medusa 1.5.1, Halmos 0.3.3. `reproduce.sh` refuses older Foundry: before 1.9.0 the same `--fuzz-seed` does not
replay the same campaign ([foundry#17928](https://github.com/foundry-rs/foundry/issues/17928), fixed by
[#17931](https://github.com/foundry-rs/foundry/pull/17931)). On 1.10.1 every Foundry number in the notebook repeats exactly.

Halmos is run with `FOUNDRY_DYNAMIC_TEST_LINKING=false`: Foundry 1.10 links tests dynamically by default, and then
`forge build --ast` (which Halmos calls) fails on this repository with `Declaration "WETH" not found`.

The Claude cells read the **saved** answers in `test/audit/claude/answers.json`. To ask Claude yourself:
`python3 test/audit/claude/ask_claude_a01.py naive_receiver --anon` (needs the `claude` CLI).

## What is in this folder

| file | what it is |
|---|---|
| `a01_audit.ipynb` | the notebook from the video, executed |
| `audit_view.py` | runs each tool and prints its answer as a short table |
| `test/audit/SideEntranceInvariant.t.sol` | Side Entrance: the naive and the structured borrower, the promise, three campaigns |
| `test/audit/TrusterInvariant.t.sol` | Truster: any target + any bytes (naive) vs "pick a token function" (structured) |
| `test/audit/NaiveReceiverInvariant.t.sol` | Naive Receiver: two promises (R: receiver keeps its WETH, D: deployer keeps its deposit) |
| `test/audit/NaiveReceiverChecks.t.sol` | the fix's unit tests, harness sanity checks, the Halmos false alarm replayed |
| `test/audit/NaiveReceiverSteps.t.sol` | the Naive Receiver attack one step at a time, every balance logged |
| `test/audit/NaiveReceiverClaudeFindings.t.sol` | tests for two smaller findings of Claude's |
| `test/audit/Halmos*.t.sol`, `HalmosChecks.t.sol` | the Halmos checks |
| `test/audit/echidna/` | Echidna / Medusa harnesses and configs |
| `test/audit/fix/` | the fixed pools and receiver, and `SideFixedUnit.t.sol` |
| `test/side-entrance/`, `test/truster/`, `test/naive-receiver/` | the three challenges, solved |
| `test/audit/claude/` | the saved answers and the script that asks |

## The three bugs, with the line that causes each

**Side Entrance** (`SideEntranceLenderPool.sol`). `flashLoan` checks only `address(this).balance` (line 40), and
`deposit()` (lines 19-24) can be called from inside the loan's callback (line 38). Borrow 1,000 ether, pay it back
*as a deposit*: the pool's balance is 1,000 again, so the loan counts as repaid, and the books now owe the attacker
1,000. `withdraw()` (lines 26-33) pays it out. Fix: a lock that refuses deposits while a loan is open, and a
`receive()` so that repaying is not depositing.

**Truster** (`TrusterLenderPool.sol`). Line 28, `target.functionCall(data)`, makes any call the borrower chooses,
as the pool. Borrow 0 with `target = token`, `data = approve(attacker, 1,000,000)`: the pool approves the attacker,
the balance check on line 30 passes, and `transferFrom` takes everything after the loan.
Fix: never make a call the borrower chose with the pool's own identity.

**Naive Receiver** (two holes that only work together).
- **R:** anyone may call `flashLoan` for any receiver (`NaiveReceiverPool.sol` line 43); `FlashLoanReceiver.onFlashLoan`
  ignores who started the loan (line 15) and pays the fixed 1 WETH fee (lines 37, 58), which goes to the deployer's
  deposit (line 61). Ten loans of 0: the receiver 10 → 0, the deployer's deposit 1,000 → 1,010.
- **D:** `_msgSender()` trusts the last 20 bytes of the call data when the caller is the forwarder (lines 86-92), and
  `multicall` delegatecalls the pool with only the inner call (`Multicall.sol` line 12), so the forwarder's real
  tail (`BasicForwarder.sol` line 63) is lost and the attacker's own tail — the deployer — is read instead.
  An 88-byte inner call withdraws 1,010 WETH from the deployer's deposit.
- Fix: the receiver checks `initiator == owner` (what ERC-3156 asks of every borrower); `multicall` glues the
  forwarder's real signer to every inner call (the same fix as OpenZeppelin 5.0.1 `Multicall`).

## Who found what (Foundry 1.10.1, 10 seeds each)

See the table at the end of the video and the notebook's outputs. In short: naive harnesses 0 of 10 on all three
pools; structured harnesses 10 of 10 on all three. Slither missed the first two, flagged the line of hole R on the
third — and raised `reentrancy-eth` (High) on our Side Entrance **fix** (the lock is a write after an outside call).

## Mistakes in my own harnesses (all in the video)
- Promise R first said "exactly 10 WETH": the fuzzer broke it with a *gift*. A gift is not a loss → `assertGe`.
- In Halmos, `vm.addr(key)` is symbolic: the player could alias the deployer → a false second "attack".
  Fixed with `vm.assume(player != deployer, ...)`; `NRHalmosReplay` shows the false one does nothing in Foundry.
- Medusa printed `PASSED` for hole D in a trial run because `stopOnFailedTest: true` stopped it after hole R.
- The naive Side Entrance harness is green because **every** loan reverted: the pool has no `receive()`.
  Read Foundry's `reverts` column, not just PASS.

Not claimed: Halmos in invariant mode passed on the fixed Naive Receiver only after 41 minutes and with 8,280 paths
it could not check — that is not a full proof.

Educational. Everything runs on a local test chain — no real users or funds.
