"""Print one saved answer from answers.json: exactly what Claude said in our trial run.
ask_claude.py is the script that asks (about $0.06 a run); this one only reads the saved answers,
so the video and your screen show the same list.

    python3 test/audit/claude/show_answer.py unstoppable 0
    python3 test/audit/claude/show_answer.py unstoppable_fixed 1
"""
import json
import re
import sys
from pathlib import Path

case, repeat = sys.argv[1], int(sys.argv[2])
saved = json.loads((Path(__file__).parent / "answers.json").read_text())
a = next(v for v in saved.values() if v["case"] == case and v["anon"]
         and v["model"] == "claude-opus-5-5" and v["repeat"] == repeat)
found = json.loads(re.search(r"\[.*\]", a["answer"], re.S).group(0))
print(f"{a['model']}, anonymised code, answer {repeat + 1} of 3:")
for i, f in enumerate(found, 1):
    print(f"#{i} [{f['severity'].upper()}] {f['title']}")
