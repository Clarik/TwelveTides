# Progress

- [x] 1. Rules engine: the official solo rules. Every rule tested; 6,000 random games keep every card.
- [x] 2. Bot and simulator. Simple bot wins about 8% on Easy, 1% on Medium, 0.1% on Hard (2,000 games each). It is a weak player; the numbers are not tuned and must not be.
- [x] Music (menu, battle, abyss) and 16 sound effects, made by `tool/make_audio.sh`.
- [x] 3. Main menu, difficulty, table with attack animations, settings (music, effects, vibration, fast animations), how to play, results, save and resume. `test/test_ui.gd` plays whole voyages by tapping at five screen sizes, resizing the window on the way: about 8,300 checks each.
- [x] First APK (1.0.0, about 30 MB, arm64, Android 7 or newer): signed, aligned, only the VIBRATE permission. Its unpacked contents run on this machine. Not yet run on a real phone.
- [x] 1.1.0: a normal deck of cards instead of the invented symbols.
- [x] 1.2.0: `build/pc/index.html`, the whole game in one page for a PC, with a layout for wide windows. Tested from disk in Chromium, Firefox, and Windows Chrome and Edge.
- [x] 1.3.0: move preview, warnings, "Pick for me", hurrying, keyboard, sorting, piles to look through, records; new scenery, beasts, effects and motion. `test/test_motion.gd` checks every movement for jumps. In Windows Chrome no frame of three turns took over 30 ms on a quiet computer; with other heavy work running, a few took 35 to 50 ms.
- [x] 1.3.1: Continue always on the menu, plain words. Checked by closing the whole browser in the middle of an attack and opening it again (Windows Chrome and Edge, from the `wsl.localhost` address the user has). Firefox under WSL: the same page reopened and continued.
- [x] 1.4.0: attack (gold) and defend (red) can no longer be mistaken for each other. The shuffle was checked and is fair.
- [x] 1.4.1: edge cases (listed in `activeContext.md`). A second rule set agrees with the engine on every move, and random play (`test/test_monkey.gd`) finds no broken state.
- [x] 1.5.0: random challenges, 15 goals sized per level, if the player wants them. 900 games are the same move for move with and without one.
- [ ] The user has played it on their phone

Ideas not asked for, so not built: guided first fight, undo, dragging cards.
