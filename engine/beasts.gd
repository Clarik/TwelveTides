extends RefCounted
## The twelve beasts and every balance number in the game.

const BARNACLE := 0
const GULPER := 1
const EEL := 2
const GULLS := 3
const CRAB := 4
const RAY := 5
const CHOIR := 6
const SQUID := 7
const KELP := 8
const PILOT := 9
const BELL_BELOW := 10
const UNDERTOW := 11

const NAMES: Array[String] = [
	"Old Barnacle", "The Gulper", "Slack Eel", "The Gull Court",
	"Ferry Crab", "Widow Ray", "The Drowned Choir", "Glass Squid",
	"Mother Kelp", "The Blind Pilot", "The Bell Below", "The Undertow",
]

const TRAITS: Array[String] = [
	"Harpoons don't double",
	"Lamps draw half",
	"Anchors work at half strength",
	"Bells return nothing",
	"Heals 3 at the end of each turn",
	"Every third strike is 50% stronger",
	"Your hand limit is 1 lower",
	"A craft you used last turn has no power",
	"Heals 5 at the end of each turn",
	"Its strike grows by 2 each turn",
	"Locks one card in your hand each turn",
	"Copies two beasts you already beat",
]

## The craft a beast works as once it is tamed.
const CRAFT: Array[int] = [2, 1, 0, 3, 2, 0, 3, 1, 3, 1, 0, 2]

const WAVE_NAMES: Array[String] = ["Shallows", "Deep", "Abyss"]
const TAMED_NUMBER: Array[int] = [11, 14, 18]

const EASY := 0
const MEDIUM := 1
const HARD := 2
const DIFFICULTY_NAMES: Array[String] = ["Easy", "Medium", "Hard"]

## Difficulty is only this: how many beacon charges you start with, which is
## also the most you can hold. The beasts are the same on every level.
const CHARGES: Array[int] = [2, 1, 0]

const HAND_LIMIT := 8
## Indexed by wave: Shallows, Deep, Abyss.
const HEALTH: Array[int] = [16, 30, 50]
const STRIKE: Array[int] = [8, 13, 20]
const PAIR_LIMIT := 10


static func wave_of(beast: int) -> int:
	return beast / 4
