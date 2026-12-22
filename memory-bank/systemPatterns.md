# System patterns

- `engine/` is rules only and never touches a screen. `game.gd` holds one voyage; `beasts.gd` holds every balance number; `cards.gd` explains card numbers; `bot.gd` is the simulator's player.
- A card is an int: crew = `craft * 32 + number`, tamed beast = `128 + beast id`. The top of the deck is the last item.
- `Game.preview(cards)` works out a move and `Game.play(cards)` applies that same result, so the screen can never promise something different.
- Same seed + same actions = same game. All randomness goes through `game.rng`.
- Saves store the 64-bit random state as text, because JSON numbers lose digits.
- Scripts load each other with `preload`, not `class_name`, so tests run without an editor import first.
