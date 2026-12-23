@tool
extends Control
## The coast at night: sky, moon, lighthouse and moving water.
## Used twice on the table: once behind the beast, once (front_only) in front.

const Palette := preload("res://ui/palette.gd")

@export var front_only := false
## Where the horizon sits, as a share of the height.
@export_range(0.1, 0.95) var horizon := 0.5
## 1 = lamp lit, 0 = dark.
@export_range(0.0, 1.0) var light := 1.0
## 0 = night, 1 = morning.
@export_range(0.0, 1.0) var dawn := 0.0
## 0 = calm shallows, 1 = deep, 2 = abyss.
@export_range(0.0, 2.0) var depth := 0.0
## Where the moon hangs: share of the width, share of the sky.
@export var moon := Vector2(0.15, 0.24)
## Extra brightness for the beam, used when a joker is played.
var flare := 0.0
var t := 0.0
var _stars: Array[Vector3] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for i in 70:
		_stars.append(Vector3(r.randf(), r.randf(), r.randf_range(1.0, 2.6)))


func _process(delta: float) -> void:
	t += delta
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var hy := size.y * horizon
	var a := Color("16324a").lerp(Color("131f45"), clampf(depth, 0, 1)).lerp(Color("2a1536"), clampf(depth - 1, 0, 1))
	var sea := a.lerp(Color("5c8fa3"), dawn)
	if front_only:
		_wave(hy + 6, 11, 0.9, 210, sea.lightened(0.10), size.y)
		_wave(hy + 40, 13, -1.2, 260, sea, size.y)
		draw_rect(Rect2(0, hy + 66, w, size.y - hy - 66), sea.darkened(0.45 * (1.0 - dawn * 0.6)))
		_wave(hy + 74, 9, 0.8, 190, sea.darkened(0.45 * (1.0 - dawn * 0.6)), size.y)
		return
	var top := Color("0a121d").lerp(Color("120a1c"), clampf(depth - 1, 0, 1)).lerp(Color("6f9fc4"), dawn)
	var low := Color("20425a").lerp(Color("252a5c"), clampf(depth, 0, 1)).lerp(Color("4a1f48"), clampf(depth - 1, 0, 1)).lerp(Color("f6c58b"), dawn)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w, hy + 40), Vector2(0, hy + 40)]), PackedColorArray([top, top, low, low]))
	for s in _stars:
		draw_circle(Vector2(s.x * w, s.y * hy * 0.9), s.z, Color(Palette.PAPER, (0.35 + 0.3 * sin(t * 1.3 + s.x * 40)) * (1 - dawn)))
	draw_circle(Vector2(w * moon.x, hy * moon.y), 34, Color(Palette.PAPER, 0.9 * (1 - dawn)))
	draw_circle(Vector2(w * moon.x + 13, hy * moon.y - 7), 29, top.lerp(low, hy * moon.y / (hy + 40)))
	if dawn > 0:
		draw_circle(Vector2(w * 0.3, hy + 40 - 90 * dawn), 60, Color(Color("fff0cf"), dawn))
	_lighthouse(Vector2(w * 0.84, hy + 16), hy)
	_wave(hy, 7, 0.5, 170, sea.lightened(0.16), size.y)


func _lighthouse(base: Vector2, hy: float) -> void:
	var h := clampf(hy * 0.44, 130, 260)
	var lamp := base + Vector2(0, -h)
	var on := light * (1 - dawn * 0.8)
	if on > 0.01:
		for k in 2:
			var a := t * 0.5 + k * PI
			# A turning beam, squashed so it seems to sweep towards us
			var dir := Vector2(cos(a), sin(a) * 0.20 - 0.05)
			var side := dir.orthogonal().normalized() * (50 + 110 * (0.5 + 0.5 * sin(a)))
			var far := lamp + dir * (size.x * 1.3)
			var c := Color(Color("ffe9ad"), minf(0.75, (0.20 + flare * 0.5) * on))
			draw_polygon(PackedVector2Array([lamp, far - side, far + side]), PackedColorArray([c, Color(c, 0), Color(c, 0)]))
		draw_circle(lamp, 46 + flare * 90, Color(Color("ffe08a"), (0.16 + flare * 0.3) * on))
	var rock := Color("0c1520").lerp(Color("4a5560"), dawn)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-120, 40), base + Vector2(-70, 2), base + Vector2(-34, -14), base + Vector2(38, -16), base + Vector2(90, -2), base + Vector2(200, 40)]), rock)
	var wall := Color("c9bfae").lerp(Palette.PAPER, dawn).darkened(0.32 * (1 - dawn))
	var tw := h * 0.105
	draw_colored_polygon(PackedVector2Array([base + Vector2(-tw * 1.5, -12), base + Vector2(-tw, -h + 26), base + Vector2(tw, -h + 26), base + Vector2(tw * 1.5, -12)]), wall)
	for k in 2:
		var y0 := lerpf(-12, -h + 26, 0.22 + k * 0.38)
		var y1 := lerpf(-12, -h + 26, 0.40 + k * 0.38)
		var w0 := lerpf(tw * 1.5, tw, 0.22 + k * 0.38)
		var w1 := lerpf(tw * 1.5, tw, 0.40 + k * 0.38)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-w0, y0), base + Vector2(-w1, y1), base + Vector2(w1, y1), base + Vector2(w0, y0)]), Color("8e3a2c").darkened(0.25 * (1 - dawn)))
	draw_rect(Rect2(lamp + Vector2(-tw * 1.35, 20), Vector2(tw * 2.7, 7)), rock)
	draw_rect(Rect2(lamp + Vector2(-tw * 0.75, -13), Vector2(tw * 1.5, 33)), Color("ffe08a").lerp(Color("28323c"), 1 - on))
	draw_colored_polygon(PackedVector2Array([lamp + Vector2(-tw * 1.1, -13), lamp + Vector2(0, -13 - tw * 1.2), lamp + Vector2(tw * 1.1, -13)]), Color("8e3a2c").darkened(0.25 * (1 - dawn)))


func _wave(y: float, amp: float, speed: float, length: float, color: Color, bottom: float) -> void:
	var p := PackedVector2Array()
	var steps := maxi(56, int(size.x / 13))
	for i in steps + 1:
		var x := size.x * i / steps
		p.append(Vector2(x, y + sin(x / length * TAU + t * speed) * amp + sin(x / length * 2.3 * TAU - t * speed * 1.4) * amp * 0.35))
	var line := p.duplicate()
	p.append(Vector2(size.x, bottom))
	p.append(Vector2(0, bottom))
	draw_colored_polygon(p, color)
	draw_polyline(line, Color(Palette.FOAM, 0.28), 2.5, true)
