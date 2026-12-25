extends Control
## The main menu, every pop-up panel, and moving between screens.

const Game := preload("res://engine/game.gd")
const Beasts := preload("res://engine/beasts.gd")
const Cards := preload("res://engine/cards.gd")
const Advice := preload("res://engine/advice.gd")
const Palette := preload("res://ui/palette.gd")
const Look := preload("res://ui/theme.gd")
const Icon := preload("res://ui/icon.gd")
const CardRow := preload("res://ui/card_row.gd")
const Track := preload("res://ui/track.gd")
const Layout := preload("res://ui/layout.gd")
const Challenge := preload("res://engine/challenge.gd")
const Star := preload("res://ui/goal_star.gd")
const TableScene := preload("res://ui/table.tscn")

var on_phone := OS.has_feature("mobile")
var table: Control
var panels: Array[Control] = []
var _time := 0.0
var _frames := 0      # drawn since _since, to see whether this phone keeps up
var _since := 0
var _slow := 0
var _told := false    # that saving doesn't work
var _water: Tween     # the veil's one mover

@onready var menu: Control = $Menu
@onready var back: Control = $Back
@onready var continue_button: Button = %Continue
@onready var new_button: Button = %New
@onready var beast: Node2D = $Back/Beast
@onready var sea: Control = $Back/Sea
@onready var veil: ColorRect = $Veil

## How far the water covers the screen: 0 not at all, 1 completely.
var _level := 0.0:
	set(v):
		_level = v
		veil.visible = v > 0
		(veil.material as ShaderMaterial).set_shader_parameter("level", v)


func _ready() -> void:
	theme = Look.make()
	_wire(continue_button, _continue)
	_wire(new_button, _choose_level)
	_wire(%Challenges, _challenges)
	_wire(%Help, _help)
	_wire(%Settings, _settings)
	for b: Button in %Buttons.get_children():
		Look.lively(b)
	_show_menu()
	get_window().size_changed.connect(_rescale)
	resized.connect(_fit)
	_rescale()
	_fit()
	# The water drains away, the title rises, and the buttons follow.
	_level = 1
	_dark(false, 1.0)
	_appear(%Title, 0.35, 0.8)
	var delay := 0.55
	for c: Control in %Buttons.get_children():
		_appear(c, delay, 0.45)
		delay += 0.08


## Fades in while rising into place.
func _appear(c: Control, delay: float, sec: float) -> void:
	c.offset_transform_enabled = true
	c.offset_transform_position = Vector2(0, 30)
	c.modulate.a = 0
	var tw := c.create_tween().set_parallel()
	tw.tween_property(c, "modulate:a", 1.0, sec).set_delay(delay).set_trans(Tween.TRANS_SINE)
	tw.tween_property(c, "offset_transform_position", Vector2.ZERO, sec * 1.2).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## A phone that can't keep up draws fewer pixels: smooth matters more than sharp.
## Called with the speed over each second; three slow ones in a row decide it.
func _judge_speed(fps: float, screen_rate: float) -> void:
	var enough := minf(45, screen_rate * 0.75) if screen_rate > 0 else 45.0
	_slow = _slow + 1 if fps < enough else 0
	if _slow == 3 and get_window().content_scale_mode != Window.CONTENT_SCALE_MODE_VIEWPORT:
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		_fit()


func _count_frame() -> void:
	var now := Time.get_ticks_msec()
	_frames += 1
	if now - _since >= 1000:
		# A gap means the game was in the background, not slow
		if now - _since < 1500:
			_judge_speed(_frames * 1000.0 / (now - _since), DisplayServer.screen_get_refresh_rate())
		_since = now
		_frames = 0


func _process(delta: float) -> void:
	if OS.has_feature("mobile"):
		_count_frame()
	if Store.trouble and not _told and panels.is_empty() and not veil.visible and not (table and table.busy):
		_told = true
		_warn_unsaved()
	if veil.visible:
		_time += delta
		var m := veil.material as ShaderMaterial
		m.set_shader_parameter("t", _time)
		m.set_shader_parameter("size", veil.size)


func _wire(b: Button, what: Callable) -> void:
	b.pressed.connect(func() -> void:
		Sound.play("tap")
		what.call())


## Space taken by notches and rounded corners: left, top, right, bottom.
func insets() -> Vector4:
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var s := Rect2(DisplayServer.get_display_safe_area())
	var w := Vector2(DisplayServer.window_get_size())
	if s.size.x <= 0 or w.x <= 0:
		return Vector4.ZERO
	var k := size.x / w.x
	return Vector4(maxf(0, s.position.x), maxf(0, s.position.y), maxf(0, w.x - s.end.x), maxf(0, w.y - s.end.y)) * k


func _rescale() -> void:
	var base := Layout.base_for(get_window().size)
	if get_window().content_scale_size != base:
		get_window().content_scale_size = base


func _fit() -> void:
	var i := insets()
	var wide := size.x >= Layout.WIDE_FROM
	var left := maxf(60, size.x * 0.07) if wide else 60.0
	$Menu/Safe.add_theme_constant_override("margin_left", int(left))
	$Menu/Safe.add_theme_constant_override("margin_right", int(size.x - left - 560) if wide else 60)
	$Menu/Safe.add_theme_constant_override("margin_top", int(40 + i.y))
	$Menu/Safe.add_theme_constant_override("margin_bottom", int(48 + i.w))
	# Tonight's beast stands in the sea, clear of the title and the buttons.
	var line: float = size.y * sea.horizon + 6
	var s := clampf((line - (70.0 if wide else 340.0 + i.y)) / 331, 0.6, 1.45)
	var at := Vector2(size.x * (0.56 if wide else 0.40), line - 96 * s)
	beast.place(at, s, get_viewport().get_final_transform().get_scale().x)
	sea.ripple = Vector3(at.x, 165 * s, 1)
	if table:
		table.set_insets(i)


func _show_menu() -> void:
	menu.show()
	back.show()
	back.process_mode = Node.PROCESS_MODE_INHERIT
	var run := Store.load_run()
	beast.id = run.beast() if run else randi() % 12
	beast.show()
	# Always there, so players can see that a game can be continued.
	continue_button.disabled = run == null
	continue_button.text = "Continue: %s" % (_where(run) if run else "no saved game")
	# Only one solid button at a time: the likeliest next step.
	continue_button.theme_type_variation = &"MainButton" if run else &""
	new_button.theme_type_variation = &"" if run else &"MainButton"
	%Challenges.text = "Challenges" if Store.done.is_empty() else "Challenges: %d of %d done" % [Store.done.size(), Challenge.ALL.size()]
	Sound.music("menu")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not _step_back():
		get_tree().quit()


## On a computer: Esc does what the back button does on a phone, except quit.
## Enter and Space press the gold button. The table knows the other keys.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:
		return   # meant for the browser or the computer
	var used := true
	if event.keycode == KEY_ESCAPE:
		_step_back()
	elif _changing():
		pass
	elif table and panels.is_empty():
		used = table.key(event)
	elif event.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_press_gold(panels.back() if not panels.is_empty() else menu)
	else:
		used = false
	if used:
		get_viewport().set_input_as_handled()


func _press_gold(from: Control) -> void:
	if from.has_meta("guarded"):
		return
	for b: Button in from.find_children("*", "Button", true, false):
		if b.theme_type_variation == &"MainButton" and b.is_visible_in_tree() and not b.disabled:
			b.pressed.emit()
			return


## The screen is dark between the menu and the table. Until it is light again,
## nothing else may be opened: a quick second tap would deal the same game twice.
func _changing() -> bool:
	return veil.mouse_filter == Control.MOUSE_FILTER_STOP


## Closes the top panel, or pauses. False if there is nothing to go back from.
func _step_back() -> bool:
	if _changing():
		return true
	if not panels.is_empty():
		if panels.back().get_meta("closable"):
			close_panel()
	elif table:
		_pause()
	else:
		return false
	return true


# --- Voyages ---------------------------------------------------------------

func _where(run: Game) -> String:
	return "tide %d, %s" % [run.tide + 1, Beasts.DIFFICULTY_NAMES[run.difficulty]]


func _continue() -> void:
	if _changing():
		return
	var run := Store.load_run()
	if run:
		_open_table(run, false)
	else:
		_show_menu()


## A new game on this level. With random challenges on, it first shows which one came up.
func _choose(level: int) -> void:
	if _changing():
		return
	if Store.challenges:
		_show_goal(level, Challenge.make(Challenge.pick(level, Store.recent, randi()), level))
	else:
		_start(level)


func _start(level: int, goal: Challenge = null) -> void:
	if _changing():
		return
	Store.last_level = level
	Store.save_settings()
	var g := Game.new()
	g.start(randi() ^ (int(Time.get_unix_time_from_system()) << 20), level)
	if goal:
		g.challenge = goal
		Store.challenge_begun(goal.id)
	Store.save_run(g)
	_open_table(g, true)


func _open_table(g: Game, fresh: bool) -> void:
	if _changing():
		return
	await _dark(true)
	_drop_panels()
	if table:
		table.queue_free()
	menu.hide()
	back.hide()
	back.process_mode = Node.PROCESS_MODE_DISABLED
	table = TableScene.instantiate()
	add_child(table)
	move_child(table, veil.get_index())
	table.set_insets(insets())
	table.pause_wanted.connect(_pause)
	table.look_wanted.connect(_look)
	table.finished.connect(_result)
	# Building the table takes a moment; the water drains once that is done.
	for i in 3:
		await get_tree().process_frame
	_dark(false)
	table.begin(g, fresh)


func _to_menu() -> void:
	if _changing():
		return
	await _dark(true)
	_drop_panels()
	if table:
		table.queue_free()
		table = null
	_show_menu()
	_dark(false)


func _dark(on: bool, sec := 0.0) -> void:
	veil.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	veil.show()   # now, not with the first drop: a hidden veil stops no taps
	if _water:
		_water.kill()
	_water = create_tween()
	_water.tween_property(self, "_level", 1.0 if on else 0.0, sec if sec > 0 else (0.42 if on else 0.6)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if on:
		await _water.finished


# --- Panels ----------------------------------------------------------------

## Opens a pop-up and returns the column to fill.
func open_panel(title: String, closable := true, wide := 660.0) -> VBoxContainer:
	Engine.time_scale = 1.0   # whatever was being hurried along
	var shade := ColorRect.new()
	shade.color = Color(Palette.NIGHT, 0.72)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.set_meta("closable", closable)
	add_child(shade)
	move_child(shade, veil.get_index())
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.add_child(center)
	var box := PanelContainer.new()
	box.custom_minimum_size.x = minf(size.x - 48, wide)
	center.add_child(box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	box.add_child(col)
	var t := Label.new()
	t.text = title
	t.theme_type_variation = &"TitleLabel"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	panels.append(shade)
	shade.set_meta("box", box)
	box.offset_transform_enabled = true
	box.offset_transform_scale = Vector2.ONE * 0.94
	box.offset_transform_position = Vector2(0, 34)
	shade.modulate.a = 0
	var tw := shade.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(shade, "modulate:a", 1.0, 0.18)
	tw.tween_property(box, "offset_transform_scale", Vector2.ONE, 0.30)
	tw.tween_property(box, "offset_transform_position", Vector2.ZERO, 0.30)
	if closable:
		shade.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and panels.back() == shade:
				close_panel())
	else:
		_guard(shade)
	return col


## For a moment a panel that appears by itself ignores taps and keys, which were
## meant for whatever was there before.
func _guard(shade: Control) -> void:
	var glass := Control.new()
	glass.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(glass)
	shade.set_meta("guarded", true)
	shade.create_tween().tween_callback(func() -> void:
		shade.remove_meta("guarded")
		glass.queue_free()).set_delay(0.6)


func close_panel() -> void:
	if panels.is_empty():
		return
	var shade: Control = panels.pop_back()
	shade.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var tw := shade.create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(shade, "modulate:a", 0.0, 0.13)
	tw.tween_property(shade.get_meta("box"), "offset_transform_scale", Vector2.ONE * 0.97, 0.13)
	tw.chain().tween_callback(shade.queue_free)


## All at once, while the screen is covered.
func _drop_panels() -> void:
	while not panels.is_empty():
		(panels.pop_back() as Control).queue_free()


func _button(col: Container, text: String, what: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ACCESSIBILITY
	b.custom_minimum_size.y = 92
	if main:
		b.theme_type_variation = &"MainButton"
	_wire(b, what)
	Look.lively(b)
	col.add_child(b)
	return b


func _text(col: Container, text: String, strong := false, fs := 28) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", fs)
	if strong:
		l.theme_type_variation = &"StrongLabel"
	col.add_child(l)
	return l


func _center(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


func _choose_level() -> void:
	var col := open_panel("New game")
	var run := Store.load_run()
	if run:
		_center(_text(col, "This replaces your saved game (%s)." % _where(run)))
	_toggle(col, "Random challenge", Store.challenges, func(on: bool) -> void: Store.challenges = on)
	_center(_text(col, "One extra goal. The rules stay the same.", false, 24))
	var about := ["2 jokers", "1 joker", "No jokers"]
	for level in 3:
		var n := level
		_button(col, "%s: %s" % [Beasts.DIFFICULTY_NAMES[level], about[level]], func() -> void: _choose(n), level == Store.last_level)
		if Store.voyages[level] > 0:
			_center(_text(col, _record(level), false, 24))
	_center(_text(col, "A joker swaps your whole hand for 8 new cards.", false, 26))


## The challenge that came up, before the game begins.
func _show_goal(level: int, goal: Challenge) -> void:
	var col := open_panel("Your challenge")
	var star := Star.new(Challenge.State.OPEN, 150)
	star.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(star)
	star.offset_transform_enabled = true
	var tw := star.create_tween().set_parallel()
	tw.tween_property(star, "offset_transform_scale", Vector2.ONE, 0.7).from(Vector2.ONE * 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(star, "offset_transform_rotation", 0.0, 0.8).from(-1.9).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	Sound.play("lamp")
	_center(_text(col, goal.name(), true, 42))
	_center(_text(col, goal.how()))
	_button(col, "Start", func() -> void: _start(level, goal), true)
	_button(col, "Play without it", func() -> void: _start(level))
	_center(_text(col, "You'll see it above the beast's name the whole game. Missing it doesn't end the game.", false, 26))
	_guard(panels.back())   # so a double tap on the level doesn't start it unread


## The star, the challenge, and a line about it.
func _goal_row(col: Container, goal: Challenge, line: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.add_child(Star.new(goal.state, 64))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 2)
	row.add_child(words)
	_text(words, goal.name(), true, 30)
	_text(words, line, false, 26)
	col.add_child(row)


func _goal_so_far(goal: Challenge) -> String:
	match goal.state:
		Challenge.State.DONE:
			return "Done!"
		Challenge.State.MISSED:
			return "Missed. The game goes on as usual."
	return "Not done yet." if goal.goal == 1 else "%s so far." % goal.count_text()


## Every challenge there is, and which ones have been done.
func _challenges() -> void:
	var outer := open_panel("Challenges", true, 900)
	_toggle(outer, "Random challenge", Store.challenges, func(on: bool) -> void: Store.challenges = on)
	var level: int = Store.last_level
	_center(_text(outer, "%d of %d done. With this on, each new game gets one at random. The numbers depend on the level; these are for %s." % [Store.done.size(), Challenge.ALL.size(), Beasts.DIFFICULTY_NAMES[level]], false, 26))
	var col := _scroll(outer, 560)
	for id: String in Challenge.ALL:
		var goal: Challenge = Challenge.make(id, level)
		var times: int = Store.done.get(id, 0)
		if times > 0:
			goal.state = Challenge.State.DONE
		var line := goal.how()
		if Challenge.ALL[id].n[Beasts.HARD] == 0:
			line += " Not on Hard."
		if times > 0:
			line += " Done %s." % ("once" if times == 1 else "%d times" % times)
		_goal_row(col, goal, line)
	_button(outer, "Close", close_panel, true)


## A column that scrolls, `others` high enough to leave room for the rest of the panel.
func _scroll(outer: Container, others: float) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(size.y - others, 900)
	outer.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 16)
	scroll.add_child(col)
	return col


func _record(level: int) -> String:
	var n: int = Store.voyages[level]
	var line := "%d of %d %s won" % [Store.wins[level], n, "game" if n == 1 else "games"]
	if Store.wins[level] == 0 and Store.best[level] >= 0:
		line += ". Best: %d of 12 beasts" % Store.best[level]
	return line


func _pause() -> void:
	if not panels.is_empty():
		return
	var col := open_panel("Paused")
	if table.g and table.g.challenge:
		_goal_row(col, table.g.challenge, _goal_so_far(table.g.challenge))
	_button(col, "Keep playing", close_panel, true)
	_button(col, "How to play", _help)
	_button(col, "Settings", _settings)
	_button(col, "Main menu", _to_menu)
	_center(_text(col, "This game isn't being saved. If you close it, it will be lost." if Store.trouble
		else "Your game is saved after every move. You can close it and continue later.", false, 26))


func _warn_unsaved() -> void:
	var col := open_panel("Saving isn't working")
	_center(_text(col, "You can keep playing, but the game will be lost when you close it."))
	_center(_text(col, "Your browser isn't keeping data for this page. A private window does that, and so does a setting that blocks cookies or site data." if OS.has_feature("web")
		else "The storage may be full.", false, 26))
	_button(col, "OK", close_panel, true)


## What is in a pile. Discards are face up. The deck's cards are those not in
## sight anywhere else, so only their order is a secret.
func _look(which: String) -> void:
	if not panels.is_empty():
		return
	var g: Game = table.g
	if which == "goal":
		var about := open_panel("Your challenge")
		_goal_row(about, g.challenge, _goal_so_far(g.challenge))
		_center(_text(about, g.challenge.how()))
		_button(about, "Keep playing", close_panel, true)
		return
	var deck := which == "deck"
	var cards: Array[int] = Advice.left_in_deck(g) if deck else Advice.by_suit(g.discard)
	var col := open_panel("The deck" if deck else "Discard pile")
	if cards.is_empty():
		_center(_text(col, "The deck is empty. Hearts put discards back under it." if deck else "Nothing has been discarded yet."))
	else:
		_center(_text(col, ("%d still to be drawn. This is not their order." if deck else "%d discarded. Hearts return some at random.") % cards.size(), false, 26))
	for suit in 4:
		var mine: Array[int] = cards.filter(func(c: int) -> bool: return Cards.suit_of(c) == suit)
		if not mine.is_empty():
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 16)
			row.add_child(Icon.new(suit, 46))
			row.add_child(CardRow.new(mine))
			col.add_child(row)
	_button(col, "Done", close_panel, true)


func _settings() -> void:
	var col := open_panel("Settings")
	_slider(col, "Music", Store.music, func(v: float) -> void:
		Store.music = v
		Sound.apply_volume())
	var fx_slider := _slider(col, "Sound effects", Store.effects, func(v: float) -> void:
		Store.effects = v
		Sound.apply_volume())
	fx_slider.drag_ended.connect(func(_changed: bool) -> void: Sound.play("hit"))
	if on_phone:
		_toggle(col, "Vibration", Store.vibration, func(on: bool) -> void:
			Store.vibration = on
			Store.buzz(60))
	_toggle(col, "Fast animations", Store.fast, func(on: bool) -> void: Store.fast = on)
	_button(col, "Done", close_panel, true)


func _slider(col: Container, title: String, value: float, changed: Callable) -> HSlider:
	var row := HBoxContainer.new()
	col.add_child(row)
	_text(row, title, true, 30)
	var pct := Label.new()
	pct.text = "%d%%" % roundi(value * 100)
	row.add_child(pct)
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.01
	s.value = value
	s.custom_minimum_size.y = 64
	s.focus_mode = Control.FOCUS_NONE
	s.accessibility_name = title
	s.value_changed.connect(func(v: float) -> void:
		pct.text = "%d%%" % roundi(v * 100)
		changed.call(v))
	s.drag_ended.connect(func(_c: bool) -> void: Store.save_settings())
	col.add_child(s)
	return s


func _toggle(col: Container, title: String, value: bool, changed: Callable) -> void:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_ACCESSIBILITY
	b.button_pressed = value
	b.custom_minimum_size.y = 84
	b.text = "%s: %s" % [title, "on" if value else "off"]
	b.toggled.connect(func(on: bool) -> void:
		b.text = "%s: %s" % [title, "on" if on else "off"]
		Sound.play("tap")
		changed.call(on)
		Store.save_settings())
	Look.lively(b)
	col.add_child(b)


func _help() -> void:
	var outer := open_panel("How to play", true, 900)
	var col := _scroll(outer, 420)
	_text(col, "You play with a normal deck of cards. The face cards are twelve beasts that rise from the sea, one at a time: first the jacks, then the queens, then the kings. Beat them all. Your hand is both your weapon and your shield.")
	_text(col, "Attack: the gold screen", true, 34)
	_text(col, "Attack with a card. Its number is the damage, and its suit adds a power worth the same number. An ace counts as 1.")
	var powers := ["Clubs: the damage counts twice.", "Diamonds: draw that many cards, up to 8 in hand.",
		"Spades: this beast's strike drops by that much until it is beaten.", "Hearts: that many random discards go back under the deck."]
	for suit in 4:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.add_child(Icon.new(suit, 60))
		_text(row, powers[suit])
		col.add_child(row)
	_text(col, "Defend: the red screen", true, 34)
	_text(col, "If the beast is still up, it strikes. Discard cards that add up to its strike or more. Only the numbers count here: suits have no power. If you can't, the light goes out and the game ends.")
	_text(col, "Playing cards together", true, 34)
	_example(col, [Cards.crew(0, 3), Cards.crew(1, 3), Cards.crew(3, 3)], "Cards with the same number, if they add up to 10 or less.")
	_example(col, [Cards.crew(2, 1), Cards.crew(3, 7)], "Or an ace with any one other card.")
	_text(col, "The numbers are added, and every suit uses the total.")
	_text(col, "Immunity", true, 34)
	_text(col, "Each beast ignores the power of its own suit. Those cards are crossed out. They still do their plain damage.")
	_text(col, "Beaten beasts", true, 34)
	_example(col, [Cards.TAMED_BASE, Cards.TAMED_BASE + 7, Cards.TAMED_BASE + 8], "Draw a beast you have beaten and it fights for you: a jack is worth 10, a queen 15 and a king 20.")
	_text(col, "Bring a beast to exactly 0 and it goes on top of your deck. Go past 0 and it goes to the discard pile. Cards you played stay on the table until the beast is beaten, then they are discarded.")
	_text(col, "Jokers", true, 34)
	_text(col, "A joker discards your hand and draws 8 new cards. Use it before you attack or before you take a strike.")
	_text(col, "Challenges", true, 34)
	_text(col, "Switch on Random challenge when you start a new game to get an extra goal, different each time. It stays above the beast's name with your progress, and you can %s it to read it again. It changes no rules, and missing it doesn't end the game." % ("tap" if on_phone else "click"))
	_text(col, "Good to know", true, 34)
	_text(col, "The deck is never reshuffled on its own, so save some diamonds and hearts. If you have no cards to play and no jokers, the game ends.")
	_text(col, "%s the deck or the discard pile to look through it. %s anywhere during an animation to speed it up." % (["Tap", "Tap"] if on_phone else ["Click", "Click"]))
	if not on_phone:
		_text(col, "Keys", true, 34)
		_text(col, "1 to 8: choose a card\nEnter or Space: attack, discard, or speed up\nJ: joker\nS: sort your hand\nEsc: pause")
	_button(outer, "Got it", close_panel, true)


## A few cards with a line about them.
func _example(col: Container, cards: Array[int], text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var shown := CardRow.new(cards, true)
	shown.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(shown)
	_text(row, text).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_child(row)


func _result(g: Game) -> void:
	var won: bool = g.phase == Game.Phase.WON
	var col := open_panel("The light held" if won else "The light went out", false)
	var level: String = Beasts.DIFFICULTY_NAMES[g.difficulty]
	var line := ""
	if won:
		var medal: String = ["Gold", "Silver", "Bronze"][g.jokers_used]
		line = "All twelve beasts beaten on %s.\n%s light: %s." % [level, medal, ["no jokers used", "one joker used", "two jokers used"][g.jokers_used]]
	else:
		line = "%s ended your game at tide %d of 12, on %s." % [Beasts.NAMES[g.beast()], g.tide + 1, level]
	var trail := Track.new()
	trail.show_game(g)
	col.add_child(trail)
	_center(_text(col, line, false, 30))
	if g.challenge:
		var done: bool = g.challenge.state == Challenge.State.DONE
		_goal_row(col, g.challenge, "Challenge done!" if done else ("Not done this time." if g.challenge.have == 0 else "Not done this time: %d of %d." % [g.challenge.have, g.challenge.goal]))
	if Store.new_best and not won:
		_center(_text(col, "Your best yet on %s!" % level, true, 30)).add_theme_color_override("font_color", Palette.GOLD)
	_center(_text(col, "Turns taken: %d\nExact finishes: %d\n%s: %s" % [g.turns_total, g.clean_total, level, _record(g.difficulty)]))
	var lvl := g.difficulty
	_button(col, "Play again", func() -> void: _choose(lvl), true)
	_button(col, "Main menu", _to_menu)
