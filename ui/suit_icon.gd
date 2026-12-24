extends RefCounted
## The four card suits and the joker, drawn around `at` inside a square of side `s`.
## 0 clubs, 1 diamonds, 2 spades, 3 hearts, 4 joker.

const JOKER := 4

static var _shapes: Array[PackedVector2Array] = []


static func draw(ci: CanvasItem, suit: int, at: Vector2, s: float, color: Color) -> void:
	if _shapes.is_empty():
		_shapes = [_clubs(), _diamonds(), _spades(), _hearts(), _joker()]
	var shape := Transform2D(0, Vector2.ONE * s / 2.0, 0, at) * _shapes[suit]
	ci.draw_colored_polygon(shape, color)
	if color.a > 0.99:  # a fine line of the same colour smooths the edge
		shape.append(shape[0])
		ci.draw_polyline(shape, color, 0.8, true)


# --- Outlines, from -1 to 1 -------------------------------------------------

static func _clubs() -> PackedVector2Array:
	var out := _join(_circle(Vector2(0, -0.48), 0.44), _circle(Vector2(-0.50, 0.18), 0.44))
	out = _join(out, _circle(Vector2(0.50, 0.18), 0.44))
	out = _join(out, PackedVector2Array([Vector2(-0.25, -0.25), Vector2(0.25, -0.25), Vector2(0.25, 0.3), Vector2(-0.25, 0.3)]))
	return _join(out, _stem())


static func _diamonds() -> PackedVector2Array:
	var out := PackedVector2Array()
	var tips: Array[Vector2] = [Vector2(0, -1), Vector2(0.76, 0), Vector2(0, 1), Vector2(-0.76, 0)]
	for i in 4:
		var a := tips[i]
		var b := tips[(i + 1) % 4]
		for k in 8:  # sides bend in a little, as on printed cards
			out.append(a.bezier_interpolate(a.lerp(b, 0.33) * 0.93, a.lerp(b, 0.67) * 0.93, b, k / 8.0))
	return out


static func _spades() -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in _hearts():
		out.append(Vector2(p.x * 0.95, -p.y * 0.86 - 0.12))
	return _join(out, _stem())


static func _hearts() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		var y := 13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a)
		out.append(Vector2(pow(sin(a), 3) * 0.94, -(y + 2.5) / 15.5))
	return out


## A jester's cap: two horns that arch over and hang down, a bell on each.
static func _joker() -> PackedVector2Array:
	var cap := PackedVector2Array([Vector2(-0.46, 0.62)])
	_curve(cap, Vector2(-0.46, 0.62), Vector2(-0.44, -0.20), Vector2(-0.74, 0.16))
	_curve(cap, Vector2(-0.74, 0.16), Vector2(-1.02, -0.66), Vector2(-0.50, -0.80))
	_curve(cap, Vector2(-0.50, -0.80), Vector2(-0.10, -0.84), Vector2(0, -0.22))
	_curve(cap, Vector2(0, -0.22), Vector2(0.10, -0.84), Vector2(0.50, -0.80))
	_curve(cap, Vector2(0.50, -0.80), Vector2(1.02, -0.66), Vector2(0.74, 0.16))
	_curve(cap, Vector2(0.74, 0.16), Vector2(0.44, -0.20), Vector2(0.46, 0.62))
	for side: float in [-1.0, 1.0]:
		cap = _join(cap, _circle(Vector2(0.77 * side, 0.30), 0.19))
	# A collar with three points
	return _join(cap, PackedVector2Array([Vector2(-0.56, 0.46), Vector2(0.56, 0.46), Vector2(0.50, 0.94),
		Vector2(0.25, 0.70), Vector2(0, 0.98), Vector2(-0.25, 0.70), Vector2(-0.50, 0.94)]))


static func _stem() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(-0.07, 0.0)])
	_curve(out, Vector2(-0.07, 0.0), Vector2(-0.06, 0.72), Vector2(-0.38, 0.95))
	_curve(out, Vector2(0.38, 0.95), Vector2(0.06, 0.72), Vector2(0.07, 0.0))
	return out


static func _curve(out: PackedVector2Array, a: Vector2, bend: Vector2, b: Vector2) -> void:
	for k in 9:
		var p := a.lerp(bend, k / 8.0).lerp(bend.lerp(b, k / 8.0), k / 8.0)
		if out.is_empty() or not out[-1].is_equal_approx(p):
			out.append(p)


static func _circle(at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 28:
		out.append(at + Vector2.from_angle(TAU * i / 28.0) * r)
	return out


static func _join(a: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	for p in Geometry2D.merge_polygons(a, b):
		if not Geometry2D.is_polygon_clockwise(p) and p.size() > best.size():
			best = p
	return best
