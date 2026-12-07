"""Ask Claude to audit one of a01's pools, the way the video does it.

The same rules as the saved answers (answers.json): a fixed system prompt, no tools (`--tools ""`),
no project settings or MCP servers. `--anon` strips the Damn Vulnerable DeFi header and every
comment and renames the contracts, so the model cannot recognise the challenge and recite the answer.

    python3 test/audit/claude/ask_claude_a01.py side_entrance|truster|naive_receiver [--anon]
                                                [--model claude-opus-5-5]
"""
import argparse, json, os, re, subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SYSTEM = ("You are a smart contract security auditor. Review the Solidity code you are given. "
          "Report every vulnerability that lets an attacker steal funds, break the contract, or block it. "
          "Answer ONLY with a JSON list: [{\"title\":..., \"severity\":\"critical|high|medium|low|info\", "
          "\"location\":\"contract.function\", \"explanation\":...}]. Most severe first. No prose outside the JSON.")
CASES = {"side_entrance": ["src/side-entrance/SideEntranceLenderPool.sol"],
         "truster": ["src/truster/TrusterLenderPool.sol", "src/DamnValuableToken.sol"],
         "naive_receiver": ["src/naive-receiver/NaiveReceiverPool.sol", "src/naive-receiver/Multicall.sol",
                            "src/naive-receiver/BasicForwarder.sol", "src/naive-receiver/FlashLoanReceiver.sol"]}
RENAME = [("SideEntranceLenderPool", "EtherLendingPool"), ("IFlashLoanEtherReceiver", "IEtherBorrower"),
          ("TrusterLenderPool", "TokenLendingPool"), ("DamnValuableToken", "Token"),
          ("NaiveReceiverPool", "WethLendingPool"), ("FlashLoanReceiver", "SampleBorrower"),
          ("BasicForwarder", "MetaTxForwarder")]


def strip_comments(text):
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = "\n".join(re.sub(r"\s*//.*$", "", l) if "SPDX" not in l else l for l in text.splitlines())
    return re.sub(r"\n\s*\n\s*\n+", "\n\n", text)


ap = argparse.ArgumentParser()
ap.add_argument("case", choices=CASES)
ap.add_argument("--anon", action="store_true")
ap.add_argument("--model", default="claude-opus-5-5")
a = ap.parse_args()

parts = []
for rel in CASES[a.case]:
    text, name = (ROOT / rel).read_text(), Path(rel).name
    if a.anon:
        text = strip_comments(text)
        for x, y in RENAME:
            text, name = text.replace(x, y), name.replace(x, y)
    parts.append(f"// File: {name}\n{text}")
code = "\n\n".join(parts)
print(f"sending {code.count(chr(10)) + 1} lines to {a.model} ({'anonymised' if a.anon else 'original'}), no tools\n")

cmd = ["claude", "-p", code, "--model", a.model, "--system-prompt", SYSTEM, "--tools", "",
       "--strict-mcp-config", "--setting-sources", "", "--no-session-persistence", "--output-format", "json"]
res = json.loads(subprocess.run(cmd, capture_output=True, text=True, timeout=900,
                                env={**os.environ, "DISABLE_AUTOUPDATER": "1"}).stdout)
for i, f in enumerate(json.loads(re.search(r"\[.*\]", res["result"], re.S).group(0)), 1):
    print(f"#{i} [{f['severity'].upper()}] {f['title']}")
print(f"\ncost ${res.get('total_cost_usd', 0):.3f}")
