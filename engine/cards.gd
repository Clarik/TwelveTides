extends RefCounted
## Cards are plain ints so games are cheap to copy and save.
## Crew card: craft * 32 + number (1..10). Tamed beast: 128 + beast id.

const HARPOON := 0
const LAMP := 1
const ANCHOR := 2
const BELL := 3

const CRAFT_NAMES: Array[String] = ["Harpoon", "Lamp", "Anchor", "Bell"]
const TAMED_BASE := 128
const Beasts := preload("res://engine/beasts.gd")


static func crew(craft: int, number: int) -> int:
	return craft * 32 + number


static func is_tamed(card: int) -> bool:
	return card >= TAMED_BASE


static func number_of(card: int) -> int:
	if card >= TAMED_BASE:
		return Beasts.TAMED_NUMBER[Beasts.wave_of(card - TAMED_BASE)]
	return card % 32


static func craft_of(card: int) -> int:
	if card >= TAMED_BASE:
		return Beasts.CRAFT[card - TAMED_BASE]
	return card / 32


static func full_crew() -> Array[int]:
	var out: Array[int] = []
	for craft in 4:
		for number in range(1, 11):
			out.append(crew(craft, number))
	return out


static func label(card: int) -> String:
	if is_tamed(card):
		return "%s (%s %d)" % [Beasts.NAMES[card - TAMED_BASE], CRAFT_NAMES[craft_of(card)], number_of(card)]
	return "%s %d" % [CRAFT_NAMES[craft_of(card)], number_of(card)]
