extends Control
## Short-lived effects drawn over the table: weapons, splashes, slashes, numbers.

const Palette := preload("res://ui/palette.gd")
const Icon := preload("res://ui/suit_icon.gd")

var speed := 1.0
var _list: Array[Dictionary] = []
var _font: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if _list.is_empty():
		return
	for e in _list:
		e.t += delta * speed / e.dur
		if e.kind == "drops":
			for p: Array in e.bits:
				p[1] += Vector2(0, 1100) * delta * speed
				p[0] += p[1] * delta * speed
	_list = _list.filter(func(e: Dictionary) -> bool: return e.t < 1.0)
	queue_redraw()


func add(kind: String, dur: float, data: Dictionary) -> void:
	data["kind"] = kind
	data["dur"] = dur
	data["t"] = 0.0
	_list.append(data)


func drops(at: Vector2, color: Color, n: int, power: float) -> void:
	var bits: Array = []
	for i in n:
		var a := randf_range(-PI * 0.95, -PI * 0.05)
		bits.append([at + Vector2(randf_range(-30, 30), 0), Vector2(cos(a), sin(a)) * randf_range(0.35, 1.0) * power, randf_range(3, 9)])
	add("drops", 0.9, {"bits": bits, "color": color})


func number(at: Vector2, text: String, color: Color, fs := 92) -> void:
	add("number", 1.0, {"at": at, "text": text, "color": color, "fs": fs})


func screen(color: Color, dur: float) -> void:
	add("screen", dur, {"color": color})


func _draw() -> void:
	for e in _list:
		var t: float = e.t
		match e.kind:
			"drops":
				for p: Array in e.bits:
					draw_circle(p[0], p[2] * (1 - t), Color(e.color, 1 - t * t))
			"number":
				var up := 70 * (1 - pow(1 - t, 3))
				var s := 1.0 + 0.5 * maxf(0, 1 - t * 6)
				var w := _font.get_string_size(e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, e.fs).x
				draw_set_transform(e.at + Vector2(0, -up), 0, Vector2.ONE * s)
				var fade := clampf((1 - t) * 3, 0, 1)
				draw_string_outline(_font, Vector2(-w / 2, e.fs * 0.35), e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, e.fs, 16, Color(Palette.NIGHT, fade))
				draw_string(_font, Vector2(-w / 2, e.fs * 0.35), e.text, HORIZONTAL_ALIGNMENT_LEFT, -1, e.fs, Color(e.color, fade))
				draw_set_transform(Vector2.ZERO)
			"screen":
				draw_rect(Rect2(-Vector2(200, 200), size + Vector2(400, 400)), Color(e.color, e.color.a * (1 - t)))
			"harpoon":
				var k := minf(1, t / 0.55)
				var from: Vector2 = e.from
				var tip := from.lerp(e.to, k * k)
				var dir := (Vector2(e.to) - from).normalized()
				var a := clampf((1 - t) * 3, 0, 1)
				draw_line(from, tip - dir * 150, Color(Palette.PAPER_SHADE, a * 0.8), 4, true)
				draw_line(tip - dir * 190, tip, Color(Color("a87b52"), a), 15, true)
				var n := dir.orthogonal()
				draw_colored_polygon(PackedVector2Array([tip + dir * 52, tip - n * 36 - dir * 22, tip - dir * 3, tip + n * 36 - dir * 22]), Color(Palette.ACCENT[0], a))
			"slam":  # a plain hit: a bright crescent across the beast
				var k := minf(1, t * 2.4)
				var a := 1 - t
				for i in 3:
					var c: Vector2 = e.at + Vector2(0, (i - 1) * 26)
					var from := -1.05 + (i - 1) * 0.08
					draw_arc(c + Vector2(-40, 170), 230, -PI / 2 + from * 0.7, -PI / 2 + lerpf(from, 1.0, k) * 0.7, 22, Color(e.color if i == 1 else Palette.PAPER, a), (16 if i == 1 else 6) * a, true)
			"claws":  # the beast's strike, raking across the hand
				var r: Rect2 = e.rect
				var k := minf(1, t * 3.2)
				for i in 4:
					var x := r.position.x + r.size.x * (0.2 + i * 0.2)
					var a := Vector2(x + 90, r.position.y - 60)
					var b := Vector2(x - 90, r.end.y + 20)
					var m := a.lerp(b, k)
					var wide := 26.0 * (1 - t)
					var n := (b - a).normalized().orthogonal() * wide
					var mid := a.lerp(m, 0.5)
					if a.distance_to(m) > 4 and wide > 0.5:
						draw_colored_polygon(PackedVector2Array([a, mid + n, m, mid - n]), Color(Palette.DANGER, 1 - t))
						draw_line(a, m, Color(1, 0.95, 0.9, 1 - t), wide * 0.35, true)
			"spade":  # drops onto the beast and holds it down
				var k := minf(1, t / 0.4)
				var y := lerpf(-120, e.at.y, k * k)
				var a := clampf((1 - t) * 3, 0, 1)
				for i in 3:
					var x: float = e.at.x + (i - 1) * 44
					draw_line(Vector2(x, y - 90), Vector2(x, y - 90 - 260 * (1 - t)), Color(Palette.ACCENT[2], a * 0.6), 7, true)
				Icon.draw(self, 2, Vector2(e.at.x, y), 160, Color(Palette.SUIT_LIGHT[2], a))
			"mark":  # a symbol that pops up and fades
				var pop := 1 + 0.4 * maxf(0, 1 - t * 6)
				var color: Color = Palette.GOLD if e.suit == Icon.JOKER else Palette.SUIT_LIGHT[e.suit]
				Icon.draw(self, e.suit, e.at, 130 * pop, Color(color, clampf((1 - t) * 3, 0, 1)))
			"rings":
				for i in 3:
					var k := t * 1.3 - i * 0.16
					if k > 0 and k < 1:
						draw_arc(e.at, 30 + k * e.reach, 0, TAU, 48, Color(e.color, (1 - k) * 0.9), 9 * (1 - k) + 1, true)
				if e.has("suit"):
					draw_set_transform(e.at, sin(t * 22) * 0.35 * (1 - t))
					Icon.draw(self, e.suit, Vector2.ZERO, 130, Color(Palette.SUIT_LIGHT[e.suit], clampf((1 - t) * 3, 0, 1)))
					draw_set_transform(Vector2.ZERO)
			"rays":
				var a := sin(t * PI)
				for i in 10:
					var ang := i * TAU / 10 + t * 1.2
					var d := Vector2(cos(ang), sin(ang))
					var n := d.orthogonal() * 26
					var c := Color(e.color, a * 0.5)
					draw_polygon(PackedVector2Array([e.at, e.at + d * e.reach - n, e.at + d * e.reach + n]), PackedColorArray([c, Color(c, 0), Color(c, 0)]))
				if e.has("suit"):
					Icon.draw(self, e.suit, e.at, 130, Color(Palette.SUIT_LIGHT[e.suit], a))
			"immune":
				var a := clampf((1 - t) * 3, 0, 1)
				var pop := 1 + 0.4 * maxf(0, 1 - t * 6)
				Icon.draw(self, e.suit, e.at, 104 * pop, Color(Palette.SUIT_LIGHT[e.suit], a))
				draw_line(e.at + Vector2(-58, -58) * pop, e.at + Vector2(58, 58) * pop, Color(Palette.DANGER, a), 13, true)
