"""audit_view (a01): run a real audit tool and print its answer as a short table.

Every function runs the actual command (shown in its docstring), reads the tool's raw output and
prints only what the video talks about. Addresses become names, wei become ether / tokens.
Nothing is computed here that the tool did not report. Run from the root of a Damn Vulnerable
DeFi v4.1.0 checkout with Foundry 1.10.1 (or newer) first on the PATH.
"""
import json
import os
import re
import subprocess
import textwrap

E18 = 10**18
# fixed addresses in the harnesses -> names (Foundry deploys at the same addresses every run)
NAMES = {
    "0x44e97af4418b7a17aabd8090bea0a471a366305c": "player",     # makeAddr("player")
    "0x5991a2df15a8f6a256d3ec51e99254cd3fb576a9": "receiver",   # NR: the sample receiver
    "0x7fa9385be102ac3eac297483dd6233d62b3e1496": "deployer",   # NR: the test contract = deployer
    "0xaaaa0005": "receiver", "0xaaaa0002": "the token",          # Halmos setUp addresses
    "0x0000000000000000000000000000000000001337": "player",     # HalmosTruster: player = 0x1337
    # Echidna / Medusa deploy their own copies at their own fixed addresses
    "0xb4c79dab8f259c7aee6e5b2aa729821864227e84": "the token",  # Echidna, TrusterEchidna
    "0x00a329c0648769a73afac7f9381e08fb43dbea72": "the harness",  # Echidna's contract under test
    "0xc94cf1a6d4b8a25e424b3ed8792eed1f1b95b86e": "receiver",   # Echidna, NaiveReceiverEchidna
    "0xee35211c4d9126d520bbfeaf3cfee5fe7b86f221": "deployer",
    "0x61916e84d7e106ff6cc9688fc28639eed52c9e3": "receiver",    # Medusa (prints no leading 0)
    "0xfc11d02bd1b627683935c7cd70b328df9af6275d": "deployer",
}
SIDE_ACT = ["send back", "deposit", "withdraw"]              # StructuredSideHandler: act % 3
TOKEN_FN = ["approve", "transfer", "balanceOf"]               # Truster StructuredHandler: fn % 3
SHAPE = ["direct", "forwarder only", "multicall only", "forwarder + multicall"]


def _run(cmd, env=None):
    out = subprocess.run(cmd, shell=True, capture_output=True, text=True,
                         env=dict(os.environ, **(env or {})))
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


def _name(a):
    a = a.strip().lower()
    return NAMES.get(a, a[:6] + "…" + a[-4:] if len(a) > 12 else a)


def _amount(s, unit="ether"):
    """'1' -> '1 wei'; '1000000000000000000000' -> '1,000 ether'; huge raw fuzz input -> '4826…7887'."""
    s = re.sub(r"\s*\[.*?\]$", "", s.strip())
    if s.startswith("0x"):
        s = str(int(s, 16))
    if not s.isdigit():
        return s
    n = int(s)
    if len(s) > 30:
        return s[:4] + "…" + s[-4:]
    if n >= 10**15:
        v = n / E18
        return (f"{v:,.0f}" if v == int(v) else f"{v:,.3f}") + f" {unit}"
    return f"{n:,} wei"


def _raw(s, unit):
    """A fuzzer's raw argument: small numbers as they are (the handler bounds them), big ones in units."""
    s = re.sub(r"\s*\[.*?\]$", "", s.strip())
    return s if s.isdigit() and int(s) < 10_000 else _amount(s, unit)


ASCII = ("NUL SOH STX ETX EOT ENQ ACK BEL BS HT LF VT FF CR SO SI DLE DC1 DC2 DC3 DC4 NAK SYN "
         "ETB CAN EM SUB ESC FS GS RS US").split() + ["SP"]


def _hsbytes(lit):
    """Echidna prints `bytes` as a Haskell string literal: "\t^\167..." -> the raw bytes."""
    out, i, s = bytearray(), 0, lit.strip()[1:-1]
    simple = {"n": 10, "t": 9, "r": 13, "a": 7, "b": 8, "f": 12, "v": 11, "\\": 92, '"': 34, "'": 39}
    while i < len(s):
        c = s[i]
        if c != "\\":
            out.append(ord(c)); i += 1; continue
        i += 1
        if s[i] == "&":
            i += 1; continue
        m = re.match(r"\d+", s[i:])
        if m:
            out.append(int(m.group(0))); i += len(m.group(0)); continue
        name = next((n for n in sorted(ASCII, key=len, reverse=True) if s.startswith(n, i)), None)
        if name:
            out.append(ASCII.index(name) if name != "SP" else 32); i += len(name); continue
        if s[i] == "^":
            out.append(ord(s[i + 1]) - 64); i += 2; continue
        out.append(simple[s[i]]); i += 1
    return bytes(out)


SELECTORS = {"095ea7b3": "approve", "a9059cbb": "transfer", "70a08231": "balanceOf",
             "23b872dd": "transferFrom"}


def _calldata(data, unit):
    """Raw calldata -> 'approve(player, 1,000,000 DVT)' when it is a known token call."""
    h = data.hex()
    fn = SELECTORS.get(h[:8])
    if not fn:
        return f"{len(data)} bytes starting 0x{h[:8]}"
    words = [h[8 + 64 * k: 8 + 64 * (k + 1)] for k in range((len(h) - 8) // 64)]
    shown = [_name("0x" + w[24:]) if j == 0 and fn != "transferFrom" else _amount(str(int(w, 16)), unit)
             for j, w in enumerate(words[:2])]
    return f"{fn}({', '.join(shown)}), {len(data)} bytes"


def _args(raw):
    return [a.strip() for a in re.sub(r"\s*\[[\d.e+]+\]", "", raw).split(",")] if raw.strip() else []


def _call(fn, raw, unit="ether"):
    """One fuzzer call in words: the handler's own argument meanings."""
    a = _args(raw)
    if fn == "flashLoan" and len(a) == 2:                       # Side Entrance structured
        return f"flashLoan({_raw(a[0], unit)}, then {SIDE_ACT[int(a[1]) % 3]})"
    if fn == "flashLoanCallingToken":
        act = TOKEN_FN[int(a[1]) % 3]
        what = {"approve": f"{_name(a[2])}, {_raw(a[3], unit)}", "transfer": f"{_name(a[2])}, 0",
                "balanceOf": _name(a[2])}[act]
        return f"loan {_raw(a[0], unit)}, pool calls token.{act}({what})"
    if fn == "flashLoan" and len(a) >= 3 and a[2].startswith('"'):     # Truster, Echidna harness
        data = _calldata(_hsbytes(raw.split(",", 2)[2]), unit)
        return f"flashLoan({_raw(a[0], unit)}, {_name(a[1])}, {data})"
    if fn == "pull":
        return f"pull({_raw(a[0], unit)})"
    if fn == "flashLoanFor":
        return f"flashLoanFor({_name(a[0])}, {_raw(a[1], unit)})"
    if fn == "withdrawShaped":
        return f"withdrawShaped({SHAPE[int(a[0]) % 4]}, {_raw(a[1], unit)}, {_name(a[2])})"
    return f"{fn}({', '.join(_raw(x, unit) if x[:1].isdigit() else _name(x) for x in a)})"


# ----------------------------------------------------------------------------- Foundry
def version():
    """forge --version"""
    print(_run("forge --version").splitlines()[0])


def _campaign(contract, seed):
    return _run(f"rm -rf cache/invariant && forge test --match-contract '^{contract}$' "
                f"--fuzz-seed {seed}")


def _selector(text, name):
    """(calls, reverts) of one handler function, from Foundry's metrics table."""
    m = re.search(rf"\|\s*\w+\s*\|\s*{name}\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|", text)
    return (int(m.group(1)), int(m.group(2))) if m else (0, 0)


def _shrunk(text, after=None):
    block = text if after is None else text[text.index(after):]
    block = block.split("invariant_")[0] if after is None else block
    return re.findall(r"calldata=(\w+)\([^)]*\) args=\[(.*?)\]\n", block)


def _short(text, name="", unit="ether"):
    """'[FAIL: pool lost tokens: 999...9 != 1000...0]' -> 'pool lost tokens: 1 wei short'."""
    m = re.search(rf"\[FAIL: ([^:\]]+): (\d+) (?:<|!=) (\d+)\]\s*{name}", text)
    if not m:
        return ""
    return f"{m.group(1)}: {_amount(str(int(m.group(3)) - int(m.group(2))), unit)} short"


def fuzz(contract, seeds, loans=None, unit="ether"):
    """rm -rf cache/invariant && forge test --match-contract '^<contract>$' --fuzz-seed <seed>

    One invariant. loans = a handler function: also print how many of its calls reverted."""
    rows, first = [], None
    for seed in seeds:
        text = _campaign(contract, seed)
        m = re.search(r"\(runs: (\d+), calls: (\d+), reverts: (\d+)\)", text)
        res = "FAIL" if "[FAIL" in text else "PASS"
        row = [seed, res, f"{int(m.group(2)):,}"]
        if loans:
            c, r = _selector(text, loans)
            row += [f"{c:,}", f"{r:,}"]
        rows.append(row)
        if res == "FAIL" and first is None:
            first = (seed, _shrunk(text.split("Failing tests")[0]), _short(text, unit=unit))
    head = ["seed", "result", "calls"] + (["loans", "loans reverted"] if loans else [])
    found = sum(r[1] == "FAIL" for r in rows)
    _table(head, rows, f"found (FAIL): {found} of {len(rows)}")
    if first:
        print(f"seed {first[0]}: {first[2]}, shrunk to {len(first[1])} call(s):")
        for fn, raw in first[1]:
            print("  " + _call(fn, raw, unit))


def fuzz2(contract, seeds, unit="WETH"):
    """The same, for a contract with two promises (R and D) checked in one campaign."""
    rows, first = [], {}
    for seed in seeds:
        text = _campaign(contract, seed)
        res = {n: r for r, n in re.findall(r"^\[(PASS|FAIL)[^\]]*\] invariant_(\w+)$", text, re.M)}
        m = re.search(r"invariants \(runs: \d+, calls: (\d+), reverts: \d+\)", text)
        rows.append([seed, res.get("receiverKeepsItsWeth", "?"),
                     res.get("deployerKeepsDeposit", "?"), f"{int(m.group(1)):,}"])
        for name in ("receiverKeepsItsWeth", "deployerKeepsDeposit"):
            if res.get(name) == "FAIL" and name not in first:
                part = text[text.index(f"invariant_{name}\n"):]
                seq = part.split("\n\n")[0].split("\n", 1)[1] + "\n"
                first[name] = (seed, _shrunk(seq),
                               _short(text, f"invariant_{name}", unit))
    found = lambda i: sum(r[i] == "FAIL" for r in rows)
    _table(["seed", "R: receiver", "D: deployer", "calls"], rows,
           f"found: R {found(1)} of {len(rows)}, D {found(2)} of {len(rows)}")
    for name, label in (("receiverKeepsItsWeth", "R"), ("deployerKeepsDeposit", "D")):
        if name in first:
            seed, calls, short = first[name]
            print(f"{label}, seed {seed}: {short}, shrunk to {len(calls)} call(s):")
            for fn, raw in calls:
                print("  " + _call(fn, raw, unit))


def tests(match, unit="ether", only=None):
    """forge test --match-test|--match-contract <match> -vv: each test, its result, its logs.
    only: a regex; keep just the log blocks whose first line matches it."""
    flag = "--match-test" if match.startswith("test_") else "--match-contract"
    only_tests = "" if match.startswith("test_") else " --match-test '^test_'"   # not the invariants
    text = _run(f"forge test {flag} '{match}'{only_tests} -vv")
    for res, name, logs in re.findall(
            r"\[(PASS|FAIL)[^\]]*\] (\w+)\(\)[^\n]*\n(?:Logs:\n)?((?:  .*\n)*)", text):
        print(f"{res}  {name}")
        keep = True
        for log in logs.splitlines():
            inner = log.startswith("   ")                  # a line of the block above it
            if only and not inner:
                keep = re.fullmatch(only, log.strip()) is not None
            if not keep or log.strip().startswith("Bound result"):
                continue
            log = re.sub(r"\b(\d{16,})\b", lambda m: _amount(m.group(1), unit), log.strip())
            print(("        " if inner else "      ") + log)


# ----------------------------------------------------------------------------- Slither
def slither(path, summary=False):
    """slither <path> --solc-remaps "$(forge remappings)" --exclude-dependencies --json -"""
    raw = subprocess.run(f'slither {path} --solc-remaps "$(forge remappings)" '
                         f'--exclude-dependencies --json -',
                         shell=True, capture_output=True, text=True).stdout
    found = json.loads(raw)["results"]["detectors"]
    groups = {}
    for r in found:
        e = r["elements"][0] if r["elements"] else {}
        lines = sorted({el["source_mapping"]["lines"][0] for el in r["elements"]
                        if el.get("type") == "node" and el.get("source_mapping", {}).get("lines")})
        if not lines:
            lines = e.get("source_mapping", {}).get("lines", ["?"])[:1]
        where = f"{e.get('name', '')}, line{'s' if len(lines) > 1 else ''} " + \
                ", ".join(map(str, lines[:3]))
        g = groups.setdefault(r["check"], [r["impact"].replace("Informational", "Info"), where, 0])
        g[2] += 1
    total = f"{len(groups)} detectors, {len(found)} results"
    if summary:
        print(f"{path.split('/')[-1]}: {total}")
        return
    _table(["detector", "impact", "where", "results"],
           [[k, v[0], v[1], v[2]] for k, v in groups.items()], total)


# ----------------------------------------------------------------------------- Echidna, Medusa
def echidna(harness, contract, seeds=(1,), unit="ether"):
    """echidna <harness> --contract <contract> --config echidna.yaml --format text --seed <seed>"""
    rows, first = [], {}
    for seed in seeds:
        text = _run(f"echidna test/audit/echidna/{harness} --contract {contract} "
                    f"--config test/audit/echidna/echidna.yaml --format text --seed {seed}")
        calls = int(re.search(r"Total calls: (\d+)", text).group(1))
        res = re.findall(r"^echidna_(\w+): (passing|failed)", text, re.M)
        rows.append([seed] + ["FAILED" if r == "failed" else "passing" for _, r in res]
                    + [f"{calls:,}"])
        for name, r in res:
            if r == "failed" and name not in first:
                block = text.split(f"echidna_{name}: failed", 1)[1].split("Traces")[0]
                first[name] = re.findall(r"^    \w+\.(\w+)\((.*)\)\s*$", block, re.M)
    names = [n for n, _ in res]
    _table(["seed"] + names + ["calls"], rows)
    for name, seq in first.items():
        print(f"{name}, shrunk to {len(seq)} call(s):")
        for fn, raw in seq:
            print("  " + _call(fn, raw, unit))


def medusa(config, unit="ether"):
    """cd test/audit/echidna && medusa fuzz --config <config> --no-color"""
    import time
    start = time.time()
    text = _run(f"cd test/audit/echidna && medusa fuzz --config {config} --no-color")
    wall = time.time() - start
    prog = re.findall(r"elapsed:\s*(\S+), calls:\s*(\d+)", text)
    for res, name in sorted(dict.fromkeys(re.findall(
            r"\[(FAILED|PASSED)\] Property Test: \w+\.echidna_(\w+)\(\)", text)), key=lambda x: x[1]):
        print(f"{name}: {res}")
    calls = f", {int(prog[-1][1]):,} calls" if prog and int(prog[-1][1]) else ""
    print(f"whole run {wall:.0f} s with compiling{calls}")
    shown = []
    blocks = text.split("[Call Sequence]")[1:]
    blocks.sort(key=lambda b: re.findall(r"^\d+\) \w+\.(\w+)\(", b, re.M))
    for block in blocks:
        seq = re.findall(r"^\d+\) \w+\.(\w+)\([^)]*\)\((.*?)\) \(block", block, re.M)
        lines = [_call(fn, raw, unit) for fn, raw in seq]
        if [fn for fn, _ in seq] in shown:
            continue
        shown.append([fn for fn, _ in seq])
        print(f"shrunk to {len(lines)} call(s):")
        for line in lines:
            print("  " + line)


# ----------------------------------------------------------------------------- Halmos
LABELS = {"act": "act", "amount": "amount", "r": "receiver", "shape": "shape", "suffix": "suffix",
          "data": "data", "target": "target"}


def halmos(contract, function="check_", extra="", unit="ether", names=None):
    """forge clean && halmos --contract <contract> --function <function> --no-status
    (FOUNDRY_DYNAMIC_TEST_LINKING=false: Foundry 1.10's default breaks `forge build --ast`)"""
    NAMES.update(names or {})
    text = _run(f"forge clean && halmos --contract {contract} --function {function} "
                f"--no-status {extra}",
                env={"FOUNDRY_DYNAMIC_TEST_LINKING": "false", "COLUMNS": "400"})   # no rich wrapping
    rows = []
    for m in re.finditer(r"\[(PASS|FAIL)\]\s*(\w+)\(", text):
        t = re.search(r"time:\s*([\d.]+)s", text[m.end():m.end() + 400])
        rows.append([m.group(2), m.group(1), (t.group(1) + " s") if t else "?"])
    _table(["check", "result", "time"], rows)
    # the counterexamples printed before "[FAIL] check_x(" belong to check_x; show its first one
    pieces = re.split(r"\[FAIL\]\s*(\w+)\(", text)
    for before, check in zip(pieces[0::2], pieces[1::2]):
        if "Counterexample:" not in before:
            continue
        block = re.split(r"\[FAIL\]|\[PASS\]|\n\s*\n", before.split("Counterexample:")[1])[0]
        print(f"{check}, counterexample:")
        for part in _counterexample(block, unit):
            print("  " + part)


def _counterexample(block, unit):
    vals = re.findall(r"p_(\w+?) = (0x[0-9a-f]+)", block)
    parts, length = [], {}
    for full, v in vals:
        if "_length_" in full:
            length[full.split("_length_")[0]] = int(v, 16)
    order = {"target": 0, "r": 0, "suffix": 2, "shape": 1, "act": 0}
    vals.sort(key=lambda fv: order.get(re.match(r"([a-z]+)", fv[0]).group(1), 3))
    for full, v in vals:
        if "_length_" in full:
            continue
        name = re.match(r"([a-z]+)", full).group(1)
        label = LABELS.get(name, name)
        if label == "data":
            digits = v[2:].rjust(len(v[2:]) + len(v[2:]) % 2, "0")   # Halmos drops a leading 0
            raw = bytes.fromhex(digits)
            raw = raw.rjust(max(len(raw), length.get(name, 0)), b"\0")[:length.get(name, len(raw))]
            parts.append("data = " + _calldata(raw, unit))
        elif label == "shape":
            parts.append(f"shape {int(v, 16) % 4} = {SHAPE[int(v, 16) % 4]}")
        elif label == "act":
            parts.append(f"act {int(v, 16) % 3} = {SIDE_ACT[int(v, 16) % 3]}")
        elif label in ("receiver", "suffix", "target"):
            parts.append(f"{label} = {_name(v)}")
        else:
            parts.append(f"{label} = {_amount(v, unit)}")
    return parts


# ----------------------------------------------------------------------------- Claude
def claude(case, top=1):
    """The saved answers in test/audit/claude/answers.json (ask_claude.py made them): Claude Opus,
    the original code and the anonymised code, three answers each. Prints the top findings."""
    saved = json.load(open("test/audit/claude/answers.json"))
    rows = []
    for v in sorted(saved.values(), key=lambda v: (v["anon"], v["repeat"])):
        if v["case"] != case or v["model"] != "claude-opus-5-5":
            continue
        found = json.loads(re.search(r"\[.*\]", v["answer"], re.S).group(0))
        label = f"{'anonymised' if v['anon'] else 'original'} {v['repeat'] + 1}"
        for i, f in enumerate(found[:top], 1):
            for j, part in enumerate(textwrap.wrap(f["title"], 44)):
                rows.append([label if i == 1 and j == 0 else "", f"#{i}" if j == 0 else "",
                             f["severity"].upper() if j == 0 else "", part])
    _table(["answer", "#", "severity", "finding"], rows, "Claude Opus 5.5, no tools")


# ----------------------------------------------------------------------------- source code
WIDTH = 68


def _wrap(code):
    """Break a long line after a comma or a space; continuation lines go 4 deeper."""
    out, pad = [], re.match(r"^\s*", code).group(0)
    comment = ""
    if "//" in code and not code.strip().startswith("//"):
        code, comment = code.split("//", 1)
        code, comment = code.rstrip(), "// " + comment.strip()
    while len(code) > WIDTH + 4:
        cut = max(code.rfind(", ", 0, WIDTH) + 1, code.rfind(" ", 0, WIDTH),
                  code.rfind("(", 0, WIDTH) + 1)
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
    print(f"== {path.split('/')[-1]} ==")
    for span in spans:
        first, last = span if isinstance(span, tuple) else (span, span)
        for n in range(first, last + 1):
            for i, piece in enumerate(_wrap(src[n - 1])):
                print(f"{n if i == 0 else '':>3}  {piece}".rstrip())
