extends Control
## The deck, the discard pile, and the cards played at this beast.

const Palette := preload("res://ui/palette.gd")
const CardView := preload("res://ui/card_view.gd")
const MINI := Vector2(62, 74)

var deck := 0:
	set(v):
		deck = v
		queue_redraw()
var discard := 0:
	set(v):
		discard = v
		queue_redraw()
var played: Array[int] = []
var _font: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")


func deck_at() -> Vector2:
	return Vector2(MINI.x / 2 + 6, MINI.y / 2 + 2)


func discard_at() -> Vector2:
	return Vector2(size.x - MINI.x / 2 - 6, MINI.y / 2 + 2)


func chip_at(i: int, n: int) -> Vector2:
	var room := size.x - 2 * (MINI.x + 60) - MINI.x
	var step := minf(MINI.x + 6, room / maxf(1, n - 1))
	return Vector2(size.x / 2 + (i - (n - 1) / 2.0) * step, MINI.y / 2 + 2)


func _draw() -> void:
	for side: Array in [[deck, deck_at(), "Deck"], [discard, discard_at(), "Discard"]]:
		var at: Vector2 = side[1]
		var n: int = side[0]
		if n == 0:
			draw_style_box(Palette.box(Color(Palette.NIGHT, 0.5), 8, 2, Color(Palette.MUTED, 0.6)), Rect2(at - MINI / 2, MINI))
		for k in mini(3, ceili(n / 12.0)):
			draw_set_transform(at - MINI / 2 + Vector2(0, -k * 4))
			CardView.draw_card(self, _font, 0, MINI, false)
		draw_set_transform(Vector2.ZERO)
		var s := str(n)
		var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
		draw_string_outline(_font, at + Vector2(-w / 2, 10), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 12, Palette.NIGHT)
		draw_string(_font, at + Vector2(-w / 2, 10), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Palette.PAPER)
		var lw := _font.get_string_size(side[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
		var lx := clampf(at.x - lw / 2, 0, size.x - lw)
		draw_string(_font, Vector2(lx, MINI.y + 28), side[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Palette.FOAM)
	for i in played.size():
		draw_set_transform(chip_at(i, played.size()) - MINI / 2)
		CardView.draw_card(self, _font, played[i], MINI, true)
	draw_set_transform(Vector2.ZERO)
