#!/usr/bin/env bash
# Builds build/pc/index.html: the whole game in one page that opens from disk.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$HOME/.local/bin/godot}"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
"$GODOT" --headless --path . --export-release Web "$tmp/index.html" >"$tmp/log" 2>&1 || { cat "$tmp/log"; exit 1; }
[ -f "$tmp/index.pck" ] || { cat "$tmp/log"; echo "No web export was made"; exit 1; }
python3 -I tool/pack_web.py "$tmp" build/pc/index.html
if grep -oE '(src|href)="[^"]{1,80}"' build/pc/index.html | grep -v '"data:'; then echo "FAIL: the page still points at other files"; exit 1; fi
