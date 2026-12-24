#!/usr/bin/env bash
# Closes a real Windows browser in the middle of a game, opens it again and
# continues, with the page at the address the player uses. From WSL:
#   windows_reopen.sh chrome close    or   windows_reopen.sh edge kill
#   windows_reopen.sh chrome tabs     the page open twice at once
# Leaves pictures and the report in the folder it prints; delete that afterwards.
set -euo pipefail
cd "$(dirname "$0")/.."
NODE="/mnt/c/Program Files/nodejs/node.exe"
declare -A EXE=([chrome]='C:\Program Files\Google\Chrome\Application\chrome.exe' [edge]='C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe')
temp="$(wslpath "$(cd /mnt/c && cmd.exe /c 'echo %TEMP%' 2>/dev/null | tr -d '\r')")"
W="$(mktemp -d "$temp/twelve-tides-XXXXXX")"
cp test/windows_reopen.js test/windows_tabs.js "$W/"
python3 -I - "$W" <<'PY'
import re, sys
t = open('test/test_web.py').read()
open(sys.argv[1] + '/saved.js', 'w').write(re.search(r'SAVED = """(.*?)"""', t, re.S).group(1))
PY
url="file:$(wslpath -m "$PWD/build/pc/index.html")"
cd "$W"
timeout 75 "$NODE" windows_reopen.js "${EXE[$1]}" "$1" "$url" "${2:-close}" >report.txt 2>&1 || echo "$1 didn't finish"
cat report.txt
echo "$W"
