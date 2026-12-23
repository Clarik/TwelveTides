# Active context

Last update: 2026-12-23, morning.

## Now

Version 1.1.0 (code 2) is built: `build/twelve-tides.apk` (not in git; rebuild with `tool/build_apk.sh`).

1.1.0 replaced the four invented symbols of 1.0.0 (Harpoon, Lamp, Anchor, Bell, and beacon charges) with a normal deck: suits, A, J, Q, K and jokers. The rules did not change. Voyages saved by 1.0.0 still open (`from_dict` reads save version 2).

## Next steps

1. Wait for the user's feedback from the phone: touch feel, sound, vibration, notch and speed can only be judged there.

## Decisions

- Rules of play are the official solo rules. Never add or change one.
- Played cards sit in `in_play` until the beast is beaten, so hearts can't return them.
- A beaten beast goes to the deck top on exact damage, else to the discard pile.
- Art and music are original. The choir beast was redrawn because its masks looked like a famous horror mask.
- The Joker button needs a second tap within 3 seconds, so a slip can't waste one.
- Turns are saved before the animation plays, so closing the app never loses or repeats a move.
- For every new APK, raise `version/code` in `export_presets.cfg`, or Android may refuse the update.
