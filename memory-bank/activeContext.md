# Active context

Last update: 2026-12-24.

## Now

Version 1.3.0 (code 4) is built, for phones `build/twelve-tides.apk` and for computers `build/pc/index.html` (not in git; rebuild with `tool/build_apk.sh` and `tool/build_web.sh`).

1.3.0 answers "make the game better in terms of UI and gameplay, makes no mistakes" and "I want the animation more beautiful and smooth". The rules did not change; the engine was checked again against the publisher's PDF. New:

- The bars show what the chosen cards would leave. A warning comes before a move that is certain to end the voyage. "Pick for me" covers a strike as cheaply as possible.
- A tap anywhere hurries an animation. On a PC: 1 to 8, Enter or Space, J, S, Esc.
- Sort by suit or number, twelve pips for the voyage, a face-up discard pile, both piles can be looked through, records per level.
- Scenery and beasts lit by shaders, cards and view on springs, new effects, water rising and draining between screens.
- Fixed: face cards on the table (since 1.2.0 and before) lost their picture and suit to the wrong spot.

Earlier: 1.2.0 added the PC page and the wide layout. 1.1.0 replaced the invented symbols of 1.0.0 with a normal deck. Voyages saved by 1.0.0 still open (`from_dict` reads save version 2).

## Next steps

1. Wait for the user's feedback from the phone: touch feel, sound, vibration, notch and speed can only be judged there. If a phone stays under about 45 frames a second for 3 seconds, `main.gd` switches to drawing fewer pixels; that has only been tested by calling it.

## Decisions

- Rules of play are the official solo rules. Never add or change one.
- Played cards sit in `in_play` until the beast is beaten, so hearts can't return them.
- A beaten beast goes to the deck top on exact damage, else to the discard pile.
- Art and music are original. The choir beast was redrawn because its masks looked like a famous horror mask.
- The Joker button needs a second tap within 3 seconds, so a slip can't waste one.
- Turns are saved before the animation plays, so closing the app never loses or repeats a move.
- Players may look through the discard pile (the designer's ruling of 2025-11-10, quoted by RulesPal; an older rules PDF said only the top card). What is left in the deck follows from what is in sight, so showing it, never its order, gives nothing away.
- The helpers in `engine/advice.gd` only do sums a player could do on paper. They are aids, never rules.
- For every new APK, raise `version/code` in `export_presets.cfg`, or Android may refuse the update.
