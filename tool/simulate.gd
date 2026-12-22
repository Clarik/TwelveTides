extends SceneTree
## Plays many bot games and prints the win rate.
## godot --headless --path . -s tool/simulate.gd -- games=1000 seed=1 level=1 pair=10
## Several copies can run at once with different seeds; see tool/simulate.sh.

const Game := preload("res://engine/game.gd")
const Bot := preload("res://engine/bot.gd")
const Beasts := preload("res://engine/beasts.gd")


func _init() -> void:
	var opt := {"games": 500, "seed": 1, "level": 1, "pair": Beasts.PAIR_LIMIT}
	var tables := {"health": Beasts.HEALTH, "strike": Beasts.STRIKE}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2 and kv[0] in ["health", "strike"]:
			# Try other numbers without editing beasts.gd: health=20,32,46
			var row: Array[int] = []
			for v in kv[1].split(","):
				row.append(v.to_int())
			tables[kv[0]] = row
		elif kv.size() == 2 and opt.has(kv[0]):
			opt[kv[0]] = kv[1].to_int()
	var wins := 0
	var stuck := 0
	var turns := 0
	var faced: Array[int] = []
	var lost_to: Array[int] = []
	faced.resize(12)
	lost_to.resize(12)
	var lost_wave: Array[int] = [0, 0, 0]
	for i: int in opt.games:
		var g := Game.new()
		g.record_events = false
		g.pair_limit = opt.pair
		g.health_table = tables.health
		g.strike_table = tables.strike
		g.start(opt.seed * 1000003 + i, opt.level)
		var steps := 0
		while not g.is_over() and steps < 3000:
			if not Bot.step(g):
				break
			steps += 1
		if not g.is_over():
			stuck += 1
		for t in g.tide + 1:
			faced[g.order[t]] += 1
		if g.phase == Game.Phase.WON:
			wins += 1
		elif g.phase == Game.Phase.LOST:
			lost_to[g.beast()] += 1
			lost_wave[Beasts.wave_of(g.beast())] += 1
		turns += g.turns_total
	print("SIM ", JSON.stringify({"level": opt.level, "games": opt.games, "wins": wins,
		"stuck": stuck, "turns": turns, "faced": faced, "lost_to": lost_to, "lost_wave": lost_wave}))
	quit()
