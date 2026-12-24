extends Control
## The twelve beasts as small cards: beaten ones face up, then the one you are
## fighting, then the ones still to come, whose order is a secret.

const Game := preload("res://engine/game.gd")
const Beasts := preload("res://engine/beasts.gd")
const Palette := preload("res://ui/palette.gd")
const Icon := preload("res://ui/suit_icon.gd")

const PIP := Vector2(25, 31)
const GAP := 5.0
const WAVE_GAP := 17.0

var _suits: Array[int] = []   # of every beast met so far
var _beaten := 0
var _lost := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(12 * PIP.x + 9 * GAP + 2 * WAVE_GAP, PIP.y + 2)


func show_game(g: Game) -> void:
	_suits.clear()
	for t in g.tide + 1:
		_suits.append(Beasts.SUIT[g.order[t]])
	_beaten = 12 if g.phase == Game.Phase.WON else g.tide
	_lost = g.phase == Game.Phase.LOST
	accessibility_name = "%d of 12 beasts beaten" % _beaten
	queue_redraw()


func _draw() -> void:
	var x := (size.x - custom_minimum_size.x) / 2
	for i in 12:
		var r := Rect2(Vector2(x, (size.y - PIP.y) / 2), PIP)
		if i < _beaten:
			draw_style_box(Palette.box(Palette.PAPER, 5), r)
			Icon.draw(self, _suits[i], r.get_center(), 18, Palette.SUIT[_suits[i]])
		elif i < _suits.size():
			draw_style_box(Palette.box(Palette.NIGHT, 5, 3, Palette.DANGER if _lost else Palette.GOLD), r.grow(1))
			Icon.draw(self, _suits[i], r.get_center(), 16, Palette.SUIT_LIGHT[_suits[i]])
		else:
			draw_style_box(Palette.box(Color(Palette.NIGHT, 0.55), 5, 2, Color(Palette.MUTED, 0.55)), r)
		x += PIP.x + (WAVE_GAP if i % 4 == 3 else GAP)
