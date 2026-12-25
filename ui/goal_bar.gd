extends Control
## The challenge of this game, always in sight above the beast's name: what it is and
## how far it has come. Blue while it is open, green when done, grey when missed.

signal pressed

const Challenge := preload("res://engine/challenge.gd")
const Palette := preload("res://ui/palette.gd")
const Star := preload("res://ui/goal_star.gd")
const FONT: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")

const LEFT := 56.0    # where the words begin
const RIGHT := 18.0

var title := ""
var count := ""
var state := 0
var _part := 0.0      # how much of it is done, as drawn
var _glow := 0.0:
	set(v):
		_glow = v
		queue_redraw()
var _tw: Tween


func _init() -> void:
	hide()


## Null hides it.
func show_goal(c: Challenge) -> void:
	visible = c != null
	if c:
		title = c.name()
		_say(c.count_text(), c.state)
		_part = float(c.have) / c.goal
		queue_redraw()


## Something happened: it fills up and gives a small jump.
func turn(c: Challenge, have: int, to: int, sec: float) -> void:
	_say(c.count_text(have, to), to)
	if _tw:
		_tw.kill()
	offset_transform_enabled = true
	_tw = create_tween().set_parallel()
	_tw.tween_property(self, "_part", float(have) / c.goal, sec).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.tween_property(self, "_glow", 0.0, sec * 2.4).from(1.0).set_trans(Tween.TRANS_SINE)
	_tw.tween_property(self, "offset_transform_scale", Vector2.ONE, sec * 1.4).from(Vector2(1.03, 1.18)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _say(text: String, to: int) -> void:
	count = text
	state = to
	accessibility_name = "Challenge: %s, %s" % [title, count]


func star_at() -> Vector2:
	return Vector2(30, size.y / 2)


## The size at which the words fit beside the count.
func font_size() -> int:
	var room := size.x - LEFT - RIGHT - 16 - FONT.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
	var need := FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x
	return 27 if need <= room else maxi(16, int(27 * room / need))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		pressed.emit()


func _draw() -> void:
	var color := Star.COLORS[state]
	draw_style_box(Palette.box(Color(Palette.NIGHT, 0.78), 12, 2, Color(color, 0.75)), Rect2(Vector2.ZERO, size))
	var w := size.x * clampf(_part, 0, 1)
	if w > 8 and state != Challenge.State.MISSED:
		draw_style_box(Palette.box(Color(color, 0.24), int(minf(12, w / 2))), Rect2(0, 0, w, size.y))
	if _glow > 0:
		draw_style_box(Palette.box(Color(color, 0.45 * _glow), 12), Rect2(Vector2.ZERO, size))
	Star.paint(self, star_at(), 16 + 4 * _glow, state)
	var ink := Palette.MUTED if state == Challenge.State.MISSED else Palette.PAPER
	var fs := font_size()
	draw_string(FONT, Vector2(LEFT, size.y / 2 + fs * 0.35), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	draw_string(FONT, Vector2(0, size.y / 2 + 9.5), count, HORIZONTAL_ALIGNMENT_RIGHT, size.x - RIGHT, 27, color.lightened(0.25))
