extends Control
## The beast's health and the strike it will hit with.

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
var _font: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")


func _draw() -> void:
	var h := size.y
	var bar := Rect2(0, 0, size.x - 176, h)
	draw_style_box(Palette.box(Color(Palette.NIGHT, 0.85), 14, 2, Color(Palette.MUTED, 0.6)), bar)
	var inner := bar.grow(-5)
	for pair: Array in [[trail, Color(Palette.PAPER, 0.55)], [health, Color("c9493a")]]:
		var w: float = inner.size.x * clampf(pair[0] / full, 0, 1)
		if w > 3:
			draw_style_box(Palette.box(pair[1], int(minf(10, w / 2))), Rect2(inner.position, Vector2(w, inner.size.y)))
	_text("Health %d of %d" % [roundi(health), full], bar.get_center(), 30, Palette.PAPER)
	var box := Rect2(size.x - 164, 0, 164, h)
	var c := Palette.DANGER.lerp(Palette.CRAFT_LIGHT[2], 1.0 - float(strike) / full_strike)
	draw_style_box(Palette.box(Color(Palette.NIGHT, 0.85).lerp(c, bump * 0.6), 14, 2, c), box)
	_text("Strike %d" % strike, box.get_center(), int(32 + bump * 8), c.lightened(0.15))


func _text(s: String, at: Vector2, fs: int, color: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(_font, at + Vector2(-w / 2, fs * 0.35), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
