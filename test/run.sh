#!/usr/bin/env bash
# Every test, in parallel. Exits non-zero if any part fails.
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/.local/bin/godot}"
out="$(mktemp -d)"; trap 'rm -rf "$out"' EXIT
declare -A pids
for part in rules random0 random1 random2 random3; do
  timeout 170 "$GODOT" --headless --path . -s test/test_engine.gd -- "part=$part" >"$out/$part" 2>&1 & pids[$part]=$!
done
if [ -f test/test_ui.gd ]; then
  for size in 720x1280 1080x2400 800x1280; do
    timeout 170 "$GODOT" --headless --path . -s test/test_ui.gd -- "size=$size" >"$out/ui-$size" 2>&1 & pids[ui-$size]=$!
  done
fi
bad=0
for part in "${!pids[@]}"; do
  wait "${pids[$part]}"; code=$?
  if [ $code -ne 0 ] || grep -qE 'SCRIPT ERROR|Parse Error|^ERROR' "$out/$part"; then
    bad=1; echo "FAILED $part (exit $code)"; tail -n 40 "$out/$part"
  else tail -n 1 "$out/$part"; fi
done
exit $bad
