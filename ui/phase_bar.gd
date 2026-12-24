extends Control
## The flag above the hand: whose turn it is and how the chosen cards count.
## Gold with swords while you attack. Red with a shield while you defend, and
## then it fills up as the chosen cards cover the strike.

const Palette := preload("res://ui/palette.gd")
const Mark := preload("res://ui/phase_mark.gd")

## 0 while attacking, 1 while defending.
var heat := 0.0:
	set(v):
		heat = v
		queue_redraw()
var defending := false
var note := "":
	set(v):
		if note != v:
			note = v
			queue_redraw()
## How much of the strike is covered, from 0 to 1.
var cover := 0.0:
	set(v):
		cover = clampf(v, 0, 1)
		set_process(true)
var _cover := 0.0
var _title: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")


func _process(delta: float) -> void:
	_cover = lerpf(_cover, cover, 1 - exp(-delta * 14))
	if absf(_cover - cover) < 0.003:
		_cover = cover
		set_process(false)
	queue_redraw()


func turn(defend: bool, sec: float) -> void:
	defending = defend
	note = ""
	cover = 0
	_cover = 0
	accessibility_name = "Defend" if defend else "Attack"
	if sec <= 0:
		heat = 1.0 if defend else 0.0
		return
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "heat", 1.0 if defend else 0.0, sec).set_trans(Tween.TRANS_SINE)
	offset_transform_enabled = true
	tw.tween_property(self, "offset_transform_scale", Vector2.ONE, sec * 2).from(Vector2(1.03, 1.22)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw() -> void:
	var all := Rect2(Vector2.ZERO, size)
	var solid := Palette.GOLD.lerp(Palette.BLOCK, heat)
	draw_style_box(Palette.box(Palette.GOLD.lerp(Palette.BLOCK_DEEP, heat), 14, 2, solid), all)
	var w := size.x * _cover * heat
	if w > 8:
		draw_style_box(Palette.box(Palette.BLOCK, int(minf(14, w / 2))), Rect2(0, 0, w, size.y))
	var ink := Palette.INK.lerp(Palette.PAPER, heat)
	var y := size.y / 2
	Mark.paint(self, defending, Vector2(38, y), 20, ink)
	draw_string(_title, Vector2(72, y + 13), "Defend" if defending else "Attack", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, ink)
	draw_string(_title, Vector2(0, y + 11), note, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 20, 30, ink)
