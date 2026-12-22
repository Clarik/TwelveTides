extends RefCounted
## The twelve beasts. Three waves of four, one beast per craft in each wave.

const NAMES: Array[String] = [
	"Old Barnacle", "The Gulper", "Slack Eel", "The Gull Court",
	"Ferry Crab", "Widow Ray", "The Drowned Choir", "Glass Squid",
	"Mother Kelp", "The Blind Pilot", "The Bell Below", "The Undertow",
]

## Each beast shrugs off the power of its own craft, and works as that craft
## once it is on your side. 0 Harpoon, 1 Lamp, 2 Anchor, 3 Bell.
const CRAFT: Array[int] = [2, 1, 0, 3, 2, 0, 3, 1, 3, 1, 0, 2]

const WAVE_NAMES: Array[String] = ["Shallows", "Deep", "Abyss"]
## Indexed by wave.
const HEALTH: Array[int] = [20, 30, 40]
const STRIKE: Array[int] = [10, 15, 20]

const EASY := 0
const MEDIUM := 1
const HARD := 2
const DIFFICULTY_NAMES: Array[String] = ["Easy", "Medium", "Hard"]
## Beacon charges (the jokers) at the start. Nothing else changes.
const CHARGES: Array[int] = [2, 1, 0]

const HAND_LIMIT := 8
const SET_LIMIT := 10


static func wave_of(beast: int) -> int:
	return beast / 4
