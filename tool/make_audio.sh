#!/usr/bin/env bash
# Rebuilds everything in audio/ from tool/make_audio.c.
set -euo pipefail
cd "$(dirname "$0")/.."
bin="$(mktemp)"; trap 'rm -f "$bin"' EXIT
gcc -O2 -Wall -o "$bin" tool/make_audio.c -lm
pids=(); for part in menu battle abyss effects; do "$bin" "$part" & pids+=($!); done
for p in "${pids[@]}"; do wait "$p"; done
