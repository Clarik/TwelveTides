extends Control
## The star that stands for a challenge: a blue outline while it is open, solid
## green with a tick once it is done, grey with a line through it if it is missed.
## Never gold or red, which mean attacking and defending.

const Challenge := preload("res://engine/challenge.gd")
const Palette := preload("res://ui/palette.gd")

const COLORS: Array[Color] = [Palette.ACCENT[2], Palette.ACCENT[3], Palette.MUTED]

var state := 0:
	set(v):
		state = v
		queue_redraw()


func _init(which := 0, side := 48.0) -> void:
	state = which
	custom_minimum_size = Vector2(side, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	paint(self, size / 2, minf(size.x, size.y) * 0.48, state)


static func shape(at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 10:
		out.append(at + Vector2.from_angle(-PI / 2 + i * PI / 5) * (r if i % 2 == 0 else r * 0.47))
	return out


static func paint(ci: CanvasItem, at: Vector2, r: float, which: int) -> void:
	var color := COLORS[which]
	var pts := shape(at + Vector2(0, r * 0.06), r)
	var line := maxf(2.0, r * 0.13)
	ci.draw_colored_polygon(pts, color if which == Challenge.State.DONE else Color(color, 0.18))
	pts.append(pts[0])
	ci.draw_polyline(pts, color, line if which != Challenge.State.DONE else 1.2, true)
	if which == Challenge.State.DONE:
		ci.draw_polyline(PackedVector2Array([at + Vector2(-0.30, 0.08) * r, at + Vector2(-0.06, 0.32) * r, at + Vector2(0.34, -0.18) * r]), Palette.INK, line * 1.3, true)
	elif which == Challenge.State.MISSED:
		ci.draw_line(at + Vector2(-0.95, 0.75) * r, at + Vector2(0.95, -0.65) * r, color, line, true)
