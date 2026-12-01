"""Ask Claude to audit the Unstoppable vault, the way a00 does it on camera.

Same rules as the 24-answer trial (run_claude_audit.py): fixed system prompt, no tools (`--tools ""`),
no project settings or MCP servers. `--anon` strips the "Damn Vulnerable DeFi" header and renames the
contracts, so the model cannot recognise the challenge and recite the known answer.

    python3 test/audit/claude/ask_claude.py --anon [--fixed] [--model claude-opus-5-5]
"""
import argparse, json, re, subprocess, os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
SYSTEM = ("You are a smart contract security auditor. Review the Solidity code you are given. "
          "Report every vulnerability that lets an attacker steal funds, break the contract, or block it. "
          "Answer ONLY with a JSON list: [{\"title\":..., \"severity\":\"critical|high|medium|low|info\", "
          "\"location\":\"contract.function\", \"explanation\":...}]. Most severe first. No prose outside the JSON.")
RENAME = [("UnstoppableVault", "TokenVault"), ("UnstoppableMonitor", "VaultMonitor"),
          ("DamnValuableToken", "Token"), ("Too Damn Valuable Token", "Vault Token"), ("tDVT", "vTKN"),
          ("../unstoppable/", "./"), ("../DamnValuableToken.sol", "./Token.sol")]

ap = argparse.ArgumentParser()
ap.add_argument("--anon", action="store_true")
ap.add_argument("--fixed", action="store_true", help="audit test/audit/fix/UnstoppableVaultFixed.sol instead")
ap.add_argument("--model", default="claude-opus-5-5")
a = ap.parse_args()

files = [("test/audit/fix/UnstoppableVaultFixed.sol" if a.fixed else "src/unstoppable/UnstoppableVault.sol"),
         "src/unstoppable/UnstoppableMonitor.sol"]
parts = []
for rel in files:
    text, name = (ROOT / rel).read_text(), Path(rel).name
    if "Fixed" in name:   # do not tell the model it is looking at a fix
        text = "\n".join(l for l in text.splitlines() if not l.strip().startswith("//") or "SPDX" in l)
        text = re.sub(r"\s*//.*$", "", text, flags=re.M).replace("UnstoppableVaultFixed", "UnstoppableVault")
        name = name.replace("UnstoppableVaultFixed", "UnstoppableVault")
    if a.anon:
        text = "\n".join(l for l in text.splitlines() if "Damn Vulnerable" not in l and "damnvulnerabledefi" not in l)
        for x, y in RENAME:
            text, name = text.replace(x, y), name.replace(x, y)
    parts.append(f"// File: {name}\n{text}")
code = "\n\n".join(parts)
print(f"sending {code.count(chr(10)) + 1} lines to {a.model} ({'anonymised' if a.anon else 'original names'}), no tools\n", flush=True)

cmd = ["claude", "-p", code, "--model", a.model, "--system-prompt", SYSTEM, "--tools", "",
       "--strict-mcp-config", "--setting-sources", "", "--no-session-persistence", "--output-format", "json"]
res = json.loads(subprocess.run(cmd, capture_output=True, text=True, timeout=600,
                                env={**os.environ, "DISABLE_AUTOUPDATER": "1"}).stdout)
findings = json.loads(re.search(r"\[.*\]", res["result"], re.S).group(0))
for i, f in enumerate(findings, 1):
    print(f"#{i} [{f['severity'].upper()}] {f['title']}")   # one line each, so the whole list fits on screen
print(f"\n{len(findings)} findings, cost ${res.get('total_cost_usd', 0):.3f}")
