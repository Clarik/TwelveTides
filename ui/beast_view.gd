extends Node2D
## The beast on the table: breathes, takes hits, attacks, sinks and rises.
##
## Three layers of movement add up, so none of them can fight another: one tween
## at a time moves the beast from place to place, springs answer blows, and slow
## waves keep it alive. It is drawn into a picture of its own, larger than it
## will be shown, which keeps its edges smooth and lets a shader light it.

const Art := preload("res://ui/beast_art.gd")
const AREA := Rect2(-215, -235, 430, 430)   # everything a beast can reach

var id := -1
var t := 0.0
var home := Vector2.ZERO
var size_scale := 1.0
var anger := 0.0
var _mat := ShaderMaterial.new()
var _stage := SubViewport.new()
var _model := Node2D.new()
var _picture := Sprite2D.new()
var _tw: Tween
# Springs: how far off, and how fast
var _push := Vector2.ZERO
var _push_v := Vector2.ZERO
var _squash := 0.0
var _squash_v := 0.0
var _twist := 0.0
var _twist_v := 0.0


func _ready() -> void:
	_stage.transparent_bg = true
	_stage.disable_3d = true
	_stage.gui_disable_input = true
	add_child(_stage)
	_stage.add_child(_model)
	_model.draw.connect(func() -> void:
		if id >= 0:
			Art.draw(_model, id, t))
	_mat.shader = preload("res://ui/beast.gdshader")
	_mat.set_shader_parameter("noise", preload("res://assets/noise.png"))
	_picture.material = _mat
	_picture.texture = _stage.get_texture()
	_picture.centered = false
	add_child(_picture)
	_sharpness(2.2)


## Picture dots per unit of drawing.
func _sharpness(per_unit: float) -> void:
	var side := clampi(int(ceilf(AREA.size.x * per_unit / 64) * 64), 512, 1280)
	if _stage.size.x != side:
		_stage.size = Vector2i(side, side)
	var k := side / AREA.size.x
	_model.scale = Vector2.ONE * k
	_model.position = -AREA.position * k
	_picture.offset = AREA.position * k


func _process(delta: float) -> void:
	var up := visible and id >= 0
	_stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS if up else SubViewport.UPDATE_DISABLED
	if not up:
		return
	t += delta * (1.0 + anger * 0.8)
	# In small steps, so a slow frame can't make the springs jump
	var steps := clampi(ceili(delta * 180), 1, 24)
	for i in steps:
		_spring(delta / steps)
	var breathe := sin(t * 1.8) * 0.014
	var shiver := Vector2(sin(t * 31) + 0.6 * sin(t * 47), 0.7 * sin(t * 39)) * anger
	_picture.position = _push + shiver + Vector2(sin(t * 0.7) * 3, sin(t * 1.1) * 5)
	_picture.rotation = _twist + sin(t * 0.8) * 0.012
	var k := _model.scale.x
	_picture.scale = Vector2(1 + breathe + _squash, 1 - breathe - _squash) / k
	_mat.set_shader_parameter("t", t)
	_mat.set_shader_parameter("anger", anger)
	_model.queue_redraw()


func _spring(dt: float) -> void:
	const PULL := 190.0
	const DRAG := 8.5
	_push_v += (-PULL * _push - DRAG * _push_v) * dt
	_push += _push_v * dt
	_squash_v += (-PULL * 1.5 * _squash - DRAG * _squash_v) * dt
	_squash += _squash_v * dt
	_twist_v += (-PULL * 0.8 * _twist - DRAG * _twist_v) * dt
	_twist += _twist_v * dt


## `dots` is how many screen dots one unit of the layout takes up.
func place(at: Vector2, s: float, dots := 1.0) -> void:
	home = at
	size_scale = s
	position = at
	scale = Vector2.ONE * s
	_sharpness(s * dots * 1.6)


## One tween at a time moves the beast; a new one takes over where it is.
func _move() -> Tween:
	if _tw and _tw.is_valid():
		_tw.kill()
	_tw = create_tween()
	return _tw


func _light(key: String) -> Callable:
	return func(v: float) -> void: _mat.set_shader_parameter(key, v)


func rise(sec: float) -> void:
	visible = true
	anger = 0
	rotation = 0
	scale = Vector2.ONE * size_scale
	position = home + Vector2(0, 330 * size_scale)
	for key in ["flash", "gold", "gone"]:
		_mat.set_shader_parameter(key, 0.0)
	_mat.set_shader_parameter("deep", 1.0)
	var tw := _move().set_parallel()
	tw.tween_property(self, "position", home, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(_light("deep"), 1.0, 0.0, sec * 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## A blow: the springs do the rest, on top of whatever else it is doing.
func hit(power: float) -> void:
	_push_v += Vector2(randf_range(-160, 160) * power, -260 - 620 * power)
	_squash_v += 1.1 + 2.2 * power
	_twist_v += [-1.0, 1.0].pick_random() * (0.7 + 2.2 * power)
	create_tween().tween_method(_light("flash"), 0.45 + 0.5 * power, 0.0, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Rears back and growls: a strike is coming.
func threaten(sec: float) -> void:
	var tw := _move().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "anger", 1.0, sec).set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "scale", Vector2.ONE * size_scale * 1.10, sec)
	tw.tween_property(self, "position", home + Vector2(0, -8 * size_scale), sec)
	tw.tween_property(self, "rotation", 0.0, sec)


## First half of an attack: coils up, then throws itself forward.
func lunge(target: Vector2, sec: float) -> void:
	var tw := _move()
	tw.tween_property(self, "position", home + Vector2(0, -62), sec * 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "scale", Vector2(0.93, 1.10) * size_scale, sec * 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "position", home.lerp(target, 0.62), sec * 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "scale", Vector2.ONE * size_scale * 1.7, sec * 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)


func settle(sec: float) -> void:
	var tw := _move().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", home, sec)
	tw.tween_property(self, "scale", Vector2.ONE * size_scale, sec)
	tw.tween_property(self, "rotation", 0.0, sec)
	tw.tween_property(self, "anger", 0.0, sec)


## Beaten: rears up once, then slides under.
func sink(sec: float) -> void:
	anger = 0
	var tw := _move()
	tw.tween_property(self, "position", home + Vector2(-8, -24) * size_scale, sec * 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "rotation", -0.07, sec * 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", home + Vector2(44, 340) * size_scale, sec * 0.76).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "rotation", 0.5, sec * 0.76).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.parallel().tween_method(_light("deep"), 0.0, 0.9, sec * 0.76)
	tw.tween_callback(hide)


## Exact finish: turns to gold and blows away in sparks.
func tame(sec: float) -> void:
	var tw := _move()
	tw.tween_method(_light("gold"), 0.0, 0.8, sec * 0.35).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "anger", 0.0, sec * 0.3)
	tw.parallel().tween_property(self, "scale", Vector2.ONE * size_scale * 1.06, sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_method(_light("gone"), 0.0, 1.0, sec * 0.75).set_delay(sec * 0.25).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(hide)
