extends Control
## The beast's health and the strike it will hit with, and what the chosen
## cards would leave of both.

const Palette := preload("res://ui/palette.gd")

var health := 20.0:
	set(v):
		health = v
		queue_redraw()
var trail := 20.0:   # the slower pale bar behind the health
	set(v):
		trail = v
		queue_redraw()
var full := 20
var strike := 10:
	set(v):
		strike = v
		queue_redraw()
var full_strike := 10
var bump := 0.0:
	set(v):
		bump = v
		queue_redraw()
## What the chosen cards would leave, or -1 when nothing is chosen.
var next_health := -1
var next_strike := -1
## 1 while the strike is on its way: its box is then solid red.
var alarm := 0.0:
	set(v):
		alarm = v
		queue_redraw()
var _aim := 0.0    # the gold line, gliding to next_health
var _font: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")


func promise(health_after: int, strike_after: int) -> void:
	if next_health < 0:
		_aim = health
	next_health = health_after
	next_strike = strike_after
	queue_redraw()


func _process(delta: float) -> void:
	if next_health >= 0 and not is_equal_approx(_aim, next_health):
		_aim = lerpf(_aim, next_health, 1 - exp(-delta * 16))
		if absf(_aim - next_health) < 0.02:
			_aim = next_health
		queue_redraw()


func _draw() -> void:
	var h := size.y
	var bar := Rect2(0, 0, size.x - 176, h)
	draw_style_box(Palette.box(Color(Palette.NIGHT, 0.85), 14, 2, Palette.GOLD if next_health == 0 else Color(Palette.MUTED, 0.6)), bar)
	var inner := bar.grow(-5)
	_fill(inner, trail, Color(Palette.PAPER, 0.55))
	if next_health >= 0:
		_fill(inner, health, Color("74302c"))
		_fill(inner, _aim, Color("c9493a"))
		var x := inner.position.x + inner.size.x * clampf(_aim / full, 0, 1)
		if next_health > 0:
			draw_rect(Rect2(x - 2, inner.position.y, 4, inner.size.y), Palette.GOLD)
		_text("Health %d → %d of %d" % [roundi(health), next_health, full], bar.get_center(), 30, Palette.PAPER)
	else:
		_fill(inner, health, Color("c9493a"))
		_text("Health %d of %d" % [roundi(health), full], bar.get_center(), 30, Palette.PAPER)
	var box := Rect2(size.x - 164, 0, 164, h)
	var shown := next_strike if next_strike >= 0 else strike
	var left := float(shown) / full_strike
	var c: Color = Palette.DANGER if left > 0.67 else (Palette.GOLD if left > 0.34 else Palette.ACCENT[2])
	draw_style_box(Palette.box(Color(Palette.NIGHT, 0.85).lerp(c, bump * 0.6).lerp(Palette.BLOCK, alarm), 14, 2, c.lerp(Palette.BLOCK.lightened(0.25), alarm)), box)
	if next_strike >= 0 and next_strike != strike:
		_text("%d → %d" % [strike, next_strike], box.get_center(), 32, c.lightened(0.15))
	else:
		_text("Strike %d" % strike, box.get_center(), int(32 + bump * 8), c.lightened(0.15).lerp(Palette.PAPER, alarm))


func _fill(inner: Rect2, amount: float, color: Color) -> void:
	var w := inner.size.x * clampf(amount / full, 0, 1)
	if w > 3:
		draw_style_box(Palette.box(color, int(minf(10, w / 2))), Rect2(inner.position, Vector2(w, inner.size.y)))


func _text(s: String, at: Vector2, fs: int, color: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string_outline(_font, at + Vector2(-w / 2, fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 9, Color(Palette.NIGHT, 0.8))
	draw_string(_font, at + Vector2(-w / 2, fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
