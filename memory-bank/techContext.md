# Tech context

- WSL2, 20 cores. Godot **4.8 stable**, standard build (GDScript), at `~/.local/share/godot-dist/4.8-stable/`, linked as `~/.local/bin/godot`. Downloads were checked against the official SHA-512 list.
- Android export templates: `~/.local/share/godot/export_templates/4.8.stable/` (Android and web without threads only; the other platforms were not unpacked).
- Android SDK `~/Android/Sdk` (platform 36, build-tools 36.1.0), Java 21.
- No emulator and no phone attached.

## Commands (from the project folder)

| Command | Does |
|---|---|
| `test/run.sh` | Every test, in parallel: the rules, `referee` (random games replayed by a second rule set in Python), the screens at five sizes, motion, and three monkeys |
| `godot --headless --audio-driver Dummy --fixed-fps 20 --path . -s test/test_monkey.gd -- seed=9` | One monkey: 2,500 random taps, keys, window shapes and menu visits, comparing game, save and screen. Try new seeds after changing `ui/`. New games use the clock, so a seed doesn't repeat exactly |
| `tool/simulate.sh 3000` | Bot win rates for all three difficulties |
| `tool/build_apk.sh` | Builds, signs and checks `build/twelve-tides.apk` |
| `tool/build_web.sh` | Builds `build/pc/index.html`, about 18 MB |
| `python3 test/test_web.py shots` | Plays that page from disk in Chromium and Firefox at once, about 2 minutes. Not part of `run.sh`. Needs `CHROME=/path`: the Playwright Chromium in `~/.cache` disappeared on 2026-12-23 |
| `test/windows_browser.sh chrome edge` | Plays the page in the real Windows browsers, hidden, and times every frame; about 35 seconds each. Prints the folder with its pictures (in the Windows Temp folder; delete it afterwards) |
| `test/windows_reopen.sh chrome close` | Starts a game in the real Windows browser, closes all of it (`close` or `kill`), opens it again and continues. `chrome` or `edge`, about 25 seconds; prints a Temp folder to delete |
| `test/windows_reopen.sh chrome tabs` | The page open in two tabs of the real browser: only the newest plays, and no save is lost. `test_web.py` does the same in Firefox |
| `tool/make_audio.sh` | Rebuilds the music and effects |
| `godot --path . --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s tool/shots.gd -- size=720x1600 only=menu` | Pictures of every screen in `shots/` (parts: menu, look, beasts, play, strike, draw, joker, end). Drawing is done in software: run at most three at once |
| `godot --headless --path . -s tool/sheet.gd -- out.png 900 a.png b.png` | Puts pictures side by side |
| `godot --headless --path . -s tool/make_noise.gd` | Rebuilds `assets/noise.png` |

## Good to know

- Signing key: `~/.config/twelve-tides/` (outside git). Updates only install over an app signed with the same key.
- After adding an image, font or sound: `godot --headless --path . --import`.
- UI tests run in a SubViewport because a headless window has no size, with `--fixed-fps` so animations don't take real time.
- "resources still in use at exit" after a test is a cut-off animation, not a failure.
