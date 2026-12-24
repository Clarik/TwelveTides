extends Control
## Crossed swords for attacking, a shield for defending. As a child of the main
## button it stands just left of the words.

var defend := false:
	set(v):
		defend = v
		queue_redraw()

static var _sword := PackedVector2Array([Vector2(0, -1.36), Vector2(0.12, -1.14), Vector2(0.12, 0.56), Vector2(0.33, 0.56),
	Vector2(0.33, 0.72), Vector2(0.08, 0.72), Vector2(0.08, 1.16), Vector2(-0.08, 1.16), Vector2(-0.08, 0.72),
	Vector2(-0.33, 0.72), Vector2(-0.33, 0.56), Vector2(-0.12, 0.56), Vector2(-0.12, -1.14)])
static var _shield := PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	var b := get_parent() as Button
	if b == null:
		return
	var w := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
	var ink := b.get_theme_color("font_disabled_color" if b.disabled else "font_color")
	paint(self, defend, Vector2((size.x - w) / 2 - 38, size.y / 2), 19, ink)


## `r` is half the height.
static func paint(ci: CanvasItem, shield: bool, at: Vector2, r: float, color: Color) -> void:
	if shield:
		if _shield.is_empty():
			_shield = _heater()
		_shape(ci, Transform2D(0, Vector2.ONE * r, 0, at) * _shield, color)
	else:
		for lean: float in [-0.78, 0.78]:
			_shape(ci, Transform2D(lean, Vector2.ONE * r * 0.98, 0, at) * _sword, color)


static func _shape(ci: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	ci.draw_colored_polygon(points, color)
	if color.a > 0.99:   # a fine line of the same colour smooths the edge
		points.append(points[0])
		ci.draw_polyline(points, color, 0.8, true)


static func _heater() -> PackedVector2Array:
	var right := PackedVector2Array([Vector2(0, -1.0)])
	for k in 9:   # the top dips from the middle to the corner
		var p := Vector2(0, -1.0).lerp(Vector2(0.40, -0.72), k / 8.0).lerp(Vector2(0.40, -0.72).lerp(Vector2(0.84, -0.74), k / 8.0), k / 8.0)
		if k > 0:
			right.append(p)
	for k in range(1, 13):
		right.append(Vector2(0.84, -0.74).bezier_interpolate(Vector2(0.90, 0.10), Vector2(0.56, 0.70), Vector2(0, 1.04), k / 12.0))
	var out := right.duplicate()
	for i in range(right.size() - 2, 0, -1):
		out.append(Vector2(-right[i].x, right[i].y))
	return out
