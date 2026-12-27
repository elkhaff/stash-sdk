#!/usr/bin/env python3
"""Update README smoke-test status from per-language result JSON files.

Usage: update-status.py <results-dir>
Each result file: {"language": "go", "status": "passed"|"failed"}
Only the Status column inside the smoke-status markers is rewritten.
"""
import json, pathlib, sys

root = pathlib.Path(__file__).resolve().parents[2]
results = {}
for f in pathlib.Path(sys.argv[1]).rglob("*.json"):
    try:
        d = json.loads(f.read_text())
        results[d["language"]] = d["status"]
    except Exception:
        pass

folders = ["javascript","python","php","go","rust","java","kotlin","csharp","ruby","dart","swift","cpp","elixir"]
for readme, passed, failed in [
    ("README.md", "✅ Smoke test passed", "❌ Smoke test failing"),
    ("README.id.md", "✅ Smoke test lulus", "❌ Smoke test gagal"),
]:
    p = root / readme
    lines = p.read_text().splitlines()
    inside = False
    for i, line in enumerate(lines):
        if "smoke-status:start" in line: inside = True; continue
        if "smoke-status:end" in line: inside = False; continue
        if not inside or not line.startswith("|"): continue
        for folder in folders:
            if f"[`{folder}/`]" in line and folder in results:
                cells = [c.strip() for c in line.strip().strip("|").split("|")]
                if len(cells) >= 4:
                    cells[3] = passed if results[folder] == "passed" else failed
                    if folder == "javascript" and results[folder] == "passed":
                        cells[3] = ("✅ Published on npm, smoke test passed" if readme == "README.md"
                                    else "✅ Terbit di npm, smoke test lulus")
                    lines[i] = "| " + " | ".join(cells) + " |"
    p.write_text("\n".join(lines) + "\n")
print("status updated:", results)
