extends RefCounted
## The twelve beasts are the face cards of the deck: four jacks, then four
## queens, then four kings, one of each suit.

const NAMES: Array[String] = [
	"Old Barnacle", "The Gulper", "Slack Eel", "The Gull Court",
	"Ferry Crab", "Widow Ray", "The Drowned Choir", "Glass Squid",
	"Mother Kelp", "The Blind Pilot", "The Bell Below", "The Undertow",
]

## Each beast shrugs off the power of its own suit, and works as that suit
## once it is on your side. 0 clubs, 1 diamonds, 2 spades, 3 hearts.
const SUIT: Array[int] = [2, 1, 0, 3, 2, 0, 3, 1, 3, 1, 0, 2]

const RANK_NAMES: Array[String] = ["Jack", "Queen", "King"]
const WAVE_NAMES: Array[String] = ["Shallows", "Deep", "Abyss"]
## Indexed by wave.
const HEALTH: Array[int] = [20, 30, 40]
const STRIKE: Array[int] = [10, 15, 20]

const EASY := 0
const MEDIUM := 1
const HARD := 2
const DIFFICULTY_NAMES: Array[String] = ["Easy", "Medium", "Hard"]
## Jokers at the start. Nothing else changes.
const JOKERS: Array[int] = [2, 1, 0]

const HAND_LIMIT := 8
const SET_LIMIT := 10


static func wave_of(beast: int) -> int:
	return beast / 4
