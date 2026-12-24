#!/usr/bin/env bash
# Plays the PC page in the Windows browsers from WSL: windows_browser.sh chrome [edge]
# Leaves pictures and the report in the folder it prints. Only works on a PC
# with WSL, Windows Node and the browsers in their usual places.
set -euo pipefail
cd "$(dirname "$0")/.."
NODE="/mnt/c/Program Files/nodejs/node.exe"
declare -A EXE=([chrome]='C:\Program Files\Google\Chrome\Application\chrome.exe' [edge]='C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe')
temp="$(wslpath "$(cd /mnt/c && cmd.exe /c 'echo %TEMP%' 2>/dev/null | tr -d '\r')")"
W="$(mktemp -d "$temp/twelve-tides-XXXXXX")"
cp build/pc/index.html test/windows_browser.js "$W/"
python3 -I - "$W" <<'PY'
import re, sys
t = open('test/test_web.py').read()
for name, file in (('LISTEN', 'listen.js'), ('SAVED', 'saved.js')):
    open(sys.argv[1] + '/' + file, 'w').write(re.search(name + r' = """(.*?)"""', t, re.S).group(1))
PY
cd "$W"
for b in "$@"; do timeout 75 "$NODE" windows_browser.js "${EXE[$b]}" "$b" >"$b.txt" 2>&1 || echo "$b didn't finish"; cat "$b.txt"; done
echo "$W"
