extends RefCounted
## Every colour in the game, in one place.

const NIGHT := Color("0e1824")
const DEEP := Color("14263a")
const SEA := Color("1d4257")
const FOAM := Color("cfe3e6")
const PAPER := Color("f2e8d5")
const PAPER_SHADE := Color("dccdb0")
const INK := Color("1b2430")
const GOLD := Color("f2c14e")
const DANGER := Color("ec6547")
## Defending is red all over; attacking is gold.
const BLOCK := Color("c8372f")
const BLOCK_DEEP := Color("3d1318")
const MUTED := Color("8fa9b5")

## Clubs, diamonds, spades, hearts: black and red, as on any deck.
const SUIT: Array[Color] = [INK, Color("c0282d"), INK, Color("c0282d")]
## The same four for use on the night sky, where black would vanish.
const SUIT_LIGHT: Array[Color] = [PAPER, Color("ff6f61"), PAPER, Color("ff6f61")]
## Colours for effects and for the beasts' markings.
const ACCENT: Array[Color] = [Color("f07f63"), Color("f2c14e"), Color("7fbfe6"), Color("7fd0a6")]


static func box(color: Color, radius := 14, border := 0, border_color := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = border_color
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	return s
