extends SceneTree
## Plays the real screens by tapping. Run through test/run.sh, which adds
## --fixed-fps so animations take simulated time instead of real time.
## godot --headless --fixed-fps 30 --path . -s test/test_ui.gd -- size=720x1280

const Game := preload("res://engine/game.gd")
const Bot := preload("res://engine/bot.gd")
const Advice := preload("res://engine/advice.gd")
const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")
const Layout := preload("res://ui/layout.gd")
const Challenge := preload("res://engine/challenge.gd")

var checks := 0
var failures := 0
var main: Control
var store: Node
var where := ""
## Start looking for voyages here, to play different ones: skip=5000
var skip := 0
## Only this test, while working on it: only=challenges
var only := ""
## The screens run in their own viewport, because a headless window has no size.
var screen: SubViewport
var shape := Vector2i.ZERO
## What the voyages happened to show, so a check that never ran is noticed.
var seen := {}


func _initialize() -> void:
	var want := Vector2i(720, 1280)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("skip="):
			skip = a.substr(5).to_int()
		if a.begins_with("only="):
			only = a.substr(5)
		if a.begins_with("size="):
			var p := a.substr(5).split("x")
			want = Vector2i(p[0].to_int(), p[1].to_int())
	screen = SubViewport.new()
	shape = want
	screen.size = Layout.laid_out(want)
	screen.gui_embed_subwindows = true
	root.add_child(screen)
	await process_frame
	store = root.get_node("Store")
	store.folder = "user://uitest-%dx%d-%d/" % [want.x, want.y, skip]
	DirAccess.make_dir_recursive_absolute(store.folder)
	for f in ["voyage.json", "settings.json"]:
		if FileAccess.file_exists(store.folder + f):
			DirAccess.remove_absolute(store.folder + f)
	store.music = 0.7
	store.effects = 0.8
	store.fast = false
	store.last_level = 0
	store.wins = [0, 0, 0]
	store.voyages = [0, 0, 0]
	store.best = [-1, -1, -1]
	store.by_number = false
	for script in ["main", "table"]:   # don't sit waiting for a screen that can't start
		if not (load("res://ui/%s.gd" % script) as GDScript).can_instantiate():
			print("FAIL ui/%s.gd doesn't compile" % script)
			quit(1)
			return
	main = load("res://ui/main.tscn").instantiate()
	screen.add_child(main)
	main.on_phone = want.y > want.x
	await wait(1.5)
	ok(absf(main.size.x / main.size.y - float(want.x) / want.y) < 0.02, "screen shape %s for %s" % [main.size, want])
	if only != "":
		await call(only)
		main.queue_free()
		await wait(0.2)
		print("ui %dx%d, only %s: %d checks, %d failures" % [want.x, want.y, only, checks, failures])
		quit(1 if failures > 0 or checks < 20 else 0)
		return
	old_records()
	await menu_and_panels()
	await whole_voyage(find_seed(0, true), 0, true)
	await whole_voyage(find_seed(1, false), 1, false)
	await whole_voyage(find_seed(2, false), 2, false)
	await play_again()
	await warnings()
	await low_deck()
	await two_taps()
	await music()
	await challenges()
	await no_saving()
	await close_and_continue()
	where = "slow phone"
	var was := root.content_scale_mode
	for fps in [60.0, 30.0, 30.0, 60.0, 30.0, 30.0]:
		main._judge_speed(fps, 60)
	ok(root.content_scale_mode == was, "a short dip changes nothing")
	main._judge_speed(30, 60)
	ok(root.content_scale_mode == Window.CONTENT_SCALE_MODE_VIEWPORT, "three slow seconds draw fewer pixels")
	await wait(0.2)
	root.content_scale_mode = was
	where = "coverage"
	for what in ["picked", "warned strike", "warned cards", "needs joker", "keys", "hurried", "deck", "discard", "sorted", "exact", "attacking", "defending"]:
		ok(seen.has(what), "never saw: %s" % what)
	root.get_node("Sound").process_mode = Node.PROCESS_MODE_DISABLED
	for p in root.get_node("Sound").get_children():
		p.stop()
	main.queue_free()
	await wait(0.2)
	print("ui %dx%d: %d checks, %d failures" % [want.x, want.y, checks, failures])
	quit(1 if failures > 0 or checks < 500 else 0)


# --- Tools -----------------------------------------------------------------

func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		if failures < 25:
			print("FAIL ", where, ": ", what)


func wait(sec: float) -> void:
	for i in ceili(sec * 30):
		await process_frame


func key(code: Key, with := "") -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		if with != "":
			e.set(with + "_pressed", true)
		e.pressed = down
		screen.push_input(e, true)
		await process_frame


func tap(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		screen.push_input(e, true)
		await process_frame


func tap_on(c: Control) -> void:
	await tap(c.get_global_rect().get_center())


func button(text: String) -> Button:
	var from: Node = main.panels.back() if not main.panels.is_empty() else main
	for b: Button in from.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with(text):
			return b
	ok(false, "no button '%s'" % text)
	return null


func press(text: String) -> void:
	var b := button(text)
	if b:
		await tap_on(b)


## Everything visible stays on the screen and big enough to touch.
func check_fits(node: Node, what: String) -> void:
	var edge := Rect2(Vector2.ZERO, main.size).grow(1)
	for c: Control in node.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label or c is Button or c is HSlider):
			continue
		var in_scroll := false
		var p := c.get_parent()
		while p and p != node:
			in_scroll = in_scroll or p is ScrollContainer
			p = p.get_parent()
		if in_scroll:
			ok(c.get_global_rect().position.x >= -1 and c.get_global_rect().end.x <= main.size.x + 1, "%s: '%s' runs off the side" % [what, c.get("text")])
			continue
		ok(edge.encloses(c.get_global_rect()), "%s: '%s' leaves the screen %s" % [what, c.get("text"), c.get_global_rect()])
		if c is Button:
			ok(c.size.y >= 74, "%s: '%s' is too small to tap" % [what, c.text])


## A voyage the bot wins (or loses), so both endings get played.
func find_seed(level: int, win: bool) -> int:
	for s in range(skip + 1, skip + 5000):
		var g := Game.new()
		g.start(s, level)
		while not g.is_over():
			Bot.step(g)
		if (g.phase == Game.Phase.WON) == win and (win or g.tide >= 2):
			return s
	ok(false, "no suitable voyage found")
	return 1


# --- Tests -----------------------------------------------------------------

func menu_and_panels() -> void:
	where = "menu"
	var again: Button = main.get_node("%Continue")
	ok(again.visible and again.disabled and again.text == "Continue: no saved game", "nothing to continue yet, and it says so")
	await tap_on(again)
	await wait(0.6)
	ok(main.table == null and main.panels.is_empty(), "and tapping it does nothing")
	ok(root.get_node("Sound").track == "menu", "menu music")
	check_fits(main.get_node("Menu"), "menu")

	where = "settings"
	await press("Settings")
	await wait(0.4)
	check_fits(main.panels.back(), "settings")
	var sliders: Array[Node] = main.panels.back().find_children("*", "HSlider", true, false)
	ok(sliders.size() == 2, "two volume sliders")
	for pair: Array in [[sliders[0], "music", "Music"], [sliders[1], "effects", "Effects"]]:
		var r: Rect2 = pair[0].get_global_rect()
		var bus := AudioServer.get_bus_index(pair[2])
		await tap(r.position + r.size * Vector2(0.95, 0.5))
		var loud := AudioServer.get_bus_volume_db(bus)
		await tap(r.position + r.size * Vector2(0.3, 0.5))
		ok(absf(store.get(pair[1]) - 0.3) < 0.06, "%s slider sets the volume (%s)" % [pair[1], store.get(pair[1])])
		ok(AudioServer.get_bus_volume_db(bus) < loud - 6, "%s really gets quieter" % pair[1])
		await tap(r.position + Vector2(1, r.size.y / 2))
		ok(AudioServer.is_bus_mute(bus), "%s silent at zero" % pair[1])
		await tap(r.position + r.size * Vector2(0.6, 0.5))
		ok(not AudioServer.is_bus_mute(bus), "%s back on" % pair[1])
	await press("Fast animations")
	ok(store.fast, "fast animations on")
	await press("Fast animations")
	ok(not store.fast, "and off")
	if main.on_phone:
		await press("Vibration")
		await press("Vibration")
	else:
		for b: Button in main.panels.back().find_children("*", "Button", true, false):
			ok(not b.text.begins_with("Vibration"), "no vibration setting on a computer")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(store.folder + "settings.json"))
	ok(absf(saved.music - store.music) < 0.001 and absf(saved.effects - store.effects) < 0.001, "volumes are saved")
	await press("Done")
	ok(main.panels.is_empty(), "closes")

	where = "help"
	await press("How to play")
	await wait(0.4)
	check_fits(main.panels.back(), "help")
	await press("Got it")
	ok(main.panels.is_empty(), "closes")

	where = "levels"
	await press("New game")
	await wait(0.4)
	check_fits(main.panels.back(), "levels")
	for text in ["Easy: 2", "Medium: 1", "Hard: No"]:
		button(text)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(main.panels.is_empty(), "the back button closes a panel")


## Settings written by 1.2.0 keep their wins, and nothing is made up.
func old_records() -> void:
	where = "old records"
	var old: Node = load("res://data/store.gd").new()
	old.folder = store.folder + "old/"
	DirAccess.make_dir_recursive_absolute(old.folder)
	var f := FileAccess.open(old.folder + "settings.json", FileAccess.WRITE)
	f.store_string('{"music":0.4,"effects":0.5,"vibration":true,"fast":true,"last_level":1,"wins":[1,0,0],"voyages":[3,2,0]}')
	f.close()
	old.load_settings()
	ok(old.wins == [1, 0, 0] and old.voyages == [3, 2, 0] and old.fast and old.last_level == 1, "everything old is read")
	ok(old.best == [12, -1, -1], "a win counts as twelve, a loss as unknown: %s" % [old.best])
	ok(not old.by_number, "sorted by suit until asked")
	var g := Game.new()
	g.start(5, 1)
	g.phase = Game.Phase.LOST
	for pair: Array in [[4, false, 4], [2, false, 4], [6, true, 6]]:
		g.tide = pair[0]
		old.record(g)
		ok(old.new_best == pair[1] and old.best[1] == pair[2], "tide %d: best %d, new %s" % [pair[0], old.best[1], old.new_best])
	old.load_settings()
	ok(old.best == [12, 6, -1] and old.voyages == [3, 5, 0], "saved")
	old.free()


func settle() -> void:
	for i in 900:
		await process_frame
		if main.table and not main.table.busy:
			break
	ok(not main.table.busy, "animations finish")
	await wait(0.6)


func check_table() -> void:
	var t: Control = main.table
	var g: Game = t.g
	ok(t.views.size() == g.hand.size(), "%d cards shown, %d in hand" % [t.views.size(), g.hand.size()])
	check_phase()
	var rects: Array[Rect2] = []
	var top: float = t.hint.get_global_rect().end.y
	var bottom: float = t.act.get_global_rect().position.y
	for c in g.hand:
		if not t.views.has(c):
			ok(false, "%s is missing" % Cards.label(c))
			continue
		var r: Rect2 = t.views[c].get_global_rect()
		ok(r.position.x >= 0 and r.end.x <= main.size.x and r.position.y >= top - 1 and r.end.y <= bottom + 1, "%s is out of place: %s, between %d and %d" % [Cards.label(c), r, top, bottom])
		var lifted := 0.4 if t.views[c]._hover else 0.0   # the mouse is resting on it
		ok(t.views[c].face_up and is_equal_approx(t.views[c].scale.x, 1 + 0.045 * lifted) and absf(t.views[c].rotation) < 0.005, "%s is face up, straight, full size (%s, turned %s, up %s, hover %s)" % [Cards.label(c), t.views[c].scale, t.views[c].rotation, t.views[c].face_up, t.views[c]._hover])
		for other in rects:
			ok(not r.grow(-1).intersects(other), "%s overlaps another card" % Cards.label(c))
		rects.append(r)
	ok(roundi(t.meter.health) == g.health, "health bar %s, really %d" % [t.meter.health, g.health])
	ok(t.meter.strike == g.strike_now(), "strike %d, really %d" % [t.meter.strike, g.strike_now()])
	ok(t.piles.top == (g.discard.back() if not g.discard.is_empty() else -1), "top discard %d" % t.piles.top)
	ok(t.track._beaten == g.tide and t.track._suits.size() == g.tide + 1 and t.track._suits.back() == g.beast_suit(), "the voyage track is right")
	ok(t.track.size.x >= t.track.custom_minimum_size.x, "the voyage track fits")
	ok(t.meter.next_health == -1 and t.meter.next_strike == -1, "nothing chosen, nothing promised")
	ok(is_equal_approx(Engine.time_scale, 1), "back to normal speed")
	ok(t.joker_row.get_children().filter(func(k: Control) -> bool: return k.lit).size() == g.jokers, "jokers shown")
	ok(t.piles.deck == g.deck.size() and t.piles.discard == g.discard.size(), "piles %d and %d, really %d and %d" % [t.piles.deck, t.piles.discard, g.deck.size(), g.discard.size()])
	var on_table: Array = t.piles.played.duplicate()
	var in_play := g.in_play.duplicate()
	on_table.sort()
	in_play.sort()
	ok(on_table == in_play, "cards on the table %s, really %s" % [on_table, in_play])
	ok(t.beast.id == g.beast() and t.beast.visible, "the right beast is up")
	ok(t.cards_layer.get_child_count() == g.hand.size(), "no stray cards (%d)" % t.cards_layer.get_child_count())
	for layer: Control in [t.fx, t.fx._light, t.back._shore, t.back._sky, t.back._beam, t.front._sea]:
		ok(layer.size.x >= t.size.x and layer.size.y > 60, "a layer of %s is only %s, so it can vanish at the edge" % [layer.get_parent().name, layer.size])
	ok(t.space.size.y > 200, "room for the beast (%d)" % t.space.size.y)
	check_fits(t.get_node("Safe"), "table")


## Attacking and defending must never look alike.
func check_phase() -> void:
	var t: Control = main.table
	var g: Game = t.g
	var defend := g.phase == Game.Phase.STRIKE
	var word := "defend" if defend else "attack"
	ok(t.flag.defending == defend and is_equal_approx(t.flag.heat, float(defend)), "the flag says %s" % word)
	ok(is_equal_approx(t.shelf.heat, float(defend)) and is_equal_approx(t.meter.alarm, float(defend)), "the tray and the strike show %s" % word)
	ok(String(t.act.theme_type_variation).begins_with("Defend") == defend and t.act.get_child(0).defend == defend, "the button shows %s: %s" % [word, t.act.theme_type_variation])
	for v: Control in t.views.values():
		ok(v.guarding == defend, "every card shows %s" % word)
	var tray: Rect2 = t.shelf.tray
	for c: Control in [t.flag, t.hint, t.act, t.joker]:
		ok(tray.has_point(t._at(c, c.size / 2)), "%s is on the tray" % c.name)
	ok(t.act.get_child(0).size.is_equal_approx(t.act.size), "the button's sign is inside it")
	if defend:
		ok(t.flag.note == "%d of %d covered" % [g.total_of(t.chosen), g.strike_now()], "counts what is covered: %s" % t.flag.note)
		seen["defending"] = true
	else:
		var known: bool = not t.chosen.is_empty() and g.play_problem(t.chosen) == ""
		ok(t.flag.note == ("%d damage" % g.preview(t.chosen).damage if known else ""), "counts the damage: %s" % t.flag.note)
		seen["attacking"] = true


## What the screen says about the chosen cards must be what the engine will do.
func check_choice() -> void:
	var t: Control = main.table
	var g: Game = t.g
	if g.phase == Game.Phase.PLAY:
		var p := g.preview(t.chosen)
		var doom := Advice.certain_loss(g, t.chosen)
		ok(t.meter.next_health == p.health_after and t.meter.next_strike == p.strike, "the bars promise what will happen")
		ok(t.act.text == ("Attack anyway" if doom != "" else "Attack") and not t.act.disabled, "attack button: %s" % t.act.text)
		ok(t.hint.text.contains("This ends the game") == (doom != ""), "warning: %s" % t.hint.text)
		if doom != "":
			seen["warned " + doom] = true
		elif g.jokers > 0 and p.draw == 0 and p.cover < p.strike:
			ok(t.hint.text.contains("need a joker"), "says a joker is needed: %s" % t.hint.text)
			seen["needs joker"] = true
		if p.clean:
			ok(t.hint.text.contains("Exactly enough"), "says it is exact: %s" % t.hint.text)
			seen["exact"] = true
	elif g.total_of(g.hand) >= g.strike_now():
		var have := g.total_of(t.chosen)
		ok(t.act.disabled == (have < g.strike_now()), "discard button only when covered")
		var doom := Advice.certain_loss(g, t.chosen) if have >= g.strike_now() else ""
		ok(t.act.text == "Discard anyway" if doom != "" else t.act.text.begins_with("Discard %d" % have), "discard button: %s" % t.act.text)
		ok(t.hint.text.contains("This ends the game") == (doom != ""), "defending: %s" % t.hint.text)
	check_phase()


## "Pick for me" chooses a legal cover, never discards by itself.
func pick_for_me() -> void:
	var t: Control = main.table
	var g: Game = t.g
	ok(t.act.text == "Pick for me" and not t.act.disabled, "offers to pick")
	var before := JSON.stringify(g.to_dict())
	await tap_on(t.act)
	await tap_on(t.act)   # an impatient second tap
	ok(JSON.stringify(g.to_dict()) == before, "picking discards nothing, even on a double tap")
	ok(t.chosen == Advice.cheapest_cover(g) and g.total_of(t.chosen) >= g.strike_now(), "picks enough: %s" % [t.chosen])
	await wait(0.5)
	check_choice()
	for c: int in t.chosen.duplicate():
		await tap_on(t.views[c])
	ok(t.chosen.is_empty(), "and can be undone")
	await wait(0.3)
	seen["picked"] = true


func look_through_piles() -> void:
	var t: Control = main.table
	var g: Game = t.g
	for which in ["deck", "discard"]:
		var spot: Vector2 = t.piles.deck_at() if which == "deck" else t.piles.discard_at()
		await tap(t.piles.global_position + spot)
		await wait(0.4)
		ok(main.panels.size() == 1, "%s opens" % which)
		if main.panels.is_empty():
			return
		check_fits(main.panels.back(), which)
		var shown: Array = []
		for row: Control in main.panels.back().find_children("*", "Control", true, false):
			if row.get_script() == preload("res://ui/card_row.gd"):
				shown.append_array(row.cards)
				ok(row.step() * (row.cards.size() - 1) + row.MINI.x <= row.size.x + 1, "%s: the cards fit in the row" % which)
				ok(row.cards.size() < 2 or row.step() > 26, "%s: every corner can be read (%s)" % [which, row.step()])
		var really: Array = (g.deck if which == "deck" else g.discard).duplicate()
		var in_order: bool = shown == really and really.size() > 3
		shown.sort()
		really.sort()
		ok(shown == really, "%s shows %s, really %s" % [which, shown, really])
		ok(which != "deck" or not in_order, "the order of the deck stays secret")
		seen[which] = true
		await press("Done")
		ok(main.panels.is_empty(), "%s closes" % which)
		await wait(0.2)


func sort_hand() -> void:
	var t: Control = main.table
	for how in ["number", "suit"]:
		await tap_on(main.table.get_node("%Sort"))
		await wait(0.5)
		var want: Array[int] = Advice.by_number(t.g.hand) if how == "number" else Advice.by_suit(t.g.hand)
		var seen_order := t.g.hand.duplicate() as Array[int]
		seen_order.sort_custom(func(a: int, b: int) -> bool:
			var pa: Vector2 = t.views[a].position
			var pb: Vector2 = t.views[b].position
			return pa.x < pb.x if absf(pa.y - pb.y) < 40 else pa.y < pb.y)
		ok(seen_order == want, "sorted by %s: %s" % [how, seen_order])
		ok(store.by_number == (how == "number"), "remembered")
		check_table()
	seen["sorted"] = true


func whole_voyage(s: int, level: int, expect_win: bool) -> void:
	where = "voyage %s seed %d" % [Beasts.DIFFICULTY_NAMES[level], s]
	var g := Game.new()
	g.start(s, level)
	store.save_run(g)
	main._open_table(g, true)
	await wait(1.0)
	await settle()
	ok(root.get_node("Sound").track == "battle", "battle music")
	var moves := 0
	var used_joker := false
	while not g.is_over() and moves < 300:
		moves += 1
		check_table()
		# Ask the bot what it would do, then do the same by tapping.
		var plan := Game.new()
		plan.from_dict(g.to_dict())
		Bot.step(plan)
		var first: Dictionary = plan.events[0]
		var t: Control = main.table
		if first.kind == "refresh":
			await tap_on(t.joker)
			await tap_on(t.joker)
			ok(g.jokers == plan.jokers + 1, "the first tap only asks, and a double tap does no more")
			var n := mini(8, g.deck.size())
			ok(t.hint.text.to_lower().contains("draw 8" if n == 8 else ("draw the last card" if n == 1 else "last %d cards" % n)), "says how many it draws: %s" % t.hint.text)
			await wait(0.5)
			await tap_on(t.joker)
			used_joker = true
		else:
			if moves == 1:
				ok(t.act.disabled, "can't attack with nothing chosen")
				await tap_on(t.act)
				ok(g.turns_total == 0, "and tapping it does nothing")
			if g.phase == Game.Phase.STRIKE and g.total_of(g.hand) >= g.strike_now() and (moves < 6 or moves % 5 == 0):
				await pick_for_me()
			var by_key := moves % 3 == 2
			for c: int in first.cards:
				if by_key:
					await key((KEY_1 if moves % 2 else KEY_KP_1) + t._sorted_hand().find(c) as Key)
				else:
					await tap_on(t.views[c])
				check_choice()
			if moves == 1:  # changing your mind
				var last: int = first.cards.back()
				await tap_on(t.views[last])
				ok(not t.chosen.has(last), "a second tap puts a card back")
				await tap_on(t.views[last])
			var picked: Array = t.chosen.duplicate()
			var wanted: Array = first.cards.duplicate()
			picked.sort()
			wanted.sort()
			ok(picked == wanted, "chose %s, wanted %s" % [picked, wanted])
			await wait(0.2)
			check_fits(t.get_node("Safe"), "choosing")
			if by_key:
				await key(KEY_SPACE if moves % 2 else KEY_ENTER)
				seen["keys"] = true
			else:
				await tap_on(t.act)
			# Taps and keys during an animation only speed it up
			if moves % 2 and not g.is_over():
				ok(is_equal_approx(Engine.time_scale, 1), "normal speed at first")
				match moves % 10:
					1: await tap_on(t.act)
					3: await key(KEY_ENTER)
					5: await tap(t.space.get_global_rect().get_center())
					7: await tap_on(t.get_node("%Sort"))
					9: await tap(t.piles.global_position + t.piles.deck_at())
				ok(t.busy and Engine.time_scale > 2, "hurried (move %d)" % moves)
				seen["hurried"] = true
			for c: int in g.hand.slice(0, 2):
				if t.views.has(c):
					await tap_on(t.views[c])
		if g.to_dict() != plan.to_dict():
			print("  move %d, %s %s, now %s, planned %s" % [moves, first.kind, first.get("cards"), g.to_dict(), plan.to_dict()])
		ok(g.to_dict() == plan.to_dict(), "tapping did what the engine planned")
		if g.is_over():
			break
		await settle()
		if moves == 2 or moves == 9:
			await look_through_piles()
		if moves == 5:
			await sort_hand()
		if moves == 3 or moves == 8:
			await resize_and_back(moves == 8)
		if moves == 4 or moves == 11:
			await leave_and_return(g)
			g = main.table.g
			await settle()
	ok(g.is_over(), "the voyage ends")
	ok((g.phase == Game.Phase.WON) == expect_win, "with the expected ending")
	for i in 600:
		await process_frame
		if not main.panels.is_empty():
			break
	ok(is_equal_approx(Engine.time_scale, 1), "the ending leaves the speed normal")
	await key(KEY_ENTER)
	await tap_on(button("Play again"))
	ok(main.panels.size() == 1 and main.panels.back().modulate.a < 1, "a stray tap or key doesn't skip the results")
	await wait(0.8)
	ok(main.panels.size() == 1 and main.table.g == g, "and the results stay")
	ok(store.best[level] == (12 if expect_win else g.tide), "best voyage kept")
	check_fits(main.panels.back(), "results")
	ok(store.load_run() == null, "a finished voyage can't be continued")
	ok(store.voyages[level] >= 1 and (store.wins[level] == 1) == expect_win, "recorded")
	if level == 0:
		ok(used_joker or g.jokers_used == 0, "joker used through its button")


## Dragging the window to another shape, still or in the middle of an animation.
func resize_and_back(moving: bool) -> void:
	for other in [Vector2i(1920, 950), Vector2i(1000, 1000), Vector2i(720, 1280), shape]:
		if moving and not main.table.g.is_over() and main.table.g.phase == Game.Phase.PLAY:
			main.table.busy = true
			main.table.beast.hit(0.2)
			screen.size = Layout.laid_out(other)
			await wait(0.4)
			main.table.busy = false
			main.table._after()
		else:
			screen.size = Layout.laid_out(other)
		await wait(0.6)
		check_table()


func leave_and_return(g: Game) -> void:
	var before := g.to_dict()
	await key(KEY_ESCAPE)
	await wait(0.4)
	ok(main.panels.size() == 1, "Esc opens the pause panel")
	await key(KEY_ESCAPE)
	await wait(0.2)
	ok(main.panels.is_empty() and main.table != null, "and closes it")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.4)
	ok(main.panels.size() == 1, "back opens the pause panel")
	check_fits(main.panels.back(), "pause")
	await press("Main menu")
	await wait(1.0)
	ok(main.table == null and main.get_node("Menu").visible, "back at the menu")
	await press("Continue")
	await wait(1.2)
	ok(main.table != null, "voyage opens again")
	ok(JSON.stringify(main.table.g.to_dict()) == JSON.stringify(before), "exactly where it stopped")


## Positions made to show each warning, on screen, then played to see it was true.
func warnings() -> void:
	where = "warnings"
	# hand, jokers, health, what to play, expected warning
	for w: Array in [
			[[3, 34], 0, 20, [3], "strike"],          # 3 clubs, 2 diamonds: 2 can't cover 10
			[[3 + 64, 10 + 96], 0, 20, [10 + 96], "strike"],
			[[10], 0, 40, [10], "cards"],
			[[7, 10 + 96], 0, 30, [7], "cards"],      # covering takes the last card
			[[3, 34], 1, 20, [3], ""]]:
		var g := Game.new()
		g.start(77, 0)
		g.tide = 4 if w[2] == 30 else (8 if w[2] == 40 else 0)
		g._begin_fight()
		g.health = w[2]
		g.jokers = w[1]
		g.shield = 5 if w[2] == 30 else 0
		var all: Array[int] = Cards.full_crew()
		g.hand.assign(w[0])
		g.deck.assign(all.filter(func(c: int) -> bool: return not g.hand.has(c)))
		g.discard.clear()
		for t in g.tide:
			g.discard.append(Cards.TAMED_BASE + g.order[t])
		main._open_table(g, false)
		await wait(0.8)
		await settle()
		check_table()
		for c: int in w[3]:
			await tap_on(main.table.views[c])
		var pick: Array[int] = []
		pick.assign(w[3])
		ok(Advice.certain_loss(g, pick) == w[4], "expected '%s', got '%s'" % [w[4], Advice.certain_loss(g, pick)])
		check_choice()
		check_fits(main.table.get_node("Safe"), "warning")
		ok(main.table.hint.get_line_count() <= 2 and main.table.hint.size.y < 100, "the warning fits: %s" % main.table.hint.text)
	main._to_menu()
	await wait(1.0)


## Opens the table on made-up cards. Every other card has been discarded.
func deal(hand: Array, deck: Array, jokers: int, defend := false, goal: Challenge = null) -> Game:
	var g := Game.new()
	g.start(77, 0)
	g.challenge = goal
	g.jokers = jokers
	g.hand.assign(hand)
	g.deck.assign(deck)
	g.discard.assign(Cards.full_crew().filter(func(c: int) -> bool: return not (hand.has(c) or deck.has(c))))
	if defend:
		g.phase = Game.Phase.STRIKE
	main._open_table(g, false)
	await wait(0.8)
	await settle()
	return g


## A full phone or a browser that keeps nothing: say so, and don't lose the game.
func no_saving() -> void:
	where = "no saving"
	main._show_menu()
	await press("New game")
	await wait(0.5)
	await press("Easy")
	await wait(1.2)
	await settle()
	ok(not store.trouble and main.panels.is_empty(), "no trouble yet")
	var real: String = store.folder
	store.folder = real + "not/there/"
	var g: Game = main.table.g
	await tap_on(main.table.views[main.table._sorted_hand()[0]])
	await tap_on(main.table.act)
	ok(store.trouble, "notices that saving failed")
	await settle()
	ok(main.panels.size() == 1, "and says so once the attack is over")
	if not main.panels.is_empty():
		check_fits(main.panels.back(), "saving isn't working")
		await press("OK")
	await wait(0.6)
	ok(main.panels.is_empty(), "once is enough")
	main._pause()
	await wait(0.4)
	var told: Array = main.panels.back().find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text.contains("isn't being saved"))
	ok(told.size() == 1, "the pause panel tells the truth")
	check_fits(main.panels.back(), "paused without saving")
	await press("Main menu")
	await wait(1.2)
	var left := JSON.stringify(g.to_dict())
	await press("Continue")
	await wait(1.2)
	await settle()
	ok(JSON.stringify(main.table.g.to_dict()) == left, "the menu still has the game")
	store.folder = real
	store.save_run(main.table.g)
	ok(not store.trouble and JSON.stringify(store.load_run().to_dict()) == left, "saving again as soon as it can")
	main._to_menu()
	await wait(1.0)


## Does the panel on top say this?
func says(text: String) -> bool:
	if main.panels.is_empty():
		return false
	return main.panels.back().find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.is_visible_in_tree() and l.text.contains(text))


## The bar must tell the truth, and lie clear of everything around it.
func check_goal(g: Game) -> void:
	var t: Control = main.table
	var bar: Control = t.goal_bar
	ok(bar.visible == (g.challenge != null), "the bar is there only with a challenge")
	if g.challenge == null:
		return
	ok(bar.title == g.challenge.name() and bar.count == g.challenge.count_text() and bar.state == g.challenge.state, "the bar says %s, %s" % [bar.title, bar.count])
	var r: Rect2 = bar.get_global_rect()
	ok(Rect2(Vector2.ZERO, main.size).encloses(r) and r.size.y >= 40, "the bar is on the screen: %s" % r)
	for other: Control in [t.track, t.tide_label, t.name_label, t.immune_row, t.meter, t.get_node("%Pause"), t.get_node("%Sort")]:
		ok(not r.intersects(other.get_global_rect()), "the bar is clear of %s" % other.name)


## Random challenges: offered, shown before the game, in sight all through it, and
## kept when it is closed.
func challenges() -> void:
	where = "challenges"
	store.clear_run()
	store.challenges = false
	store.done = {}
	store.recent = []
	store.last_level = 0
	main._show_menu()
	await press("New game")
	await wait(0.5)
	check_fits(main.panels.back(), "new game with the switch")
	ok(button("Random challenge").text == "Random challenge: off", "off until the player wants it")
	await press("Random challenge")
	ok(store.challenges and button("Random challenge").text == "Random challenge: on", "switched on")
	var last := ""
	for again in 3:
		await press("Easy")
		await tap_on(main)   # the second half of a double tap
		await wait(0.9)
		ok(main.table == null and main.panels.size() == 2 and says("Your challenge"), "it is shown before the game begins")
		ok(store.load_run() == null and store.recent.is_empty(), "and nothing has begun yet")
		check_fits(main.panels.back(), "your challenge")
		var mine: Array = Challenge.for_level(0).filter(func(id: String) -> bool: return says(Challenge.make(id, 0).name()) and says(Challenge.make(id, 0).how()))
		ok(mine.size() == 1, "one challenge, with its name and how it works: %s" % [mine])
		last = mine[0]
		if again < 2:   # thinking better of it
			await key(KEY_ESCAPE)
			await wait(0.4)
			ok(main.panels.size() == 1, "back to the levels")
	await press("Start")
	await wait(1.2)
	await settle()
	var g: Game = main.table.g
	ok(g.challenge != null and g.challenge.id == last and store.recent == [last], "the game has the challenge that was shown")
	check_goal(g)
	check_table()

	# Every challenge fits the bar, at its longest
	var bar: Control = main.table.goal_bar
	for id: String in Challenge.ALL:
		for level in 3:
			bar.show_goal(Challenge.make(id, level))
			ok(bar.font_size() >= 21, "%s is readable: size %d" % [bar.title, bar.font_size()])
	bar.show_goal(g.challenge)

	# Reading it again, from the bar and from the pause panel
	await tap_on(bar)
	await wait(0.4)
	ok(says(g.challenge.name()) and says(g.challenge.how()), "a tap on the bar explains it")
	check_fits(main.panels.back(), "about the challenge")
	await press("Keep playing")
	await wait(0.4)
	main._pause()
	await wait(0.4)
	ok(says(g.challenge.name()), "the pause panel has it")
	check_fits(main.panels.back(), "paused with a challenge")
	await press("Main menu")
	await wait(1.4)
	ok(JSON.stringify(store.load_run().to_dict()) == JSON.stringify(g.to_dict()), "saved with the game")
	await press("Continue")
	await wait(1.2)
	await settle()
	ok(main.table.g.challenge.id == last, "continued with the same challenge")
	check_goal(main.table.g)

	# Moving on, done, missed
	g = await deal([10, 10 + 96, 9, 10 + 64, 5 + 32], [5, 6, 7], 2, false, Challenge.make("beasts", 1))
	check_goal(g)
	await tap_on(main.table.views[10])
	await tap_on(main.table.act)
	await settle()
	ok(g.challenge.have == 1 and main.table.goal_bar.count == "1 of 7", "one beast beaten: %s" % main.table.goal_bar.count)
	check_goal(g)
	ok(store.done.is_empty(), "not done yet")
	g = await deal([10, 1, 9, 10 + 64, 5 + 32], [5, 6, 7], 2, false, Challenge.make("heavy", 0))
	for c in [10, 1]:
		await tap_on(main.table.views[c])
	await tap_on(main.table.act)
	ok(store.done == {"heavy": 1}, "counted as soon as it is done")
	var told := false
	for i in 900:
		await process_frame
		told = told or (main.table.banner.visible and main.table.banner._word == "Challenge done!" and main.table.banner._line == g.challenge.name())
		if not main.table.busy:
			break
	ok(told, "and announced")
	await wait(0.6)
	check_goal(g)
	ok(main.table.goal_bar.count == "Done" and main.table.goal_bar.state == Challenge.State.DONE, "the bar is ticked")
	g = await deal([10, 1, 9, 10 + 64, 5 + 32], [5, 6, 7, 8, 9 + 32], 2, false, Challenge.make("calm", 0))
	await tap_on(main.table.joker)
	await wait(0.5)
	await tap_on(main.table.joker)
	told = false
	for i in 900:
		await process_frame
		told = told or (main.table.banner.visible and main.table.banner._word == "Challenge missed")
		if not main.table.busy:
			break
	ok(told and g.challenge.state == Challenge.State.MISSED and not g.is_over(), "missed, and the game goes on")
	await wait(0.6)
	check_goal(g)
	check_table()
	ok(store.done == {"heavy": 1}, "and not counted")

	# The end of a game says how it went
	for how: Array in [["heavy", 0, "Not done this time."], ["exact", 2, "Not done this time: 2 of 6."], ["single", -1, "Challenge done!"]]:
		var goal: Challenge = Challenge.make(how[0], 0)
		goal.have = goal.goal if how[1] < 0 else how[1]
		goal.state = Challenge.State.DONE if how[1] < 0 else Challenge.State.OPEN
		g = await deal([3, 34], [], 0, false, goal)
		await tap_on(main.table.views[3])
		await tap_on(main.table.act)
		for i in 900:
			await process_frame
			if not main.panels.is_empty():
				break
		await wait(0.8)
		ok(g.is_over() and says(goal.name()) and says(how[2]), "the result says: %s" % how[2])
		check_fits(main.panels.back(), "result with a challenge")
	await press("Play again")
	await wait(0.9)
	ok(says("Your challenge"), "playing again brings another")
	await press("Play without it")
	await wait(1.2)
	await settle()
	ok(main.table.g.challenge == null and store.recent == [last], "or none, if the player prefers")
	check_goal(main.table.g)
	check_table()
	main._to_menu()
	await wait(1.4)

	# The list
	ok(main.get_node("%Challenges").text == "Challenges: 1 of 15 done", "the menu counts them: %s" % main.get_node("%Challenges").text)
	check_fits(main.get_node("Menu"), "menu")
	await press("Challenges")
	await wait(0.4)
	check_fits(main.panels.back(), "list of challenges")
	for id: String in Challenge.ALL:
		ok(says(Challenge.make(id, 0).name()), "lists %s" % id)
	var stars: Array = main.panels.back().find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.get_script() == load("res://ui/goal_star.gd"))
	ok(stars.size() == 15 and stars.filter(func(s: Control) -> bool: return s.state == Challenge.State.DONE).size() == 1, "one star ticked of %d" % stars.size())
	await press("Random challenge")
	ok(not store.challenges, "it can be switched off here too")
	await press("Close")
	await wait(0.4)
	store.load_settings()
	ok(store.done == {"heavy": 1} and store.recent == [last] and not store.challenges, "all of it is kept: %s %s" % [store.done, store.recent])
	await press("New game")
	await wait(0.5)
	await press("Easy")
	await wait(1.2)
	await settle()
	ok(main.table.g.challenge == null, "switched off, a game starts as it always did")
	main._to_menu()
	await wait(1.0)
	store.clear_run()
	main._show_menu()


## Leaving a screen before its music has finished fading in.
func music() -> void:
	where = "music"
	var sound: Node = root.get_node("Sound")
	for gap: float in [0.0, 0.3, 0.8, 1.1]:
		for piece: String in ["battle", "menu", "abyss", "menu"]:
			sound.music(piece)
			await wait(gap)
		await wait(1.5)
		ok(sound._music.playing and sound._music.stream == sound.TRACKS.menu, "the last piece goes on, %.1f s apart" % gap)
		ok(is_zero_approx(sound._volume(sound._music.bus)), "at full volume")
		ok(not sound._old.playing, "and nothing plays under it")


## A double tap, or two fingers, within one frame: only the first one counts.
func two_taps() -> void:
	where = "two taps"
	var at_once := func(a: Control, b: Control) -> void:
		for c in [a, b]:
			for down in [true, false]:
				var e := InputEventMouseButton.new()
				e.button_index = MOUSE_BUTTON_LEFT
				e.pressed = down
				e.position = c.get_global_rect().get_center()
				e.global_position = e.position
				screen.push_input(e, true)
	var one_table := func() -> bool:
		var t: Control = main.table
		return main.get_children().filter(func(n: Node) -> bool: return n.scene_file_path == t.scene_file_path).size() == 1 and t.cards_layer.get_child_count() == t.g.hand.size()
	var g := await deal([3, 34, 10 + 96], [5, 6], 2)
	store.save_run(g)
	var was := JSON.stringify(g.to_dict())
	main._pause()
	await wait(0.5)
	at_once.call(button("Main menu"), button("Main menu"))
	await wait(1.5)
	ok(main.table == null and main.panels.is_empty() and main.menu.visible, "back in the menu")
	at_once.call(main.continue_button, main.continue_button)
	await wait(1.2)
	await settle()
	ok(one_table.call() and JSON.stringify(main.table.g.to_dict()) == was, "continue: one game, dealt once")
	main._to_menu()
	await wait(1.5)
	await press("New game")
	await wait(0.5)
	at_once.call(button("Easy"), button("Hard"))
	await wait(1.2)
	await settle()
	ok(one_table.call() and main.table.g.difficulty == 0, "new game: the first level tapped, dealt once")
	ok(JSON.stringify(store.load_run().to_dict()) == JSON.stringify(main.table.g.to_dict()), "and that one is saved")
	main._to_menu()
	await wait(1.0)


## What the screen says when the deck is nearly used up.
func low_deck() -> void:
	where = "low deck"
	for w: Array in [[[5, 6, 7], "the last 3 cards"], [[5], "the last card"], [[], "The deck is empty"]]:
		var g := await deal([3, 34, 10 + 96], w[0], 2)
		await tap_on(main.table.joker)
		ok(main.table.hint.text.contains(w[1]), "%d left: %s" % [w[0].size(), main.table.hint.text])
		ok(main.table.hint.get_line_count() <= 2, "it fits")
		await wait(0.5)
		await tap_on(main.table.joker)
		ok(g.jokers == 1 and g.hand.size() == w[0].size(), "draws what there is")
		ok(g.is_over() == w[0].is_empty(), "and nothing drawn is the end")
		if g.is_over():
			for i in 600:
				await process_frame
				if not main.panels.is_empty():
					break
			ok(not main.panels.is_empty(), "the end is shown")
		else:
			await settle()
	# Shortcuts of the browser or the computer don't play the game
	var still := await deal([3, 34, 10 + 96], [5, 6], 2)
	for with: String in ["ctrl", "alt", "meta"]:
		for code: Key in [KEY_1, KEY_J, KEY_S, KEY_ESCAPE]:
			var sorted: bool = store.by_number
			await key(code, with)
			ok(main.table.chosen.is_empty() and main.table._sure <= 0 and store.by_number == sorted and main.panels.is_empty(), "%s and %s do nothing" % [with, OS.get_keycode_string(code)])
	await key(KEY_1)
	ok(main.table.chosen.size() == 1 and still.jokers == 2, "the key alone still works")
	# A whole hand given up while less would do
	var g := await deal([9, 3 + 32, 2 + 64], [5], 0, true)
	for c: int in g.hand.duplicate():
		await tap_on(main.table.views[c])
		check_choice()
	ok(main.table.act.text == "Discard anyway", "warns before the last cards go")
	await tap_on(main.table.views[2 + 64])
	check_choice()
	ok(main.table.act.text == "Discard 12", "and not once one stays")
	main._to_menu()
	await wait(1.0)


func play_again() -> void:
	where = "play again"
	await press("Play again")
	await wait(1.2)
	await settle()
	ok(main.table.g.difficulty == 2 and main.table.g.tide == 0, "a new game on the same level")
	check_table()
	# Closing in the middle of an animation keeps the move
	var c: int = main.table.g.hand[0]
	await tap_on(main.table.views[c])
	await tap_on(main.table.act)
	ok(main.table.busy, "animation running")
	var saved: Game = store.load_run()
	if saved:
		ok(JSON.stringify(saved.to_dict()) == JSON.stringify(main.table.g.to_dict()), "the move was saved at once")
	else:
		ok(main.table.g.is_over(), "no save only because it ended")
	await wait(0.2)
	main._to_menu()
	await wait(1.0)
	ok(main.table == null, "leaving mid-animation is safe")


## The whole game is closed and opened again, on the player's turn and on the
## beast's, and carries on from the same cards.
func close_and_continue() -> void:
	where = "close and continue"
	store.clear_run()
	main._show_menu()
	await press("New game")
	await wait(0.5)
	await press("Medium")
	await wait(1.2)
	await settle()
	for closing in ["before the first move", "facing a strike"]:
		var g: Game = main.table.g
		if closing == "facing a strike":
			# Anything but a ten, which could beat the Jack or stop its whole strike
			var small: Array = main.table._sorted_hand().filter(func(c: int) -> bool: return Cards.number_of(c) < 10)
			await tap_on(main.table.views[small[0]])
			await tap_on(main.table.act)
			ok(main.table.busy and g.phase == Game.Phase.STRIKE, "closed while the attack is still moving")
		var left := JSON.stringify(g.to_dict())
		var home := main.get_parent()
		main.queue_free()
		await wait(0.2)
		Engine.time_scale = 1
		main = load("res://ui/main.tscn").instantiate()
		home.add_child(main)
		main.on_phone = shape.y > shape.x
		await wait(1.6)
		var again: Button = main.get_node("%Continue")
		ok(again.visible and not again.disabled and again.text == "Continue: tide 1, Medium", "%s: the menu offers it (%s)" % [closing, again.text])
		check_fits(main.get_node("Menu"), "menu with a saved game")
		# Looking at New game and thinking better of it loses nothing
		await press("New game")
		await wait(0.5)
		var told: Array = main.panels.back().find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == "This replaces your saved game (tide 1, Medium).")
		ok(told.size() == 1, "%s: a new game warns first" % closing)
		check_fits(main.panels.back(), "levels with a saved game")
		await key(KEY_ESCAPE)
		await wait(0.4)
		ok(JSON.stringify(store.load_run().to_dict()) == left, "%s: still saved" % closing)
		await press("Continue")
		await wait(1.2)
		await settle()
		ok(JSON.stringify(main.table.g.to_dict()) == left, "%s: the same game goes on" % closing)
		check_table()
	main._to_menu()
	await wait(1.0)
