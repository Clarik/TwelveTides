extends Control
## Small face-up cards side by side, closing up if there isn't room.

const Palette := preload("res://ui/palette.gd")
const Cards := preload("res://engine/cards.gd")
const CardView := preload("res://ui/card_view.gd")
const MINI := Vector2(62, 74)

var cards: Array[int] = []
var _font: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")


## `snug` keeps the row as wide as its cards; otherwise it takes what it gets.
func _init(list: Array[int] = [], snug := false) -> void:
	cards = list
	accessibility_name = ", ".join(cards.map(func(c: int) -> String: return Cards.label(c)))
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(cards.size() * (MINI.x + 6) - 6 if snug else MINI.x, MINI.y + 4)
	if not snug:
		size_flags_horizontal = Control.SIZE_EXPAND_FILL


func step() -> float:
	return minf(MINI.x + 6, (size.x - MINI.x) / maxf(1, cards.size() - 1))


func _draw() -> void:
	for i in cards.size():
		draw_set_transform(Vector2(i * step(), 0))
		CardView.draw_card(self, _font, cards[i], MINI, true)
	draw_set_transform(Vector2.ZERO)
