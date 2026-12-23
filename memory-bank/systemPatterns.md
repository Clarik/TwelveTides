# System patterns

- `engine/` is rules only and never touches a screen. `game.gd` holds one voyage; `beasts.gd` holds every balance number; `cards.gd` explains card numbers; `bot.gd` is the simulator's player.
- A card is an int: number card = `suit * 32 + number` (0 clubs, 1 diamonds, 2 spades, 3 hearts), tamed beast = `128 + beast id`. The top of the deck is the last item.
- `Game.preview(cards)` works out a move and `Game.play(cards)` applies that same result, so the screen can never promise something different.
- Same seed + same actions = same game. All randomness goes through `game.rng`.
- Saves store the 64-bit random state as text, because JSON numbers lose digits.
- Scripts load each other with `preload`, not `class_name`, so tests run without an editor import first.
- `ui/table.gd` turns taps into engine actions, saves, then plays `game.events` back in order as animation (`_ev_*`). It never works out rules itself.
- `ui/main.gd` owns the menu, all pop-up panels and moving between screens. `Store` (data/store.gd) and `Sound` (audio/sound.gd) are autoloads.
- Colours only in `ui/palette.gd`, button and text styles only in `ui/theme.gd`. Beasts are drawn in `ui/beast_art.gd`, suits and the joker in `ui/suit_icon.gd`. Suits are black and red on cards (`SUIT`), pale and red on the night sky (`SUIT_LIGHT`); `ACCENT` is only for effects and beast markings.
- `ui/layout.gd` holds the sizes: 720 x 1280 for tall screens, 1280 x 1120 for wide windows, both growing with the screen. From 1100 wide the hand is one row of eight. The table lays itself out again when the window changes, after any running animation.
- The PC page: `tool/web_shell.html` is the page, `tool/pack_web.py` puts the engine, game files and sound helpers inside it, and the page answers the engine's own requests for them. A page opened from disk can't fetch files beside it, load blob worklets or use service workers.
- Godot's 2D edge smoothing does nothing in the Compatibility renderer. The PC page draws up to 2x the pixels instead, and stops doing so if it runs under 40 frames a second.
- Every duration goes through `_d()` so "Fast animations" works everywhere.
