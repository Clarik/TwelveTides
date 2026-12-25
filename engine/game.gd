extends RefCounted
## One voyage. Holds the state and applies actions; knows nothing about screens.
## The same seed and the same actions always give the same game.

const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")
const Challenge := preload("res://engine/challenge.gd")

enum Phase { PLAY, STRIKE, WON, LOST }

const SAVE_VERSION := 3

var difficulty := Beasts.MEDIUM
var phase: Phase = Phase.PLAY
var deck: Array[int] = []      # the top card is the last one
var hand: Array[int] = []
var in_play: Array[int] = []   # played at this beast; discarded once it is beaten
var discard: Array[int] = []
var order: Array[int] = []     # beast ids in the order they arrive
var tide := 0                  # index into order
var health := 0
var shield := 0                # total strike removed by spades this fight
var jokers := 0
var jokers_used := 0
var turns_total := 0
var clean_total := 0
var rng := RandomNumberGenerator.new()

## A goal the player took on, or null. It watches; the rules never look at it.
var challenge: Challenge

## What happened during the last action, for the screen to show in order.
var events: Array[Dictionary] = []
var record_events := true


func start(game_seed: int, level: int) -> void:
	rng.seed = game_seed
	difficulty = level
	deck = Cards.full_crew()
	_shuffle(deck)
	order.clear()
	for wave in 3:
		var group: Array[int] = [wave * 4, wave * 4 + 1, wave * 4 + 2, wave * 4 + 3]
		_shuffle(group)
		order.append_array(group)
	hand.clear()
	in_play.clear()
	discard.clear()
	jokers = Beasts.JOKERS[level]
	jokers_used = 0
	turns_total = 0
	clean_total = 0
	challenge = null
	tide = 0
	phase = Phase.PLAY
	events.clear()
	_begin_fight()
	_draw(Beasts.HAND_LIMIT)


# --- Questions -------------------------------------------------------------

func beast() -> int:
	return order[tide]


func beast_suit() -> int:
	return Beasts.SUIT[beast()]


func max_health() -> int:
	return Beasts.HEALTH[Beasts.wave_of(beast())]


## What the beast will hit for, if spades took off `extra` more.
func strike_now(extra := 0) -> int:
	return maxi(0, Beasts.STRIKE[Beasts.wave_of(beast())] - shield - extra)


func total_of(cards: Array[int]) -> int:
	var t := 0
	for c in cards:
		t += Cards.number_of(c)
	return t


func is_over() -> bool:
	return phase == Phase.WON or phase == Phase.LOST


func can_refresh() -> bool:
	return jokers > 0 and not is_over()


## Why these cards can't be played together, or "" if they can.
func play_problem(cards: Array[int]) -> String:
	if phase != Phase.PLAY:
		return "Not now"
	if cards.is_empty():
		return "Choose a card"
	for i in cards.size():
		if not hand.has(cards[i]):
			return "Not in your hand"
		if cards.find(cards[i]) != i:
			return "Choose different cards"
	if cards.size() == 1:
		return ""
	var ones := 0
	for c in cards:
		if Cards.number_of(c) == 1:
			ones += 1
	if ones > 0:
		return "" if cards.size() == 2 else "An ace pairs with one other card"
	for c in cards:
		if Cards.number_of(c) != Cards.number_of(cards[0]):
			return "Cards in a set need the same number"
	if total_of(cards) > Beasts.SET_LIMIT:
		return "A set can add up to %d at most" % Beasts.SET_LIMIT
	return ""


## Every legal play from the current hand.
func legal_plays() -> Array:
	var out: Array = []
	var n := hand.size()
	for mask in range(1, 1 << n):
		var pick: Array[int] = []
		for i in n:
			if mask & (1 << i):
				pick.append(hand[i])
				if pick.size() > 4:
					break
		if pick.size() <= 4 and play_problem(pick) == "":
			out.append(pick)
	return out


## Exactly what a play would do. The play itself uses this same result.
func preview(cards: Array[int]) -> Dictionary:
	var attack := total_of(cards)
	var suits: Array[int] = []
	var blocked := -1
	for c in cards:
		var suit := Cards.suit_of(c)
		if suit == beast_suit():
			blocked = suit
		elif not suits.has(suit):
			suits.append(suit)
	var damage := attack * 2 if suits.has(Cards.CLUBS) else attack
	var weaken := attack if suits.has(Cards.SPADES) else 0
	var recall := mini(attack, discard.size()) if suits.has(Cards.HEARTS) else 0
	var room := Beasts.HAND_LIMIT - (hand.size() - cards.size())
	var draw := clampi(mini(attack, room), 0, deck.size() + recall) if suits.has(Cards.DIAMONDS) else 0
	var left := health - damage
	return {
		"attack": attack, "suits": suits, "blocked": blocked, "damage": damage,
		"weaken": weaken, "recall": recall, "draw": draw,
		"health_after": maxi(0, left), "beaten": left <= 0, "clean": left == 0,
		"strike": 0 if left <= 0 else strike_now(weaken),
		"cover": total_of(hand) - attack,
	}


# --- Actions ---------------------------------------------------------------

func play(cards: Array[int]) -> bool:
	if play_problem(cards) != "":
		return false
	events.clear()
	var p := preview(cards)
	for c in cards:
		hand.erase(c)
	in_play.append_array(cards)
	turns_total += 1
	_event("play", {"cards": cards.duplicate(), "attack": p.attack, "suits": p.suits, "blocked": p.blocked})
	# Hearts always come before diamonds.
	if p.recall > 0:
		_recall(p.recall)
	if p.draw > 0:
		_draw(p.draw)
	if p.weaken > 0:
		shield += p.weaken
		_event("weaken", {"n": p.weaken, "strike": strike_now()})
	health = p.health_after
	_event("damage", {"n": p.damage, "health": health, "doubled": p.suits.has(Cards.CLUBS)})
	if p.beaten:
		_beaten(p.clean)
	elif strike_now() == 0:
		_event("held", {})
		_check_play()
	else:
		phase = Phase.STRIKE
		_check_strike()
	_tell_challenge()
	return true


func take_strike(cards: Array[int]) -> bool:
	if phase != Phase.STRIKE or total_of(cards) < strike_now():
		return false
	for i in cards.size():
		if not hand.has(cards[i]) or cards.find(cards[i]) != i:
			return false
	events.clear()
	for c in cards:
		hand.erase(c)
	discard.append_array(cards)
	_event("struck", {"n": strike_now(), "cards": cards.duplicate()})
	phase = Phase.PLAY
	_check_play()
	_tell_challenge()
	return true


## Play a joker: discard the whole hand and draw a new one.
func refresh() -> bool:
	if not can_refresh():
		return false
	events.clear()
	jokers -= 1
	jokers_used += 1
	_event("refresh", {"cards": hand.duplicate()})
	discard.append_array(hand)
	hand.clear()
	_draw(Beasts.HAND_LIMIT)
	if phase == Phase.STRIKE:
		_check_strike()
	else:
		_check_play()
	_tell_challenge()
	return true


# --- Inner workings --------------------------------------------------------

func _event(kind: String, data: Dictionary) -> void:
	if record_events:
		data["kind"] = kind
		events.append(data)


## Lets the challenge see what happened. Its news is shown before the next beast
## rises or the game ends.
func _tell_challenge() -> void:
	if challenge == null or not record_events:
		return
	var left := order.size() - tide - (1 if phase == Phase.WON else 0)
	if not challenge.follow(events, left):
		return
	var at := 0
	while at < events.size() and not events[at].kind in ["arrive", "won", "lost"]:
		at += 1
	events.insert(at, {"kind": "challenge", "have": challenge.have, "state": challenge.state})


func _shuffle(list: Array[int]) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := list[i]
		list[i] = list[j]
		list[j] = t


func _draw(n: int) -> void:
	var drawn: Array[int] = []
	while drawn.size() < n and not deck.is_empty() and hand.size() < Beasts.HAND_LIMIT:
		var c: int = deck.pop_back()
		hand.append(c)
		drawn.append(c)
	if not drawn.is_empty():
		_event("draw", {"cards": drawn})


func _recall(n: int) -> void:
	_shuffle(discard)
	var back: Array[int] = []
	for i in n:
		back.append(discard.pop_back())
	deck = back + deck
	# The pile goes back face up, so its new top card is in sight.
	_event("recall", {"n": n, "top": discard.back() if not discard.is_empty() else -1})


func _begin_fight() -> void:
	health = max_health()
	shield = 0
	_event("arrive", {"beast": beast()})


func _beaten(clean: bool) -> void:
	var card := Cards.TAMED_BASE + beast()
	if clean:
		deck.append(card)
		clean_total += 1
	else:
		discard.append(card)
	discard.append_array(in_play)
	in_play.clear()
	_event("beaten", {"beast": beast(), "clean": clean})
	if tide == order.size() - 1:
		phase = Phase.WON
		_event("won", {})
		return
	tide += 1
	phase = Phase.PLAY
	_begin_fight()
	_check_play()


## A joker is only a way out if there is a card left for it to draw: the deck is
## never refilled by one, so with an empty deck the game is already lost.
func _can_be_saved() -> bool:
	return jokers > 0 and not deck.is_empty()


func _check_play() -> void:
	if hand.is_empty() and not _can_be_saved():
		_lose()


func _check_strike() -> void:
	if total_of(hand) < strike_now() and not _can_be_saved():
		_lose()


func _lose() -> void:
	phase = Phase.LOST
	_event("lost", {})


# --- Saving ----------------------------------------------------------------

const _LISTS: Array[String] = ["deck", "hand", "in_play", "discard", "order"]
const _NUMBERS: Array[String] = ["difficulty", "phase", "tide", "health", "shield",
	"jokers", "jokers_used", "turns_total", "clean_total"]


func to_dict() -> Dictionary:
	var d := {"version": SAVE_VERSION}
	for key in _LISTS:
		d[key] = (get(key) as Array).duplicate()
	for key in _NUMBERS:
		d[key] = get(key)
	# 64-bit values go in as text: JSON numbers would lose digits.
	d["rng_seed"] = str(rng.seed)
	d["rng_state"] = str(rng.state)
	if challenge:
		d["challenge"] = challenge.to_dict()
	return d


## Returns false and changes nothing if the data isn't a usable save.
func from_dict(d: Dictionary) -> bool:
	if _whole(d.get("version")) and int(d.version) == 2:  # 1.0.0 called the jokers charges
		d = d.duplicate()
		d["version"] = SAVE_VERSION
		d["jokers"] = d.get("charges")
		d["jokers_used"] = d.get("charges_used")
	if not _sound(d):
		return false
	for key in _LISTS:
		var list: Array[int] = get(key)
		list.clear()
		for v: Variant in d[key]:
			list.append(int(v))
	for key in _NUMBERS:
		set(key, int(d[key]))
	rng.seed = str(d.rng_seed).to_int()
	rng.state = str(d.rng_state).to_int()
	challenge = Challenge.from_dict(d.get("challenge"))
	events.clear()
	return true


## JSON gives every number back as a float.
static func _whole(v: Variant) -> bool:
	return v is int or (v is float and v == floorf(v) and absf(v) < 1e9)


## Could this have been a real game? A damaged save must not open as a broken one.
static func _sound(d: Dictionary) -> bool:
	for key: String in _NUMBERS + (["version"] as Array[String]):
		if not _whole(d.get(key)):
			return false
	for key in _LISTS:
		if not d.get(key) is Array or not (d[key] as Array).all(_whole):
			return false
	for key: String in ["rng_seed", "rng_state"]:
		if not (d.get(key) is String and (d[key] as String).is_valid_int()):
			return false
	if int(d.version) != SAVE_VERSION or d.order.size() != 12 or d.hand.size() > Beasts.HAND_LIMIT:
		return false
	for limit: Array in [["difficulty", 2], ["phase", Phase.LOST], ["tide", 11], ["shield", 1000], ["jokers", 2], ["jokers_used", 2], ["turns_total", 100000], ["clean_total", 12]]:
		if int(d[limit[0]]) < 0 or int(d[limit[0]]) > limit[1]:
			return false
	# Four jacks, four queens, four kings
	var met := {}
	for i in 12:
		var id := int(d.order[i])
		if id < 0 or id > 11 or Beasts.wave_of(id) != i / 4 or met.has(id):
			return false
		met[id] = true
	# Every card in exactly one place, and of the beasts only the beaten ones
	var won := int(d.phase) == Phase.WON
	var want := Cards.full_crew()
	for i in int(d.tide) + (1 if won else 0):
		want.append(Cards.TAMED_BASE + int(d.order[i]))
	var got: Array[int] = []
	for key: String in ["deck", "hand", "in_play", "discard"]:
		for v: Variant in d[key]:
			got.append(int(v))
	want.sort()
	got.sort()
	if got != want:
		return false
	var wave := Beasts.wave_of(int(d.order[int(d.tide)]))
	if int(d.health) < (0 if won else 1) or int(d.health) > Beasts.HEALTH[wave]:
		return false
	# There is something to do
	if int(d.phase) == Phase.STRIKE and int(d.shield) >= Beasts.STRIKE[wave]:
		return false
	return int(d.phase) != Phase.PLAY or not d.hand.is_empty() or int(d.jokers) > 0
