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
const Layout := preload("res://ui/layout.gd")
const TableScene := preload("res://ui/table.tscn")

var on_phone := OS.has_feature("mobile")
var table: Control
var panels: Array[Control] = []

@onready var menu: Control = $Menu
@onready var back: Control = $Back
@onready var continue_button: Button = %Continue
@onready var new_button: Button = %New
@onready var veil: ColorRect = $Veil


func _ready() -> void:
	theme = Look.make()
	_wire(continue_button, _continue)
	_wire(new_button, _choose_level)
	_wire(%Help, _help)
	_wire(%Settings, _settings)
	_show_menu()
	get_window().size_changed.connect(_rescale)
	resized.connect(_fit)
	_rescale()
	_fit()
	# The title rises out of the dark, then the buttons follow.
	veil.color.a = 1
	create_tween().tween_property(veil, "color:a", 0.0, 0.9)
	var delay := 0.35
	for b: Control in %Buttons.get_children():
		b.modulate.a = 0
		create_tween().tween_property(b, "modulate:a", 1.0, 0.4).set_delay(delay)
		delay += 0.09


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
	if table:
		table.set_insets(i)


func _show_menu() -> void:
	menu.show()
	back.show()
	var run := Store.load_run()
	continue_button.visible = run != null
	if run:
		continue_button.text = "Continue: tide %d, %s" % [run.tide + 1, Beasts.DIFFICULTY_NAMES[run.difficulty]]
	# Only one solid button at a time: the likeliest next step.
	new_button.theme_type_variation = &"" if run else &"MainButton"
	Sound.music("menu")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and not _step_back():
		get_tree().quit()


## On a computer: Esc does what the back button does on a phone, except quit.
## Enter and Space press the gold button. The table knows the other keys.
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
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


## The screen is dark between the menu and the table.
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

func _continue() -> void:
	var run := Store.load_run()
	if run:
		_open_table(run, false)
	else:
		_show_menu()


func _start(level: int) -> void:
	Store.last_level = level
	Store.save_settings()
	var g := Game.new()
	g.start(randi() ^ (int(Time.get_unix_time_from_system()) << 20), level)
	Store.save_run(g)
	_open_table(g, true)


func _open_table(g: Game, fresh: bool) -> void:
	await _dark(true)
	_drop_panels()
	if table:
		table.queue_free()
	menu.hide()
	back.hide()
	table = TableScene.instantiate()
	add_child(table)
	move_child(table, veil.get_index())
	table.set_insets(insets())
	table.pause_wanted.connect(_pause)
	table.look_wanted.connect(_look)
	table.finished.connect(_result)
	_dark(false)
	table.begin(g, fresh)


func _to_menu() -> void:
	await _dark(true)
	_drop_panels()
	if table:
		table.queue_free()
		table = null
	_show_menu()
	_dark(false)


func _dark(on: bool) -> void:
	veil.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(veil, "color:a", 1.0 if on else 0.0, 0.28)
	await tw.finished


# --- Panels ----------------------------------------------------------------

## Opens a pop-up and returns the column to fill.
func open_panel(title: String, closable := true) -> VBoxContainer:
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
	box.custom_minimum_size.x = minf(size.x - 48, 660)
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
	shade.modulate.a = 0
	create_tween().tween_property(shade, "modulate:a", 1.0, 0.16)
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
	if not panels.is_empty():
		(panels.pop_back() as Control).queue_free()


func _drop_panels() -> void:
	while not panels.is_empty():
		close_panel()


func _button(col: Container, text: String, what: Callable, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_ACCESSIBILITY
	b.custom_minimum_size.y = 92
	if main:
		b.theme_type_variation = &"MainButton"
	_wire(b, what)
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


func _center(l: Label) -> void:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _choose_level() -> void:
	var col := open_panel("New voyage")
	if Store.load_run():
		_center(_text(col, "This replaces the voyage you haven't finished."))
	var about := ["2 jokers", "1 joker", "No jokers"]
	for level in 3:
		var n := level
		_button(col, "%s: %s" % [Beasts.DIFFICULTY_NAMES[level], about[level]], func() -> void: _start(n), level == Store.last_level)
	_center(_text(col, "A joker swaps your whole hand for 8 new cards.", false, 26))


func _pause() -> void:
	if not panels.is_empty():
		return
	var col := open_panel("Paused")
	_button(col, "Keep playing", close_panel, true)
	_button(col, "How to play", _help)
	_button(col, "Settings", _settings)
	_button(col, "Main menu", _to_menu)
	_center(_text(col, "Your voyage is saved after every move.", false, 26))


## What is in a pile. Discards are face up. The deck's cards are those not in
## sight anywhere else, so only their order is a secret.
func _look(which: String) -> void:
	if not panels.is_empty():
		return
	var g: Game = table.g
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
	col.add_child(b)


func _help() -> void:
	var outer := open_panel("How to play")
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size.y = minf(size.y - 420, 900)
	outer.add_child(scroll)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 16)
	scroll.add_child(col)
	_text(col, "You play with a normal deck of cards. The jacks, queens and kings are twelve beasts that rise from the sea, one at a time: first the jacks, then the queens, then the kings. Beat them all before you run out of cards. Your hand is both your weapon and your shield.")
	_text(col, "Your turn", true, 34)
	_text(col, "Attack with a card. Its number is the damage, and its suit adds a power worth the same number. An ace counts as 1.")
	var powers := ["Clubs: the damage counts twice.", "Diamonds: draw that many cards, up to 8 in hand.",
		"Spades: this beast's strike drops by that much until it is beaten.", "Hearts: that many random discards go back under the deck."]
	for suit in 4:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		row.add_child(Icon.new(suit, 60))
		_text(row, powers[suit])
		col.add_child(row)
	_text(col, "Its turn", true, 34)
	_text(col, "If the beast is still up, it strikes. Discard cards that add up to its strike or more. If you can't, the light goes out and the voyage ends.")
	_text(col, "Playing cards together", true, 34)
	_text(col, "Play cards with the same number if they add up to 10 or less, like 3, 3 and 3. Or play an ace with any one other card. The numbers are added, and every suit uses the total.")
	_text(col, "Immunity", true, 34)
	_text(col, "Each beast ignores the power of its own suit. Those cards are crossed out. They still do their plain damage.")
	_text(col, "Beaten beasts", true, 34)
	_text(col, "Bring a beast to exactly 0 and it goes on top of your deck. Go past 0 and it goes to the discard pile. Once drawn, it fights for you: a jack is worth 10, a queen 15 and a king 20. Cards you played stay on the table until the beast is beaten, then they are discarded.")
	_text(col, "Jokers", true, 34)
	_text(col, "A joker discards your hand and draws 8 new cards. Use it before you attack or before you take a strike.")
	_text(col, "Good to know", true, 34)
	_text(col, "The deck is never reshuffled on its own, so save some diamonds and hearts. If you have no cards to play and no jokers, the voyage ends.")
	_button(outer, "Got it", close_panel, true)


func _result(g: Game) -> void:
	var won: bool = g.phase == Game.Phase.WON
	var col := open_panel("The light held" if won else "The light went out", false)
	var level: String = Beasts.DIFFICULTY_NAMES[g.difficulty]
	var line := ""
	if won:
		var medal: String = ["Gold", "Silver", "Bronze"][g.jokers_used]
		line = "All twelve beasts beaten on %s.\n%s light: %s." % [level, medal, ["no jokers used", "one joker used", "two jokers used"][g.jokers_used]]
	else:
		line = "%s ended your voyage at tide %d of 12, on %s." % [Beasts.NAMES[g.beast()], g.tide + 1, level]
	_center(_text(col, line, false, 30))
	_center(_text(col, "Turns taken: %d\nExact finishes: %d\nWins on %s: %d of %d" % [g.turns_total, g.clean_total, level, Store.wins[g.difficulty], Store.voyages[g.difficulty]]))
	var lvl := g.difficulty
	_button(col, "Sail again", func() -> void: _start(lvl), true)
	_button(col, "Main menu", _to_menu)
