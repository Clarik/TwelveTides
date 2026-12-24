extends Control
## The tray the hand lies on. It turns red while you defend, so the lower half of
## the screen never looks the same in both phases.

const Palette := preload("res://ui/palette.gd")

var heat := 0.0:
	set(v):
		heat = v
		queue_redraw()
var tray := Rect2():
	set(v):
		tray = v
		queue_redraw()


func _draw() -> void:
	if tray.size.y <= 0:
		return
	draw_style_box(Palette.box(Color(Palette.NIGHT, 0.60).lerp(Color(Palette.BLOCK_DEEP, 0.92), heat), 22, 2,
		Color(Palette.GOLD, 0.35).lerp(Color(Palette.BLOCK, 0.9), heat)), tray)
