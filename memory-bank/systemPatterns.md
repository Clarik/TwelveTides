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
- Layout is 720 wide and grows with the screen. Every duration goes through `_d()` so "Fast animations" works everywhere.
