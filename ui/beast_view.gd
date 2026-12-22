extends Node2D
## The beast on the table: breathes, takes hits, attacks, sinks and rises.

const Art := preload("res://ui/beast_art.gd")

var id := -1
var t := 0.0
var home := Vector2.ZERO
var size_scale := 1.0
var anger := 0.0

var _mat := ShaderMaterial.new()


func _ready() -> void:
	_mat.shader = preload("res://ui/flash.gdshader")
	material = _mat


func _process(delta: float) -> void:
	t += delta * (1.0 + anger * 1.5)
	queue_redraw()


func _draw() -> void:
	if id >= 0:
		var breathe := 1.0 + sin(t * 1.8) * 0.012
		draw_set_transform(Vector2(randf_range(-2, 2) * anger, sin(t * 1.1) * 5), 0, Vector2(breathe, 2 - breathe))
		Art.draw(self, id, t)


func place(at: Vector2, s: float) -> void:
	home = at
	size_scale = s
	position = at
	scale = Vector2.ONE * s


func _tint(color: Color, amount: float) -> void:
	_mat.set_shader_parameter("tint", color)
	_mat.set_shader_parameter("amount", amount)


func rise(sec: float) -> Tween:
	visible = true
	anger = 0
	rotation = 0
	modulate.a = 1
	scale = Vector2.ONE * size_scale
	position = home + Vector2(0, 330 * size_scale)
	_tint(Color("0a1420"), 0.85)
	var tw := create_tween()
	tw.tween_property(self, "position", home + Vector2(0, -26), sec * 0.72).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(a: float) -> void: _tint(Color("0a1420"), a), 0.85, 0.0, sec * 0.9)
	tw.tween_property(self, "position", home, sec * 0.28).set_trans(Tween.TRANS_SINE)
	return tw


func hit(power: float, sec: float) -> Tween:
	var tw := create_tween()
	_tint(Color.WHITE, 0.95)
	var push := Vector2(0, -14 - 26 * power) * size_scale
	tw.tween_property(self, "position", home + push, sec * 0.14).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "rotation", randf_range(-0.12, 0.12) * (0.5 + power), sec * 0.14)
	tw.parallel().tween_property(self, "scale", Vector2(1.10, 0.88) * size_scale, sec * 0.14)
	tw.tween_method(func(a: float) -> void: _tint(Color.WHITE, a), 0.95, 0.0, sec * 0.36)
	tw.parallel().tween_property(self, "position", home, sec * 0.86).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "rotation", 0.0, sec * 0.86).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "scale", Vector2.ONE * size_scale, sec * 0.86).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	return tw


## Rears back and growls: a strike is coming.
func threaten(sec: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(self, "anger", 1.0, sec)
	tw.parallel().tween_property(self, "scale", Vector2.ONE * size_scale * 1.12, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "position", home + Vector2(0, -20), sec)
	return tw


## First half of an attack. The table shakes when this ends.
func lunge(target: Vector2, sec: float) -> Tween:
	var tw := create_tween()
	tw.tween_property(self, "position", home + Vector2(0, -54), sec * 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(self, "scale", Vector2(0.92, 1.12) * size_scale, sec * 0.5)
	tw.tween_property(self, "position", home.lerp(target, 0.62), sec * 0.28).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "scale", Vector2.ONE * size_scale * 1.7, sec * 0.28).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
	return tw


func settle(sec: float) -> Tween:
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "position", home, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "scale", Vector2.ONE * size_scale, sec).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "rotation", 0.0, sec)
	tw.tween_property(self, "anger", 0.0, sec)
	return tw


func sink(sec: float) -> Tween:
	anger = 0
	var tw := create_tween().set_parallel()
	tw.tween_property(self, "position", home + Vector2(40, 340 * size_scale), sec).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(self, "rotation", 0.55, sec).set_ease(Tween.EASE_IN)
	tw.tween_method(func(a: float) -> void: _tint(Color("0a1420"), a), 0.0, 0.8, sec)
	tw.chain().tween_callback(hide)
	return tw


## Exact finish: turns to gold light and shrinks into a card at `to`.
func tame(to: Vector2, sec: float) -> Tween:
	anger = 0
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: _tint(Color("ffe08a"), a), 0.0, 0.9, sec * 0.35)
	tw.parallel().tween_property(self, "scale", Vector2.ONE * size_scale * 1.12, sec * 0.35)
	tw.tween_property(self, "scale", Vector2.ONE * 0.08, sec * 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(self, "position", to, sec * 0.65).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(hide)
	return tw
