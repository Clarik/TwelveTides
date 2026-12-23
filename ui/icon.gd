@tool
extends Control
## A suit symbol, or the joker, as a layout item.

const Icon := preload("res://ui/suit_icon.gd")
const Palette := preload("res://ui/palette.gd")

@export_range(0, 4) var suit := 0:
	set(v):
		suit = v
		queue_redraw()
@export var lit := true


func _init(which := 0, side := 48.0, on := true) -> void:
	suit = which
	lit = on
	custom_minimum_size = Vector2(side, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var color: Color = Palette.GOLD if suit == Icon.JOKER else Palette.SUIT_LIGHT[suit]
	Icon.draw(self, suit, size / 2, minf(size.x, size.y) * 0.9, color if lit else Color(Palette.MUTED, 0.45))
