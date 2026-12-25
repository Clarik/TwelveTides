extends RefCounted
## A goal to aim for during one game. It only watches what happens: no rule ever
## looks at it, and missing it changes nothing.

const Cards := preload("res://engine/cards.gd")

enum State { OPEN, DONE, MISSED }

## `n` is the number in the name on easy, medium and hard; 0 means it doesn't come up
## there. It is also how often the thing must happen, unless `goal` says otherwise.
## `one` is the name when n is 1. A simple computer player that ignores them reaches
## most of these in 40 to 70 of 100 games (test_engine.gd, part goals). Saves and records use the keys: never reuse one.
const ALL := {
	"exact": {"n": [6, 5, 3], "name": "Beat %d beasts exactly", "how": "Bring a beast to exactly 0, not below."},
	"calm": {"n": [4, 4, 0], "name": "Reach the queens without a joker", "how": "Beat all four jacks before you play a joker."},
	"single": {"n": [2, 1, 1], "name": "Beat %d beasts with one attack each", "one": "Beat a beast with one attack", "how": "Your first attack on a beast has to beat it. Clubs count twice."},
	"hold": {"n": [3, 2, 2], "name": "Bring %d strikes down to 0", "how": "Play enough spades on a beast that its strike falls to 0."},
	"quick": {"n": [8, 8, 9], "goal": 4, "name": "Beat 4 beasts in %d turns", "how": "Each attack is one turn. Defending and playing a joker don't count."},
	"together": {"n": [7, 5, 3], "name": "Attack with cards together %d times", "how": "Play cards with the same number, or an ace with another card."},
	"heavy": {"n": [22, 22, 20], "goal": 1, "name": "Deal %d damage in one attack", "how": "Clubs count twice, unless the beast is immune to clubs."},
	"allies": {"n": [4, 3, 1], "name": "Attack with %d beaten beasts", "one": "Attack with a beaten beast", "how": "Draw a jack, queen or king you have beaten, and attack with it."},
	"draw": {"n": [6, 6, 5], "goal": 1, "name": "Draw %d cards with one attack", "how": "Attack with diamonds when your hand has room for that many cards."},
	"return": {"n": [11, 10, 8], "goal": 1, "name": "Return %d cards with one attack", "how": "Attack with hearts when the discard pile has at least that many cards."},
	"red": {"n": [1, 1, 1], "name": "Beat a beast with red cards only", "how": "Use only hearts and diamonds on it, from your first attack to your last."},
	"neat": {"n": [7, 5, 3], "name": "Block %d strikes exactly", "how": "Discard cards that add up to the strike, with nothing to spare."},
	"untouched": {"n": [2, 2, 2], "name": "Beat %d beasts before they hit you", "how": "Beat a beast before you have to discard any cards to its strike."},
	"suits": {"n": [1, 1, 1], "name": "Use all four suits on one beast", "how": "Attack it with clubs, diamonds, spades and hearts. The suit it is immune to counts too."},
	"beasts": {"n": [9, 7, 5], "name": "Beat %d beasts", "how": "There are 12 in all: four jacks, four queens and four kings."},
}

const _BLACK := 1 << Cards.CLUBS | 1 << Cards.SPADES
const _EVERY := 15

var id := ""
var n := 1
var goal := 1
var have := 0
var state: State = State.OPEN
var turns := 0     # attacks so far in this game
# About the beast being fought
var attacks := 0
var strikes := 0
var suits := 0     # one bit for each suit played at it
var held := 0      # its strike has been brought to 0


static func make(which: String, level: int) -> RefCounted:
	var c: RefCounted = new()
	c.id = which
	c._size(maxi(1, ALL[which].n[level]))
	return c


func _size(number: int) -> void:
	n = number
	goal = ALL[id].get("goal", n)


static func for_level(level: int) -> Array[String]:
	var out: Array[String] = []
	for key: String in ALL:
		if ALL[key].n[level] > 0:
			out.append(key)
	return out


## Any one of them, but none of the last few.
static func pick(level: int, recent: Array, roll: int) -> String:
	var from := for_level(level).filter(func(key: String) -> bool: return not recent.has(key))
	return from[absi(roll) % from.size()]


func name() -> String:
	var text: String = ALL[id].get("one", ALL[id].name) if n == 1 else ALL[id].name
	return text % n if text.contains("%d") else text


func how() -> String:
	return ALL[id].how


## How far it has come, in a few words.
func count_text(so_far := have, now := state as int) -> String:
	if now == State.DONE:
		return "Done"
	if now == State.MISSED:
		return "Missed"
	if goal == 1:
		return "Not yet"
	var text := "%d of %d" % [so_far, goal]
	if id == "quick":
		text += ", %d turn%s left" % [n - turns, "" if n - turns == 1 else "s"]
	return text


## Looks at what an action did. True if there is news for the player.
func follow(events: Array[Dictionary], beasts_left: int) -> bool:
	if state != State.OPEN:
		return false
	var before := have
	var by_attack := false   # cards drawn by a joker don't count
	for e in events:
		match e.kind:
			"play":
				by_attack = true
				turns += 1
				attacks += 1
				for c: int in e.cards:
					suits |= 1 << Cards.suit_of(c)
					_count("allies", Cards.is_tamed(c))
				_count("together", e.cards.size() > 1)
				_count("suits", suits == _EVERY)
			"draw":
				_count("draw", by_attack and e.cards.size() >= n)
			"recall":
				_count("return", e.n >= n)
			"weaken":
				if e.strike == 0 and held == 0:
					held = 1
					_count("hold", true)
			"damage":
				_count("heavy", e.n >= n)
			"struck":
				strikes += 1
				var given := 0
				for c: int in e.cards:
					given += Cards.number_of(c)
				_count("neat", given == e.n)
			"refresh":
				if id == "calm":
					state = State.MISSED
			"beaten":
				_count("exact", e.clean)
				_count("single", attacks == 1)
				_count("red", suits & _BLACK == 0)
				_count("untouched", strikes == 0)
				for key: String in ["calm", "quick", "beasts"]:
					_count(key, true)
				attacks = 0
				strikes = 0
				suits = 0
				held = 0
	if have >= goal:
		have = goal
		state = State.DONE
	elif id == "quick" and turns >= n:
		state = State.MISSED
	elif id in ["exact", "untouched", "single"] and have + beasts_left < goal:
		state = State.MISSED
	return have != before or state != State.OPEN


func _count(key: String, happened: bool) -> void:
	if id == key and happened:
		have += 1


# --- Saving ----------------------------------------------------------------

## The most each number can be.
const _NUMBERS := {"n": 100, "have": 100, "state": 2, "turns": 100000, "attacks": 100000, "strikes": 100000, "suits": _EVERY, "held": 1}


func to_dict() -> Dictionary:
	var d := {"id": id}
	for key: String in _NUMBERS:
		d[key] = int(get(key))
	return d


## Null if this can't be one. The game itself goes on without it.
static func from_dict(d: Variant) -> RefCounted:
	if not d is Dictionary or not d.get("id") is String or not ALL.has(d.id):
		return null
	var c: RefCounted = new()
	c.id = d.id
	for key: String in _NUMBERS:
		var v: Variant = d.get(key)
		if not (v is int or v is float) or v != floorf(v) or v < 0 or v > _NUMBERS[key]:
			return null
		c.set(key, int(v))
	if c.n < 1:
		return null
	c._size(c.n)
	return c if c.have <= c.goal and (c.have == c.goal) == (c.state == State.DONE) else null
