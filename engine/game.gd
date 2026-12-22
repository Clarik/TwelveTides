extends RefCounted
## One voyage. Holds the state and applies actions; knows nothing about screens.
## The same seed and the same actions always give the same game.

const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")

enum Phase { PLAY, STRIKE, REWARD, WON, LOST }

const SAVE_VERSION := 1

var difficulty := Beasts.MEDIUM
var phase: Phase = Phase.PLAY
var deck: Array[int] = []      # the top card is the last one
var hand: Array[int] = []
var discard: Array[int] = []
var order: Array[int] = []     # beast ids in the order they arrive
var tide := 0                  # index into order
var health := 0
var max_health := 0
var base_strike := 0
var weakened := 0              # total strike removed by anchors this fight
var turn := 1                  # turn number inside this fight
var traits: Array[int] = []
var last_crafts: Array[int] = []
var locked := -1               # card held shut by The Bell Below
var charges := 0
var tamed_count := 0
var turns_total := 0
var refreshes_used := 0
var rng := RandomNumberGenerator.new()

## What happened during the last action, for the screen to show.
var events: Array[Dictionary] = []
var record_events := true
## Overridable by the simulator.
var pair_limit := Beasts.PAIR_LIMIT
var health_table: Array[int] = Beasts.HEALTH
var strike_table: Array[int] = Beasts.STRIKE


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
	discard.clear()
	charges = max_charges()
	tamed_count = 0
	turns_total = 0
	refreshes_used = 0
	tide = 0
	events.clear()
	_begin_fight()
	_draw(hand_limit())
	_begin_turn()


# --- Questions -------------------------------------------------------------

func beast() -> int:
	return order[tide]


func has_trait(id: int) -> bool:
	return traits.has(id)


func hand_limit() -> int:
	return Beasts.HAND_LIMIT - (1 if traits.has(Beasts.CHOIR) else 0)


## The strike coming at the end of this turn, if `extra` more anchor were added.
func strike_now(extra := 0) -> int:
	var s := base_strike
	if traits.has(Beasts.PILOT):
		s += 2 * (turn - 1)
	if traits.has(Beasts.RAY) and turn % 3 == 0:
		s += ceili(s / 2.0)
	return maxi(0, s - weakened - extra)


func hand_total() -> int:
	var t := 0
	for c in hand:
		t += Cards.number_of(c)
	return t


func is_over() -> bool:
	return phase == Phase.WON or phase == Phase.LOST


func max_charges() -> int:
	return Beasts.CHARGES[difficulty]


func can_refresh() -> bool:
	return charges > 0 and (phase == Phase.PLAY or phase == Phase.STRIKE)


## Why these cards can't be played, or "" if they can.
func play_problem(cards: Array[int]) -> String:
	if phase != Phase.PLAY:
		return "Not now"
	if cards.is_empty():
		return "Choose a card"
	if cards.size() > 2:
		return "Two cards at most"
	for c in cards:
		if not hand.has(c):
			return "Not in your hand"
		if c == locked:
			return "That card is locked this turn"
	if cards.size() == 2:
		if cards[0] == cards[1]:
			return "Choose two different cards"
		if Cards.number_of(cards[0]) + Cards.number_of(cards[1]) > pair_limit:
			return "Two cards can add up to %d at most" % pair_limit
	return ""


## Exactly what a play would do. The play itself uses this same result.
func preview(cards: Array[int]) -> Dictionary:
	var number := 0
	var crafts: Array[int] = []
	for c in cards:
		number += Cards.number_of(c)
		var craft := Cards.craft_of(c)
		if not crafts.has(craft):
			crafts.append(craft)
	var damage := number
	var anchor := 0
	var recall := 0
	var draw := 0
	var silent: Array[int] = []
	for craft in crafts:
		if traits.has(Beasts.SQUID) and last_crafts.has(craft):
			silent.append(craft)
			continue
		match craft:
			Cards.HARPOON:
				if traits.has(Beasts.BARNACLE):
					silent.append(craft)
				else:
					damage = number * 2
			Cards.LAMP:
				draw = ceili(number / 2.0) if traits.has(Beasts.GULPER) else number
			Cards.ANCHOR:
				anchor = ceili(number / 2.0) if traits.has(Beasts.EEL) else number
			Cards.BELL:
				if traits.has(Beasts.GULLS):
					silent.append(craft)
				else:
					recall = number
	var left := hand.size() - cards.size()
	recall = mini(recall, discard.size())
	draw = clampi(mini(draw, hand_limit() - left), 0, deck.size() + recall)
	var health_after := health - damage
	var strike := strike_now(anchor)
	var cover := hand_total() - number
	return {
		"number": number, "crafts": crafts, "silent": silent, "damage": damage,
		"anchor": anchor, "recall": recall, "draw": draw,
		"health_after": maxi(0, health_after), "beaten": health_after <= 0,
		"clean": health_after == 0, "strike": 0 if health_after <= 0 else strike,
		"cover": cover,
	}


func discard_total(cards: Array[int]) -> int:
	var t := 0
	for c in cards:
		t += Cards.number_of(c)
	return t


# --- Actions ---------------------------------------------------------------

func play(cards: Array[int]) -> bool:
	if play_problem(cards) != "":
		return false
	events.clear()
	var p := preview(cards)
	for c in cards:
		hand.erase(c)
	_event("play", {"cards": cards.duplicate(), "number": p.number})
	if p.recall > 0:
		_recall(p.recall)
	if p.draw > 0:
		_draw(p.draw)
	if p.anchor > 0:
		weakened += p.anchor
		_event("anchor", {"n": p.anchor, "strike": strike_now()})
	health = p.health_after
	_event("damage", {"n": p.damage, "health": health})
	discard.append_array(cards)
	last_crafts.assign(p.crafts)
	turns_total += 1
	locked = -1
	if p.beaten:
		_beaten(p.clean)
	else:
		phase = Phase.STRIKE
		_check_strike()
	return true


func take_strike(cards: Array[int]) -> bool:
	if phase != Phase.STRIKE or discard_total(cards) < strike_now():
		return false
	var seen: Array[int] = []
	for c in cards:
		if not hand.has(c) or seen.has(c):
			return false
		seen.append(c)
	events.clear()
	for c in cards:
		hand.erase(c)
	discard.append_array(cards)
	_event("struck", {"n": strike_now(), "cards": cards.duplicate()})
	_end_turn()
	return true


func refresh() -> bool:
	if not can_refresh():
		return false
	events.clear()
	charges -= 1
	refreshes_used += 1
	discard.append_array(hand)
	hand.clear()
	locked = -1
	_event("refresh", {})
	_draw(hand_limit())
	if phase == Phase.STRIKE:
		_check_strike()
	else:
		_lock_a_card()
		_check_play()
	return true


func choose_reward(tame: bool) -> bool:
	if phase != Phase.REWARD:
		return false
	if not tame and charges >= max_charges():
		return false
	events.clear()
	if tame:
		_tame()
	else:
		charges += 1
		_event("relit", {})
	_next_tide()
	return true


# --- Inner workings --------------------------------------------------------

func _event(kind: String, data: Dictionary) -> void:
	if record_events:
		data["kind"] = kind
		events.append(data)


func _shuffle(list: Array[int]) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := list[i]
		list[i] = list[j]
		list[j] = t


func _draw(n: int) -> void:
	var drawn: Array[int] = []
	while drawn.size() < n and not deck.is_empty() and hand.size() < hand_limit():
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
	_event("recall", {"n": n})


func _begin_fight() -> void:
	var id := beast()
	var wave := Beasts.wave_of(id)
	max_health = health_table[wave]
	health = max_health
	base_strike = strike_table[wave]
	weakened = 0
	turn = 1
	last_crafts.clear()
	locked = -1
	traits.clear()
	if id == Beasts.UNDERTOW:
		var beaten: Array[int] = order.slice(0, tide)
		_shuffle(beaten)
		traits.append(beaten[0])
		traits.append(beaten[1])
	else:
		traits.append(id)
	_event("arrive", {"beast": id})


func _begin_turn() -> void:
	phase = Phase.PLAY
	_lock_a_card()
	_check_play()


func _lock_a_card() -> void:
	if traits.has(Beasts.BELL_BELOW) and hand.size() > 1:
		locked = hand[rng.randi_range(0, hand.size() - 1)]
		_event("locked", {"card": locked})


func _check_play() -> void:
	if hand.is_empty() and charges == 0:
		_lose()


func _check_strike() -> void:
	if strike_now() == 0:
		_end_turn()
	elif hand_total() < strike_now() and charges == 0:
		_lose()


func _end_turn() -> void:
	var heal := 0
	if traits.has(Beasts.CRAB):
		heal += 3
	if traits.has(Beasts.KELP):
		heal += 5
	heal = mini(heal, max_health - health)
	if heal > 0:
		health += heal
		_event("heal", {"n": heal, "health": health})
	turn += 1
	_begin_turn()


func _beaten(clean: bool) -> void:
	_event("beaten", {"beast": beast(), "clean": clean})
	if tide == order.size() - 1:
		phase = Phase.WON
		_event("won", {})
	elif clean and charges < max_charges():
		phase = Phase.REWARD
	else:
		# Nothing to relight, so a clean finish always tames.
		if clean:
			_tame()
		_next_tide()


func _tame() -> void:
	deck.append(Cards.TAMED_BASE + beast())
	tamed_count += 1
	_event("tamed", {"beast": beast()})


func _next_tide() -> void:
	tide += 1
	_begin_fight()
	_begin_turn()


func _lose() -> void:
	phase = Phase.LOST
	_event("lost", {})


# --- Saving ----------------------------------------------------------------

func to_dict() -> Dictionary:
	return {
		"version": SAVE_VERSION, "difficulty": difficulty, "phase": phase,
		"deck": deck.duplicate(), "hand": hand.duplicate(), "discard": discard.duplicate(),
		"order": order.duplicate(), "tide": tide, "health": health, "weakened": weakened,
		"turn": turn, "traits": traits.duplicate(), "last_crafts": last_crafts.duplicate(),
		"locked": locked, "charges": charges, "tamed_count": tamed_count,
		"turns_total": turns_total, "refreshes_used": refreshes_used,
		"max_health": max_health, "base_strike": base_strike,
		# 64-bit values go in as text: JSON numbers would lose digits.
		"rng_seed": str(rng.seed), "rng_state": str(rng.state),
	}


## Returns false and changes nothing if the data isn't a usable save.
func from_dict(d: Dictionary) -> bool:
	if int(d.get("version", 0)) != SAVE_VERSION:
		return false
	for key: String in to_dict():
		if not d.has(key):
			return false
	for key in ["deck", "hand", "discard", "order", "traits", "last_crafts"]:
		if not d[key] is Array:
			return false
	if d.order.size() != 12 or int(d.tide) < 0 or int(d.tide) > 11:
		return false
	difficulty = clampi(int(d.difficulty), 0, 2)
	phase = clampi(int(d.phase), 0, Phase.LOST) as Phase
	_load_ints(deck, d.deck)
	_load_ints(hand, d.hand)
	_load_ints(discard, d.discard)
	_load_ints(order, d.order)
	_load_ints(traits, d.traits)
	_load_ints(last_crafts, d.last_crafts)
	tide = int(d.tide)
	health = int(d.health)
	max_health = int(d.max_health)
	base_strike = int(d.base_strike)
	weakened = int(d.weakened)
	turn = int(d.turn)
	locked = int(d.locked)
	charges = int(d.charges)
	tamed_count = int(d.tamed_count)
	turns_total = int(d.turns_total)
	refreshes_used = int(d.refreshes_used)
	rng.seed = str(d.rng_seed).to_int()
	rng.state = str(d.rng_state).to_int()
	events.clear()
	return true


func _load_ints(into: Array[int], from: Array) -> void:
	into.clear()
	for v: Variant in from:
		into.append(int(v))
