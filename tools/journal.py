#!/usr/bin/env python3
"""Summarises a run log copied from the phone (Settings, Account, Copy log).

usage: python3 tools/journal.py log.jsonl
"""
import json
import statistics
import sys
from collections import Counter

events = []
for line in open(sys.argv[1], encoding="utf-8"):
    try:
        events.append(json.loads(line))
    except json.JSONDecodeError:
        pass  # a line cut by the clipboard or a chat
runs = [e for e in events if e.get("e") == "run"]
buys = [e for e in events if e.get("e") == "buy"]
if not runs:
    sys.exit("no runs in the log")

hours = sum(r.get("seconds", 0) for r in runs) / 3600
essence = sum(r.get("essence", 0) + r.get("bonus", 0) for r in runs)
won = [r for r in runs if r.get("won")]
print(f"runs {len(runs)}, won {len(won)}, played {hours:.1f} h")
print(f"median run {statistics.median(r.get('seconds', 0) for r in runs) / 60:.1f} min")
if hours:
    print(f"essence {essence}, {essence / hours:.0f} an hour")

played = 0.0
for index, run in enumerate(runs, 1):
    played += run.get("seconds", 0) / 3600
    if run.get("won"):
        print(f"first win: run {index}, after {played:.1f} h")
        break

lost = [r for r in runs if not r.get("won") and not r.get("abandoned")]
for title, key in (("died on floor", "floor"), ("died in room", "room"), ("killed by boss", "boss")):
    counts = Counter(r.get(key) for r in lost if r.get(key))
    if counts:
        print(f"{title}: " + ", ".join(f"{k} x{n}" for k, n in counts.most_common(6)))
print(f"given up: {sum(1 for r in runs if r.get('abandoned'))}")
print(f"bought {len(buys)}: " + ", ".join(f"{b['what']} {b['id']}" for b in buys))
