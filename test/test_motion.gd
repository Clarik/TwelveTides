extends SceneTree
## Is every movement smooth? Plays turns of every kind at 60 frames a second and
## watches everything that moves. A thing that jumps from one frame to the next,
## instead of speeding up first, fails.
## godot --headless --fixed-fps 60 --path . -s test/test_motion.gd -- size=720x1280

const Game := preload("res://engine/game.gd")
const Cards := preload("res://engine/cards.gd")
const Layout := preload("res://ui/layout.gd")

var checks := 0
var failures := 0
var main: Control
var screen: SubViewport
var last := {}      # what -> [position, speed]
var worst := {}     # kind of thing -> [biggest change of speed, where]
var where := ""
var watching := false


func _initialize() -> void:
	var want := Vector2i(720, 1280)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("size="):
			var p := a.substr(5).split("x")
			want = Vector2i(p[0].to_int(), p[1].to_int())
	for script in ["main", "table"]:
		await process_frame
		if not (load("res://ui/%s.gd" % script) as GDScript).can_instantiate():
			print("FAIL ui/%s.gd doesn't compile" % script)
			quit(1)
			return
	screen = SubViewport.new()
	screen.size = Layout.laid_out(want)
	root.add_child(screen)
	await process_frame
	var store := root.get_node("Store")
	store.folder = "user://motion-%dx%d/" % [want.x, want.y]
	DirAccess.make_dir_recursive_absolute(store.folder)
	store.fast = false
	main = load("res://ui/main.tscn").instantiate()
	screen.add_child(main)
	await wait(1.5)

	# Every kind of turn: hand, beast, health, jokers, what to play, what to discard
	await turn("clubs", [c(0, 7), c(1, 4), c(3, 9), c(2, 10)], 1, 20, 0, [c(0, 7)], [c(3, 9), c(1, 4)])
	await turn("plain hit", [c(3, 3), c(1, 9), c(0, 8), c(2, 2)], 3, 20, 0, [c(3, 3)], [c(1, 9), c(2, 2)])
	await turn("spades and diamonds", [c(2, 4), c(1, 4), c(0, 9), c(3, 10), c(0, 10)], 5, 30, 0, [c(2, 4), c(1, 4)], [c(3, 10)])
	await turn("hearts, held", [c(3, 5), c(2, 5), c(0, 9)], 2, 20, 5, [c(3, 5), c(2, 5)], [])
	await turn("beaten", [c(0, 9), c(2, 3), c(1, 2)], 1, 9, 0, [c(0, 9)], [])
	await turn("exact", [c(3, 9), c(2, 3), c(1, 2)], 1, 9, 0, [c(3, 9)], [])
	await turn("joker", [c(3, 9), c(2, 3), c(1, 2), c(0, 6)], 1, 20, 0, [], [])

	for kind: String in worst:
		print("  %s: speed changes by at most %.1f a frame, in %s" % [kind, worst[kind][0], worst[kind][1]])
	print("motion %dx%d: %d checks, %d failures" % [want.x, want.y, checks, failures])
	for p in root.get_node("Sound").get_children():
		p.stop()
	main.queue_free()
	await process_frame
	quit(1 if failures > 0 or checks < 5000 else 0)


func c(suit: int, n: int) -> int:
	return Cards.crew(suit, n)


func wait(sec: float) -> void:
	for i in ceili(sec * 60):
		await process_frame
		if watching:
			watch()


func turn(what: String, hand: Array, id: int, health: int, shield: int, play: Array, cover: Array) -> void:
	where = what
	var g := Game.new()
	g.start(4, 0)
	g.tide = g.order.find(id)
	g._begin_fight()
	g.health = health
	g.shield = shield
	g.hand.assign(hand)
	g.deck.clear()
	g.discard.clear()
	for card in Cards.full_crew():
		if not g.hand.has(card):
			(g.discard if g.discard.size() < 9 else g.deck).append(card)
	main._open_table(g, false)
	await wait(1.0)
	watching = true
	last.clear()
	await quiet()
	if play.is_empty():
		main.table._on_joker()
		await wait(0.5)
		main.table._on_joker()
	else:
		for card: int in play:
			main.table._on_card(card)
			await wait(0.2)
		main.table._on_act()
	await quiet()
	if g.phase == Game.Phase.STRIKE and not cover.is_empty():
		for card: int in cover:
			main.table._on_card(card)
			await wait(0.1)
		main.table._on_act()
		await quiet()
	watching = false


func quiet() -> void:
	for i in 900:
		await wait(1.0 / 60)
		if not main.table.busy:
			break
	await wait(0.6)


func watch() -> void:
	var t: Control = main.table
	var now := {}
	if t.beast.visible:
		now["beast"] = [t.beast.position + t.beast._picture.position * t.beast.scale, 100.0]
		now["beast size"] = [t.beast.scale * 300, 80.0]
	now["view"] = [t.world.position + t.position, 26.0]
	now["zoom"] = [t.world.scale * 1000, 12.0]
	now["health bar"] = [Vector2(t.meter.health / t.meter.full * 500, 0), 80.0]
	for v: Control in t.cards_layer.get_children():
		if v.visible and not v.is_queued_for_deletion():
			now["card %d" % v.get_instance_id()] = [v.position, 75.0]
			now["card size %d" % v.get_instance_id()] = [Vector2(v.scale.y, 0) * 160, 12.0]
			now["card turn %d" % v.get_instance_id()] = [Vector2(v.rotation, 0) * 100, 14.0]
	for key: String in now:
		var at: Vector2 = now[key][0]
		if not last.has(key):
			now[key] = [at, Vector2.INF]
			continue
		var speed: Vector2 = at - last[key][0]
		if last[key][1] != Vector2.INF:
			var jump: float = (speed - last[key][1]).length()
			var kind := key.rstrip("0123456789").strip_edges()
			if not worst.has(kind) or jump > worst[kind][0]:
				worst[kind] = [jump, where]
			checks += 1
			if jump > now[key][1]:
				failures += 1
				if failures < 20:
					print("FAIL %s: %s jumps by %.0f in one frame" % [where, key, jump])
		now[key] = [at, speed]
	last = now
