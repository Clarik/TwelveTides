extends RefCounted
## How the screens fit phones, tablets and computer windows.

## The size the screens are laid out for. A window wider than it is tall gets
## its own, so text stays readable on a small laptop.
const TALL := Vector2i(720, 1280)
const WIDE := Vector2i(1280, 1120)

## From this width the whole hand fits in one row and the menu sits beside the lighthouse.
const WIDE_FROM := 1100.0
## On a wide screen the controls stay within this.
const COLUMN := 1440.0


static func base_for(window: Vector2) -> Vector2i:
	return WIDE if window.x > window.y * 1.1 else TALL


## The size the game sees in a window this big: the base, expanding one way.
static func laid_out(window: Vector2) -> Vector2i:
	var base := Vector2(base_for(window))
	return Vector2i((window / minf(window.x / base.x, window.y / base.y)).round())
