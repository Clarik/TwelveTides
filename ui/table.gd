extends Control
## The fight. The engine decides everything that happens; this screen plays its
## events back as animation and turns taps into actions.

signal pause_wanted
signal finished(game: RefCounted)
## The player wants to look through the "deck" or the "discard", or read the "goal".
signal look_wanted(which: String)

const Game := preload("res://engine/game.gd")
const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")
const Advice := preload("res://engine/advice.gd")
const Palette := preload("res://ui/palette.gd")
const CardView := preload("res://ui/card_view.gd")
const Icon := preload("res://ui/icon.gd")
const Layout := preload("res://ui/layout.gd")
const Look := preload("res://ui/theme.gd")
const Mark := preload("res://ui/phase_mark.gd")
const Challenge := preload("res://engine/challenge.gd")

const EDGE := 40.0   # how far the scenery reaches past the screen, for shaking
const HURRY := 4.0   # how fast things go after a tap during an animation
const PAUSE := 0.4   # how long "Pick for me" ignores taps meant for something else

var g: Game
var chosen: Array[int] = []
var busy := false
var views := {}      # card -> CardView
var card_size := Vector2(160, 148)
var _sway := Vector2.ZERO     # how far a blow has moved the view, and how fast
var _sway_v := Vector2.ZERO
var _zoom := 0.0              # how far the view has pushed in, and where to
var _zoom_to := 0.0
var _said := ""
var _sure := 0.0     # seconds left to confirm the joker
var _deaf := 0.0     # seconds until the main button listens again
var _insets := Vector4.ZERO
var _settle := 0     # frames until the containers have caught up with a new size
var _phase := -1     # the phase the player has been told about
var _stale := false  # the size changed during an animation

@onready var world: Control = $World
@onready var back: Control = $World/Back
@onready var front: Control = $World/Front
@onready var beast: Node2D = $World/Beast
@onready var safe: MarginContainer = $Safe
@onready var tide_label: Label = %Tide
@onready var track: Control = %Track
@onready var goal_bar: Control = %Goal
@onready var name_label: Label = %Name
@onready var immune_row: HBoxContainer = %ImmuneRow
@onready var immune_icon: Control = %ImmuneIcon
@onready var immune_label: Label = %Immune
@onready var joker_row: HBoxContainer = %Jokers
@onready var meter: Control = %Meter
@onready var space: Control = %Space
@onready var piles: Control = %Piles
@onready var shelf: Control = $Shelf
@onready var flag: Control = %Phase
@onready var banner: Control = $Banner
@onready var hint: Label = %Hint
@onready var hand_area: Control = %Hand
@onready var joker: Button = %Joker
@onready var act: Button = %Act
@onready var cards_layer: Control = $Cards
@onready var fx: Control = $Fx


func _ready() -> void:
	%Pause.pressed.connect(func() -> void:
		Sound.play("tap")
		pause_wanted.emit())
	act.pressed.connect(_on_act)
	joker.pressed.connect(_on_joker)
	%Sort.pressed.connect(_on_sort)
	piles.looked.connect(_on_look)
	goal_bar.pressed.connect(_on_look.bind("goal"))
	# A button that is switched off still notices a tap meant to hurry things along.
	for b: Button in [act, joker]:
		b.gui_input.connect(_gui_input)
	for b: Button in [act, joker, %Pause, %Sort]:
		Look.lively(b)
	act.add_child(Mark.new())
	for l: Control in [name_label, immune_row]:
		l.offset_transform_enabled = true
	resized.connect(_on_resized)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _process(delta: float) -> void:
	_move_view(delta)
	if _settle > 0:
		_settle -= 1
		if _settle == 0:
			_stale = busy
			if not busy:
				_relayout()
	_deaf = maxf(0, _deaf - delta)
	if _sure > 0:
		_sure -= delta
		if _sure <= 0:
			_refresh()


## A blow never moves the view outright. It gives it speed, and springs bring it
## back, so it swings smoothly. The scenery moves more than the cards and buttons.
func _move_view(delta: float) -> void:
	var steps := clampi(ceili(delta * 240), 1, 32)
	var dt := delta / steps
	for i in steps:
		_sway_v += (_sway * Vector2(-1150, -1600) - _sway_v * 9.5) * dt
		_sway += _sway_v * dt
	position = _sway * 0.3
	world.position = _sway * 0.7
	_zoom_to *= exp(-5.0 * delta)
	_zoom = lerpf(_zoom, _zoom_to, 1 - exp(-10.0 * delta))
	world.pivot_offset = beast.home
	world.scale = Vector2.ONE * (1 + _zoom)


func _blow(power: float) -> void:
	_sway_v += Vector2([-1.0, 1.0].pick_random() * 0.6, 1).normalized() * (120 + 640 * power)
	_zoom_to = maxf(_zoom_to, 0.012 + 0.03 * power)


func set_insets(i: Vector4) -> void:
	_insets = i
	_margins()


func _wide() -> bool:
	return size.x >= Layout.WIDE_FROM


func _margins() -> void:
	var side := maxf(18, (size.x - Layout.COLUMN) / 2) if _wide() else 18.0
	safe.add_theme_constant_override("margin_left", int(side + _insets.x))
	safe.add_theme_constant_override("margin_top", int(16 + _insets.y))
	safe.add_theme_constant_override("margin_right", int(side + _insets.z))
	safe.add_theme_constant_override("margin_bottom", int(18 + _insets.w))
	hand_area.custom_minimum_size.y = 224 if _wide() else 312
	flag.custom_minimum_size.y = 52 if _wide() else 58
	goal_bar.custom_minimum_size.y = 42 if _wide() else 46
	# Closer together with the challenge there, so the beast keeps its room
	$Safe/Rows.add_theme_constant_override("separation", 5 if goal_bar.visible else 8)
	# On one line where there is width to spare but no height
	%Who.vertical = not _wide()
	%Who.add_theme_constant_override("separation", 36 if _wide() else 8)


func _on_resized() -> void:
	_margins()
	_settle = 3


## Shows a voyage: a new one from its first card, or a saved one where it stopped.
func begin(game: Game, fresh: bool) -> void:
	g = game
	busy = true
	goal_bar.show_goal(g.challenge)
	_margins()
	_paint_phase(g.phase == Game.Phase.STRIKE, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	_relayout()
	if fresh:
		var ev := g.events.duplicate(true)
		piles.deck = 40
		piles.discard = 0
		piles.top = -1
		await _show(ev)
	else:
		_show_beast()
		_count_piles()
		piles.played = g.in_play.duplicate()
		piles.queue_redraw()
		for c in g.hand:
			_add_view(c, hand_area.get_global_rect().get_center() - global_position)
		_arrange()
		Sound.play("deal")
		beast.rise(_d(0.9))
		_ripple(1, 0.9)
		await _wait(0.9)
		busy = false
		_after()


# --- Layout ----------------------------------------------------------------

func _pace() -> float:
	return 2.0 if Store.fast else 1.0


func _d(sec: float) -> float:
	return sec / _pace()


func _wait(sec: float) -> void:
	var tw := create_tween()
	tw.tween_interval(_d(sec))
	await tw.finished


func _at(c: Control, local: Vector2) -> Vector2:
	return c.global_position - global_position + local


func _relayout() -> void:
	if g == null:
		return
	var r := Rect2(_at(space, Vector2.ZERO), space.size)
	var s := clampf(minf(r.size.y / 335.0, r.size.x / 400.0), 0.55, 1.75)
	var line := r.end.y - 30
	for b: Control in [back, front]:
		b.horizon = (line + EDGE) / (size.y + EDGE * 2)
	# The moon hangs just below the health bar on any screen
	back.moon.y = (r.position.y + EDGE + 62) / (line + EDGE)
	beast.place(Vector2(size.x / 2, line - 96 * s), s, get_viewport().get_final_transform().get_scale().x)
	front.ripple = Vector3(size.x / 2 + EDGE, 165 * s, front.ripple.z)
	if _wide():
		card_size = Vector2(minf(168, (hand_area.size.x - 70) / 8), hand_area.size.y)
	else:
		card_size = Vector2(minf(168, (hand_area.size.x - 30) / 4), (hand_area.size.y - 14) / 2)
	for c: int in views:
		views[c].setup(c, card_size)
	_arrange(true)
	piles.queue_redraw()
	var top := _at(flag, Vector2(-7, -5))
	shelf.tray = Rect2(top, Vector2(flag.size.x + 14, size.y + 60 - top.y))
	if g.phase == Game.Phase.STRIKE and not busy:
		beast.threaten(_d(0.2))


## The hand in the order it is shown.
func _sorted_hand() -> Array[int]:
	return Advice.by_number(g.hand) if Store.by_number else Advice.by_suit(g.hand)


func _slot(i: int, n: int) -> Vector2:
	var per_row := 8 if _wide() else 4
	var row := i / per_row
	var in_row := mini(per_row, n - row * per_row)
	var x := hand_area.size.x / 2 + ((i % per_row) - (in_row - 1) / 2.0) * (card_size.x + 10) - card_size.x / 2
	var y := row * (card_size.y + 14) if n > per_row else (hand_area.size.y - card_size.y) / 2
	return _at(hand_area, Vector2(x, y))


## Sends every card in hand to its place.
func _arrange(now := false) -> void:
	var h := _sorted_hand()
	for i in h.size():
		if not views.has(h[i]):
			continue
		var v: Control = views[h[i]]
		var to := _slot(i, h.size()) + Vector2(0, -12 if chosen.has(h[i]) else 0)
		if now:
			v.jump(to)
		else:
			v.haste = 17 * _pace()
			v.glide(to)


func _add_view(c: int, at: Vector2) -> Control:
	var v := CardView.new()
	cards_layer.add_child(v)
	v.setup(c, card_size)
	v.position = at - card_size / 2
	v.guarding = flag.defending
	v.tapped.connect(_on_card)
	views[c] = v
	return v


# --- Showing the state -----------------------------------------------------

## Attacking is gold, defending is red: the flag, the tray, the cards, the strike.
func _paint_phase(defend: bool, sec: float) -> void:
	flag.turn(defend, sec)
	for v: Control in views.values():
		v.guarding = defend
	var to := 1.0 if defend else 0.0
	if sec <= 0:
		shelf.heat = to
		meter.alarm = to
		return
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE)
	tw.tween_property(shelf, "heat", to, sec)
	tw.tween_property(meter, "alarm", to, sec)


## Tells the player when it is time for something else.
func _tell_phase() -> void:
	if _phase == g.phase:
		return
	_phase = g.phase
	var defend := g.phase == Game.Phase.STRIKE
	if flag.defending != defend:
		_paint_phase(defend, _d(0.3))
	banner.announce(defend, "It strikes for %d" % g.strike_now() if defend else "Your turn", _at(space, space.size / 2).y, _d(1.25))


func _show_beast() -> void:
	var id := g.beast()
	var wave := Beasts.wave_of(id)
	beast.id = id
	tide_label.text = "Tide %d of 12, %s" % [g.tide + 1, Beasts.WAVE_NAMES[wave]]
	name_label.text = Beasts.NAMES[id]
	immune_label.text = "%s, immune to %s" % [Cards.face_name(id), Cards.SUIT_NAMES[g.beast_suit()]]
	immune_icon.suit = g.beast_suit()
	immune_label.add_theme_color_override("font_color", Palette.SUIT_LIGHT[g.beast_suit()])
	meter.full = g.max_health()
	meter.health = g.health
	meter.trail = g.health
	meter.full_strike = Beasts.STRIKE[wave]
	meter.strike = g.strike_now()
	track.show_game(g)
	Sound.music("abyss" if wave == 2 else "battle")
	var tw := create_tween().set_parallel()
	tw.tween_property(back, "depth", float(wave), 1.5)
	tw.tween_property(front, "depth", float(wave), 1.5)


func _refresh() -> void:
	for c: int in views:
		var v: Control = views[c]
		v.chosen = chosen.has(c)
		if not busy:   # the crosses wait until the beast has had its turn
			v.blocked = g.phase == Game.Phase.PLAY and Cards.suit_of(c) == g.beast_suit()
		v.faded = false
		if g.phase == Game.Phase.PLAY and not chosen.is_empty() and not chosen.has(c):
			var with := chosen.duplicate()
			with.append(c)
			v.faded = g.play_problem(with) != ""
	_show_jokers()
	var warn := false
	var solid := true   # the main button is gold, unless it's only an offer
	var defend := g.phase == Game.Phase.STRIKE
	flag.note = ""
	flag.cover = 0
	meter.promise(-1, -1)
	if g.phase == Game.Phase.PLAY:
		act.text = "Attack"
		act.disabled = busy or g.play_problem(chosen) != ""
		if chosen.is_empty():
			hint.text = "Choose a card to attack with" if not g.hand.is_empty() else "No cards left. Play a joker."
		elif g.play_problem(chosen) == "":
			var p := g.preview(chosen)
			flag.note = "%d damage" % p.damage
			meter.promise(p.health_after, p.strike)
			var doom := Advice.certain_loss(g, chosen)
			warn = _explain(p, doom)
			if doom != "":
				act.text = "Attack anyway"
				solid = false
	elif g.phase == Game.Phase.STRIKE:
		var need := g.strike_now()
		var have := g.total_of(chosen)
		flag.note = "%d of %d covered" % [have, need]
		flag.cover = float(have) / need
		act.text = "Discard %d" % have if have >= need else "Discard %d of %d" % [have, need]
		act.disabled = busy or have < need
		if g.total_of(g.hand) < need:
			warn = true
			act.text = "Discard"
			hint.text = "Your hand is worth %d and it strikes for %d.\nPlay a joker!" % [g.total_of(g.hand), need]
		elif chosen.is_empty():
			act.text = "Pick for me"
			act.disabled = busy
			solid = false
			hint.text = "Discard cards worth %d or more to block it.\nOnly their numbers count now, not their suits." % need
		elif have < need:
			hint.text = "These cards will be discarded.\nYou need %d more." % (need - have)
		elif have == need:
			hint.text = "These cards will be discarded.\nThey block it exactly."
		else:
			hint.text = "These cards will be discarded.\nThey block it with %d to spare." % (have - need)
		if Advice.certain_loss(g, chosen) != "":
			warn = true
			solid = false
			act.text = "Discard anyway"
			hint.text = "This ends the game: you'd have no cards left."
	if defend:
		act.theme_type_variation = &"DefendButton" if solid else &"DefendOffer"
	else:
		act.theme_type_variation = &"MainButton" if solid else &""
	_mark_button()
	if hint.text != _said:
		_said = hint.text
		create_tween().tween_property(hint, "modulate:a", 1.0, 0.16).from(0.25)
	hint.add_theme_color_override("font_color", Palette.DANGER.lightened(0.25) if warn else Palette.PAPER)


func _mark_button() -> void:
	(act.get_child(0) as Mark).defend = flag.defending


## Says what the chosen cards will do. True if it is a warning.
func _explain(p: Dictionary, doom: String) -> bool:
	var parts: Array[String] = ["%d damage" % p.damage]
	if p.recall > 0:
		parts.append("return %d" % p.recall)
	if p.draw > 0:
		parts.append("draw %d" % p.draw)
	if p.weaken > 0 and not p.beaten:
		parts.append("strike falls to %d" % p.strike)
	hint.text = ", ".join(parts) + "."
	if doom == "strike":
		hint.text += "\nThis ends the game: you'd have %d to cover its %d." % [p.cover, p.strike]
	elif doom == "cards":
		hint.text += "\nThis ends the game: you'd have no cards left."
	elif p.clean:
		hint.text += "\nExactly enough: it joins your deck!"
	elif p.beaten:
		hint.text += "\nThat beats it."
	elif p.strike == 0:
		hint.text += "\nIt can't hurt you."
	elif p.cover < p.strike:
		if p.draw > 0:
			hint.text += "\nYou'll have %d plus what you draw to cover its %d." % [p.cover, p.strike]
		else:
			hint.text += "\nYou'd have %d to cover its %d, so you'd need a joker." % [p.cover, p.strike]
		return true
	elif p.weaken == 0:
		hint.text += "\nThen it strikes for %d." % p.strike
	return doom != ""


func _show_jokers() -> void:
	var all := Beasts.JOKERS[g.difficulty]
	joker.visible = all > 0
	joker.disabled = busy or not g.can_refresh()
	joker.text = "New hand?" if _sure > 0 else "Joker"
	joker.accessibility_name = "%s, %d left" % [joker.text, g.jokers]
	joker_row.visible = _sure <= 0
	if joker_row.get_child_count() != all:
		for k in joker_row.get_children():
			joker_row.remove_child(k)
			k.queue_free()
		for i in all:
			joker_row.add_child(Icon.new(4, 42))
	for i in all:
		joker_row.get_child(i).lit = i < g.jokers
		joker_row.get_child(i).queue_redraw()


func _count_piles() -> void:
	piles.deck = g.deck.size()
	piles.discard = g.discard.size()
	piles.top = g.discard.back() if not g.discard.is_empty() else -1


# --- Taps ------------------------------------------------------------------

## A tap anywhere while things are moving speeds them up.
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		hurry()


func hurry() -> void:
	if busy:
		Engine.time_scale = HURRY


## Keys on a computer. False if this one means nothing here.
func key(event: InputEventKey) -> bool:
	for code: int in [event.keycode, event.physical_keycode]:
		for first: int in [KEY_1, KEY_KP_1]:
			if code >= first and code < first + Beasts.HAND_LIMIT:
				var h := _sorted_hand()
				if code - first < h.size():
					_on_card(h[code - first])
				return true
	match event.keycode:
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if busy:
				hurry()
			elif not act.disabled:
				_on_act()
		KEY_J:
			_on_joker()
		KEY_S:
			_on_sort()
		_:
			return false
	return true


func _on_look(which: String) -> void:
	if busy:
		hurry()
	else:
		Sound.play("tap")
		look_wanted.emit(which)


func _on_sort() -> void:
	if busy:
		hurry()
		return
	Sound.play("deal")
	Store.by_number = not Store.by_number
	Store.save_settings()
	_arrange()


func _on_card(c: int) -> void:
	if busy:
		hurry()
		return
	if not g.hand.has(c):
		return
	_sure = 0
	_deaf = 0
	Sound.play("tap", 1.0 + Cards.number_of(c) * 0.02)
	if chosen.has(c):
		chosen.erase(c)
	elif g.phase == Game.Phase.PLAY:
		var with := chosen.duplicate()
		with.append(c)
		if g.play_problem(with) == "":
			chosen = with
		else:
			chosen = [c]
	else:
		chosen.append(c)
	_arrange()
	_refresh()


func _on_act() -> void:
	if busy or _deaf > 0:
		return
	_sure = 0
	if g.phase == Game.Phase.STRIKE and chosen.is_empty():
		chosen = Advice.cheapest_cover(g)
		_deaf = PAUSE   # so a double tap doesn't also discard them
		Sound.play("deal")
		_arrange()
		_refresh()
		return
	var cards := chosen.duplicate()
	var done := g.play(cards) if g.phase == Game.Phase.PLAY else g.take_strike(cards)
	if done:
		_committed()


func _on_joker() -> void:
	if busy or not g.can_refresh():
		return
	Sound.play("tap")
	if _sure <= 0:
		_sure = 3.0
		_refresh()
		hint.text = _joker_question()
		_deaf = PAUSE   # so a double tap doesn't spend it
		return
	if _deaf > 0:
		return
	_sure = 0
	if g.refresh():
		_committed()


func _joker_question() -> String:
	var left := g.deck.size()
	if left == 0:
		return "The deck is empty, so you'd draw nothing.\nThis ends the game. Tap again to do it."
	var draw := "draw 8"
	if left == 1:
		draw = "draw the last card"
	elif left < Beasts.HAND_LIMIT:
		draw = "draw the last %d cards" % left
	if g.hand.is_empty():
		return "D%s?\nTap again to do it." % draw.substr(1)
	return "Discard your whole hand and %s?\nTap again to do it." % draw


func _committed() -> void:
	chosen.clear()
	busy = true
	banner.dismiss()
	Store.save_run(g)
	if g.is_over():
		Store.record(g)
	for e in g.events:
		if e.kind == "challenge" and e.state == Challenge.State.DONE:
			Store.challenge_done(g.challenge.id)
	var label := act.text
	var note: String = flag.note
	var cover: float = flag.cover
	_refresh()
	act.text = label
	act.theme_type_variation = &"DefendButton" if flag.defending else &"MainButton"
	_mark_button()
	flag.note = note
	flag.cover = cover
	act.disabled = true
	hint.text = ""
	await _show(g.events.duplicate(true))


# --- Playing events back ---------------------------------------------------

func _show(list: Array) -> void:
	fx.speed = _pace()
	for e: Dictionary in list:
		match e.kind:
			"play": await _ev_play(e)
			"recall": await _ev_recall(e)
			"draw": await _ev_draw(e)
			"weaken": await _ev_weaken(e)
			"damage": await _ev_damage(e)
			"held": await _ev_held()
			"struck": await _ev_struck(e)
			"refresh": await _ev_refresh(e)
			"beaten": await _ev_beaten(e)
			"arrive": await _ev_arrive()
			"challenge": await _ev_challenge(e)
			"won": await _ev_won()
			"lost": await _ev_lost()
	busy = false
	_after()


func _after() -> void:
	Engine.time_scale = 1.0
	_deaf = PAUSE
	if _stale:
		_stale = false
		_relayout()
	_count_piles()
	goal_bar.show_goal(g.challenge)
	if g.is_over():
		finished.emit(g)
		return
	_tell_phase()
	if g.phase == Game.Phase.STRIKE:
		beast.threaten(_d(0.3))
		Sound.play("roar", randf_range(0.9, 1.1))
	_refresh()


var _attack: Array = []   # views of the cards being played


func _ripple(strength: float, sec: float) -> void:
	create_tween().tween_property(front, "ripple:z", strength, _d(sec)).set_trans(Tween.TRANS_SINE)


func _waterline() -> Vector2:
	return beast.home + Vector2(0, 100 * beast.size_scale)


## Over the beast, but low enough that what rises from here stays off the bars.
func _above(up: float) -> Vector2:
	return Vector2(beast.home.x, maxf(beast.home.y - up * beast.size_scale, _at(space, Vector2.ZERO).y + 128))


func _ev_play(e: Dictionary) -> void:
	_attack = []
	var n: int = e.cards.size()
	# On a wide screen the cards are taller, so they shrink to stay below the beast.
	var grow := 0.76 if _wide() else 1.08
	var y: float = beast.home.y + 130 * beast.size_scale
	if _wide():
		y = beast.home.y + 78 * beast.size_scale + card_size.y * grow / 2
	Sound.play("deal")
	for i in n:
		var v: Control = views[e.cards[i]]
		views.erase(e.cards[i])
		_attack.append(v)
		v.z_index = 5
		v.chosen = false
		v.faded = false
		var side := i - (n - 1) / 2.0
		var to := Vector2(size.x / 2 + side * card_size.x * grow * 0.74, y) - card_size / 2
		v.fly(to, _d(0.36), Vector2((v.position.x - to.x) * 0.25, -30), grow, side * 0.09, false, _d(i * 0.03))
	_arrange()
	await _wait(0.40 + 0.03 * n)
	if e.blocked >= 0:
		fx.add("immune", 0.85, {"at": beast.home, "suit": e.blocked})
		Sound.play("anchor", 1.6)
		await _wait(0.6)


func _ev_recall(e: Dictionary) -> void:
	var at: Vector2 = beast.home + Vector2(0, 40)
	var from: Vector2 = _at(piles, piles.discard_at())
	var to: Vector2 = _at(piles, piles.deck_at())
	fx.add("rings", 1.1, {"at": at, "color": Palette.ACCENT[3], "reach": 260.0, "suit": 3})
	Sound.play("bell")
	await _wait(0.3)
	fx.motes(from, Vector2(30, 34), to, Palette.ACCENT[3], 12 + e.n * 2, 1.0)
	var shown := mini(e.n, 10)
	for i in shown:
		_ghost(from, to, i * 0.05)
	piles.discard = maxi(0, piles.discard - e.n)
	piles.top = e.top
	await _wait(0.42 + 0.05 * shown)
	piles.deck += e.n
	await _wait(0.1)


## A small card flying between piles, face down unless `card` says which it is.
func _ghost(from: Vector2, to: Vector2, delay: float, card := -1) -> void:
	var v := CardView.new()
	v.face_up = card >= 0
	cards_layer.add_child(v)
	v.setup(maxi(0, card), piles.MINI)
	v.position = from - piles.MINI / 2
	v.visible = false
	create_tween().tween_callback(v.show).set_delay(_d(delay))
	var turn := TAU * signf(to.x - from.x)
	v.fly(to - piles.MINI / 2, _d(0.46), Vector2(0, -190), 1.0, turn, false, _d(delay)).tween_callback(v.queue_free)


func _ev_draw(e: Dictionary) -> void:
	if not _attack.is_empty():
		fx.add("rays", 1.0, {"at": beast.home + Vector2(0, 40), "color": Palette.ACCENT[1], "reach": 420.0, "suit": 1})
		Sound.play("lamp")
		await _wait(0.3)
		fx.motes(beast.home + Vector2(0, 40), Vector2(60, 60), _at(piles, piles.deck_at()), Palette.ACCENT[1], 14, 0.9)
		await _wait(0.12)
	var from: Vector2 = _at(piles, piles.deck_at())
	var h := _sorted_hand()
	_arrange()
	for i in e.cards.size():
		var c: int = e.cards[i]
		var v := _add_view(c, from)
		v.face_up = false
		v.scale = Vector2.ONE * piles.MINI.x / card_size.x
		v.rotation = -0.25
		v.z_index = 2
		v.haste = 17 * _pace()
		var to := _slot(h.find(c), h.size())
		var tw: Tween = v.fly(to, _d(0.42), Vector2(0, -90), 1.0, 0.0, true)
		tw.tween_callback(func() -> void:
			v.z_index = 0
			v.mouse_filter = Control.MOUSE_FILTER_STOP
			v.glide(to))
		piles.deck = maxi(0, piles.deck - 1)
		Sound.play("deal", 1.0 + i * 0.04)
		await _wait(0.075)
	await _wait(0.42)


func _ev_weaken(e: Dictionary) -> void:
	var at: Vector2 = beast.home + Vector2(0, -30)
	fx.add("spade", 1.05, {"at": at})
	await _wait(0.34)
	Sound.play("anchor")
	fx.impact(at, Palette.ACCENT[2], 0.25)
	_blow(0.12)
	beast.hit(0.25)
	meter.strike = e.strike
	create_tween().tween_property(meter, "bump", 0.0, _d(0.7)).from(1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fx.number(_at(meter, Vector2(meter.size.x - 84, 178)), "-%d" % e.n, Palette.ACCENT[2], 56)
	await _wait(0.5)


func _ev_damage(e: Dictionary) -> void:
	var target: Vector2 = beast.home
	var power := clampf(e.n / 20.0, 0.15, 1.0)
	if e.doubled:
		fx.add("mark", 0.95, {"at": target + Vector2(0, -30), "suit": Cards.CLUBS})
		for i in 2:
			var v: Control = _attack[i % _attack.size()]
			var from: Vector2 = v.position + card_size / 2
			fx.add("harpoon", 0.8, {"from": from, "to": target + Vector2(-34 + i * 68, -10 + i * 24)})
			Sound.play("throw", 1.0 + i * 0.12)
			# The card recoils as it throws
			var home: Vector2 = v.position
			var tw: Tween = v.free_hand()
			tw.tween_property(v, "position", home + Vector2(0, 20), _d(0.08)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.tween_property(v, "position", home, _d(0.30)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			await _wait(0.13)
		await _wait(0.12)
		Sound.play("bighit")
	else:
		for v: Control in _attack:
			var home: Vector2 = v.position
			var lean: float = v.rotation
			var tw: Tween = v.free_hand()
			tw.tween_property(v, "position", home + Vector2(0, 34), _d(0.15)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(v, "rotation", lean * 0.4, _d(0.15)).set_trans(Tween.TRANS_SINE)
			tw.tween_property(v, "position", home.lerp(target - card_size / 2, 0.8), _d(0.13)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tw.tween_property(v, "position", home, _d(0.36)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(v, "rotation", lean, _d(0.36)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		await _wait(0.27)
		fx.add("slam", 0.55, {"at": target, "color": Palette.GOLD, "tilt": randf_range(-0.35, 0.35)})
		Sound.play("bighit" if e.n >= 12 else "hit", randf_range(0.94, 1.06))
	# Impact
	_blow(power)
	Store.buzz(25 + int(35 * power))
	beast.hit(power)
	fx.impact(target, Palette.GOLD if e.doubled else Color("ffe9c4"), power)
	fx.drops(_waterline(), Palette.FOAM, 14 + int(22 * power), 420 + 420 * power)
	fx.number(_above(90), "-%d" % e.n, Palette.GOLD if e.doubled else Palette.PAPER, 84 + int(44 * power))
	var tw := create_tween()
	tw.tween_property(meter, "health", float(e.health), _d(0.24)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(meter, "trail", float(e.health), _d(0.5)).set_delay(_d(0.08)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _wait(0.6)
	_attack_to_table()
	await _wait(0.36)


## Played cards shrink into the row that stays until the beast is beaten.
func _attack_to_table() -> void:
	var n: int = piles.played.size() + _attack.size()
	var first: int = piles.played.size()
	for i in _attack.size():
		var v: Control = _attack[i]
		var to: Vector2 = _at(piles, piles.chip_at(first + i, n)) - card_size / 2
		v.fly(to, _d(0.32), Vector2(0, -24), piles.MINI.x / card_size.x).tween_callback(func() -> void:
			piles.played.append(v.card)
			piles.queue_redraw()
			v.queue_free())
	_attack = []


func _ev_held() -> void:
	beast.threaten(_d(0.24))
	Sound.play("roar", 1.3)
	await _wait(0.26)
	Sound.play("anchor", 1.2)
	fx.number(beast.home + Vector2(0, -40), "Held fast", Palette.ACCENT[2], 64)
	fx.add("shock", 0.6, {"at": beast.home, "color": Palette.ACCENT[2], "reach": 230.0})
	_blow(0.1)
	beast.settle(_d(0.45))
	await _wait(0.55)


func _ev_struck(e: Dictionary) -> void:
	var middle := _at(hand_area, hand_area.size / 2)
	var shields: Array = []
	var n: int = e.cards.size()
	for i in n:
		var v: Control = views[e.cards[i]]
		views.erase(e.cards[i])
		v.z_index = 5
		v.chosen = false
		shields.append(v)
		var side := i - (n - 1) / 2.0
		var to := Vector2(size.x / 2 + side * card_size.x * 0.55, _at(hand_area, Vector2.ZERO).y + 10 + absf(side) * 5) - Vector2(card_size.x / 2, card_size.y * 0.3)
		v.fly(to, _d(0.30), Vector2(0, -30), 1.04, side * 0.05)
	await _wait(0.24)
	await _beast_attack(middle)
	var pile: Vector2 = _at(piles, piles.discard_at())
	for i in n:
		var v: Control = shields[i]
		var bend := Vector2(randf_range(-150, 90), randf_range(-330, -210))
		v.guarding = false   # an ordinary card again on the pile
		v.fly(pile - card_size / 2, _d(0.56), bend, piles.MINI.x / card_size.x, [-TAU, TAU].pick_random(), false, _d(0.05 * i)).tween_callback(func() -> void:
			piles.add_discard(v.card)
			v.queue_free())
	_arrange()
	# Until the last card has landed on the pile
	await _wait(0.6 + 0.05 * n)


## The beast throws itself at your hand.
func _beast_attack(target: Vector2) -> void:
	Sound.play("roar", 0.85)
	beast.z_index = 4
	beast.lunge(target, _d(0.5))
	await _wait(0.5)
	Sound.play("strike")
	Store.buzz(140)
	_blow(1.25)
	fx.edges(Color(Palette.DANGER, 0.55), 0.8)
	fx.add("claws", 0.7, {"rect": Rect2(_at(hand_area, Vector2.ZERO), hand_area.size)})
	fx.sparks(target + Vector2(0, -90), Palette.DANGER.lightened(0.3), 22, 1100)
	fx.drops(target + Vector2(0, -150), Palette.FOAM, 30, 900)
	beast.settle(_d(0.6))
	await _wait(0.16)
	beast.z_index = 0


func _ev_refresh(e: Dictionary) -> void:
	Sound.play("beacon")
	fx.add("mark", 1.2, {"at": beast.home, "suit": 4})
	fx.add("rays", 1.3, {"at": beast.home, "color": Palette.GOLD, "reach": 460.0})
	fx.edges(Color(Palette.GOLD, 0.30), 1.2)
	create_tween().tween_property(back, "flare", 0.0, _d(1.6)).from(1.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var pile: Vector2 = _at(piles, piles.discard_at())
	var n: int = e.cards.size()
	for i in n:
		var v: Control = views[e.cards[i]]
		views.erase(e.cards[i])
		v.fly(pile - card_size / 2, _d(0.44), Vector2(0, -170), piles.MINI.x / card_size.x, TAU, false, _d(i * 0.04)).tween_callback(func() -> void:
			piles.add_discard(v.card)
			v.queue_free())
	await _wait(0.5 + n * 0.04)


func _ev_beaten(e: Dictionary) -> void:
	var card: int = Cards.TAMED_BASE + e.beast
	_ripple(0, 0.8)
	if e.clean:
		Sound.play("tame")
		fx.number(_above(150), "Exactly!", Palette.GOLD, 76)
		fx.add("rays", 1.4, {"at": beast.home, "color": Palette.GOLD, "reach": 460.0})
		beast.tame(_d(1.05))
		await _wait(0.34)
		fx.motes(beast.home, Vector2(120, 130) * beast.size_scale, beast.home, Palette.GOLD, 34, 1.0)
		await _wait(0.38)
		await _join_deck(card)
	else:
		Sound.play("sink")
		fx.drops(_waterline(), Palette.FOAM, 24, 520)
		beast.sink(_d(1.0))
		await _wait(0.62)
		fx.drops(_waterline(), Palette.FOAM, 42, 800)
		await _wait(0.38)
		_ghost(_waterline(), _at(piles, piles.discard_at()), 0, card)
		await _wait(0.46)
		piles.add_discard(card)
	var gone: Array[int] = piles.played.duplicate()
	piles.played.clear()
	piles.queue_redraw()
	for i in gone.size():
		_ghost(_at(piles, piles.chip_at(i, gone.size())), _at(piles, piles.discard_at()), i * 0.03, gone[i])
	await _wait(0.48 + 0.03 * gone.size())
	for c in gone:
		piles.add_discard(c)


## The gold gathers into the beast's own card, which goes on top of the deck.
func _join_deck(card: int) -> void:
	var v := CardView.new()
	cards_layer.add_child(v)
	v.setup(card, card_size)
	v.z_index = 6
	v.position = beast.home - card_size / 2
	v.scale = Vector2.ONE * 0.1
	fx.add("halo", 0.8, {"at": beast.home, "color": Palette.GOLD, "reach": 330.0})
	var tw: Tween = v.free_hand()
	tw.tween_property(v, "scale", Vector2.ONE * 1.12, _d(0.34)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await _wait(0.62)
	v.fly(_at(piles, piles.deck_at()) - card_size / 2, _d(0.5), Vector2(0, -130), piles.MINI.x / card_size.x, 0.0, true)
	await _wait(0.5)
	v.queue_free()
	piles.deck += 1
	fx.sparks(_at(piles, piles.deck_at()), Palette.GOLD, 14, 480)


func _ev_arrive() -> void:
	_show_beast()
	Sound.play("arrive")
	var tw := create_tween().set_parallel()
	for pair: Array in [[name_label, 0.0], [immune_row, 0.18]]:
		var l: Control = pair[0]
		l.modulate.a = 0
		l.offset_transform_position = Vector2(0, 18)
		tw.tween_property(l, "modulate:a", 1.0, _d(0.45)).set_delay(_d(pair[1]))
		tw.tween_property(l, "offset_transform_position", Vector2.ZERO, _d(0.55)).set_delay(_d(pair[1])).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for bar in ["health", "trail"]:
		tw.tween_property(meter, bar, float(g.max_health()), _d(0.8)).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	meter.health = 0
	meter.trail = 0
	beast.rise(_d(1.05))
	_ripple(1, 1.0)
	fx.drops(_waterline(), Palette.FOAM, 26, 520)
	await _wait(0.3)
	fx.drops(_waterline(), Palette.FOAM, 30, 760)
	await _wait(0.8)


## The challenge has moved on, or has been decided.
func _ev_challenge(e: Dictionary) -> void:
	goal_bar.turn(g.challenge, e.have, e.state, _d(0.4))
	var star := _at(goal_bar, goal_bar.star_at())
	var middle: float = _at(space, space.size / 2).y
	match int(e.state):
		Challenge.State.OPEN:
			Sound.play("bell", 1.5)
			fx.sparks(star, Palette.ACCENT[2], 10, 420)
			await _wait(0.5)
		Challenge.State.DONE:
			Sound.play("tame")
			fx.edges(Color(Palette.ACCENT[3], 0.35), 1.2)
			fx.sparks(star, Palette.ACCENT[3], 22, 640)
			fx.motes(Vector2(size.x / 2, middle), Vector2(size.x * 0.3, 60), star, Palette.ACCENT[3], 30, 1.1)
			banner.tell_goal(e.state, g.challenge.name(), middle, _d(1.8))
			await _wait(1.8)
		Challenge.State.MISSED:
			Sound.play("anchor", 0.8)
			banner.tell_goal(e.state, "The game goes on as usual.", middle, _d(1.5))
			await _wait(1.5)


func _ev_won() -> void:
	track.show_game(g)
	Sound.music("")
	Sound.play("win")
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(back, "dawn", 1.0, 2.6)
	tw.tween_property(front, "dawn", 1.0, 2.6)
	await _wait(2.8)


func _ev_lost() -> void:
	track.show_game(g)
	Sound.music("")
	var useless := "\nThe deck is empty, so a joker can't help." if g.jokers > 0 else ""
	if not g.hand.is_empty():
		hint.text = "Your hand is worth %d. It strikes for %d." % [g.total_of(g.hand), g.strike_now()] + useless
		await _wait(0.9)
		await _beast_attack(_at(hand_area, hand_area.size / 2))
	else:
		hint.text = "No cards left to play." + useless
		await _wait(0.9)
	Sound.play("lose")
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(back, "light", 0.0, 0.9)
	tw.tween_property(cards_layer, "modulate", Color(0.35, 0.4, 0.5), 1.1)
	await _wait(1.5)
