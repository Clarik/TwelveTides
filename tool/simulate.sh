#!/usr/bin/env bash
# Win rates for all three difficulties, split over several processes.
# Usage: tool/simulate.sh [games per difficulty] [pair limit]
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/.local/bin/godot}"
GAMES="${1:-3000}"; PAIR="${2:-10}"; PARTS=4
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
pids=()
for level in 0 1 2; do for part in $(seq "$PARTS"); do
  "$GODOT" --headless --path . -s tool/simulate.gd -- "games=$((GAMES / PARTS))" "seed=$part" "level=$level" "pair=$PAIR" >"$out/$level-$part.txt" 2>&1 &
  pids+=($!)
done; done
for p in "${pids[@]}"; do wait "$p"; done
python3 - "$out" <<'P'
import json, pathlib, sys
names = ["Barnacle","Gulper","Eel","Gulls","Crab","Ray","Choir","Squid","Kelp","Pilot","BellBelow","Undertow"]
tot, parts = {}, 0
for f in pathlib.Path(sys.argv[1]).glob("*.txt"):
    text = f.read_text()
    lines = [l for l in text.splitlines() if l.startswith("SIM ")]
    if not lines or "ERROR" in text:
        sys.exit(f"{f.name} failed:\n{text}")
    d = json.loads(lines[0][4:]); parts += 1
    t = tot.setdefault(int(d["level"]), {k: 0 if not isinstance(v, list) else [0]*len(v) for k, v in d.items()})
    for k, v in d.items():
        t[k] = [a+b for a, b in zip(t[k], v)] if isinstance(v, list) else t[k]+v
for lv in sorted(tot):
    t = tot[lv]; n = t["games"]
    print(f"{['Calm','Rough','Storm'][lv]:6} win {100*t['wins']/n:5.1f}%  games {n:.0f}  stuck {t['stuck']:.0f}  turns/run {t['turns']/n:.1f}  lost by wave {[round(100*x/n) for x in t['lost_wave']]}%")
    print("       loss when faced: " + ", ".join(f"{a} {100*l/max(f,1):.0f}%" for a, l, f in zip(names, t["lost_to"], t["faced"])))
P
