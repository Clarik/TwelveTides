extends Control
## Sweeps across the screen when the phase changes, or the challenge is decided.
## It never blocks a tap.

const Palette := preload("res://ui/palette.gd")
const Mark := preload("res://ui/phase_mark.gd")
const Star := preload("res://ui/goal_star.gd")
const TITLE: Font = preload("res://assets/fonts/IMFellEnglishSC.ttf")
const BODY: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")

var at := 0.0          # the height of its middle
var _defend := false
var _goal := 0        # the challenge's state, if this is about the challenge
var _word := ""
var _line := ""
var _open := 0.0:      # how far it has opened
	set(v):
		_open = v
		queue_redraw()
var _x := 0.0
var _tw: Tween


func announce(defend: bool, line: String, y: float, sec: float) -> void:
	_defend = defend
	_goal = 0
	_sweep("Defend!" if defend else "Attack!", line, y, sec)


## The challenge was done, or can't be done any more.
func tell_goal(state: int, line: String, y: float, sec: float) -> void:
	_goal = state
	_sweep("Challenge done!" if state == Star.Challenge.State.DONE else "Challenge missed", line, y, sec)


func _sweep(word: String, line: String, y: float, sec: float) -> void:
	if _tw and _tw.is_valid():
		_tw.kill()
	_word = word
	_line = line
	at = y
	modulate.a = 1
	show()
	_open = 0
	_x = -1
	_tw = create_tween()
	_tw.tween_property(self, "_open", 1.0, sec * 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.parallel().tween_property(self, "_x", 0.0, sec * 0.30).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.tween_interval(sec * 0.45)
	_tw.tween_property(self, "modulate:a", 0.0, sec * 0.25).set_trans(Tween.TRANS_SINE)
	_tw.tween_callback(hide)


## Out of the way at once: the player has already acted.
func dismiss() -> void:
	if visible:
		if _tw and _tw.is_valid():
			_tw.kill()
		_tw = create_tween()
		_tw.tween_property(self, "modulate:a", 0.0, 0.12)
		_tw.tween_callback(hide)


func _draw() -> void:
	var tall := 132.0 * _open
	if tall < 2:
		return
	var main := Palette.BLOCK if _defend else Palette.GOLD
	var ink := Palette.PAPER if _defend else Palette.INK
	if _goal > 0:
		main = [Palette.ACCENT[3], Palette.SEA][_goal - 1]
		ink = [Palette.INK, Palette.PAPER][_goal - 1]
	draw_rect(Rect2(0, at - tall / 2, size.x, tall), Color(main, 0.95))
	for side: float in [-1.0, 1.0]:
		draw_rect(Rect2(0, at + side * (tall / 2 + 7) - 1.5, size.x, 3), Color(main, 0.8))
	if _open < 0.4:
		return
	var fs := 78
	var w := TITLE.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > size.x - 150:
		fs = int(fs * (size.x - 150) / w)
		w = TITLE.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var x := size.x / 2 + _x * size.x * 0.5
	var fade := Color(ink, clampf((_open - 0.4) / 0.4, 0, 1))
	var sign_at := Vector2(x - w / 2 - 32, at - 14)
	if _goal > 0:
		draw_circle(sign_at, 34, Color(Palette.NIGHT, 0.85 * fade.a), true, -1, true)
		Star.paint(self, sign_at, 26, _goal)
	else:
		Mark.paint(self, _defend, sign_at, 36, fade)
	draw_string(TITLE, Vector2(x - w / 2 + 34, at + 10), _word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, fade)
	var lw := BODY.get_string_size(_line, HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
	draw_string(BODY, Vector2(size.x / 2 - _x * size.x * 0.3 - lw / 2, at + 50), _line, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, fade)
