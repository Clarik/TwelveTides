extends Control
## Short-lived effects drawn over the table: weapons, splashes, slashes, sparks,
## numbers. Solid things are drawn here, glowing ones on a layer that adds light.

const Palette := preload("res://ui/palette.gd")
const Icon := preload("res://ui/suit_icon.gd")

var speed := 1.0
var _list: Array[Dictionary] = []
var _light := Control.new()
var _font: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")
static var _glow_dot: Texture2D
static var _drop_dot: Texture2D
static var _frame: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _glow_dot == null:
		_glow_dot = _radial([0.0, 0.25, 0.55, 1.0], [1.0, 0.42, 0.10, 0.0])
		_drop_dot = _radial([0.0, 0.80, 0.96, 1.0], [1.0, 0.95, 0.0, 0.0])
		_frame = _radial([0.0, 0.50, 0.80, 1.0], [0.0, 0.05, 0.45, 1.0])
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_light.material = m
	_light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Without a size it would count as off screen whenever a blow moves the view up
	_light.set_anchors_preset(Control.PRESET_FULL_RECT)
	_light.draw.connect(_draw_light)
	add_child(_light)


static func _radial(at: Array, alpha: Array) -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array(at)
	var c := PackedColorArray()
	for a: float in alpha:
		c.append(Color(1, 1, 1, a))
	g.colors = c
	var x := GradientTexture2D.new()
	x.gradient = g
	x.width = 128
	x.height = 128
	x.fill = GradientTexture2D.FILL_RADIAL
	x.fill_from = Vector2(0.5, 0.5)
	x.fill_to = Vector2(1.0, 0.5)
	return x


func _process(delta: float) -> void:
	if _list.is_empty():
		return
	var dt := delta * speed
	for e in _list:
		e.t += dt / e.dur
		if e.has("bits"):
			var drag: float = exp(-e.drag * dt)
			for p: Array in e.bits:
				p[1] = p[1] * drag + Vector2(0, e.fall) * dt
				p[0] += p[1] * dt
	_list = _list.filter(func(e: Dictionary) -> bool: return e.t < 1.0)
	queue_redraw()
	_light.queue_redraw()


func add(kind: String, dur: float, data: Dictionary) -> void:
	data["kind"] = kind
	data["dur"] = dur
	data["t"] = 0.0
	_list.append(data)


func _burst(kind: String, dur: float, at: Vector2, spread: Vector2, color: Color, n: int, power: float, from: float, to: float, fall: float, drag: float) -> void:
	var bits: Array = []
	for i in n:
		var a := randf_range(from, to)
		# where, how fast, how big, how long it lasts
		bits.append([at + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * spread, Vector2.from_angle(a) * power * sqrt(randf_range(0.06, 1.0)), randf_range(0.45, 1.0), randf_range(0.6, 1.0)])
	add(kind, dur, {"bits": bits, "color": color, "fall": fall, "drag": drag})


## Water thrown up from `at`, and the rings it leaves.
func drops(at: Vector2, color: Color, n: int, power: float) -> void:
	_burst("drops", 1.0, at, Vector2(70, 4), color, n, power, -PI * 0.86, -PI * 0.14, 1250, 0.5)
	add("ripples", 1.3, {"at": at, "color": color, "reach": 120 + power * 0.26})


func sparks(at: Vector2, color: Color, n: int, power: float) -> void:
	_burst("sparks", 0.6, at, Vector2(12, 12), color, n, power, 0, TAU, 380, 4.2)


## Lights that drift from around `from` to `to`.
func motes(from: Vector2, spread: Vector2, to: Vector2, color: Color, n: int, dur: float) -> void:
	var paths: Array = []
	for i in n:
		var a := from + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * spread
		var out := (a - from) * 0.9 + Vector2(randf_range(-70, 70), randf_range(-150, -30))
		paths.append([a, a + out, to.lerp(a, 0.25) + Vector2(randf_range(-50, 50), randf_range(-110, 20)), randf_range(0, 0.4), randf_range(5, 13)])
	add("motes", dur, {"paths": paths, "to": to, "color": color})


## A flash of light with a ring running out from it.
func impact(at: Vector2, color: Color, power: float) -> void:
	add("halo", 0.42, {"at": at, "color": color, "reach": 190 + 260 * power})
	add("shock", 0.55, {"at": at, "color": color, "reach": 130 + 170 * power})
	sparks(at, color, 12 + int(22 * power), 700 + 900 * power)


func number(at: Vector2, text: String, color: Color, fs := 92) -> void:
	add("number", 1.05, {"at": at, "text": text, "color": color, "fs": fs})


## Colour closing in from the edges of the screen.
func edges(color: Color, dur: float) -> void:
	add("edges", dur, {"color": color})


# --- Shapes ----------------------------------------------------------------

static func _out(x: float) -> float:
	return 1 - pow(1 - clampf(x, 0, 1), 3)


## Overshoots a little before it stops.
static func _back(x: float) -> float:
	var k := clampf(x, 0, 1) - 1
	return 1 + 2.7 * k * k * k + 1.7 * k * k


static func _smooth(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)


## A ribbon along `pts` whose colour fades to nothing at both sides, so it needs
## no hard edge. Width and colour are given for each point. Ribbons are gathered
## here and drawn together by _flush: one shape a frame instead of dozens.
var _v := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


func ribbon(pts: PackedVector2Array, wide: PackedFloat32Array, colors: PackedColorArray) -> void:
	var n := pts.size()
	var first := _v.size()
	for i in n:
		var dir := pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]
		var side := dir.normalized().orthogonal() * wide[i]
		var clear := Color(colors[i], 0)
		_v.append_array([pts[i] - side, pts[i], pts[i] + side])
		_c.append_array([clear, colors[i], clear])
		if i > 0:
			var a := first + (i - 1) * 3
			var b := first + i * 3
			_i.append_array([a, b, a + 1, a + 1, b, b + 1, a + 1, b + 1, a + 2, a + 2, b + 1, b + 2])


func _flush(ci: CanvasItem) -> void:
	if not _i.is_empty():
		RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _i, _v, _c)
	_v.clear()
	_c.clear()
	_i.clear()


func _ring(at: Vector2, r: Vector2, wide: float, color: Color) -> void:
	var pts := PackedVector2Array()
	var w := PackedFloat32Array()
	var c := PackedColorArray()
	for i in 57:
		pts.append(at + Vector2.from_angle(TAU * i / 56.0) * r)
		w.append(wide)
		c.append(color)
	ribbon(pts, w, c)


static func _dot(ci: CanvasItem, tex: Texture2D, at: Vector2, r: float, color: Color) -> void:
	ci.draw_texture_rect(tex, Rect2(at - Vector2(r, r), Vector2(r, r) * 2), false, color)


## A symbol with a dark shadow, so it reads on any beast.
func _symbol(suit: int, at: Vector2, s: float, color: Color, turn := 0.0) -> void:
	draw_set_transform(at, turn)
	Icon.draw(self, suit, Vector2(0, s * 0.03), s * 1.12, Color(Palette.NIGHT, color.a * 0.55))
	Icon.draw(self, suit, Vector2.ZERO, s, color)
	draw_set_transform(Vector2.ZERO)


# --- Solid things ----------------------------------------------------------

func _draw() -> void:
	for e in _list:
		var t: float = e.t
		match e.kind:
			"ripples":
				for i in 3:
					var k := _out(t * 1.25 - i * 0.14)
					if t * 1.25 > i * 0.14:
						_ring(e.at + Vector2(0, 8), Vector2(1, 0.13) * lerpf(30, e.reach, k), 5 * (1 - k) + 1.5, Color(e.color, 0.55 * (1 - k)))
			"claws":   # the beast's strike, raking across the hand
				var r: Rect2 = e.rect
				for i in 4:
					_gash(r.position.x + r.size.x * (0.2 + i * 0.2), r, t - i * 0.035, 30, Color(Palette.NIGHT, 0.8))
	_flush(self)
	for e in _list:
		var t: float = e.t
		match e.kind:
			"drops":
				for p: Array in e.bits:
					var life := clampf(1 - t / p[3], 0, 1)
					if life <= 0:
						continue
					var v: Vector2 = p[1]
					var r: float = 8.5 * p[2] * (0.4 + 0.6 * life)
					draw_set_transform(p[0], v.angle(), Vector2(1 + minf(v.length() / 620, 1.5), 1 - minf(v.length() / 2600, 0.35)))
					_dot(self, _drop_dot, Vector2.ZERO, r, Color(e.color, 0.85 * _smooth(0, 0.35, life)))
				draw_set_transform(Vector2.ZERO)
			"edges":
				var a := _smooth(0, 0.12, t) * (1 - _smooth(0.12, 1, t))
				draw_texture_rect(_frame, Rect2(-size * 0.22, size * 1.44), false, Color(e.color, e.color.a * a))
			"number":
				var up := 78 * _out(t * 1.1)
				var s := lerpf(0.35, 1.0, _back(t / 0.24))
				var fade := 1 - _smooth(0.66, 1, t)
				var w := _font.get_string_size(e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, e.fs).x
				draw_set_transform(e.at + Vector2(0, -up), 0, Vector2.ONE * s)
				draw_string_outline(_font, Vector2(-w / 2, e.fs * 0.35), e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, e.fs, 16, Color(Palette.NIGHT, fade * 0.9))
				draw_string(_font, Vector2(-w / 2, e.fs * 0.35), e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, e.fs, Color(e.color, fade))
				draw_set_transform(Vector2.ZERO)
			"harpoon":
				var k := minf(1, t / 0.42)
				var from: Vector2 = e.from
				var tip := from.lerp(e.to, k * k * (1.6 - 0.6 * k))
				var dir := (Vector2(e.to) - from).normalized()
				# It quivers where it stuck
				if k >= 1:
					dir = dir.rotated(sin(t * 60) * 0.05 * (1 - t))
				var a := 1 - _smooth(0.7, 1, t)
				var n := dir.orthogonal()
				var shaft := dir * minf(190, from.distance_to(tip))
				draw_line(tip - shaft, tip, Color(Color("a87b52"), a), 13, true)
				draw_line(tip - shaft - n * 3, tip - n * 3, Color(Color("d3a878"), a), 3, true)
				var head := PackedVector2Array([tip + dir * 52, tip - n * 34 - dir * 24, tip - dir * 3, tip + n * 34 - dir * 24])
				draw_colored_polygon(head, Color(Palette.PAPER, a))
				draw_polyline(head + PackedVector2Array([head[0]]), Color(Palette.PAPER, a), 1.5, true)
			"spade":   # drops onto the beast and holds it down
				var k := _smooth(0, 1, t / 0.34)
				var y := lerpf(e.at.y - 420, e.at.y, k * k)
				var a := _smooth(0, 0.12, t) * (1 - _smooth(0.72, 1, t))
				var squash := 0.16 * sin(clampf((t - 0.34) / 0.3, 0, 1) * PI)
				draw_set_transform(Vector2(e.at.x, y + squash * 60), 0, Vector2(1 + squash, 1 - squash))
				Icon.draw(self, 2, Vector2(0, 5), 178, Color(Palette.NIGHT, a * 0.55))
				Icon.draw(self, 2, Vector2.ZERO, 160, Color(Palette.SUIT_LIGHT[2], a))
				draw_set_transform(Vector2.ZERO)
			"mark":   # a symbol that pops up and fades
				var color: Color = Palette.GOLD if e.suit == Icon.JOKER else Palette.SUIT_LIGHT[e.suit]
				_symbol(e.suit, e.at + Vector2(0, -26 * _out(t)), 130 * _back(t / 0.28), Color(color, 1 - _smooth(0.6, 1, t)))
			"rings", "rays":
				if e.has("suit"):
					var swing := sin(t * 20) * 0.3 * (1 - t) if e.kind == "rings" else 0.0
					_symbol(e.suit, e.at, 130 * _back(t / 0.28), Color(Palette.SUIT_LIGHT[e.suit], 1 - _smooth(0.62, 1, t)), swing)
			"immune":
				var a := 1 - _smooth(0.65, 1, t)
				_symbol(e.suit, e.at, 104 * _back(t / 0.25), Color(Palette.SUIT_LIGHT[e.suit], a))
				var k := _out((t - 0.16) / 0.22)
				if t > 0.16:
					draw_line(e.at + Vector2(-60, -60), e.at + Vector2(-60, -60).lerp(Vector2(60, 60), k), Color(Palette.DANGER, a), 13, true)


## One claw mark: it rips open from the top and closes again behind itself.
func _gash(x: float, r: Rect2, t: float, wide: float, color: Color) -> void:
	if t <= 0:
		return
	var head := _out(t / 0.34)
	var tail := _smooth(0.30, 1.0, t)
	if head - tail < 0.02:
		return
	var a := Vector2(x + 105, r.position.y - 90)
	var b := Vector2(x - 105, r.end.y + 40)
	var bend := (a + b) / 2 + Vector2(-46, 0)
	var pts := PackedVector2Array()
	var w := PackedFloat32Array()
	var c := PackedColorArray()
	for i in 19:
		var k := i / 18.0
		var at := lerpf(tail, head, k)
		pts.append(a.lerp(bend, at).lerp(bend.lerp(b, at), at))
		w.append(wide * sin(PI * pow(k, 0.7)) * (1 - t * 0.5))
		c.append(Color(color, color.a * (1 - _smooth(0.55, 1, t))))
	ribbon(pts, w, c)


# --- Light -----------------------------------------------------------------

func _draw_light() -> void:
	for e in _list:
		var t: float = e.t
		match e.kind:
			"halo":
				_dot(_light, _glow_dot, e.at, e.reach * lerpf(0.55, 1.0, _out(t)), Color(e.color, 0.85 * (1 - _smooth(0, 1, t))))
			"shock":
				var k := _out(t)
				_ring(e.at, Vector2.ONE * lerpf(20, e.reach, k), lerpf(26, 3, k), Color(e.color, 0.7 * (1 - k)))
			"sparks":
				for p: Array in e.bits:
					var life := clampf(1 - t / p[3], 0, 1)
					if life <= 0:
						continue
					var v: Vector2 = p[1]
					var back := v * 0.055
					ribbon(PackedVector2Array([p[0] - back, p[0] - back * 0.4, p[0]]), PackedFloat32Array([0.5, 4.0 * p[2], 2.0 * p[2]]),
						PackedColorArray([Color(Palette.DANGER, 0), Color(e.color, life), Color(1, 1, 1, life)]))
			"motes":
				for p: Array in e.paths:
					var k := clampf((t - p[3]) / 0.6, 0, 1)
					if k <= 0 or k >= 1:
						continue
					var go := k * k * (3 - 2 * k)
					var glow := sqrt(sin(k * PI))
					for tail in 3:
						var at: Vector2 = p[0].bezier_interpolate(p[1], p[2], e.to, maxf(0, go - tail * 0.03))
						_dot(_light, _glow_dot, at, p[4] * (2.6 - tail * 0.6), Color(e.color, glow * (0.9 - tail * 0.3)))
			"harpoon":
				var k := minf(1, t / 0.42)
				var from: Vector2 = e.from
				var tip := from.lerp(e.to, k * k * (1.6 - 0.6 * k))
				var a := 1 - _smooth(0.42, 0.75, t)
				ribbon(PackedVector2Array([from, from.lerp(tip, 0.6), tip]), PackedFloat32Array([2, 16, 22]),
					PackedColorArray([Color(Palette.ACCENT[0], 0), Color(Palette.ACCENT[0], 0.35 * a), Color(1, 0.8, 0.6, 0.65 * a)]))
			"slam":   # a plain hit: a bright crescent sweeps across the beast
				for i in 2:
					var late := t - i * 0.07
					var head := _out(late / 0.42)
					var tail := _smooth(0.10, 0.85, late)
					if late <= 0 or head - tail < 0.02:
						continue
					var pts := PackedVector2Array()
					var w := PackedFloat32Array()
					var c := PackedColorArray()
					var tilt: float = e.tilt + i * 0.5
					for s in 25:
						var k := s / 24.0
						var a := lerpf(-2.35, -0.55, lerpf(tail, head, k))
						pts.append(e.at + (Vector2.from_angle(a) * Vector2(215, 170) + Vector2(0, 110)).rotated(tilt))
						w.append((30 - i * 12) * sin(PI * pow(k, 0.65)) * (1 - 0.4 * t))
						c.append(Color(Color(1, 1, 0.92) if i == 0 else e.color, 0.95 * (1 - _smooth(0.6, 1, t))))
					ribbon(pts, w, c)
			"claws":
				var r: Rect2 = e.rect
				for i in 4:
					var x := r.position.x + r.size.x * (0.2 + i * 0.2)
					_gash(x, r, t - i * 0.035, 34, Color(Palette.DANGER, 0.75))
					_gash(x, r, t - i * 0.035, 9, Color(1, 0.93, 0.85, 1))
			"spade":
				var k := _smooth(0, 1, t / 0.34)
				var y := lerpf(e.at.y - 420, e.at.y, k * k)
				var a := _smooth(0, 0.12, t) * (1 - _smooth(0.3, 0.7, t))
				for i in 3:
					var x: float = e.at.x + (i - 1) * 46
					ribbon(PackedVector2Array([Vector2(x, y - 330), Vector2(x, y - 120), Vector2(x, y - 20)]), PackedFloat32Array([3, 13, 6]),
						PackedColorArray([Color(Palette.ACCENT[2], 0), Color(Palette.ACCENT[2], 0.6 * a), Color(Palette.ACCENT[2], 0)]))
			"rings":
				for i in 3:
					var k := t * 1.35 - i * 0.17
					if k > 0 and k < 1:
						_ring(e.at, Vector2.ONE * (30 + _out(k) * e.reach), 14 * (1 - k) + 3, Color(e.color, (1 - k) * 0.75))
				_dot(_light, _glow_dot, e.at, 210, Color(e.color, 0.4 * sin(t * PI)))
			"rays":
				var a := sin(sqrt(t) * PI)
				_dot(_light, _glow_dot, e.at, e.reach * 0.75, Color(e.color, a * 0.45))
				for i in 9:
					var ang := i * TAU / 9 + t * 0.8 + (i % 2) * 0.12
					var d := Vector2.from_angle(ang)
					var far: float = e.reach * (0.7 + 0.3 * ((i * 5) % 9) / 8.0) * _out(t * 2)
					ribbon(PackedVector2Array([e.at + d * 20, e.at + d * far * 0.45, e.at + d * far]), PackedFloat32Array([6, 22, 40]),
						PackedColorArray([Color(e.color, a * 0.55), Color(e.color, a * 0.28), Color(e.color, 0)]))
	_flush(_light)
