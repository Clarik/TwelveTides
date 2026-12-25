# System patterns

- `engine/` is rules only and never touches a screen. `game.gd` holds one voyage; `beasts.gd` holds every balance number; `cards.gd` explains card numbers; `bot.gd` is the simulator's player.
- A card is an int: number card = `suit * 32 + number` (0 clubs, 1 diamonds, 2 spades, 3 hearts), tamed beast = `128 + beast id`. The top of the deck is the last item.
- `Game.preview(cards)` works out a move and `Game.play(cards)` applies that same result, so the screen can never promise something different.
- Same seed + same actions = same game. All randomness goes through `game.rng`.
- Saves store the 64-bit random state as text, because JSON numbers lose digits.
- `Game._sound(d)` says whether a save can be true: every card exactly once, everything within bounds. `from_dict` refuses anything else. A new field in the save needs a check there.
- `Store.trouble` is true while saving fails. Every write is checked, and the last game is also kept in memory.
- **Fade a bus, never a player.** Changing an `AudioStreamPlayer`'s volume every frame can crash the sound thread of Godot 4.8 (it frees a list the mixer may still be reading). Each piece of music has a bus of its own (`MusicA`, `MusicB`) that goes into `Music`.
- **One screen change at a time.** `_dark(true)` raises the curtain at once, and everything that opens or leaves a table first asks `_changing()`.
- **One browser tab plays.** All tabs share the same files and each writes all of them, so `tool/web_shell.html` keeps the newest tab's number in localStorage and older tabs step aside.
- **A challenge only watches** (`engine/challenge.gd`). After each action `Game._tell_challenge()` shows it the events, and its news becomes one more event for the table to play back, before the next beast rises. The rules never read it. It is saved inside the game's save, and the numbers it was made with are saved too, so changing `ALL` later doesn't touch a game in progress. Its colours are blue, green and grey, never the gold and red of attacking and defending.
- Scripts load each other with `preload`, not `class_name`, so tests run without an editor import first.
- `ui/table.gd` turns taps into engine actions, saves, then plays `game.events` back in order as animation (`_ev_*`). It never works out rules itself.
- `ui/main.gd` owns the menu, all pop-up panels and moving between screens. `Store` (data/store.gd) and `Sound` (audio/sound.gd) are autoloads.
- Colours only in `ui/palette.gd`, button and text styles only in `ui/theme.gd`. Beasts are drawn in `ui/beast_art.gd`, suits and the joker in `ui/suit_icon.gd`. Suits are black and red on cards (`SUIT`), pale and red on the night sky (`SUIT_LIGHT`); `ACCENT` is only for effects, beast markings and the strike once it is weak.
- `ui/layout.gd` holds the sizes: 720 x 1280 for tall screens, 1280 x 1120 for wide windows, both growing with the screen. From 1100 wide the hand is one row of eight. The table lays itself out again when the window changes, after any running animation.
- The PC page: `tool/web_shell.html` is the page, `tool/pack_web.py` puts the engine, game files and sound helpers inside it, and the page answers the engine's own requests for them. A page opened from disk can't fetch files beside it, load blob worklets or use service workers.
- Godot's 2D edge smoothing does nothing in the Compatibility renderer. The PC page draws up to 2x the pixels instead (at most 4 million), and stops doing so if it runs under 40 frames a second.
- Every duration goes through `_d()` so "Fast animations" works everywhere.

## Motion (since 1.3.0)

- **One mover per thing.** A beast has one tween (`_move()`, a new one takes over where the last stopped), plus springs for blows and slow waves for life, all added together in `_process`. A card is either gliding after its slot on a spring (`glide`) or flying along a curve (`fly`), never both. Two tweens on one property make things jerk.
- **A blow gives speed, never a new position** (`_blow`, `beast.hit`). `test/test_motion.gd` fails if speed changes too much between two frames.
- Wait with `_wait(sec)`, not with a tween's `finished`: a tween that gets replaced never finishes, and the game would hang.
- `ui/backdrop.gd` feeds `sky`, `beam` and `sea.gdshader`; only the lighthouse is drawn by hand. The same script is used behind and in front of the beast.
- A beast is drawn into its own SubViewport, larger than shown, then lit by `beast.gdshader` (its picture has premultiplied alpha). That is what smooths its edges.
- `ui/fx.gd`: solid things in `_draw`, glowing ones on `_light`, which adds light. Ribbons are gathered and drawn as one shape.
- **Give every Control that draws a size.** With no size the engine takes it for off screen as soon as it moves a little up or left, and skips it.
- `CardView.draw_card` sets the drawing transform itself; pass it `corner`, don't set a transform around it.
- `Engine.time_scale` is the hurry. `_after()`, opening a panel and leaving the table set it back to 1.
