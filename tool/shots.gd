extends SceneTree
## Saves pictures of every screen to shots/. Needs a display.
## godot --path . --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 -s tool/shots.gd -- size=720x1600 only=menu,play

const Game := preload("res://engine/game.gd")
const Challenge := preload("res://engine/challenge.gd")
const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")
const Layout := preload("res://ui/layout.gd")

var main: Control
var v: SubViewport
var tag := ""
var only: PackedStringArray = []


func _initialize() -> void:
	var want := Vector2i(720, 1600)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("size="):
			var p := a.substr(5).split("x")
			want = Vector2i(p[0].to_int(), p[1].to_int())
		if a.begins_with("only="):
			only = a.substr(5).split(",")
	tag = "%dx%d" % [want.x, want.y]
	if want.x > want.y:  # a real window size, scaled as the game scales it
		want = Layout.laid_out(want)
	v = SubViewport.new()
	v.size = want
	# Only the pictures that are kept get drawn, which saves most of the time.
	v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(v)
	await process_frame
	var store := root.get_node("Store")
	store.folder = "user://shots-%s-%s/" % [tag, "-".join(only)]
	DirAccess.make_dir_recursive_absolute(store.folder)
	store.clear_run()
	main = load("res://ui/main.tscn").instantiate()
	v.add_child(main)
	await wait(1.6)
	if want_part("goals"):
		await goals()
	if want_part("menu"):
		await shot("menu")
		main._choose_level()
		await wait(0.4)
		await shot("levels")
		main.close_panel()
		main._settings()
		await wait(0.4)
		await shot("settings")
		main.close_panel()
		main._help()
		await wait(0.4)
		await shot("help")
		var scroll: ScrollContainer = main.panels.back().find_children("*", "ScrollContainer", true, false)[0]
		for i in 2:
			scroll.scroll_vertical += int(scroll.size.y * 0.9)
			await wait(0.1)
			await shot("help-%d" % (i + 1))
		main.close_panel()
	if want_part("beasts"):   # face cards everywhere a card can lie
		var g := await position(9, [c(0, 7), 128 + 1, 128 + 7, 128 + 10])
		g.in_play.assign([c(1, 3), 128 + 2, 128 + 5, c(3, 3)])
		g.discard.append(128 + 0)
		main.table.piles.played = g.in_play.duplicate()
		main.table._count_piles()
		await wait(0.3)
		await shot("beasts")
	if want_part("look"):
		await position(9, [c(0, 7), c(1, 4), c(2, 9), 128 + 3])
		for which in ["deck", "discard"]:
			main._look(which)
			await wait(0.5)
			await shot(which)
			main.close_panel()
			await wait(0.3)
		store.save_run(main.table.g)   # so the menu offers to continue it
		main._to_menu()
		await wait(0.25)
		await shot("tide-0")
		await wait(0.5)
		await shot("tide-1")
		await wait(1.0)
		await shot("menu-again")
		main._choose_level()
		await wait(0.4)
		await shot("levels-again")
	if want_part("phases"):   # attacking and defending must never look alike
		await position(2, [c(0, 7), c(1, 4), c(2, 9), c(3, 5), c(0, 3), c(2, 3), c(1, 1), c(3, 10)])
		main.table._phase = -1
		main.table._tell_phase()
		await wait(0.45)
		await shot("attack-banner")
		await wait(1.2)
		await shot("attack")
		main.table._on_card(c(3, 5))
		await wait(0.5)
		await shot("attack-chosen")
		main.table._on_act()
		while main.table.busy:
			await wait(1.0 / 60)
		await wait(0.45)
		await shot("defend-banner")
		await wait(1.2)
		await shot("defend")
		main.table._on_card(c(0, 3))
		await wait(0.5)
		await shot("defend-some")
		main.table._on_card(c(0, 7))
		await wait(0.5)
		await shot("defend-enough")
	if want_part("play"):
		await fight(2, [c(0, 7), c(1, 4), c(2, 9), c(3, 5), c(0, 3), c(2, 3), c(1, 1), c(3, 10)], [c(2, 9)], "spades", [0.30, 0.62, 0.95, 1.32])
		await fight(4, [c(0, 7), c(1, 4), c(2, 9), c(3, 5), c(0, 3), c(1, 3), c(1, 1), 128 + 1], [c(0, 7)], "clubs", [0.62, 0.74, 0.86, 1.0])
	if want_part("strike"):
		await strike()
	if want_part("draw"):
		await fight(9, [c(1, 9), c(0, 10), c(2, 10), c(3, 1)], [c(3, 1), c(2, 10)], "immune", [0.6, 1.1])
		await fight(8, [c(1, 9), c(0, 10), c(2, 10), c(3, 1)], [c(1, 9)], "diamonds", [0.75, 1.0, 1.25])
	if want_part("joker"):
		await position(6, [c(0, 7), c(1, 4), c(2, 9), 128 + 3])
		main.table._on_joker()
		await wait(0.5)
		await shot("joker-0")
		main.table._on_joker()
		await wait(0.35)
		await shot("joker-1")
		while main.table.busy:
			await process_frame
		await wait(0.3)
		await shot("joker-2")
	if want_part("end"):
		await finish(true)
		await finish(false)
	for p in root.get_node("Sound").get_children():
		p.stop()
	quit()


## The challenge: its switch, the panel before a game, the bar, both endings, the list.
func goals() -> void:
	var store := root.get_node("Store")
	store.challenges = true
	store.done = {"heavy": 1, "single": 3}
	main._choose_level()
	await wait(0.5)
	await shot("goal-switch")
	main._show_goal(0, Challenge.make("together", 0))
	await wait(1.0)
	await shot("goal-yours")
	main._drop_panels()
	main._challenges()
	await wait(0.5)
	await shot("goal-list")
	main._drop_panels()
	for how: Array in [["exact", 5, "done"], ["quick", 1, "missed"]]:
		var goal: Challenge = Challenge.make(how[0], 0)
		goal.have = how[1]
		goal.turns = 7
		await position(3, [c(0, 10), c(0, 1), c(0, 9), c(2, 10), c(1, 5), c(3, 4)], -1, goal)
		await wait(1.6)
		await shot("goal-open-" + how[2])
		main.table._on_card(c(0, 10) if how[2] == "done" else c(1, 5))
		main.table._on_act()
		for i in 600:
			await process_frame
			if main.table.banner.visible and main.table.banner._goal > 0:
				break
		await wait(0.7)
		await shot("goal-" + how[2])
	store.challenges = false
	store.done = {}


func want_part(p: String) -> bool:
	return only.is_empty() or only.has(p)


func c(suit: int, n: int) -> int:
	return Cards.crew(suit, n)


func wait(sec: float) -> void:
	for i in ceili(sec * 60):
		await process_frame


func shot(name_: String) -> void:
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	await process_frame
	await RenderingServer.frame_post_draw
	v.get_texture().get_image().save_png("res://shots/%s-%s.png" % [tag, name_])


## Opens the table on a made-up position.
func position(id: int, hand: Array, health := -1, goal: Challenge = null) -> Game:
	var g := Game.new()
	g.start(4, 0)
	g.challenge = goal
	var at := g.order.find(id)
	g.tide = at
	g._begin_fight()
	if health > 0:
		g.health = health
	g.hand.assign(hand)
	g.deck.clear()
	g.discard.clear()
	for card in Cards.full_crew():
		if not g.hand.has(card):
			if g.discard.size() < 9:
				g.discard.append(card)
			else:
				g.deck.append(card)
	for i in g.tide:
		if not g.hand.has(Cards.TAMED_BASE + g.order[i]):
			g.discard.insert(0, Cards.TAMED_BASE + g.order[i])
	main._open_table(g, false)
	await wait(0.6)
	while main.table == null or main.table.busy:
		await process_frame
	await wait(0.5)
	return g


func fight(id: int, hand: Array, play: Array, name_: String, times: Array) -> void:
	await position(id, hand)
	await shot(name_ + "-0")
	for card: int in play:
		main.table._on_card(card)
	await wait(0.25)
	await shot(name_ + "-1")
	main.table._on_act()
	var t := 0.0
	for i in times.size():
		await wait(times[i] - t)
		t = times[i]
		await shot("%s-%d" % [name_, i + 2])
	while main.table.busy:
		await process_frame


func strike() -> void:
	await position(6, [c(0, 7), c(1, 4), c(2, 9), c(3, 5), c(0, 3), c(2, 3), c(1, 10), c(3, 10)])
	main.table._on_card(c(1, 4))
	main.table._on_act()
	while main.table.busy:
		await process_frame
	await wait(0.4)
	main.table._on_card(c(2, 9))
	main.table._on_card(c(3, 10))
	await wait(0.2)
	await shot("strike-0")
	main.table._on_act()
	for i in 7:   # the claws land 0.74 seconds in
		await wait([0.45, 0.25, 0.09, 0.06, 0.08, 0.12, 0.3][i])
		await shot("strike-%d" % (i + 1))


func finish(win: bool) -> void:
	var g := await position(8 if win else 9, [c(0, 7), c(1, 4)] if win else [c(0, 2), c(3, 1)], 14 if win else 40)
	if win:
		g.tide = 11
		g.jokers_used = 1
		main.table._show_beast()
	else:
		g.jokers = 0
	main.table._on_card(g.hand[0])
	main.table._on_act()
	if win:
		await wait(1.15)
		for i in 5:
			await wait(0.28)
			await shot("tame-%d" % i)
		await wait(2.0)
		await shot("dawn")
	while main.panels.is_empty():
		if not win and g.is_over() and main.table.back.light < 0.5 and main.table.back.light > 0.42:
			await shot("dark")
		await process_frame
	await wait(0.5)
	await shot("won" if win else "lost")
	if not win:
		main._drop_panels()
		main._choose_level()
		await wait(0.5)
		await shot("records")
