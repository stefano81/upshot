#!/usr/bin/env python3
"""Summarize USABILITY_RESULT lines from the emulator probe log."""
import json
import re
import sys
from collections import Counter, defaultdict

path = sys.argv[1] if len(sys.argv) > 1 else "debug_out/usability_run.log"
results = []
with open(path, encoding="utf-8", errors="ignore") as fh:
    for line in fh:
        m = re.search(r"USABILITY_RESULT (\{.*\})\s*$", line)
        if m:
            try:
                results.append(json.loads(m.group(1)))
            except json.JSONDecodeError as exc:
                print(f"bad JSON: {exc}", file=sys.stderr)

if not results:
    print("No USABILITY_RESULT lines found.")
    sys.exit(1)

def label(r):
    return f"{r['bucket']} @{r.get('textScale', 1.0)}"


print(f"Runs completed: {len(results)}")
for r in results:
    issues = r["issues"]
    by_kind = Counter(i["kind"] for i in issues)
    kinds = ", ".join(f"{k}={v}" for k, v in sorted(by_kind.items())) or "none"
    print(
        f"\n=== {label(r)} (reported {r['reportedLogicalSize']}) "
        f"errors={len(r['errors'])} issues={len(issues)} [{kinds}]"
    )
    for err in r["errors"]:
        print(f"  ERROR: {err}")
    for issue in issues:
        text = issue["text"]
        if len(text) > 90:
            text = text[:87] + "..."
        print(
            f"  {issue['screen']}: {issue['kind']}: {text!r} "
            f"({issue['detail']})"
        )

print("\n=== Cross-bucket summary ===")
by_kind = Counter(i["kind"] for r in results for i in r["issues"])
for kind, count in by_kind.most_common():
    print(f"{kind}: {count}")

# Which defects are size-specific vs everywhere?
presence = defaultdict(set)
for r in results:
    for i in r["issues"]:
        presence[(i["kind"], i["text"], i["detail"])].add(label(r))
print("\nDefects by run coverage:")
for (kind, text, detail), runs in sorted(
    presence.items(), key=lambda kv: (-len(kv[1]), kv[0])
):
    short = text if len(text) < 60 else text[:57] + "..."
    print(f"  {len(runs)}/{len(results)} runs {kind}: {short!r} ({detail})")
    print(f"      {', '.join(sorted(runs))}")
