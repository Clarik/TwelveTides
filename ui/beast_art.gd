extends RefCounted
## The twelve beasts, drawn from simple shapes. Each fits roughly in a
## 300 x 300 square centred on the origin, with the waterline near y = 110.
## `t` is time in seconds; everything sways with it.

const Beasts := preload("res://engine/beasts.gd")
const Palette := preload("res://ui/palette.gd")

const BODY: Array[Color] = [Color("4f7f7a"), Color("4b5a92"), Color("6a4468")]
const DARK: Array[Color] = [Color("2b4f50"), Color("2a3462"), Color("3b2340")]
const PALE: Array[Color] = [Color("a9cdbd"), Color("a5b4e0"), Color("cfa6c6")]


static func draw(ci: CanvasItem, id: int, t: float) -> void:
	var w := Beasts.wave_of(id)
	var body := BODY[w]
	var dark := DARK[w]
	var pale := PALE[w]
	var mark: Color = Palette.ACCENT[Beasts.SUIT[id]]
	match id:
		0: _barnacle(ci, t, body, dark, pale, mark)
		1: _gulper(ci, t, body, dark, pale, mark)
		2: _eel(ci, t, body, dark, pale, mark)
		3: _gulls(ci, t, body, dark, pale, mark)
		4: _crab(ci, t, body, dark, pale, mark)
		5: _ray(ci, t, body, dark, pale, mark)
		6: _choir(ci, t, body, dark, pale, mark)
		7: _squid(ci, t, body, dark, pale, mark)
		8: _kelp(ci, t, body, dark, pale, mark)
		9: _pilot(ci, t, body, dark, pale, mark)
		10: _bell(ci, t, body, dark, pale, mark)
		11: _undertow(ci, t, body, dark, pale, mark)


# --- Helpers ---------------------------------------------------------------

static func oval(ci: CanvasItem, c: Vector2, rx: float, ry: float, color: Color, from := 0.0, to := TAU) -> void:
	var p := PackedVector2Array()
	for i in 33:
		var a := lerpf(from, to, i / 32.0)
		if i == 32 and is_equal_approx(to - from, TAU):
			break
		p.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(p, color)


static func poly(ci: CanvasItem, list: Array, color: Color) -> void:
	var p := PackedVector2Array()
	for v: Array in list:
		p.append(Vector2(v[0], v[1]))
	ci.draw_colored_polygon(p, color)


static func eye(ci: CanvasItem, c: Vector2, r: float, t: float, iris: Color) -> void:
	var shut := fmod(t + c.x * 0.01, 4.3) < 0.13
	if shut:
		ci.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Palette.INK, r * 0.35, true)
		return
	ci.draw_circle(c, r, Palette.PAPER)
	ci.draw_circle(c + Vector2(sin(t * 0.7) * r * 0.18, r * 0.12), r * 0.62, iris)
	ci.draw_circle(c + Vector2(sin(t * 0.7) * r * 0.22, r * 0.14), r * 0.32, Palette.INK)


## A limb that tapers from w0 to w1 along a list of points.
static func limb(ci: CanvasItem, pts: PackedVector2Array, w0: float, w1: float, color: Color) -> void:
	var n := pts.size()
	for i in n:
		var k := float(i) / (n - 1)
		ci.draw_circle(pts[i], lerpf(w0, w1, k) / 2.0, color)
		if i > 0:
			ci.draw_line(pts[i - 1], pts[i], color, lerpf(w0, w1, k))


static func curve(a: Vector2, b: Vector2, c: Vector2, d: Vector2, n := 16) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n + 1:
		p.append(a.bezier_interpolate(b, c, d, float(i) / n))
	return p


static func teeth(ci: CanvasItem, a: Vector2, b: Vector2, n: int, h: float, color: Color) -> void:
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var q := a.lerp(b, float(i + 1) / n)
		ci.draw_colored_polygon(PackedVector2Array([p, q, (p + q) / 2.0 + Vector2(0, h)]), color)


# --- Shallows --------------------------------------------------------------

static func _barnacle(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	poly(ci, [[-140, 130], [-128, 40], [-92, -20], [-40, -52], [30, -58], [88, -24], [126, 36], [142, 130]], dark)
	poly(ci, [[-122, 130], [-108, 48], [-74, -4], [-30, -34], [26, -40], [74, -10], [104, 44], [118, 130]], body)
	for b: Array in [[-84, 8, 34], [70, 2, 38], [-20, -44, 46], [30, 58, 30], [-60, 74, 26], [92, 70, 24]]:
		var c := Vector2(b[0], b[1])
		var s: float = b[2]
		# Feathery legs combing the water
		for k in 5:
			var a := -PI / 2 + (k - 2) * 0.34 + sin(t * 2.0 + b[0]) * 0.18
			ci.draw_line(c + Vector2(0, -s * 0.5), c + Vector2(0, -s * 0.5) + Vector2(cos(a), sin(a)) * s * 1.05, mark, 3.5, true)
		poly(ci, [[c.x - s, c.y + s * 0.75], [c.x - s * 0.48, c.y - s * 0.6], [c.x + s * 0.48, c.y - s * 0.6], [c.x + s, c.y + s * 0.75]], pale)
		ci.draw_line(c + Vector2(-s * 0.18, -s * 0.5), c + Vector2(-s * 0.4, s * 0.7), body, 3.0, true)
		ci.draw_line(c + Vector2(s * 0.18, -s * 0.5), c + Vector2(s * 0.4, s * 0.7), body, 3.0, true)
		oval(ci, c + Vector2(0, -s * 0.6), s * 0.48, s * 0.2, Palette.INK)
	eye(ci, Vector2(-34, 24), 19, t, mark)
	eye(ci, Vector2(26, 20), 15, t + 1.0, mark)


static func _gulper(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	var sway := sin(t * 1.3) * 12
	limb(ci, curve(Vector2(40, 40), Vector2(150, 60), Vector2(150 + sway, -60), Vector2(96 + sway, -128)), 74, 6, body)
	var gape := 70 + sin(t * 1.1) * 8
	oval(ci, Vector2(-20, 18), 116, 96, body)
	oval(ci, Vector2(-34, 34), 92, gape, Palette.INK)
	oval(ci, Vector2(-34, 34 + gape * 0.45), 58, gape * 0.42, Color("8d3b4a"))
	teeth(ci, Vector2(-108, 6), Vector2(40, 6), 9, 24, Palette.PAPER)
	teeth(ci, Vector2(-94, 66), Vector2(28, 66), 7, -20, pale)
	eye(ci, Vector2(-62, -48), 17, t, mark)
	eye(ci, Vector2(18, -52), 17, t + 0.4, mark)
	# Its lure
	var tip := Vector2(-104 + sway, -118)
	ci.draw_polyline(curve(Vector2(-22, -74), Vector2(-30, -140), Vector2(-84, -156), tip), dark, 6, true)
	ci.draw_circle(tip, 24 + sin(t * 3) * 3, Color(mark, 0.25))
	ci.draw_circle(tip, 12, mark)


static func _eel(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	var s := sin(t * 1.5) * 14
	limb(ci, curve(Vector2(120, 150), Vector2(150, 20), Vector2(60, 10), Vector2(74, 150)), 52, 40, dark)
	var neck := curve(Vector2(-70, 150), Vector2(-150, -20), Vector2(70 + s, -10), Vector2(16 + s, -86), 22)
	limb(ci, neck, 84, 62, body)
	for i in range(3, neck.size() - 2, 3):
		ci.draw_circle(neck[i] + Vector2(-12, 4), 8, mark)
	# Fin along the back
	for i in range(2, neck.size() - 3, 2):
		var n := (neck[i + 1] - neck[i]).orthogonal().normalized()
		var base := neck[i] - n * 36
		ci.draw_colored_polygon(PackedVector2Array([base, neck[i + 2] - n * 34, base - n * 26 + Vector2(0, sin(t * 4 + i) * 4)]), dark)
	var h := Vector2(6 + s, -96)
	var jaw := 0.2 + absf(sin(t * 1.2)) * 0.2
	poly(ci, [[h.x + 34, h.y - 28], [h.x - 30, h.y - 38], [h.x - 112, h.y - 6], [h.x - 104, h.y + 10], [h.x + 30, h.y + 14]], body)
	poly(ci, [[h.x + 34, h.y + 6], [h.x - 92, h.y + 22 + jaw * 60], [h.x - 70, h.y + 38 + jaw * 60], [h.x + 20, h.y + 40]], dark)
	teeth(ci, h + Vector2(-100, 9), h + Vector2(-14, 12), 7, 15, Palette.PAPER)
	eye(ci, h + Vector2(-24, -16), 13, t, mark)
	poly(ci, [[h.x + 20, h.y - 30], [h.x + 62, h.y - 62], [h.x + 50, h.y - 12]], pale)


static func _gulls(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	for g: Array in [[-100, -70, 0.52, 1.7], [104, -84, 0.56, 0.6], [0, 24, 1.10, 0.0]]:
		var s: float = g[2]
		var flap := sin(t * 3.2 + g[3]) * 26 * s
		var c := Vector2(g[0], g[1] + sin(t * 1.6 + g[3]) * 9)
		for side: float in [-1.0, 1.0]:
			var tip := c + Vector2(side * 118 * s, -46 * s - flap)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(side * 14 * s, -16 * s), c + Vector2(side * 62 * s, -66 * s - flap * 0.6), tip, c + Vector2(side * 64 * s, -18 * s - flap * 0.3), c + Vector2(side * 16 * s, 26 * s)]), body)
			ci.draw_colored_polygon(PackedVector2Array([tip, c + Vector2(side * 88 * s, -56 * s - flap * 0.85), c + Vector2(side * 86 * s, -28 * s - flap * 0.6)]), dark)
		oval(ci, c + Vector2(0, 12 * s), 30 * s, 48 * s, pale)
		ci.draw_circle(c + Vector2(0, -44 * s), 25 * s, Palette.PAPER)
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -42) * s, c + Vector2(9, -42) * s, c + Vector2(0, -14) * s]), Palette.GOLD)
		ci.draw_line(c + Vector2(-19, -56) * s, c + Vector2(-5, -49) * s, Palette.INK, 4 * s, true)
		ci.draw_line(c + Vector2(19, -56) * s, c + Vector2(5, -49) * s, Palette.INK, 4 * s, true)
		ci.draw_circle(c + Vector2(-11, -47) * s, 4.5 * s, Palette.INK)
		ci.draw_circle(c + Vector2(11, -47) * s, 4.5 * s, Palette.INK)
		# A judge's sash in the suit's colour
		ci.draw_line(c + Vector2(-22, -12) * s, c + Vector2(24, 36) * s, mark, 11 * s, true)


# --- Deep ------------------------------------------------------------------

static func _crab(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var lift := sin(t * 2.4 + k * 1.3 + side) * 7
			ci.draw_polyline(PackedVector2Array([Vector2(side * 62, 58 + k * 12), Vector2(side * (112 + k * 9), 34 + k * 26 + lift), Vector2(side * (130 + k * 6), 122)]), dark, 15, true)
		var c := Vector2(side * 118, -56 + sin(t * 1.4 + side) * 11)
		limb(ci, curve(Vector2(side * 74, 26), Vector2(side * 128, 26), Vector2(side * 138, -10), c), 26, 22, body)
		var snap := 0.22 + 0.22 * absf(sin(t * 1.8 + side))
		ci.draw_circle(c, 27, body)
		for jaw: float in [-1.0, 1.0]:
			var a := -PI / 2 + jaw * snap
			var d := Vector2(cos(a), sin(a))
			var n := d.orthogonal() * jaw
			limb(ci, curve(c + n * -14, c + n * -30 + d * 34, c + n * -22 + d * 66, c + n * 4 + d * 80, 10), 24, 5, body if jaw < 0 else pale)
	oval(ci, Vector2(0, 52), 104, 62, body)
	oval(ci, Vector2(0, 78), 84, 32, dark)
	# The boat it carries
	poly(ci, [[-74, -22], [74, -22], [50, 16], [-50, 16]], Color("7a5236"))
	ci.draw_line(Vector2(-78, -22), Vector2(78, -22), Color("a87b52"), 8, true)
	ci.draw_line(Vector2(0, -22), Vector2(0, -98), Color("a87b52"), 7, true)
	ci.draw_circle(Vector2(0, -98), 22 + sin(t * 3) * 2, Color(mark, 0.28))
	ci.draw_circle(Vector2(0, -98), 11, mark)
	for side: float in [-1.0, 1.0]:
		ci.draw_line(Vector2(side * 30, 40), Vector2(side * 36, 20), dark, 8, true)
		eye(ci, Vector2(side * 36, 26), 14, t, mark)
	teeth(ci, Vector2(-32, 68), Vector2(32, 68), 5, 13, Palette.PAPER)


static func _ray(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	var f := sin(t * 1.7) * 34
	limb(ci, curve(Vector2(0, 50), Vector2(20, 130), Vector2(-60, 120), Vector2(-20 + f * 0.4, 168)), 16, 3, dark)
	for side: float in [-1.0, 1.0]:
		ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -84), Vector2(side * 64, -66), Vector2(side * 150, -20 - f), Vector2(side * 88, 30 - f * 0.3), Vector2(0, 76)]), body)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(side * 150, -20 - f), Vector2(side * 102, -46 - f * 0.7), Vector2(side * 88, 30 - f * 0.3)]), dark)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(side * 16, -80), Vector2(side * 40, -76), Vector2(side * 46, -116)]), pale)
		for k in 3:
			ci.draw_arc(Vector2(side * (34 + k * 24), -12 - f * 0.1 * k), 9, 0, TAU, 16, mark, 4, true)
		eye(ci, Vector2(side * 30, -50), 12, t, mark)
	# The veil
	for k in 7:
		var x := -36.0 + k * 12
		ci.draw_line(Vector2(x, -22), Vector2(x * 1.25 + sin(t * 2 + k) * 3, 30 - absf(x) * 0.3), Color(Palette.INK, 0.65), 4, true)
	ci.draw_line(Vector2(-42, -23), Vector2(42, -23), Palette.INK, 6, true)


static func _choir(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	for g: Array in [[-104, 30, 0.74, 2.0], [104, 30, 0.74, 3.1], [-56, 8, 0.92, 1.0], [56, 8, 0.92, 4.2], [0, -14, 1.14, 0.0]]:
		var s: float = g[2]
		var c := Vector2(g[0], g[1] + sin(t * 1.5 + g[3]) * 10)
		var hood := PackedVector2Array()
		for i in 17:
			var a := PI + PI * i / 16.0
			hood.append(c + Vector2(cos(a) * 44, sin(a) * 74 - 24) * s)
		for i in 7:
			hood.append(c + Vector2(50 - i * 16.6, 122 + (12 if i % 2 else 0) + sin(t * 2 + i) * 4) * s)
		ci.draw_colored_polygon(hood, body if s > 1 else dark)
		# Round moon faces, eyes closed, singing
		ci.draw_circle(c + Vector2(0, -34) * s, 33 * s, pale)
		for side: float in [-1.0, 1.0]:
			ci.draw_arc(c + Vector2(side * 14, -42) * s, 8 * s, 0.1 * PI, 0.9 * PI, 10, Palette.INK, 4 * s, true)
			ci.draw_circle(c + Vector2(side * 21, -28) * s, 5 * s, Color(mark, 0.6))
			ci.draw_polyline(curve(c + Vector2(side * 4, -92) * s, c + Vector2(side * 34, -84) * s, c + Vector2(side * 40, -50) * s, c + Vector2(side * 36, -14) * s, 8), mark, 6 * s, true)
		ci.draw_circle(c + Vector2(0, -19) * s, (5 + 4 * absf(sin(t * 2.2 + g[3]))) * s, Palette.INK)
		ci.draw_line(c + Vector2(-40, 26) * s, c + Vector2(40, 26) * s, mark, 6 * s, true)


static func _squid(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	for k in 7:
		var x := -66.0 + k * 22
		var sw := sin(t * 1.8 + k * 0.8) * 22
		limb(ci, curve(Vector2(x * 0.7, 40), Vector2(x * 1.5, 80), Vector2(x * 1.3 + sw, 110), Vector2(x * 2.0 + sw, 156)), 19, 5, dark if k % 2 else body)
	for side: float in [-1.0, 1.0]:
		var a := curve(Vector2(side * 50, 40), Vector2(side * 150, 60), Vector2(side * 150, -40), Vector2(side * (112 + sin(t * 1.4) * 9), -92))
		limb(ci, a, 17, 9, body)
		oval(ci, a[a.size() - 1], 13, 23, mark)
		ci.draw_colored_polygon(PackedVector2Array([Vector2(side * 20, -142), Vector2(side * 88, -106), Vector2(side * 44, -66)]), Color(pale, 0.8))
	var m := PackedVector2Array()
	for i in 25:
		var k := i / 24.0
		var a := PI * k
		m.append(Vector2(-cos(a) * 66, 46 - sin(a) * 202))
	ci.draw_colored_polygon(m, Color(body, 0.88))
	oval(ci, Vector2(0, -54), 34, 70, Color(pale, 0.40))
	oval(ci, Vector2(0, -44), 15, 36, Color(mark, 0.85))
	oval(ci, Vector2(-34, -84), 7, 26, Color(1, 1, 1, 0.45))
	oval(ci, Vector2(0, 40), 66, 26, body)
	eye(ci, Vector2(-37, 26), 21, t, mark)
	eye(ci, Vector2(37, 26), 21, t, mark)


# --- Abyss -----------------------------------------------------------------

static func _kelp(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	for k in 9:
		var x := -112.0 + k * 28
		var top := -96.0 - 46.0 * cos(x / 90.0)
		var sw := sin(t * 1.1 + k * 0.7) * 20
		var line := curve(Vector2(x * 0.8, 150), Vector2(x * 1.2 - sw, 60), Vector2(x * 0.7 + sw, -20), Vector2(x + sw * 1.5, top))
		limb(ci, line, 25, 7, dark if k % 2 else body)
		for i in range(3, line.size() - 1, 3):
			var side := 1.0 if (i + k) % 2 else -1.0
			ci.draw_colored_polygon(PackedVector2Array([line[i], line[i] + Vector2(side * 30, -14 + sin(t * 2 + i) * 4), line[i] + Vector2(side * 5, 19)]), body if k % 2 else pale)
	oval(ci, Vector2(0, 32), 74, 82, body)
	oval(ci, Vector2(0, 40), 56, 62, dark)
	eye(ci, Vector2(-25, 14), 17, t, mark)
	eye(ci, Vector2(25, 14), 17, t, mark)
	eye(ci, Vector2(0, -20), 12, t + 0.9, mark)
	oval(ci, Vector2(0, 66), 32, 17 + sin(t * 1.3) * 4, Palette.INK)
	teeth(ci, Vector2(-26, 58), Vector2(26, 58), 5, 11, Palette.PAPER)
	for k in 5:
		ci.draw_circle(Vector2(-72 + k * 36, -34 - 24 * sin(k * PI / 4.0) + sin(t * 1.4 + k) * 5), 11, mark)


static func _pilot(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	# A pale whale with bandaged eyes, steering by a wheel set in its brow
	var b := sin(t * 0.9) * 6
	poly(ci, [[-146, 150], [-140, 30 + b], [-112, -46 + b], [-52, -92 + b], [40, -96 + b], [108, -54 + b], [140, 26 + b], [146, 150]], body)
	poly(ci, [[-132, 150], [-118, 66 + b], [-60, 50 + b], [60, 50 + b], [118, 66 + b], [132, 150]], pale)
	for k in 9:
		ci.draw_line(Vector2(-96 + k * 24, 66 + b), Vector2(-104 + k * 26, 150), dark, 4, true)
	ci.draw_polyline(curve(Vector2(-128, 54 + b), Vector2(-60, 26 + b), Vector2(60, 26 + b), Vector2(128, 54 + b)), Palette.INK, 9, true)
	poly(ci, [[-138, -14 + b], [138, -14 + b], [134, 20 + b], [-134, 20 + b]], Palette.PAPER)
	for k in 6:
		ci.draw_line(Vector2(-120 + k * 44, 18 + b), Vector2(-98 + k * 44, -12 + b), Palette.PAPER_SHADE, 5, true)
	poly(ci, [[126, 0 + b], [168, 26 + b + sin(t * 2) * 8], [158, 46 + b + sin(t * 2) * 8], [124, 18 + b]], Palette.PAPER_SHADE)
	var c := Vector2(0, -72 + b)
	var r := sin(t * 0.8) * 1.4
	for k in 8:
		var a := r + k * TAU / 8
		var d := Vector2(cos(a), sin(a))
		ci.draw_line(c, c + d * 58, Color("a87b52"), 7, true)
		ci.draw_circle(c + d * 58, 7, mark)
	ci.draw_arc(c, 39, 0, TAU, 32, Color("7a5236"), 12, true)
	ci.draw_circle(c, 12, mark)


static func _bell(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	for k in 6:
		var x := -80.0 + k * 32
		var sw := sin(t * 1.5 + k) * 18
		limb(ci, curve(Vector2(x, 74), Vector2(x * 1.4, 110), Vector2(x * 1.2 + sw, 126), Vector2(x * 1.7 + sw, 164)), 25, 7, dark)
	var a := sin(t * 1.0) * 0.07
	var turn := Transform2D(a, Vector2(0, -130))
	var p := PackedVector2Array()
	for i in 17:
		var k := PI + PI * i / 16.0
		p.append(turn * Vector2(cos(k) * 66, sin(k) * 62 + 74))
	for v: Array in [[74, 146], [116, 204], [-116, 204], [-74, 146]]:
		p.append(turn * Vector2(v[0], v[1]))
	for k in 5:
		ci.draw_arc(Vector2(0, -132 - k * 17), 9, 0, TAU, 20, Color(pale, 1 - k * 0.21), 5, true)   # lost in the dark
	ci.draw_colored_polygon(p, body)
	ci.draw_line(turn * Vector2(-112, 196), turn * Vector2(112, 196), mark, 13, true)
	ci.draw_line(turn * Vector2(-67, 92), turn * Vector2(67, 92), dark, 8, true)
	ci.draw_polyline(PackedVector2Array([turn * Vector2(44, 34), turn * Vector2(28, 66), turn * Vector2(46, 88), turn * Vector2(30, 118)]), Palette.INK, 6, true)
	eye(ci, turn * Vector2(-32, 128), 19, t, mark)
	eye(ci, turn * Vector2(32, 128), 19, t, mark)
	teeth(ci, turn * Vector2(-62, 162), turn * Vector2(62, 162), 8, 20, Palette.PAPER)


static func _undertow(ci: CanvasItem, t: float, body: Color, dark: Color, pale: Color, mark: Color) -> void:
	var c := Vector2(0, 16)
	oval(ci, c, 150, 124, dark)
	for ring in 4:
		var r := 1.0 - ring * 0.19
		var p := PackedVector2Array()
		for i in 41:
			var a := TAU * i / 40.0
			var wob := 1.0 + 0.05 * sin(a * 5 + t * (2.0 + ring) + ring)
			p.append(c + Vector2(cos(a) * 144 * r * wob, sin(a) * 118 * r * wob))
		ci.draw_polyline(p, body.lerp(pale, ring * 0.24), 13 - ring * 2, true)
	for arm in 3:
		var p := PackedVector2Array()
		for i in 26:
			var k := i / 25.0
			var a := -t * 1.5 + arm * TAU / 3 + k * 4.4
			p.append(c + Vector2(cos(a) * lerpf(142, 42, k), sin(a) * lerpf(116, 34, k)))
		ci.draw_polyline(p, Color(mark, 0.85), 6, true)
	oval(ci, c, 58, 47, Palette.INK)
	for k in 12:
		var a := TAU * k / 12 + t * 0.4
		var d := Vector2(cos(a), sin(a) * 0.82)
		var n := Vector2(-sin(a), cos(a) * 0.82)
		ci.draw_colored_polygon(PackedVector2Array([c + d * 60 - n * 11, c + d * 60 + n * 11, c + d * 34]), Palette.PAPER)
	eye(ci, Vector2(-74, -86), 21, t, mark)
	eye(ci, Vector2(74, -86), 21, t + 0.2, mark)
