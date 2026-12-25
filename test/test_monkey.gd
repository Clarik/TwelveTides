extends SceneTree
## A monkey at the game: taps, keys, new window shapes and visits to every menu, at
## random and at the worst moments. Whatever it does, the game must stay sound: no
## card lost, the save equal to the game, the screen equal to both, never stuck.
## godot --headless --fixed-fps 20 --path . -s test/test_monkey.gd -- seed=1

const Game := preload("res://engine/game.gd")
const Cards := preload("res://engine/cards.gd")
const Bot := preload("res://engine/bot.gd")
const Layout := preload("res://ui/layout.gd")
const Challenge := preload("res://engine/challenge.gd")
const SHAPES: Array[Vector2i] = [Vector2i(720, 1280), Vector2i(1080, 2400), Vector2i(1366, 650), Vector2i(1920, 950), Vector2i(800, 1280), Vector2i(500, 480), Vector2i(2560, 700)]
const KEYS: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_KP_1, KEY_ENTER, KEY_SPACE, KEY_J, KEY_S, KEY_ESCAPE, KEY_F5]

var dice := RandomNumberGenerator.new()
var screen: SubViewport
var main: Control
var store: Node
var checks := 0
var failures := 0
var done: Array[String] = []   # the last things it did
var met := {}
var late: Array[Dictionary] = []   # games close to being won, or with a deck running dry


func _initialize() -> void:
	dice.seed = 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			dice.seed = a.substr(5).to_int()
	seed(dice.seed)   # the game's own deals too
	screen = SubViewport.new()
	screen.size = SHAPES[0]
	root.add_child(screen)
	await process_frame
	for script in ["main", "table"]:
		if not (load("res://ui/%s.gd" % script) as GDScript).can_instantiate():
			print("FAIL ui/%s.gd doesn't compile" % script)
			quit(1)
			return
	_play_ahead()
	store = root.get_node("Store")
	store.folder = "user://monkey-%d/" % dice.seed
	DirAccess.make_dir_recursive_absolute(store.folder)
	store.clear_run()
	store.challenges = true   # it may well switch them off
	main = load("res://ui/main.tscn").instantiate()
	screen.add_child(main)
	await frames(30)
	var until := Time.get_ticks_msec() + 25000
	var steps := 0
	while steps < 2500 and Time.get_ticks_msec() < until:
		steps += 1
		await act()
		sound_now()
		if steps % 12 == 0:
			await rest()
	await rest()
	for what: String in ["game", "defend", "panel", "over", "resized while busy", "left while busy", "reopened", "won", "low deck", "challenge"]:
		ok(met.has(what), "the monkey never met: %s" % what)
	for p in root.get_node("Sound").get_children():
		p.stop()
	main.queue_free()
	await frames(5)
	print("monkey %d: %d steps, %d checks, %d failures" % [dice.seed, steps, checks, failures])
	quit(1 if failures > 0 else 0)


## Random taps don't win games, so the computer player gets a few that far.
func _play_ahead() -> void:
	var wins := 0
	var dry := 0
	for i in 400:
		if wins >= 4 and dry >= 6:
			break
		var g := Game.new()
		g.start(dice.randi(), i % 3)
		if i % 4 > 0:
			g.challenge = Challenge.make(Challenge.pick(i % 3, [], dice.randi()), i % 3)
		var before: Array[Dictionary] = []
		while not g.is_over():
			before.append(g.to_dict())
			if g.deck.size() < 4 and dry < 6 and dice.randf() < 0.2:
				dry += 1
				late.append(before.back())
			if not Bot.step(g):
				break
		if g.phase == Game.Phase.WON and wins < 4:
			wins += 1
			late.append_array(before.slice(-3))


## What the computer player would do now: the cards to choose, or none for a joker.
func _good_move(g: Game) -> Array[int]:
	var ahead := Game.new()
	ahead.from_dict(g.to_dict())
	Bot.step(ahead)
	if ahead.jokers < g.jokers:
		return []
	return g.hand.filter(func(c: int) -> bool: return not ahead.hand.has(c))


func ok(good: bool, what: String) -> void:
	checks += 1
	if not good:
		failures += 1
		if failures < 12:
			print("FAIL ", what, "\n     after: ", ", ".join(done.slice(-9)))


func frames(n: int) -> void:
	for i in n:
		await process_frame


func say(what: String) -> void:
	done.append(what)
	if done.size() > 40:
		done = done.slice(-20)


func tap(at: Vector2) -> void:
	if not Rect2(Vector2.ZERO, screen.size).has_point(at):
		return   # where something was before the window changed
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		screen.push_input(e, true)
		if dice.randf() < 0.6:
			await process_frame


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = down
		screen.push_input(e, true)


func buttons() -> Array[Button]:
	var out: Array[Button] = []
	for b: Button in main.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled:
			out.append(b)
	return out


func act() -> void:
	var roll := dice.randf()
	var table: Control = main.table
	if roll < 0.30 and table and not table.views.is_empty():
		var v: Control = table.views.values()[dice.randi() % table.views.size()]
		say("card")
		await tap(v.get_global_rect().get_center())
	elif roll < 0.50 and table:
		say("main button")
		await tap(table.act.get_global_rect().get_center())
	elif roll < 0.64:
		var all := buttons()
		if not all.is_empty():
			var b := all[dice.randi() % all.size()]
			say("button " + b.text)
			await tap(b.get_global_rect().get_center())
	elif roll < 0.72:
		var code := KEYS[dice.randi() % KEYS.size()]
		say("key " + OS.get_keycode_string(code))
		key(code)
	elif roll < 0.80:
		var at := Vector2(dice.randf() * main.size.x, dice.randf() * main.size.y)
		say("anywhere")
		await tap(at)
	elif roll < 0.83:
		var shape := SHAPES[dice.randi() % SHAPES.size()]
		say("shape %s" % shape)
		screen.size = Layout.laid_out(shape)
		if table and table.busy:
			met["resized while busy"] = true
	elif roll < 0.84:
		say("back")
		if main.table or not main.panels.is_empty():
			main._step_back()
	elif roll < 0.85:
		say("closed and opened")
		main.queue_free()
		await frames(2)
		main = load("res://ui/main.tscn").instantiate()
		screen.add_child(main)
		met["reopened"] = true
	elif roll < 0.86 and not main._changing():
		# Near the end of a game, where the rare things are
		say("skipped ahead")
		var g := Game.new()
		g.from_dict(late[dice.randi() % late.size()])
		store.save_run(g)
		main._open_table(store.load_run(), false)
	elif roll < 0.90 and table and table.g and not table.busy and not table.g.is_over() and main.panels.is_empty() and not main._changing():
		say("good move")
		var pick := _good_move(table.g)
		for c: int in table.chosen.duplicate() + pick:
			if table.views.has(c):
				table._on_card(c)
		table.act.pressed.emit()
	elif roll < 0.91 and table and table.busy and main.panels.is_empty() and not main._changing():
		say("left in the middle")
		met["left while busy"] = true
		main._pause()
		await frames(dice.randi() % 8)
		if dice.randf() < 0.7:
			main._to_menu()
	elif roll < 0.94:
		say("wait")
		await frames(dice.randi() % 30)
	await frames(dice.randi() % 4)


## True at any moment, even in the middle of an animation.
func sound_now() -> void:
	ok(main.panels.size() <= 4, "panels don't pile up (%d)" % main.panels.size())
	if main.table == null or main.table.g == null:
		return
	met["game"] = true
	var g: Game = main.table.g
	ok(g.is_over() or Game._sound(JSON.parse_string(JSON.stringify(g.to_dict()))), "the game adds up")
	if g.deck.size() < 8:
		met["low deck"] = true
	if g.phase == Game.Phase.WON:
		met["won"] = true
	if main._changing():
		return
	var saved: Game = store.load_run()
	if g.is_over():
		ok(saved == null, "a finished game isn't kept")
	else:
		ok(saved != null and JSON.stringify(saved.to_dict()) == JSON.stringify(g.to_dict()), "the save is the game")


## Once everything has come to rest, the screen must show the game as it is.
func rest() -> void:
	for i in 1200:
		if not main._changing() and not main.veil.visible and (main.table == null or not main.table.busy):
			break
		await process_frame
	ok(not main._changing() and (main.table == null or not main.table.busy), "never stuck")
	await frames(45)
	ok(is_equal_approx(Engine.time_scale, 1.0) or (main.table and main.table.busy), "normal speed again")
	if not main.panels.is_empty():
		met["panel"] = true
	var t: Control = main.table
	if t == null or t.busy or main._changing():
		return
	var g: Game = t.g
	if g.is_over():
		met["over"] = true
		ok(not main.panels.is_empty(), "a finished game shows its end")
		return
	var defend := g.phase == Game.Phase.STRIKE
	if defend:
		met["defend"] = true
	ok(t.flag.defending == defend and is_equal_approx(t.shelf.heat, float(defend)), "the right phase is shown")
	ok(t.views.size() == g.hand.size() and g.hand.all(func(c: int) -> bool: return t.views.has(c)), "the hand is on the screen")
	var goal: Challenge = g.challenge
	ok(t.goal_bar.visible == (goal != null) and (goal == null or (t.goal_bar.title == goal.name() and t.goal_bar.count == goal.count_text() and t.goal_bar.state == goal.state)), "the bar shows the challenge")
	if goal:
		met["challenge"] = true
	ok(t.chosen.all(func(c: int) -> bool: return g.hand.has(c)), "only cards in hand are chosen")
	ok(t.piles.deck == g.deck.size() and t.piles.discard == g.discard.size() and t.piles.played.size() == g.in_play.size(), "the piles are counted right")
	ok(roundi(t.meter.health) == g.health and t.meter.strike == g.strike_now(), "the bars are right")
	var stray: Array = t.cards_layer.get_children().filter(func(v: Control) -> bool: return not t.views.values().has(v))
	ok(stray.is_empty(), "no stray cards: %s" % ", ".join(stray.map(func(v: Control) -> String: return "%s at %s, size %.2f, %s" % [Cards.label(v.card), v.position.round(), v.scale.y, "gliding" if v._gliding else ("flying" if v._tw and v._tw.is_running() else "left lying")])))
	var place := Rect2(Vector2.ZERO, main.size).grow(2)
	for c: int in t.views:
		var v: Control = t.views[c]
		ok(place.encloses(Rect2(v.position, v.size)) and v.position.is_finite(), "%s is on the screen: %s in %s" % [Cards.label(c), Rect2(v.position, v.size), main.size])
	ok(t.world.position.is_finite() and t.beast.position.is_finite(), "nothing flew away")
	# There is always a way on
	var can: bool = not t.act.disabled or t.joker.visible and not t.joker.disabled
	if not can and not g.hand.is_empty():
		can = not g.legal_plays().is_empty() if not defend else g.total_of(g.hand) >= g.strike_now()
	ok(can, "there is something to do")
