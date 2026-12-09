#!/usr/bin/env python3
"""Merge an app's lifecycle trace with UI-test step markers into one ordered timeline.

Lines in both files look like:  2026-12-09T05:12:01.123Z|LAYER|source|event|detail
ISO-8601 UTC timestamps with milliseconds sort correctly as plain strings.

usage: merge_traces.py OUT TRACE [STEPS]
"""
import sys
from pathlib import Path


def read(path):
    p = Path(path)
    if not p.exists():
        return []
    return [line.rstrip("\n") for line in p.read_text(encoding="utf-8").splitlines() if "|" in line]


def main():
    out, trace = sys.argv[1], sys.argv[2]
    steps = sys.argv[3] if len(sys.argv) > 3 else None
    lines = read(trace) + (read(steps) if steps else [])
    lines.sort(key=lambda l: l.split("|", 1)[0])

    rendered = []
    n = 0
    for line in lines:
        ts, layer, source, event, *rest = (line.split("|") + ["", "", "", ""])[:5]
        detail = rest[0] if rest else ""
        if layer == "STEP":
            rendered.append("")
            rendered.append(f"===== {source}: {event} =====")
            continue
        n += 1
        if layer == "JOB":
            text = f"{n:3}. {ts[11:23]}     ↳ JOB  {source}: {event}"
            if detail:
                text += f"  ({detail})"
            rendered.append(text)
            continue
        text = f"{n:3}. {ts[11:23]}  [{layer:<8}] {source:<22} {event}"
        if detail:
            text += f"  ({detail})"
        rendered.append(text)

    Path(out).write_text("\n".join(rendered).lstrip("\n") + "\n", encoding="utf-8")
    print(f"wrote {out}: {n} callbacks")


if __name__ == "__main__":
    main()
