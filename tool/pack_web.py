#!/usr/bin/env python3
"""Puts a Godot web export into one index.html that opens by double-clicking.

pack_web.py <export folder> <output html>
"""
import base64
import gzip
import pathlib
import re
import sys

src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
page = (src / "index.html").read_text(encoding="utf-8")


def once(mark: str, new: str) -> None:
    global page
    if page.count(mark) != 1:
        sys.exit(f"pack_web: expected one {mark!r} in the page, found {page.count(mark)}")
    page = page.replace(mark, new)


def script(name: str) -> str:
    """A script's text, safe to place inside a <script> element."""
    text = (src / name).read_text(encoding="utf-8")
    if re.search(r"<!--|<script", text, re.I):
        sys.exit(f"pack_web: {name} holds text that would break the page")
    return re.sub(r"</(script)", r"<\\/\1", text, flags=re.I)


files = []
for name in ("index.wasm", "index.pck"):
    data = base64.b64encode(gzip.compress((src / name).read_bytes(), 9, mtime=0)).decode()
    files.append(f'<script type="text/plain" id="{name}">{data}</script>')
for name in ("index.audio.worklet.js", "index.audio.position.worklet.js"):
    files.append(f'<script type="text/plain" id="{name}">{script(name)}</script>')
icon = base64.b64encode((src / "index.icon.png").read_bytes()).decode()

once("<!--ICON-->", f'<link rel="icon" href="data:image/png;base64,{icon}">')
once('<script src="index.js"></script>', f"<script>{script('index.js')}</script>")
once("<!--FILES-->", "\n".join(files))
out.parent.mkdir(parents=True, exist_ok=True)
out.write_text(page, encoding="utf-8")
print(f"{out}: {out.stat().st_size / 1e6:.1f} MB")
