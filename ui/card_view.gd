extends Control
## One card. Tapping it reports `tapped`; the table decides what that means.

signal tapped(card: int)

const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")
const Palette := preload("res://ui/palette.gd")
const Icon := preload("res://ui/suit_icon.gd")
const Art := preload("res://ui/beast_art.gd")

var card := 0
var face_up := true
var chosen := false:
	set(v):
		if chosen != v:
			chosen = v
			queue_redraw()
## Can't join the cards already chosen.
var faded := false:
	set(v):
		if faded != v:
			faded = v
			queue_redraw()
## The beast is immune to this card's power.
var blocked := false:
	set(v):
		if blocked != v:
			blocked = v
			queue_redraw()
var _font: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func setup(id: int, s: Vector2) -> void:
	card = id
	size = s
	pivot_offset = s / 2
	accessibility_name = Cards.label(id)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		tapped.emit(card)


func _draw() -> void:
	draw_card(self, _font, card, size, face_up, chosen, blocked, faded)


static func draw_card(ci: CanvasItem, font: Font, id: int, s: Vector2, up: bool, lit := false, no_power := false, dim := false) -> void:
	var u := s.x / 160.0
	var radius := int(13 * u)
	ci.draw_style_box(_box(Color(0, 0, 0, 0.35), radius), Rect2(Vector2(0, 5 * u), s))
	if not up:
		ci.draw_style_box(_box(Palette.SEA, radius, int(maxf(2, 5 * u)), Palette.PAPER_SHADE), Rect2(Vector2.ZERO, s))
		for k in 3:
			ci.draw_arc(s / 2 + Vector2(0, (k - 1) * s.y * 0.2 + 8 * u), 26 * u, PI * 1.12, PI * 1.88, 12, Palette.PAPER_SHADE, 4 * u, true)
		return
	var suit := Cards.suit_of(id)
	var tamed := Cards.is_tamed(id)
	var paper := Palette.DEEP if tamed else Palette.PAPER
	var ink: Color = Palette.SUIT_LIGHT[suit] if tamed else Palette.SUIT[suit]
	var edge := Palette.GOLD if lit else (ink if tamed else Palette.PAPER_SHADE)
	ci.draw_style_box(_box(paper, radius, int(maxf(1.5, (8 if lit else 4) * u)), edge), Rect2(Vector2.ZERO, s))
	var num := Cards.corner(id)
	var fs := int(62 * u)
	ci.draw_string(font, Vector2(16 * u, 62 * u), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	var at := Vector2(s.x - 48 * u, s.y - 50 * u)
	if tamed:
		ci.draw_set_transform(Vector2(s.x * 0.62, s.y * 0.64), 0, Vector2.ONE * 0.31 * u)
		Art.draw(ci, id - Cards.TAMED_BASE, 0.8)
		ci.draw_set_transform(Vector2.ZERO)
		Icon.draw(ci, suit, Vector2(30 * u, s.y - 30 * u), 36 * u, ink)
		at = Vector2(30 * u, s.y - 30 * u)
		if u > 0.6:  # what it is worth, where there is room to read it
			ci.draw_string(font, Vector2(0, 40 * u), str(Cards.number_of(id)), HORIZONTAL_ALIGNMENT_RIGHT, s.x - 16 * u, int(32 * u), Palette.GOLD)
	else:
		Icon.draw(ci, suit, at, 70 * u, ink)
	if no_power:
		var r := (24 if tamed else 42) * u
		ci.draw_line(at + Vector2(-r, -r), at + Vector2(r, r), paper, 13 * u, true)
		ci.draw_line(at + Vector2(-r, -r), at + Vector2(r, r), Palette.DANGER, 6 * u, true)
	if dim:
		ci.draw_style_box(_box(Color(Palette.NIGHT, 0.42), radius), Rect2(Vector2.ZERO, s))


static var _boxes := {}


static func _box(color: Color, radius: int, border := 0, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var key := [color, radius, border, edge]
	if not _boxes.has(key):
		_boxes[key] = Palette.box(color, radius, border, edge)
	return _boxes[key]
