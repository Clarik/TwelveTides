# Active context

Last update: 2026-12-23, morning.

## Now

All screens work and are tested. Building the APK with `tool/build_apk.sh`.

## Next steps

1. Build and check the APK, commit, tell the user where it is and how to install it.
2. Wait for the user's feedback from the phone: touch feel, sound, vibration, notch and speed can only be judged there.

## Decisions

- Rules of play are the official solo rules. Never add or change one.
- Played cards sit in `in_play` until the beast is beaten, so a Bell can't return them.
- A beaten beast goes to the deck top on exact damage, else to the discard pile.
- Art and music are original. The choir beast was redrawn because its masks looked like a famous horror mask.
- The beacon button needs a second tap within 3 seconds, so a slip can't waste a charge.
- Turns are saved before the animation plays, so closing the app never loses or repeats a move.
