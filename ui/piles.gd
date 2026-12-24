extends Control
## The deck, the discard pile, and the cards played at this beast.

## Someone tapped the "deck" or the "discard" to see what is in it.
signal looked(which: String)

const Palette := preload("res://ui/palette.gd")
const CardView := preload("res://ui/card_view.gd")
const MINI := Vector2(62, 74)
const REACH := 150.0   # how far from each side a tap still counts

var deck := 0:
	set(v):
		deck = v
		queue_redraw()
var discard := 0:
	set(v):
		discard = v
		queue_redraw()
## The card face up on the discard pile, or -1.
var top := -1:
	set(v):
		top = v
		queue_redraw()
var played: Array[int] = []
var _font: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")


func add_discard(card: int) -> void:
	discard += 1
	top = card


func deck_at() -> Vector2:
	return Vector2(MINI.x / 2 + 6, MINI.y / 2 + 2)


func discard_at() -> Vector2:
	return Vector2(size.x - MINI.x / 2 - 6, MINI.y / 2 + 2)


func chip_at(i: int, n: int) -> Vector2:
	var room := size.x - 2 * (MINI.x + 60) - MINI.x
	var step := minf(MINI.x + 6, room / maxf(1, n - 1))
	return Vector2(size.x / 2 + (i - (n - 1) / 2.0) * step, MINI.y / 2 + 2)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if event.position.x < REACH or event.position.x > size.x - REACH:
			accept_event()
			looked.emit("deck" if event.position.x < REACH else "discard")


func _get_cursor_shape(at: Vector2) -> CursorShape:
	return CURSOR_POINTING_HAND if at.x < REACH or at.x > size.x - REACH else CURSOR_ARROW


func _draw() -> void:
	_pile(deck_at(), deck, -1, "Deck %d" % deck, Palette.DANGER.lightened(0.2) if deck == 0 else Palette.FOAM)
	_pile(discard_at(), discard, top, "Discard %d" % discard, Palette.FOAM)
	for i in played.size():
		draw_set_transform(chip_at(i, played.size()) - MINI / 2)
		CardView.draw_card(self, _font, played[i], MINI, true)
	draw_set_transform(Vector2.ZERO)


## A stack that grows with `n`; `face` is the card on top, or -1 for a back.
func _pile(at: Vector2, n: int, face: int, title: String, color: Color) -> void:
	if n == 0:
		draw_style_box(Palette.box(Color(Palette.NIGHT, 0.5), 8, 2, Color(Palette.MUTED, 0.6)), Rect2(at - MINI / 2, MINI))
	var layers := mini(3, ceili(n / 12.0))
	for k in layers:
		draw_set_transform(at - MINI / 2 + Vector2(0, -k * 4))
		if face >= 0 and k == layers - 1:
			CardView.draw_card(self, _font, face, MINI, true)
		elif face >= 0:
			draw_style_box(Palette.box(Palette.PAPER_SHADE, 5), Rect2(Vector2.ZERO, MINI))
		else:
			CardView.draw_card(self, _font, 0, MINI, false)
	draw_set_transform(Vector2.ZERO)
	var w := _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x
	draw_string(_font, Vector2(clampf(at.x - w / 2, 0, size.x - w), MINI.y + 30), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, color)
