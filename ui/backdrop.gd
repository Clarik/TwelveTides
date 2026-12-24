@tool
extends Control
## The coast at night: sky, moon, lighthouse and moving water.
## Used twice on the table: once behind the beast, once (front_only) in front.
## The shaders paint everything soft; only the lighthouse itself is drawn here.

const Palette := preload("res://ui/palette.gd")
const NOISE := preload("res://assets/noise.png")
const ABOVE := 40.0   # room for wave crests over the horizon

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
## Rings on the water around a beast: where, how wide, how strong.
var ripple := Vector3.ZERO
var t := 0.0
var _sky: ColorRect
var _shore: Control
var _beam: ColorRect
var _sea: ColorRect
var _drawn := []   # what the lighthouse was last drawn for


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not front_only:
		_sky = _paint(preload("res://ui/sky.gdshader"))
		_shore = Control.new()
		_shore.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_shore, false, INTERNAL_MODE_FRONT)
		_shore.draw.connect(_draw_shore)
		_beam = _paint(preload("res://ui/beam.gdshader"))
	_sea = _paint(preload("res://ui/sea.gdshader"))
	_update()


func _paint(shader: Shader) -> ColorRect:
	var r := ColorRect.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("noise", NOISE)
	r.material = m
	add_child(r, false, INTERNAL_MODE_FRONT)
	return r


func _give(r: ColorRect, values: Dictionary) -> void:
	for key: String in values:
		(r.material as ShaderMaterial).set_shader_parameter(key, values[key])


func _process(delta: float) -> void:
	t += delta
	_update()


func _update() -> void:
	var w := size.x
	var hy := size.y * horizon
	var a := Color("16324a").lerp(Color("131f45"), clampf(depth, 0, 1)).lerp(Color("2a1536"), clampf(depth - 1, 0, 1))
	var sea := a.lerp(Color("5c8fa3"), dawn)
	var lamp := _lamp()
	var on := light * (1 - dawn * 0.8)
	var moonlight := Color(0.36, 0.42, 0.46) * (1 - dawn)
	var lamplight := Color(0.42, 0.33, 0.16) * (on * (0.55 + 0.45 * absf(sin(t * 0.5))) + flare)
	var dark := sea.darkened(0.45 * (1.0 - dawn * 0.6))
	var rows := 1
	var shape := PackedVector4Array([Vector4(0, 7, 0.5, 170), Vector4.ZERO, Vector4.ZERO])
	var tone := PackedColorArray([sea.lightened(0.16), sea, sea])
	if front_only:
		rows = 3
		shape = PackedVector4Array([Vector4(8, 10, 0.9, 250), Vector4(42, 11, -1.1, 310), Vector4(76, 8, 0.8, 230)])
		tone = PackedColorArray([sea.lightened(0.10), sea, dark])
	_sea.position = Vector2(0, hy - ABOVE)
	_sea.size = Vector2(w, (size.y - hy if front_only else 60.0) + ABOVE)
	_give(_sea, {"size": _sea.size, "above": ABOVE, "t": t, "rows": rows, "shape": shape, "tone": tone,
		"moon_tone": moonlight if front_only else moonlight * 1.3, "lamp_tone": lamplight,
		"moon_x": w * moon.x, "lamp_x": lamp.x, "ripple": ripple})
	if front_only:
		return
	_sky.size = Vector2(w, hy + 60)
	_give(_sky, {"size": _sky.size, "hy": hy, "t": t, "dawn": dawn, "moon": Vector2(w * moon.x, hy * moon.y),
		"top": Color("0a121d").lerp(Color("120a1c"), clampf(depth - 1, 0, 1)).lerp(Color("6f9fc4"), dawn),
		"low": Color("20425a").lerp(Color("252a5c"), clampf(depth, 0, 1)).lerp(Color("4a1f48"), clampf(depth - 1, 0, 1)).lerp(Color("f6c58b"), dawn)})
	_beam.size = Vector2(w, hy + 60)
	_beam.visible = on > 0.01 or flare > 0.01
	_give(_beam, {"size": _beam.size, "lamp": lamp, "angle": fmod(t * 0.5, TAU), "t": t, "on": on, "flare": flare})
	_shore.size = size
	var now := [size, horizon, light, dawn]
	if now != _drawn:
		_drawn = now
		_shore.queue_redraw()


func _foot() -> Vector2:
	return Vector2(size.x * 0.84, size.y * horizon + 16)


func _tall() -> float:
	return clampf(size.y * horizon * 0.44, 130, 260)


func _lamp() -> Vector2:
	return _foot() + Vector2(0, -_tall())


## A filled shape whose edge is softened by a fine line of the same colour.
func _soft(p: PackedVector2Array, color: Color) -> void:
	_shore.draw_colored_polygon(p, color)
	var line := p.duplicate()
	line.append(p[0])
	_shore.draw_polyline(line, color, 1.2, true)


func _draw_shore() -> void:
	var base := _foot()
	var h := _tall()
	var lamp := _lamp()
	var on := light * (1 - dawn * 0.8)
	var rock := Color("0c1520").lerp(Color("4a5560"), dawn)
	_soft(PackedVector2Array([base + Vector2(-120, 40), base + Vector2(-70, 2), base + Vector2(-34, -14), base + Vector2(38, -16), base + Vector2(90, -2), base + Vector2(200, 40)]), rock)
	var wall := Color("c9bfae").lerp(Palette.PAPER, dawn).darkened(0.32 * (1 - dawn))
	var red := Color("8e3a2c").darkened(0.25 * (1 - dawn))
	var tw := h * 0.105
	_soft(PackedVector2Array([base + Vector2(-tw * 1.5, -12), base + Vector2(-tw, -h + 26), base + Vector2(tw, -h + 26), base + Vector2(tw * 1.5, -12)]), wall)
	for k in 2:
		var y0 := lerpf(-12, -h + 26, 0.22 + k * 0.38)
		var y1 := lerpf(-12, -h + 26, 0.40 + k * 0.38)
		var w0 := lerpf(tw * 1.5, tw, 0.22 + k * 0.38)
		var w1 := lerpf(tw * 1.5, tw, 0.40 + k * 0.38)
		_soft(PackedVector2Array([base + Vector2(-w0, y0), base + Vector2(-w1, y1), base + Vector2(w1, y1), base + Vector2(w0, y0)]), red)
	# The side away from the moon lies in shade
	var shade := Color(Color("0c1520"), 0.34 * (1 - dawn * 0.6))
	var none := Color(shade, 0)
	_shore.draw_polygon(PackedVector2Array([base + Vector2(-tw * 0.3, -12), base + Vector2(-tw * 0.2, -h + 26), base + Vector2(tw, -h + 26), base + Vector2(tw * 1.5, -12)]), PackedColorArray([none, none, shade, shade]))
	_soft(PackedVector2Array([lamp + Vector2(-tw * 1.35, 20), lamp + Vector2(tw * 1.35, 20), lamp + Vector2(tw * 1.35, 27), lamp + Vector2(-tw * 1.35, 27)]), rock)
	_shore.draw_rect(Rect2(lamp + Vector2(-tw * 0.75, -13), Vector2(tw * 1.5, 33)), Color("ffe08a").lerp(Color("28323c"), 1 - on))
	_soft(PackedVector2Array([lamp + Vector2(-tw * 1.1, -13), lamp + Vector2(0, -13 - tw * 1.2), lamp + Vector2(tw * 1.1, -13)]), red)
