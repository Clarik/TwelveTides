#!/usr/bin/env python3
"""Opens build/pc/index.html from disk in real browsers and plays it with the mouse.

test_web.py [folder for pictures]
Needs a Chromium (CHROME=/path, or the one Playwright downloads) and Firefox.
The page is copied to an empty folder first, so it can't lean on any file
beside it. The parts run at the same time, each in its own browser and profile.
"""
import base64
import glob
import json
import os
import pathlib
import select
import shutil
import socket
import subprocess
import sys
import tempfile
import time

ROOT = pathlib.Path(__file__).resolve().parent.parent
PARTS = ("chrome-play", "chrome-keep", "firefox-keep", "firefox-tabs")
PART = next((a for a in sys.argv[1:] if a in PARTS), "")
PICTURES = next((pathlib.Path(a) for a in sys.argv[1:] if a not in PARTS), None)
W, H = 640, 317  # small, because it is drawn in software; windows_browser.sh plays at full size
K = H / 1120  # the game lays a wide window out 1120 high
checks = failures = 0


def ok(good, what):
    global checks, failures
    checks += 1
    if not good:
        failures += 1
        print(f"FAIL {PART}: {what}")


def finish(proc):
    """Waits for a browser this test started, and ends it if it won't go."""
    for push in (lambda: None, proc.terminate, proc.kill):
        push()
        try:
            proc.wait(6)
            return
        except subprocess.TimeoutExpired:
            pass


class Chrome:
    """Speaks the DevTools protocol over a pipe, so no port is opened."""

    def __init__(self, folder):
        found = os.environ.get("CHROME") or next(iter(sorted(glob.glob(os.path.expanduser(
            "~/.cache/ms-playwright/chromium_headless_shell-*/*/chrome-headless-shell")), reverse=True)), None)
        if not found:
            sys.exit("No Chromium found: set CHROME=/path/to/chrome")
        r1, self.to = os.pipe()
        self.back, w2 = os.pipe()
        self.proc = subprocess.Popen(
            ["bash", "-c", f'exec "$0" "$@" 3<&{r1} 4>&{w2}', found, "--headless", "--remote-debugging-pipe",
             f"--user-data-dir={folder}", "--no-first-run", "--use-angle=swiftshader", "--enable-unsafe-swiftshader",
             "--autoplay-policy=document-user-activation-required", f"--window-size={W},{H}", "about:blank"],
            pass_fds=(r1, w2), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        os.close(r1)
        os.close(w2)
        self.buffer = b""
        self.next = 0
        self.events = []
        self.session = None
        target = next(t for t in self.send("Target.getTargets")["targetInfos"] if t["type"] == "page")
        self.session = self.send("Target.attachToTarget", targetId=target["targetId"], flatten=True)["sessionId"]
        for domain in ("Page", "Runtime", "Network", "Log"):
            self.send(domain + ".enable")
        self.resize(W, H)
        self.send("Page.addScriptToEvaluateOnNewDocument", source=LISTEN)

    def resize(self, w, h):
        self.send("Emulation.setDeviceMetricsOverride", width=w, height=h, deviceScaleFactor=1, mobile=False)

    def go(self, address):
        self.send("Page.navigate", url=address)

    def stop(self):
        try:
            self.session = None
            self.send("Browser.close")
        except (OSError, RuntimeError):
            pass
        finish(self.proc)

    def trouble(self, address):
        """Errors, and anything it asked for outside the page."""
        asked, errors = set(), []
        for e in self.events:
            p = e.get("params", {})
            if e.get("method") == "Network.requestWillBeSent":
                asked.add(p["request"]["url"][:90])
            elif e.get("method") == "Runtime.exceptionThrown":
                errors.append(p["exceptionDetails"].get("exception", {}).get("description") or p["exceptionDetails"]["text"])
            elif e.get("method") == "Runtime.consoleAPICalled" and p["type"] in ("error", "warning"):
                errors.append(" ".join(str(a.get("value", a.get("description"))) for a in p["args"]))
            elif e.get("method") == "Log.entryAdded" and p["entry"]["level"] == "error":
                errors.append(p["entry"]["text"])
        return errors, [a for a in asked if not a.startswith(("data:", "blob:", "about:")) and a != address[:90]]

    def _read(self, until):
        while b"\0" not in self.buffer:
            left = until - time.time()
            if left <= 0 or not select.select([self.back], [], [], left)[0]:
                return None
            part = os.read(self.back, 1 << 20)
            if not part:
                raise RuntimeError("the browser closed")
            self.buffer += part
        message, self.buffer = self.buffer.split(b"\0", 1)
        return json.loads(message)

    def send(self, method, **params):
        self.next += 1
        body = {"id": self.next, "method": method, "params": params}
        if self.session:
            body["sessionId"] = self.session
        os.write(self.to, json.dumps(body).encode() + b"\0")
        until = time.time() + 30
        while True:
            m = self._read(until)
            if m is None:
                raise RuntimeError(f"no answer to {method}")
            if m.get("id") == self.next:
                if "error" in m:
                    raise RuntimeError(f"{method}: {m['error']}")
                return m["result"]
            self.events.append(m)

    def wait(self, sec):
        until = time.time() + sec
        while (m := self._read(until)) is not None:
            self.events.append(m)

    def js(self, code):
        r = self.send("Runtime.evaluate", expression=code, awaitPromise=True, returnByValue=True)
        if "exceptionDetails" in r:
            raise RuntimeError(r["exceptionDetails"])
        return r["result"].get("value")

    def click(self, x, y):
        """A click at a place in the game's own layout."""
        for kind, held in (("mouseMoved", 0), ("mousePressed", 1), ("mouseReleased", 0)):
            self.send("Input.dispatchMouseEvent", type=kind, x=x * K, y=y * K, button="none" if kind == "mouseMoved" else "left",
                      buttons=held, clickCount=0 if kind == "mouseMoved" else 1)
            self.wait(0.12)

    def key(self, name, code):
        for kind in ("keyDown", "keyUp"):
            self.send("Input.dispatchKeyEvent", type=kind, key=name, code=name, windowsVirtualKeyCode=code)
            self.wait(0.1)

    def picture(self, name):
        if PICTURES:
            data = self.send("Page.captureScreenshot", format="png")["data"]
            (PICTURES / f"{PART}-{name}.png").write_bytes(base64.b64decode(data))


class Firefox:
    """Speaks Marionette, Firefox's own remote control, on a free local port."""

    def __init__(self, folder):
        folder.mkdir()
        with socket.socket() as s:
            s.bind(("127.0.0.1", 0))
            port = s.getsockname()[1]
        (folder / "user.js").write_text(f'''user_pref("marionette.port", {port});
user_pref("webgl.force-enabled", true);
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("app.update.auto", false);
''')
        self.proc = subprocess.Popen([os.environ.get("FIREFOX", "firefox"), "--headless", "--marionette", "--new-instance",
                                      "--profile", str(folder), "about:blank"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        until = time.time() + 60
        while True:
            try:
                self.link = socket.create_connection(("127.0.0.1", port), 2)
                self.link.settimeout(60)
                self._read()
                break
            except OSError:
                if time.time() > until:
                    finish(self.proc)
                    raise
                time.sleep(0.3)
        self.next = 0
        self.send("WebDriver:NewSession", capabilities={"alwaysMatch": {"acceptInsecureCerts": False}})
        self.send("WebDriver:SetTimeouts", script=40000, pageLoad=60000)
        self.resize(W, H)

    def _read(self):
        size = b""
        while not size.endswith(b":"):
            part = self.link.recv(1)
            if not part:
                raise OSError("the browser closed")
            size += part
        data = b""
        while len(data) < int(size[:-1]):
            data += self.link.recv(1 << 20)
        return json.loads(data)

    def send(self, method, **params):
        self.next += 1
        body = json.dumps([0, self.next, method, params]).encode()
        self.link.sendall(str(len(body)).encode() + b":" + body)
        while True:
            m = self._read()
            if m[0] == 1 and m[1] == self.next:
                if m[2]:
                    raise RuntimeError(f"{method}: {m[2]}")
                return m[3]

    def wait(self, sec):
        time.sleep(sec)

    def resize(self, w, h):
        self.send("WebDriver:SetWindowRect", width=w, height=h)
        for _ in range(3):  # until the page itself, without the toolbars, has the size
            iw, ih = self.js("[innerWidth, innerHeight]")
            r = self.send("WebDriver:GetWindowRect")
            if (iw, ih) == (w, h):
                break
            self.send("WebDriver:SetWindowRect", width=r["width"] + w - iw, height=r["height"] + h - ih)
            self.wait(0.3)

    def go(self, address):
        # Firefox has no way to add a script beforehand, so its copy of the page carries it.
        page = pathlib.Path(address_path(address))
        text = page.read_text(encoding="utf-8")
        if LISTEN not in text:
            page.write_text(text.replace("<head>", "<head><script>" + LISTEN + "</script>", 1), encoding="utf-8")
        self.send("WebDriver:Navigate", url=address)

    def js(self, code):
        return self.send("WebDriver:ExecuteAsyncScript", args=[], newSandbox=False, sandbox=None, script=
                         f"const done = arguments[arguments.length - 1]; Promise.resolve({code.strip().rstrip(';')}).then(done, (e) => done('error ' + e));")["value"]

    def _act(self, kind, name, *steps):
        extra = {"parameters": {"pointerType": "mouse"}} if kind == "pointer" else {}
        self.send("WebDriver:PerformActions", actions=[{"type": kind, "id": name, "actions": list(steps), **extra}])

    def click(self, x, y):
        self._act("pointer", "mouse", {"type": "pointerMove", "x": round(x * K), "y": round(y * K), "duration": 0},
                  {"type": "pause", "duration": 120}, {"type": "pointerDown", "button": 0},
                  {"type": "pause", "duration": 120}, {"type": "pointerUp", "button": 0}, {"type": "pause", "duration": 120})

    def key(self, name, code):
        key = {"Escape": "\ue00c"}[name]
        self._act("key", "keys", {"type": "keyDown", "value": key}, {"type": "pause", "duration": 100}, {"type": "keyUp", "value": key})

    def tab(self):
        return self.send("WebDriver:GetWindowHandle")["value"]

    def new_tab(self):
        self.show(self.send("WebDriver:NewWindow", type="tab", focus=True)["handle"])

    def show(self, tab):
        self.send("WebDriver:SwitchToWindow", handle=tab, focus=True)
        self.wait(1.5)

    def picture(self, name):
        if PICTURES:
            data = self.send("WebDriver:TakeScreenshot", full=False)["value"]
            (PICTURES / f"{PART}-{name}.png").write_bytes(base64.b64decode(data))

    def stop(self):
        try:
            self.send("Marionette:Quit", flags=["eForceQuit"])
        except (OSError, RuntimeError, ValueError):
            pass
        finish(self.proc)

    def trouble(self, address):
        asked = self.js("performance.getEntriesByType('resource').map((e) => e.name.slice(0, 90))")
        return self.js("window.troubles"), [a for a in asked if not a.startswith(("data:", "blob:"))]


def address_path(address):
    from urllib.parse import unquote, urlparse
    return unquote(urlparse(address).path)


# Listens to what the game sends to the speakers.
LISTEN = """
(() => {
  window.troubles = [];
  for (const kind of ['error', 'warn']) {
    const plain = console[kind];
    console[kind] = (...what) => { window.troubles.push(what.map(String).join(' ')); plain.apply(console, what); };
  }
  addEventListener('error', (e) => window.troubles.push(String(e.message)));
  addEventListener('unhandledrejection', (e) => window.troubles.push(String(e.reason)));
  const plain = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (to, ...rest) {
    if (to instanceof AudioDestinationNode && !(this instanceof AnalyserNode)) {
      const ear = this.context.createAnalyser();
      ear.fftSize = 8192;
      (window.ears = window.ears || []).push(ear);
      plain.call(this, ear);
    }
    return plain.call(this, to, ...rest);
  };
  window.loudness = () => Math.max(0, ...(window.ears || []).map((ear) => {
    const d = new Float32Array(ear.fftSize);
    ear.getFloatTimeDomainData(d);
    return Math.sqrt(d.reduce((s, v) => s + v * v, 0) / d.length);
  }));
})();
"""
# The saved files, straight from the browser's storage.
SAVED = """
new Promise((done) => {
  const open = indexedDB.open('/userfs');
  open.onerror = () => done({});
  open.onsuccess = () => {
    const db = open.result;
    if (!db.objectStoreNames.contains('FILE_DATA')) { db.close(); return done({}); }
    const out = {};
    const walk = db.transaction('FILE_DATA').objectStore('FILE_DATA').openCursor();
    walk.onsuccess = () => {
      const c = walk.result;
      if (!c) { db.close(); return done(out); }
      if (c.value.contents && String(c.key).endsWith('.json')) {
        out[String(c.key).split('/').pop()] = JSON.parse(new TextDecoder().decode(c.value.contents));
      }
      c.continue();
    };
  };
})
"""


def number(card):
    return [10, 15, 20][(card - 128) // 4] if card >= 128 else card % 32


SUIT = [2, 1, 0, 3, 2, 0, 3, 1, 3, 1, 0, 2]


def in_order(hand):
    """Left to right, as the screen sorts them."""
    return sorted(hand, key=lambda c: (SUIT[c - 128] if c >= 128 else c // 32) * 100 + number(c) + (50 if c >= 128 else 0))


def load(b, address):
    b.go(address)
    until = time.time() + 40
    while time.time() < until:
        b.wait(0.4)
        if b.js("document.readyState === 'complete' && !document.getElementById('status')"):
            b.wait(4.5)
            return True
        notice = b.js("(document.getElementById('notice') || {}).textContent || ''")
        if notice:
            print("the page says:", notice)
            return False
    return False


def play(b, turns):
    mid = W / K / 2
    actions = 0
    for _ in range(turns):
        v = b.js(SAVED).get("voyage.json")
        if not v:
            return actions
        hand = in_order(v["hand"])
        if v["phase"] == 0:
            pick = [max(range(len(hand)), key=lambda i: number(hand[i]))] if hand else []
        else:
            need = [10, 15, 20][v["order"][int(v["tide"])] // 4] - v["shield"]
            pick, have = [], 0
            for i in sorted(range(len(hand)), key=lambda i: number(hand[i])):
                if have < need:
                    pick.append(i)
                    have += number(hand[i])
            if have < need:
                pick = []
        if pick:
            for i in pick:
                b.click(mid + (i - (len(hand) - 1) / 2) * 178, 890)
            b.click(mid + 120, 1054)
        else:  # a joker, which asks first
            b.click(mid - 605, 1054)
            b.click(mid - 605, 1054)
        if actions == 0:
            b.wait(0.6)
            b.picture("attack")
        for _ in range(30):
            b.wait(0.5)
            now = b.js(SAVED).get("voyage.json")
            if now != v:
                break
        ok(now != v, f"action {actions + 1} changed the saved voyage (hand {hand}, picked {pick})")
        actions += 1
        b.wait(5.5)
    return actions


def two_tabs(b, address, before):
    """Only the newest tab plays. (Chrome and Edge: windows_reopen.sh chrome tabs)"""
    aside = "(document.getElementById('here') || {}).hidden === false"
    first = b.tab()
    b.new_tab()
    ok(load(b, address), "it opens in a second tab")
    second = b.tab()
    b.show(first)
    ok(b.js(aside), "the first tab steps aside")
    b.picture("aside")
    b.show(second)
    ok(not b.js(aside) and b.js(SAVED).get("voyage.json") == before, "the second tab has the game")
    b.show(first)
    b.js("document.getElementById('here').click()")
    b.wait(9)
    ok(not b.js(aside) and b.js("!document.getElementById('status')"), "the first tab takes the game back")
    ok(b.js(SAVED).get("voyage.json") == before, "with nothing lost")
    b.show(second)
    ok(b.js(aside), "and the second steps aside")
    b.show(first)


def run(b, address):
    t = time.time()
    ok(load(b, address), "the page opens from disk")
    print(f"  {PART}: opened in {time.time() - t - 4.5:.1f} s")
    b.picture("menu")
    mid = W / K / 2
    b.click(438, 674)  # New game
    b.wait(1.2)
    loud = 0
    for _ in range(8):
        b.wait(0.2)
        loud = max(loud, b.js("loudness()"))
    ok(loud > 0.001, f"music plays after the first click ({loud:.4f})")
    b.picture("levels")
    wanted = PART.endswith("play")
    if wanted:
        b.click(mid, 386)  # Random challenge: on
        b.wait(0.5)
    b.click(mid, 542)  # Easy
    if wanted:
        b.wait(1.5)
        b.picture("challenge")
        ok("voyage.json" not in b.js(SAVED), "the challenge is shown before the game begins")
        b.click(mid, 676)  # Start
    b.wait(7)
    b.picture("table")
    v = b.js(SAVED).get("voyage.json", {})
    ok(v.get("difficulty") == 0, "an easy voyage began and is saved")
    ok(("challenge" in v) == wanted, "it has a challenge only if the player asked for one")
    done = play(b, 2 if PART.startswith("chrome") else 1)
    ok(done >= 1, "turns can be played with the mouse")
    print(f"  {PART}: music at {loud:.3f}, {done} actions played")
    if PART.endswith("play"):
        b.resize(310, 450)
        b.wait(2)
        b.picture("narrow")
        b.resize(W, H)
        b.wait(1.5)
        b.picture("later")
    elif PART.endswith("tabs"):
        two_tabs(b, address, b.js(SAVED).get("voyage.json"))
    else:
        before = b.js(SAVED).get("voyage.json")
        b.key("Escape", 27)
        b.wait(0.8)
        b.picture("paused")
        errors, outside = b.trouble(address)
        ok(not errors, "no errors: " + " | ".join(dict.fromkeys(errors))[:1500])
        ok(load(b, address), "it opens again")
        b.picture("again")
        ok(b.js(SAVED).get("voyage.json") == before and before is not None, "the voyage is still there")
        b.click(438, 558)  # Continue
        b.wait(4)
        b.picture("continued")
        ok(b.js(SAVED).get("voyage.json") == before, "and continuing changes nothing")
    errors, outside = b.trouble(address)
    ok(not outside, f"it asks for nothing outside the page: {outside}")
    ok(not errors, "no errors: " + " | ".join(dict.fromkeys(errors))[:1500])


def main():
    if not PART:
        kids = [subprocess.Popen([sys.executable, __file__, *sys.argv[1:], p]) for p in PARTS]
        sys.exit(max([k.wait() for k in kids]))
    # In memory, because browsers write a profile in hundreds of small safe steps, slow
    # on a busy disk. Not in /tmp: Firefox as a snap only sees names like this one.
    memory = pathlib.Path("/dev/shm")
    place = memory if os.access(memory, os.W_OK) else ROOT / "build"
    with tempfile.TemporaryDirectory(prefix="snap.firefox.tides-", dir=place, ignore_cleanup_errors=True) as tmp:
        alone = pathlib.Path(tmp) / "a folder with spaces"
        alone.mkdir()
        shutil.copy(ROOT / "build/pc/index.html", alone)
        b = (Firefox if PART.startswith("firefox") else Chrome)(pathlib.Path(tmp) / "profile")
        try:
            run(b, (alone / "index.html").as_uri())
        finally:
            b.stop()
    print(f"{PART}: {checks} checks, {failures} failures")
    sys.exit(1 if failures or checks < 8 else 0)


main()
