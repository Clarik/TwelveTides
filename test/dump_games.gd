extends SceneTree
## Plays random games and writes every state and action down, for referee.py.
## godot --headless --path . -s test/dump_games.gd -- first count file

const Game := preload("res://engine/game.gd")
const Bot := preload("res://engine/bot.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out := FileAccess.open(a[2], FileAccess.WRITE)
	var dice := RandomNumberGenerator.new()
	for s in range(a[0].to_int(), a[0].to_int() + a[1].to_int()):
		dice.seed = s
		var g := Game.new()
		g.start(s, s % 3)
		out.store_line(JSON.stringify({"game": s, "state": _state(g)}))
		while not g.is_over():
			# Every third game is played well, so that queens and kings are met too.
			if s % 3 == 0 or dice.randf() < 0.6:
				Bot.step(g)
			else:
				Bot.random_step(g, dice)
			var did: Dictionary = g.events[0]
			out.store_line(JSON.stringify({"do": did.kind, "cards": did.cards, "state": _state(g)}))
	out.close()
	quit()


func _state(g: Game) -> Dictionary:
	var d := g.to_dict()
	d.erase("rng_seed")
	d.erase("rng_state")
	return d
