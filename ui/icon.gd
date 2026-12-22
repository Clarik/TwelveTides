@tool
extends Control
## A craft symbol as a layout item.

const Icon := preload("res://ui/craft_icon.gd")
const Palette := preload("res://ui/palette.gd")

@export_range(0, 3) var craft := 0
@export var lit := true


func _init(which := 0, side := 48.0, on := true) -> void:
	craft = which
	lit = on
	custom_minimum_size = Vector2(side, side)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	Icon.draw(self, craft, size / 2, minf(size.x, size.y) * 0.9, Palette.CRAFT_LIGHT[craft] if lit else Color(Palette.MUTED, 0.45))
