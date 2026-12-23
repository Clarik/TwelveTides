extends RefCounted
## Cards are plain ints so games are cheap to copy and save.
## Crew card: suit * 32 + number (1..10). Tamed beast: 128 + beast id.

const CLUBS := 0
const DIAMONDS := 1
const SPADES := 2
const HEARTS := 3

const SUIT_NAMES: Array[String] = ["clubs", "diamonds", "spades", "hearts"]
const TAMED_BASE := 128
const Beasts := preload("res://engine/beasts.gd")


static func crew(suit: int, number: int) -> int:
	return suit * 32 + number


static func is_tamed(card: int) -> bool:
	return card >= TAMED_BASE


static func number_of(card: int) -> int:
	if card >= TAMED_BASE:
		return Beasts.STRIKE[Beasts.wave_of(card - TAMED_BASE)]
	return card % 32


static func suit_of(card: int) -> int:
	if card >= TAMED_BASE:
		return Beasts.SUIT[card - TAMED_BASE]
	return card / 32


static func full_crew() -> Array[int]:
	var out: Array[int] = []
	for suit in 4:
		for number in range(1, 11):
			out.append(crew(suit, number))
	return out


static func label(card: int) -> String:
	if is_tamed(card):
		return "%s, %s, worth %d" % [face_name(card - TAMED_BASE), Beasts.NAMES[card - TAMED_BASE], number_of(card)]
	return "%s of %s" % ["Ace" if number_of(card) == 1 else str(number_of(card)), SUIT_NAMES[suit_of(card)]]


## The corner of the card: A, 2 to 10, J, Q or K.
static func corner(card: int) -> String:
	if is_tamed(card):
		return Beasts.RANK_NAMES[Beasts.wave_of(card - TAMED_BASE)][0]
	return "A" if number_of(card) == 1 else str(number_of(card))


## Such as "Jack of spades".
static func face_name(beast: int) -> String:
	return "%s of %s" % [Beasts.RANK_NAMES[Beasts.wave_of(beast)], SUIT_NAMES[Beasts.SUIT[beast]]]
