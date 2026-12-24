extends Control
## One card. Tapping it reports `tapped`; the table decides what that means.
##
## In hand it glides after its slot on a spring, which keeps its speed when the
## slot moves, so nothing jerks. On its way elsewhere it flies along a curve.

signal tapped(card: int)

const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")
const Palette := preload("res://ui/palette.gd")
const Icon := preload("res://ui/suit_icon.gd")
const Art := preload("res://ui/beast_art.gd")
const Mark := preload("res://ui/phase_mark.gd")

var card := 0
var face_up := true:
	set(v):
		if face_up != v:
			face_up = v
			queue_redraw()
var chosen := false:
	set(v):
		if chosen != v:
			chosen = v
			queue_redraw()
			set_process(true)
## Can't join the cards already chosen.
var faded := false:
	set(v):
		if faded != v:
			faded = v
			set_process(true)
## The beast is immune to this card's power.
var blocked := false:
	set(v):
		if blocked != v:
			blocked = v
			set_process(true)
## Being used to defend: only its number counts, so its suit fades, and once
## chosen it turns red and shows a shield.
var guarding := false:
	set(v):
		if guarding != v:
			guarding = v
			set_process(true)
## How fast it follows its slot.
var haste := 17.0
var _font: Font = preload("res://assets/fonts/IBMPlexSans-Medium.ttf")
var _slot := Vector2.ZERO
var _gliding := false
var _speed := Vector2.ZERO
var _lift := 0.0
var _dim := 0.0
var _cross := 0.0
var _guard := 0.0
var _hover := false
var _tw: Tween
static var _shadows := {}


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _ready() -> void:
	set_process(false)
	# A finger has no hover: it would stay lit after the tap.
	if not DisplayServer.is_touchscreen_available():
		for pair: Array in [[mouse_entered, true], [mouse_exited, false]]:
			(pair[0] as Signal).connect(func() -> void:
				_hover = pair[1]
				set_process(true))


# --- Moving ----------------------------------------------------------------

## Heads for this place from wherever it is, at whatever speed it has.
func glide(to: Vector2) -> void:
	_stop()
	_slot = to
	_gliding = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_process(true)


## Is there at once.
func jump(to: Vector2) -> void:
	_stop()
	_slot = to
	_gliding = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_speed = Vector2.ZERO
	position = to
	rotation = 0
	face_up = true
	scale = Vector2.ONE * (1 + 0.045 * _lift)
	set_process(true)


func _stop() -> void:
	if _tw and _tw.is_valid():
		_tw.kill()


## A tween that takes over from any movement so far.
func free_hand() -> Tween:
	_stop()
	_gliding = false
	_speed = Vector2.ZERO
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tw = create_tween()
	return _tw


## Flies to `to` along a curve pulled towards `bend`, growing to `grow`, ending
## turned by `turn`. With `flip` it turns over halfway.
func fly(to: Vector2, sec: float, bend := Vector2.ZERO, grow := 1.0, turn := 0.0, flip := false, wait := 0.0) -> Tween:
	var tw := free_hand()
	if wait > 0:
		tw.tween_interval(wait)
	var from := position
	var mid := (from + to) / 2 + bend
	var s0 := scale.y
	var r0 := rotation
	var up := face_up
	tw.tween_method(func(k: float) -> void:
		position = from.lerp(mid, k).lerp(mid.lerp(to, k), k)
		rotation = lerpf(r0, turn, k)
		var s := lerpf(s0, grow, k)
		scale = Vector2(s * (maxf(0.02, absf(cos(PI * k))) if flip else 1.0), s)
		if flip:
			face_up = up if k < 0.5 else not up, 0.0, 1.0, sec).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return tw


func _process(delta: float) -> void:
	var ease_in := 1 - exp(-delta * haste)
	var lift := (1.0 if chosen else (0.4 if _hover and not faded else 0.0)) if _gliding else 0.0
	var dim := 1.0 if faded else 0.0
	var cross := 1.0 if blocked else 0.0
	var guard := 1.0 if guarding else 0.0
	var still := absf(lift - _lift) < 0.004 and absf(dim - _dim) < 0.004 and absf(cross - _cross) < 0.004 and absf(guard - _guard) < 0.004
	_guard = guard if still else lerpf(_guard, guard, ease_in)
	_cross = cross if still else lerpf(_cross, cross, ease_in)
	_lift = lift if still else lerpf(_lift, lift, ease_in)
	_dim = dim if still else lerpf(_dim, dim, ease_in)
	queue_redraw()
	if _gliding:
		# A critically damped spring, exact for any frame length
		var off := position - _slot
		var fade := exp(-haste * delta)
		var step := (_speed + off * haste) * delta
		position = _slot + (off + step) * fade
		_speed = (_speed - step * haste) * fade
		rotation = clampf(_speed.x * 0.00010, -0.12, 0.12)
		scale = Vector2.ONE * (1 + 0.045 * _lift)
		if (position - _slot).length() < 0.1 and _speed.length() < 6:
			position = _slot
			_speed = Vector2.ZERO
			rotation = 0
		else:
			still = false
	if still:
		set_process(false)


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
	draw_card(self, _font, card, size, face_up, Vector2.ZERO, chosen, _cross, _dim, _lift, _guard)


## Draws one card with its top left corner at `corner`. It sets the transform itself, so a
## caller must not.
static func draw_card(ci: CanvasItem, font: Font, id: int, s: Vector2, up: bool, corner := Vector2.ZERO, lit := false, cross := 0.0, dim := 0.0, lift := 0.0, guard := 0.0) -> void:
	ci.draw_set_transform(corner)
	var u := s.x / 160.0
	var radius := int(13 * u)
	ci.draw_style_box(_shadow(radius, int(maxf(3, 9 * u))), Rect2(Vector2(0, (4 + 9 * lift) * u), s))
	if not up:
		ci.draw_style_box(_box(Palette.SEA, radius, int(maxf(2, 5 * u)), Palette.PAPER_SHADE), Rect2(Vector2.ZERO, s))
		for k in 3:
			ci.draw_arc(s / 2 + Vector2(0, (k - 1) * s.y * 0.2 + 8 * u), 26 * u, PI * 1.12, PI * 1.88, 12, Palette.PAPER_SHADE, 4 * u, true)
		return
	var suit := Cards.suit_of(id)
	var tamed := Cards.is_tamed(id)
	var paper := Palette.DEEP if tamed else Palette.PAPER
	var ink: Color = Palette.SUIT_LIGHT[suit] if tamed else Palette.SUIT[suit]
	var edge := Palette.GOLD.lerp(Palette.BLOCK, guard) if lit else (ink if tamed else Palette.PAPER_SHADE)
	ci.draw_style_box(_box(paper, radius, int(maxf(1.5, (8 if lit else 4) * u)), edge), Rect2(Vector2.ZERO, s))
	var num := Cards.corner(id)
	var fs := int(62 * u)
	ci.draw_string(font, Vector2(16 * u, 62 * u), num, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	var at := Vector2(s.x - 48 * u, s.y - 50 * u)
	var pip := ink.lerp(paper, 0.74 * guard)
	if tamed:
		ci.draw_set_transform(corner + Vector2(s.x * 0.62, s.y * 0.64), 0, Vector2.ONE * 0.31 * u)
		Art.draw(ci, id - Cards.TAMED_BASE, 0.8)
		ci.draw_set_transform(corner)
		Icon.draw(ci, suit, Vector2(30 * u, s.y - 30 * u), 36 * u, pip)
		at = Vector2(30 * u, s.y - 30 * u)
		if u > 0.6:  # what it is worth, where there is room to read it
			ci.draw_string(font, Vector2(0, 40 * u), str(Cards.number_of(id)), HORIZONTAL_ALIGNMENT_RIGHT, s.x - 16 * u, int(32 * u), Palette.GOLD)
	else:
		if not (lit and guard > 0.5):
			Icon.draw(ci, suit, at, 70 * u, pip)
	if lit and guard > 0.5:
		ci.draw_style_box(_box(Color(Palette.BLOCK, 0.24), radius), Rect2(Vector2.ZERO, s))
		Mark.paint(ci, true, Vector2(s.x - 48 * u, s.y - 50 * u), 38 * u, Palette.BLOCK)
	if cross > 0.01:   # it draws itself across the suit
		var r := (24 if tamed else 42) * u
		var tip := at + Vector2(r, r) * (2 * cross - 1)
		ci.draw_line(at + Vector2(-r, -r), tip, paper, 13 * u, true)
		ci.draw_line(at + Vector2(-r, -r), tip, Palette.DANGER, 6 * u, true)
	if dim > 0.01:
		ci.draw_style_box(_box(Color(Palette.NIGHT, snappedf(0.42 * dim, 0.03)), radius), Rect2(Vector2.ZERO, s))


static func _shadow(radius: int, soft: int) -> StyleBoxFlat:
	var key := [radius, soft]
	if not _shadows.has(key):
		var s := Palette.box(Color(0, 0, 0, 0.30), radius)
		s.shadow_color = Color(0, 0, 0, 0.22)
		s.shadow_size = soft
		_shadows[key] = s
	return _shadows[key]


static var _boxes := {}


static func _box(color: Color, radius: int, border := 0, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var key := [color, radius, border, edge]
	if not _boxes.has(key):
		_boxes[key] = Palette.box(color, radius, border, edge)
	return _boxes[key]
