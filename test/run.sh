#!/usr/bin/env bash
# Every test, in parallel. Exits non-zero if any part fails.
set -uo pipefail
SECONDS=0
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/.local/bin/godot}"
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
declare -A pids
for part in rules shuffle losing goals0 goals1 random0 random1 random2 random3; do
  timeout 170 "$GODOT" --headless --path . -s test/test_engine.gd -- "part=$part" >"$out/$part" 2>&1 & pids[$part]=$!
done
# Random games, followed by a second set of rules written on its own
for n in 0 1 2; do
  { timeout 120 "$GODOT" --headless --path . -s test/dump_games.gd -- "$((n * 100000))" 1000 "$out/games$n.jsonl" >/dev/null 2>&1; } & dumps[n]=$!
done
{ wait_for() { tail --pid="$1" -f /dev/null; }; for p in "${dumps[@]}"; do wait_for "$p"; done; python3 -I test/referee.py "$out"/games*.jsonl; } >"$out/referee" 2>&1 & pids[referee]=$!
if [ -f test/test_ui.gd ]; then
  for size in 720x1280 1080x2400 800x1280 1920x950 1366x650; do
    timeout 170 "$GODOT" --headless --audio-driver Dummy --fixed-fps 30 --path . -s test/test_ui.gd -- "size=$size" >"$out/ui-$size" 2>&1 & pids[ui-$size]=$!
  done
  for seed in 1 2 3; do
    timeout 170 "$GODOT" --headless --audio-driver Dummy --fixed-fps 20 --path . -s test/test_monkey.gd -- "seed=$seed" >"$out/monkey-$seed" 2>&1 & pids[monkey-$seed]=$!
  done
  for size in 720x1280 1366x650; do
    timeout 170 "$GODOT" --headless --audio-driver Dummy --fixed-fps 60 --path . -s test/test_motion.gd -- "size=$size" >"$out/motion-$size" 2>&1 & pids[motion-$size]=$!
  done
fi
bad=0
# (Godot reports resources held by a cut-off animation as it quits; that one line is harmless.)
for part in "${!pids[@]}"; do
  wait "${pids[$part]}"; code=$?
  if [ $code -ne 0 ] || grep -E 'SCRIPT ERROR|Parse Error|^ERROR' "$out/$part" | grep -qv 'resources still in use at exit'; then
    bad=1; echo "FAILED $part (exit $code)"; tail -n 40 "$out/$part"
  else grep -E 'checks, 0 failures' "$out/$part" | sed "s/\$/ (after $SECONDS s)/" || { bad=1; echo "FAILED $part: no result"; }; fi
done
echo "$SECONDS seconds"
exit $bad
