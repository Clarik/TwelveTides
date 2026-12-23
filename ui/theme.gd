extends RefCounted
## The look of every button, label and slider.

const Palette := preload("res://ui/palette.gd")
const TITLE: Font = preload("res://assets/fonts/IMFellEnglishSC.ttf")
const BODY: Font = preload("res://assets/fonts/IBMPlexSans-Regular.ttf")
const STRONG: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")


static func make() -> Theme:
	var t := Theme.new()
	t.default_font = BODY
	t.default_font_size = 28
	t.set_color("font_color", "Label", Palette.PAPER)
	# Plain button: outlined. "Main" button: solid gold, one per screen.
	_button(t, "Button", Color(Palette.NIGHT, 0.72), Palette.MUTED, Palette.PAPER)
	t.set_type_variation("MainButton", "Button")
	_button(t, "MainButton", Palette.GOLD, Palette.GOLD, Palette.INK)
	t.set_stylebox("panel", "PanelContainer", _roomy(Palette.box(Palette.DEEP, 22, 2, Color(Palette.MUTED, 0.5))))
	t.set_type_variation("TitleLabel", "Label")
	t.set_font("font", "TitleLabel", TITLE)
	t.set_font_size("font_size", "TitleLabel", 56)
	t.set_color("font_color", "TitleLabel", Palette.PAPER)
	t.set_type_variation("StrongLabel", "Label")
	t.set_font("font", "StrongLabel", STRONG)
	var groove := Palette.box(Color(Palette.NIGHT, 0.9), 8)
	groove.content_margin_top = 8
	groove.content_margin_bottom = 8
	var filled := Palette.box(Palette.GOLD, 8)
	filled.content_margin_top = 8
	filled.content_margin_bottom = 8
	t.set_stylebox("slider", "HSlider", groove)
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(icon, "HSlider", _knob())
	return t


static func _button(t: Theme, type: String, fill: Color, edge: Color, text: Color) -> void:
	t.set_font("font", type, STRONG)
	t.set_font_size("font_size", type, 32)
	t.set_stylebox("normal", type, Palette.box(fill, 16, 2, edge))
	t.set_stylebox("hover", type, Palette.box(fill.lightened(0.12), 16, 2, edge))
	t.set_stylebox("pressed", type, Palette.box(fill.darkened(0.25), 16, 2, Palette.GOLD))
	t.set_stylebox("disabled", type, Palette.box(Color(Palette.NIGHT, 0.6), 16, 2, Color(Palette.MUTED, 0.35)))
	t.set_stylebox("focus", type, StyleBoxEmpty.new())
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, type, text)
	t.set_color("font_disabled_color", type, Color(Palette.PAPER, 0.62))


static func _roomy(s: StyleBoxFlat) -> StyleBoxFlat:
	s.content_margin_left = 34
	s.content_margin_right = 34
	s.content_margin_top = 28
	s.content_margin_bottom = 32
	return s


static func _knob() -> Texture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.90, 0.98])
	g.colors = PackedColorArray([Palette.PAPER, Palette.PAPER, Color(Palette.PAPER, 0)])
	var x := GradientTexture2D.new()
	x.gradient = g
	x.width = 48
	x.height = 48
	x.fill = GradientTexture2D.FILL_RADIAL
	x.fill_from = Vector2(0.5, 0.5)
	x.fill_to = Vector2(1.0, 0.5)
	return x
