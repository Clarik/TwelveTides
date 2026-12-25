# Active context

Last update: 2026-12-25.

## Now

Version 1.5.0 (code 8) is built, for phones `build/twelve-tides.apk` and for computers `build/pc/index.html` (not in git; rebuild with `tool/build_apk.sh` and `tool/build_web.sh`).

1.3.0 answers "make the game better in terms of UI and gameplay, makes no mistakes" and "I want the animation more beautiful and smooth". The rules did not change; the engine was checked again against the publisher's PDF. New:

- The bars show what the chosen cards would leave. A warning comes before a move that is certain to end the voyage. "Pick for me" covers a strike as cheaply as possible.
- A tap anywhere hurries an animation. On a PC: 1 to 8, Enter or Space, J, S, Esc.
- Sort by suit or number, twelve pips for the voyage, a face-up discard pile, both piles can be looked through, records per level.
- Scenery and beasts lit by shaders, cards and view on springs, new effects, water rising and draining between screens.
- Fixed: face cards on the table (since 1.2.0 and before) lost their picture and suit to the wrong spot.

1.3.1 answers "please add continue and play new, so if I close I can continue my saves". Continuing already worked, but the button was hidden until there was a save, so the user couldn't know. Now Continue is always on the menu (greyed out as "no saved game"), and the screens say "game" and "New game" instead of "voyage" (the code still says voyage). There is one saved game; a new one replaces it, and the New game panel says so.

1.4.0 answers "I can't distinguish between attack phase and defense phase, somehow I use my good card to defense". Attacking is gold with swords, defending is red with a shield: a flag above the hand that counts damage or what is covered, a tray under the hand, the strike box, the main button, and a banner at each change. While defending the suits fade (only numbers count) and chosen cards turn red with a shield. `_paint_phase()` in `table.gd` sets all of it.

The user also thought the shuffle was unfair (a hand all hearts, then all spades). It was measured: a million deals and 400 fresh launches match the exact odds, and 64 hands from the finished page in Chrome and Edge had at most 5 of a suit. Nothing was changed; `test_engine.gd` part `shuffle` now guards it. Spreading suits on purpose would change the odds of the real game, so only do that if the user says yes to it.

1.4.1 answers "please check if there's an edge case in this game, the rules are still the same". The rules were compared with the publisher's PDF again and with a second set of rules written on its own (`test/referee.py`); they are unchanged. Found and fixed:

- With no cards to play or defend with and an empty deck, a joker can't help, but the game went on waiting for it. It now ends at once.
- The joker question always promised 8 cards. It now says how many are left, and that an empty deck ends the game. A quick double tap no longer answers it.
- Defending with every card in hand ended the game without a warning.
- A failed save was reported as saved. The game now says "Saving isn't working" once, and keeps the game in memory until it is closed.
- A damaged save could be loaded with missing or double cards. `Game._sound()` refuses it.
- Two browser tabs undid each other's saves. Only the newest tab plays; the older one offers "Play here".
- Two taps within one frame on Continue or a level opened two tables and dealt the cards twice.
- Ctrl, Alt and Windows key shortcuts played the game (Ctrl+S sorted the hand).
- Changing screens within 1.2 seconds left the game without music.
- The music fade could crash the engine's sound thread (only seen in tests at thousands of frames a second).

1.5.0 answers "making a challenge to make each game different", then "if the user want to add random challenges, but makes the challenge is shown to the user and user can know which challenge they got". One of 15 goals per game, only if the player switches on "Random challenge" (New game panel or the Challenges list; off at first). It is shown before the game begins, stays in a bar above the beast's name, and is told again when done or missed, on pause and at the end. No rule looks at it. The user also asked to "make it and test faster": while working, run only what a change touches (`only=` in `test_ui.gd`, `part=` in `test_engine.gd`), then all of `test/run.sh` (about 40 s) before each commit.

Offered and not answered, so don't add them without a yes:

- A "Balanced hands" setting (2026-12-23), or dealing again when the first hand has no diamonds. The designers suggest the second one for more players; for solo it is a house rule and not in the rulebook.
- Pass-around multiplayer for 2 to 4 players by the official rules (hands of 7, 6, 5; 0, 1, 2 jokers in the deck; yielding). `index.html` alone is enough for that. Playing over Wi-Fi needs one device as host.
- A daily deal, the same shuffle for everyone on a date.

The user opened the page through VS Code's Live Preview (`127.0.0.1:3000`), which reloads it whenever a file is made or deleted in the workspace. That is not a fault in the game: opened as a file it never reloaded.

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
