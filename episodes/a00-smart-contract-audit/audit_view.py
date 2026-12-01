"""audit_view: run a real audit tool and print its answer as a short table.

Every function runs the actual command (shown in its docstring), reads the tool's raw output and
prints only what the video talks about, in columns: who called whom, which check failed, which
call broke the promise. Addresses become names, wei become tokens. Nothing is computed here that
the tool did not report. Run from the root of a Damn Vulnerable DeFi v4.1.0 checkout.
"""
import json
import re
import subprocess

TOKEN = 10**18
SHORT = {"UnstoppableMonitor": "Monitor", "UnstoppableVault": "Vault",
         "DamnValuableToken": "Token", "Loans": "Test", "Bug1": "Test"}
# Each tool deploys the vault at a fixed address; we name it instead of printing 40 hex digits.
VAULT = {"0x2e234dae75c793f67a35089c9d99245e1c58470b": "the vault",   # Foundry tests
         "0x62d69f6867a0a084c6d313943dc22023bc263691": "the vault",   # Echidna harness
         "0x1375317aa980daabf22f990a378eccad9b40dc0": "the vault",    # Medusa harness
         "0xaaaa0003": "the vault"}                                  # Halmos setUp


def _run(cmd):
    out = subprocess.run(cmd, shell=True, capture_output=True, text=True)
    text = (out.stdout + out.stderr).replace("\r", "\n")
    return re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", text)


def _table(head, rows, total=None):
    widths = [max(len(str(r[i])) for r in [head] + rows) for i in range(len(head))]
    line = lambda r: "  ".join(str(c).ljust(w) for c, w in zip(r, widths)).rstrip()
    print(line(head))
    print("-" * len(line(head)))
    for r in rows:
        print(line(r))
    if total:
        print(total)


def _num(s):
    """'100000000000000000000 [1e20]' -> '100'; small integers stay as they are."""
    if s.strip() == "0x":
        return '""'
    m = re.match(r"^(\d+)", s.strip())
    if not m:
        return s.strip()
    n = int(m.group(1))
    if n >= 10**15:
        v = n / TOKEN
        return f"{v:,.0f}" if v == int(v) else f"{v:,.3f}"
    return f"{n:,}"


def _addr(a):
    return VAULT.get(a.lower(), a[:6] + "…" + a[-4:] if len(a) > 12 else a)


def _big(s):
    s = s.strip()
    if s.startswith("0x"):
        return _addr(s)
    return s if len(s) <= 12 else s[:4] + "…" + s[-4:]


# ----------------------------------------------------------------------------- Foundry
def trace(test):
    """forge test --match-test <test> -vvvv: every call of the test, as a numbered list."""
    text = _run(f"forge test --match-test {test} -vvvv")
    body = text[text.index(f"::{test}()"):text.index("Suite result")]
    stack, rows, at = {}, [], {}
    for raw in body.splitlines()[1:]:
        m = re.match(r"^\s*((?:│\s+)*)(?:├─|└─)\s*(?:\[\d+\]\s*)?(.*)$", raw)
        if not m:
            continue
        depth, what = len(m.group(1).replace(" ", "")), m.group(2)
        call = re.match(r"(\w+)::(\w+)\((.*)\)", what)
        if call:
            who, fn, args = call.groups()
            if who == "VM":
                continue
            args = re.sub(r"(\w+): \[0x[0-9a-fA-F]+\]", lambda a: SHORT.get(a.group(1), a.group(1)), args)
            args = ", ".join(_num(a) if a.strip()[:1].isdigit() else a.strip() for a in args.split(",")) if args else ""
            args = args.replace("«»", '""')
            caller = stack.get(depth - 1, "Test")
            callee = SHORT.get(who, who)
            stack[depth] = callee
            at[depth] = len(rows)
            rows.append([f"{len(rows) + 1}.", f"{caller} → {callee}.{fn}({args})", ""])
        elif what.startswith("← [Return]") and depth - 1 in at:
            val = what.replace("← [Return]", "").strip()
            val = re.sub(r"^(\w+): \[0x[0-9a-fA-F]+\]$", lambda a: SHORT.get(a.group(1), a.group(1)), val)
            if re.fullmatch(r"0x0*1", val):
                val = "true"
            elif re.fullmatch(r"0x[0-9a-f]{64}", val):
                val = "ok"
            else:
                val = _num(val) if val[:1].isdigit() else val
            row = rows[at[depth - 1]]
            if val and not row[2]:
                row[2] = "→ " + val
        elif what.startswith("emit FlashLoanStatus"):
            rows.append([f"{len(rows) + 1}.", f"{stack.get(depth - 1, '?')} reports {what[5:]}", ""])
    passed = "PASS" if f"[PASS] {test}" in text else "FAIL"
    _table(["#", "call (amounts in tokens)", "returns"], rows, f"{test}: {passed}")


def fuzz(contract, seeds):
    """rm -rf cache/invariant && forge test --match-contract <contract>$ --fuzz-seed <seed>"""
    rows = []
    for seed in seeds:
        text = _run(f"rm -rf cache/invariant && forge test --match-contract '{contract}$' --fuzz-seed {seed}")
        calls = re.search(r"calls: (\d+)", text).group(1)
        hit = re.search(r"calldata=(\w+)\([^)]*\) args=\[(.*?)\]", text)
        broke = f"{hit.group(1)}({', '.join(_big(a) for a in hit.group(2).split(','))})" if hit else "nothing"
        rows.append([seed, "FAIL" if "[FAIL" in text else "PASS", f"{int(calls):,}", broke])
    _table(["seed", "result", "calls", "the call that broke the promise"], rows)


def seeds(path):
    """The saved 20-seed run: seed, result and calls, in two columns of ten."""
    runs = re.findall(r"seed=(\d+) \[(PASS|FAIL)[^\]]*\] runs: \d+, calls: (\d+)", open(path).read())
    rows = []
    for i in range(10):
        left, right = runs[i], runs[i + 10]
        rows.append([left[0], left[1], f"{int(left[2]):,}", "", right[0], right[1], f"{int(right[2]):,}"])
    found = sum(r[1] == "FAIL" for r in runs)
    _table(["seed", "result", "calls", "", "seed", "result", "calls"], rows,
           f"found (FAIL): {found} of {len(runs)}")


def tests(match):
    """forge test --match-test|--match-contract <match> -vv: each test, its result and its logs."""
    flag = "--match-test" if match.startswith("test_") else "--match-contract"
    text = _run(f"forge test {flag} '{match}' -vv")
    for res, name, logs in re.findall(r"\[(PASS|FAIL)[^\]]*\] (\w+)\(\)[^\n]*\n(?:Logs:\n)?((?:  .*\n)*)", text):
        print(f"{res}  {name}")
        for log in logs.splitlines():
            print("      " + log.strip())


def attack(contract):
    """forge test --match-contract <contract> -vv, the logs of every attacker as a table."""
    text = _run(f"forge test --match-contract {contract} -vv")
    had = re.findall(r"attacker had (\d+) now has (\d+)", text)
    dep = re.findall(r"depositor can take (\d+)", text)
    rows = [[f"{int(a):,}", f"{int(b):,}", f"{int(b) - int(a):+,}", f"{int(d):,}"] for (a, b), d in zip(had, dep)]
    _table(["attacker had", "attacker has", "gain", "depositor can take"], rows,
           f"{contract}: {'PASS' if '[PASS]' in text else 'FAIL'} · the depositor put in 1,000,000")


# ----------------------------------------------------------------------------- Slither
def slither(path, summary=False):
    """slither <path> --solc-remaps "$(forge remappings)" --exclude-dependencies --json -"""
    raw = subprocess.run(f'slither {path} --solc-remaps "$(forge remappings)" --exclude-dependencies --json -',
                         shell=True, capture_output=True, text=True).stdout
    found = json.loads(raw)["results"]["detectors"]
    groups = {}
    for r in found:
        e = r["elements"][0] if r["elements"] else {}
        where = f"{e.get('name', '')}, line {e.get('source_mapping', {}).get('lines', ['?'])[0]}"
        g = groups.setdefault(r["check"], [r["impact"].replace("Informational", "Info"), where, 0])
        g[2] += 1
    total = f"{len(groups)} detectors, {len(found)} results"
    if summary:
        print(f"{path}: {total}")
        return
    _table(["detector", "impact", "first place", "results"],
           [[k, v[0], v[1], v[2]] for k, v in groups.items()], total)


# ----------------------------------------------------------------------------- Echidna, Medusa
def echidna(harness, contract):
    """echidna <harness> --contract <contract> --config test/audit/echidna/echidna.yaml --format text --seed 1"""
    text = _run(f"echidna test/audit/echidna/{harness} --contract {contract} "
                f"--config test/audit/echidna/echidna.yaml --format text --seed 1")
    calls = re.search(r"Total calls: (\d+)", text).group(1)
    rows, shrunk = [], {}
    for name, res in re.findall(r"^(echidna_\w+): (passing|failed)", text, re.M):
        rows.append([name.replace("echidna_", ""), "FAILED" if res == "failed" else "passing"])
        block = text.split(f"{name}: failed", 1)[1] if res == "failed" else ""
        seq = re.findall(r"^    \w+\.(\w+)\((.*?)\)", block.split("Traces")[0], re.M) if block else []
        shrunk[rows[-1][0]] = seq
    _table(["promise", "result"], rows, f"total calls: {int(calls):,}")
    for name, seq in shrunk.items():
        for fn, args in seq:
            parts = [_big(a) for a in args.split(",")]
            if fn == "flashLoan":          # flashLoan(amount, action, x): action % 4 picks what runs inside
                act = ["nothing", "deposit", "withdraw", "redeem"][int(parts[1]) % 4]
                parts[1] = f"action {parts[1]} = {act}"
            print(f"{name} shrunk to: {fn}({', '.join(parts)})")


def medusa(config="medusa.json"):
    """cd test/audit/echidna && medusa fuzz --config <config> --no-color"""
    text = _run(f"cd test/audit/echidna && medusa fuzz --config {config} --no-color")
    res = "FAILED" if "[FAILED]" in text else "PASSED"
    name = re.search(r"Property Test: \w+\.(\w+)\(\)", text)
    print(f"{name.group(1).replace('echidna_', '') if name else 'promise'}: {res}")
    for fn, args in re.findall(r"^\d+\) \w+\.(\w+)\([^)]*\)\((.*?)\) \(block", text, re.M):
        print(f"shrunk to: {fn}({', '.join(_big(a) for a in args.split(','))})")


# ----------------------------------------------------------------------------- Halmos
def _value(name, hexval):
    v = int(hexval, 16)
    if "address" in name:
        return f"{hexval} ({_addr(hexval)})" if _addr(hexval) != hexval else hexval
    if "timestamp" in name:
        years = v / (365 * 24 * 3600)
        return f"2^{v.bit_length() - 1} s, about {years / 1e9:,.0f} billion years" if v & (v - 1) == 0 else f"{v:,} s"
    return f"{v / TOKEN:,.3f} tokens" if v >= 10**12 else f"{v:,} wei"


HALMOS_INPUTS = {"HalmosUnstoppable": ["amount", "to"],      # check_transferNeverBreaksLoans(amount, to)
                 "HalmosTheftOriginal": ["borrow", "deposit"]}  # check_depositInsideLoanKeepsDepositor(borrow, d)


def halmos(contract, depth=None):
    """halmos --contract <contract> [--invariant-depth N --early-exit] --no-status"""
    extra = f" --invariant-depth {depth} --early-exit" if depth else ""
    text = _run(f"halmos --contract {contract}{extra} --no-status")
    rows = []
    for m in re.finditer(r"\[(PASS|FAIL)\]\s*(\w+)\(", text):
        t = re.search(r"time:\s*([\d.]+)s", text[m.end():m.end() + 400])
        rows.append([m.group(2), m.group(1), (t.group(1) + " s") if t else "?"])
    _table(["check", "result", "time"], rows)
    found = {}
    for name, val in re.findall(r"^\s*((?:halmos_block_timestamp|p_)\w*) = (0x[0-9a-f]+)", text, re.M):
        label = "clock" if "timestamp" in name else re.sub(r"^p_|_[0-9a-f]{7}_\d+$|_(uint256|address)", "", name)
        label = {"a": "amount", "d": "deposit"}.get(label, label)
        found.setdefault(label, _value(name, val))
    # The solver may pick a different, equally valid answer on another run; in the invariant mode we always
    # print the same three lines, so a value it did not need shows as "any value".
    order = ["clock", "amount", "to"] if depth else HALMOS_INPUTS.get(contract, list(found))
    for label in order:
        print(f"  counterexample: {label} = {found.get(label, 'any value')}")


# ----------------------------------------------------------------------------- Claude
def claude(case, repeat):
    """One saved answer from test/audit/claude/answers.json (ask_claude.py made them, ~$0.06 a run)."""
    import textwrap
    saved = json.load(open("test/audit/claude/answers.json"))
    a = next(v for v in saved.values() if v["case"] == case and v["anon"]
             and v["model"] == "claude-opus-5-5" and v["repeat"] == repeat)
    found = json.loads(re.search(r"\[.*\]", a["answer"], re.S).group(0))
    rows = []
    for i, f in enumerate(found, 1):
        for j, part in enumerate(textwrap.wrap(f["title"], 52)):
            rows.append([f"#{i}" if j == 0 else "", f["severity"].upper() if j == 0 else "", part])
    _table(["#", "severity", "finding"], rows, f"{a['model']}, anonymised code, answer {repeat + 1} of 3")


# ----------------------------------------------------------------------------- source code
WIDTH = 68


def _split(code):
    """One line holding several statements -> one statement per line."""
    pad = re.match(r"^\s*", code).group(0)
    body = code.strip()
    if "catch" in body and body.startswith("try "):          # try X returns (..) { a; } catch { b; }
        head, rest = body.split(" returns ", 1)
        ok, bad = rest.split(" catch ", 1)
        return [pad + head, pad + "    returns " + ok, pad + "catch " + bad]
    m = re.match(r"^(.*?\{)\s*(.+;)\s*\}$", body)
    if m and (m.group(2).count(";") >= 2 or len(code) > WIDTH):  # f(..) { a; b; }
        stmts = [x.strip() + ";" for x in m.group(2).split(";") if x.strip()]
        return [pad + m.group(1)] + [pad + "    " + x for x in stmts] + [pad + "}"]
    if "{" not in body and "(" not in body.split(";")[0] and body.count(";") >= 2:   # A a; B b; C c;
        return [pad + x.strip() + ";" for x in body.split(";") if x.strip()]
    return [code]


def _wrap(code):
    """Break a long line after a comma or a space; continuation lines go 4 deeper."""
    out, pad = [], re.match(r"^\s*", code).group(0)
    comment = ""
    if "//" in code and not code.strip().startswith("//") and '"' not in code.split("//")[0][-2:]:
        code, comment = code.split("//", 1)
        code, comment = code.rstrip(), "// " + comment.strip()
    while len(code) > WIDTH + 4:                 # a tail of a few characters stays on the line
        cut = max(code.rfind(", ", 0, WIDTH) + 1, code.rfind(" ", 0, WIDTH), code.rfind("(", 0, WIDTH) + 1)
        if cut <= len(pad) + 4:
            cut = WIDTH
        out.append(code[:cut].rstrip())
        code = pad + "    " + code[cut:].strip()
    out.append(code)
    if comment:
        out.extend(_wrap(pad + comment))
    return out


def show(path, *spans):
    """Lines of a source file with their numbers; long lines folded to fit the screen.
    spans: (first, last) pairs or single line numbers."""
    src = open(path).read().splitlines()
    for span in spans:
        first, last = span if isinstance(span, tuple) else (span, span)
        for n in range(first, last + 1):
            pieces = [p for part in _split(src[n - 1]) for p in _wrap(part)]
            for i, piece in enumerate(pieces):
                print(f"{n if i == 0 else '':>3}  {piece}".rstrip())
