extends SceneTree
## Rules tests. godot --headless --path . -s test/test_engine.gd [-- part=rules|random0|random1|...]

const Game := preload("res://engine/game.gd")
const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")
const Bot := preload("res://engine/bot.gd")

const H := Cards.HARPOON
const L := Cards.LAMP
const A := Cards.ANCHOR
const B := Cards.BELL

var checks := 0
var failures := 0
var current := ""


func _init() -> void:
	var part := "all"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("part="):
			part = a.substr(5)
	if part == "all" or part == "rules":
		for m in get_method_list():
			if String(m.name).begins_with("test_"):
				current = m.name
				call(m.name)
	for k in 4:
		if part == "all" or part == "random%d" % k:
			current = "random%d" % k
			_random_games(k * 100000, 1500)
	print("%s: %d checks, %d failures" % [part, checks, failures])
	if checks == 0:
		failures += 1
		print("FAIL nothing ran")
	quit(1 if failures > 0 else 0)


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		print("FAIL ", current, ": ", what)


func eq(got: Variant, want: Variant, what: String) -> void:
	ok(got == want, "%s: got %s, want %s" % [what, got, want])


func c(craft: int, number: int) -> int:
	return Cards.crew(craft, number)


func ints(a: Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(a)
	return out


## A fight against one beast with a known hand; every other card is in the deck.
func fight(id: int, cards: Array, in_discard: Array = []) -> Game:
	var g := Game.new()
	g.start(7, Beasts.EASY)
	var at := g.order.find(id)
	g.tide = at
	g._begin_fight()
	g.hand = ints(cards)
	g.discard = ints(in_discard)
	g.deck.clear()
	for card in Cards.full_crew():
		if not g.hand.has(card) and not g.discard.has(card):
			g.deck.append(card)
	g.health = 40
	g.max_health = 40
	g.base_strike = 10
	g.locked = -1
	g.phase = Game.Phase.PLAY
	return g


# A beast whose trait doesn't touch the four basic powers.
func plain(cards: Array, in_discard: Array = []) -> Game:
	return fight(Beasts.CRAB, cards, in_discard)


func test_setup() -> void:
	for level in 3:
		var g := Game.new()
		g.start(level + 1, level)
		eq(g.hand.size(), Beasts.HAND_LIMIT, "hand size")
		eq(g.hand.size() + g.deck.size(), 40, "forty cards")
		for t in 12:
			eq(Beasts.wave_of(g.order[t]), t / 4, "wave order")
		eq(g.charges, [2, 1, 0][level], "charges: easy 2, medium 1, hard none")


func test_harpoon_doubles() -> void:
	var g := plain([c(H, 7), c(L, 10), c(A, 10)])
	ok(g.play(ints([c(H, 7)])), "plays")
	eq(g.health, 26, "14 damage")
	eq(g.phase, Game.Phase.STRIKE, "strike follows")


func test_lamp_draws_to_limit() -> void:
	var g := plain([c(L, 3), c(A, 10)])
	g.play(ints([c(L, 3)]))
	eq(g.hand.size(), 4, "drew three")
	eq(g.health, 37, "3 damage")
	g = plain([c(L, 9), c(A, 10), c(A, 9), c(A, 8), c(A, 7), c(A, 6)])
	g.play(ints([c(L, 9)]))
	eq(g.hand.size(), 8, "stops at the hand limit")


func test_anchor_lasts() -> void:
	var g := plain([c(A, 4), c(H, 6), c(H, 1), c(L, 10)])
	g.play(ints([c(A, 4)]))
	eq(g.strike_now(), 6, "strike lowered")
	ok(g.take_strike(ints([c(H, 6)])), "exact cover is enough")
	eq(g.strike_now(), 6, "still lowered next turn")


func test_anchor_to_zero_skips_strike() -> void:
	var g := plain([c(A, 10), c(H, 1)])
	g.play(ints([c(A, 10)]))
	eq(g.phase, Game.Phase.PLAY, "no strike to pay")
	eq(g.turn, 2, "turn passed")


func test_bell_before_lamp() -> void:
	var g := plain([c(B, 4), c(L, 4), c(A, 10)], [c(H, 1), c(H, 2), c(H, 3)])
	g.deck.clear()
	g.play(ints([c(B, 4), c(L, 4)]))
	eq(g.hand.size(), 4, "drew the three cards the bell returned")
	eq(g.discard.size(), 2, "only the played cards are discarded")


func test_bell_goes_under_deck() -> void:
	var g := plain([c(B, 2), c(A, 10)], [c(H, 1), c(H, 2)])
	var top: int = g.deck.back()
	g.play(ints([c(B, 2)]))
	eq(g.deck.back(), top, "top card unchanged")
	ok(g.deck.slice(0, 2).has(c(H, 1)) and g.deck.slice(0, 2).has(c(H, 2)), "returned at the bottom")


func test_pairs() -> void:
	var g := plain([c(H, 4), c(A, 6), c(L, 5), c(A, 10)])
	eq(g.play_problem(ints([c(H, 4), c(A, 6)])), "", "4 + 6 is allowed")
	ok(g.play_problem(ints([c(A, 6), c(L, 5)])) != "", "6 + 5 is not")
	ok(g.play_problem(ints([c(H, 4), c(H, 4)])) != "", "same card twice is not")
	ok(g.play_problem(ints([])) != "", "nothing is not")
	ok(g.play_problem(ints([c(B, 9)])) != "", "a card not in hand is not")
	g.play(ints([c(H, 4), c(A, 6)]))
	eq(g.health, 23, "combined 10, doubled; then the crab heals 3 as the turn ends")
	eq(g.strike_now(), 0, "combined 10 anchor")


func test_same_craft_pair_counts_once() -> void:
	var g := plain([c(H, 4), c(H, 5), c(A, 10)])
	g.play(ints([c(H, 4), c(H, 5)]))
	eq(g.health, 22, "9 doubled once")


func test_strike_rules() -> void:
	var g := plain([c(H, 1), c(A, 5), c(L, 6), c(B, 3)])
	g.play(ints([c(H, 1)]))
	ok(not g.take_strike(ints([c(A, 5)])), "too little")
	ok(not g.take_strike(ints([c(A, 5), c(A, 5)])), "same card twice")
	eq(g.hand.size(), 3, "a refused discard changes nothing")
	ok(g.take_strike(ints([c(A, 5), c(L, 6)])), "enough")
	eq(g.hand.size(), 1, "cards gone")


func test_lose_when_cannot_cover() -> void:
	var g := plain([c(H, 1), c(A, 5)])
	g.charges = 0
	g.play(ints([c(H, 1)]))
	eq(g.phase, Game.Phase.LOST, "light goes out")
	g = plain([c(H, 1), c(A, 5)])
	g.play(ints([c(H, 1)]))
	eq(g.phase, Game.Phase.STRIKE, "a charge gives a last chance")
	ok(g.refresh(), "refresh during a strike")
	eq(g.hand.size(), 8, "full hand")
	eq(g.charges, 1, "charge spent")


func test_lose_with_empty_hand() -> void:
	var g := plain([c(A, 10)])
	g.charges = 0
	g.play(ints([c(A, 10)]))
	eq(g.phase, Game.Phase.LOST, "no cards, no charges")
	g = plain([c(A, 10)])
	g.play(ints([c(A, 10)]))
	eq(g.phase, Game.Phase.PLAY, "still alive with a charge")


func test_clean_finish() -> void:
	var g := plain([c(H, 5), c(A, 10)])
	g.health = 10
	g.charges = 1
	g.play(ints([c(H, 5)]))
	eq(g.phase, Game.Phase.REWARD, "exact zero offers a reward")
	var t := g.tide
	ok(g.choose_reward(true), "tame")
	eq(g.deck.back(), Cards.TAMED_BASE + Beasts.CRAB, "on top of the deck")
	eq(g.tide, t + 1, "next beast")
	g = plain([c(H, 5), c(A, 10)])
	g.health = 10
	g.charges = 1
	g.play(ints([c(H, 5)]))
	ok(g.choose_reward(false), "relight")
	eq(g.charges, 2, "charge back")
	g = plain([c(H, 5), c(A, 10)])
	g.health = 10
	t = g.tide
	g.play(ints([c(H, 5)]))
	eq(g.tide, t + 1, "with full charges there is no choice to make")
	eq(g.deck.back(), Cards.TAMED_BASE + Beasts.CRAB, "so the beast is tamed")


func test_hard_has_no_second_chances() -> void:
	var g := plain([c(H, 5), c(A, 10)])
	g.difficulty = Beasts.HARD
	g.charges = 0
	ok(not g.refresh(), "no refresh")
	g.health = 10
	g.play(ints([c(H, 5)]))
	eq(g.charges, 0, "a clean finish can't add a charge")
	eq(g.tamed_count, 1, "it tames instead")
	g = plain([c(H, 1), c(A, 5)])
	g.difficulty = Beasts.HARD
	g.charges = 0
	g.play(ints([c(H, 1)]))
	eq(g.phase, Game.Phase.LOST, "one bad strike ends it")


func test_overkill_skips_reward_and_strike() -> void:
	var g := plain([c(H, 6), c(A, 10)])
	g.health = 10
	var t := g.tide
	g.play(ints([c(H, 6)]))
	eq(g.tide, t + 1, "straight to the next beast")
	eq(g.phase, Game.Phase.PLAY, "no strike from a beaten beast")
	ok(not g.deck.has(Cards.TAMED_BASE + Beasts.CRAB), "not tamed")
	eq(g.hand.size(), 1, "no cards drawn between beasts")


func test_last_beast_wins() -> void:
	var g := Game.new()
	g.start(3, Beasts.EASY)
	g.tide = 11
	g._begin_fight()
	g.phase = Game.Phase.PLAY
	g.locked = -1
	g.traits = ints([Beasts.KELP])
	g.health = 1
	g.play(ints([g.hand[0]]))
	eq(g.phase, Game.Phase.WON, "won")


func test_barnacle() -> void:
	var g := fight(Beasts.BARNACLE, [c(H, 7), c(A, 10)])
	g.play(ints([c(H, 7)]))
	eq(g.health, 33, "not doubled")


func test_gulper() -> void:
	var g := fight(Beasts.GULPER, [c(L, 5), c(A, 10)])
	g.play(ints([c(L, 5)]))
	eq(g.hand.size(), 4, "half, rounded up")


func test_eel() -> void:
	var g := fight(Beasts.EEL, [c(A, 5), c(H, 10)])
	g.play(ints([c(A, 5)]))
	eq(g.strike_now(), 7, "half, rounded up")


func test_gulls() -> void:
	var g := fight(Beasts.GULLS, [c(B, 5), c(H, 10)], [c(H, 1), c(H, 2)])
	g.play(ints([c(B, 5)]))
	eq(g.discard.size(), 3, "nothing returned")
	eq(g.health, 35, "still does damage")


func test_healing() -> void:
	for pair: Array in [[Beasts.CRAB, 3], [Beasts.KELP, 5]]:
		var g := fight(pair[0], [c(L, 6), c(H, 10), c(A, 2)])
		g.play(ints([c(L, 6)]))
		eq(g.health, 34, "no healing before the strike")
		g.take_strike(ints([c(H, 10)]))
		eq(g.health, 34 + pair[1], "heals after it")
		g = fight(pair[0], [c(L, 1), c(H, 10), c(A, 2)])
		g.play(ints([c(L, 1)]))
		g.take_strike(ints([c(H, 10)]))
		eq(g.health, 40, "never above full")


func test_ray() -> void:
	var g := fight(Beasts.RAY, [c(H, 1), c(H, 10), c(A, 1)])
	eq(g.strike_now(), 10, "turn 1")
	g.turn = 3
	eq(g.strike_now(), 15, "turn 3")
	eq(g.preview(ints([c(A, 1)])).strike, 14, "anchors come off after the bonus")
	g.turn = 4
	eq(g.strike_now(), 10, "turn 4")


func test_choir() -> void:
	var g := fight(Beasts.CHOIR, [c(L, 10), c(H, 10)])
	eq(g.hand_limit(), 7, "one lower")
	g.play(ints([c(L, 10)]))
	eq(g.hand.size(), 7, "draw respects it")


func test_squid() -> void:
	var g := fight(Beasts.SQUID, [c(H, 2), c(H, 3), c(H, 4), c(L, 10), c(A, 9)])
	g.play(ints([c(H, 2)]))
	eq(g.health, 36, "first harpoon works")
	g.take_strike(ints([c(L, 10)]))
	g.play(ints([c(H, 3)]))
	eq(g.health, 33, "second in a row doesn't double")


func test_pilot() -> void:
	var g := fight(Beasts.PILOT, [c(H, 1), c(H, 10), c(A, 1)])
	g.play(ints([c(H, 1)]))
	g.take_strike(ints([c(H, 10)]))
	eq(g.strike_now(), 12, "grew by two")


func test_bell_below() -> void:
	var g := fight(Beasts.BELL_BELOW, [c(H, 1), c(H, 10), c(A, 1)])
	g._begin_turn()
	ok(g.hand.has(g.locked), "locks a card in hand")
	ok(g.play_problem(ints([g.locked])) != "", "locked card can't be played")
	g.hand = ints([c(H, 1)])
	g.locked = -1
	g._begin_turn()
	eq(g.locked, -1, "never locks your only card")


func test_locked_card_can_be_discarded() -> void:
	var g := fight(Beasts.BELL_BELOW, [c(H, 1), c(H, 10), c(A, 1)])
	g.locked = c(H, 10)
	g.play(ints([c(H, 1)]))
	ok(g.take_strike(ints([c(H, 10)])), "covers a strike")


func test_undertow() -> void:
	for s in 60:
		var g := Game.new()
		g.start(s, Beasts.EASY)
		g.tide = g.order.find(Beasts.UNDERTOW)
		g._begin_fight()
		eq(g.traits.size(), 2, "two traits")
		ok(g.traits[0] != g.traits[1], "different")
		for t in g.traits:
			ok(g.order.find(t) < g.tide, "from beaten beasts")


func test_preview_matches_play() -> void:
	for s in 300:
		var g := Game.new()
		g.start(s, s % 3)
		var guard := 0
		while not g.is_over() and guard < 400:
			guard += 1
			if g.phase == Game.Phase.PLAY and not g.hand.is_empty():
				for card in g.hand:
					var pick := ints([card])
					if g.play_problem(pick) != "":
						continue
					var p := g.preview(pick)
					var copy := Game.new()
					copy.from_dict(g.to_dict())
					var before := copy.tide
					copy.play(pick)
					if p.beaten:
						ok(copy.tide != before or copy.phase in [Game.Phase.REWARD, Game.Phase.WON], "beaten as promised")
						var got_clean := copy.phase == Game.Phase.REWARD or copy.tamed_count > g.tamed_count
						ok(got_clean == p.clean or copy.phase == Game.Phase.WON, "clean as promised")
					elif copy.phase == Game.Phase.STRIKE:
						eq(copy.health, p.health_after, "health as promised")
						eq(copy.strike_now(), p.strike, "strike as promised")
						eq(copy.hand.size(), g.hand.size() - 1 + p.draw, "draw as promised")
					break
			if not Bot.step(g):
				ok(false, "bot stuck")
				break


func test_save_round_trip() -> void:
	for s in 40:
		var g := Game.new()
		g.start(s, s % 3)
		for i in 9:
			if not g.is_over():
				Bot.step(g)
		var copy := Game.new()
		ok(copy.from_dict(JSON.parse_string(JSON.stringify(g.to_dict()))), "loads")
		while not g.is_over():
			Bot.step(g)
			Bot.step(copy)
		eq(JSON.stringify(copy.to_dict()), JSON.stringify(g.to_dict()), "plays on identically")


func test_bad_saves_are_refused() -> void:
	var g := Game.new()
	ok(not g.from_dict({}), "empty")
	var d := g.to_dict()
	g.start(1, 1)
	d = g.to_dict()
	d.erase("hand")
	ok(not g.from_dict(d), "missing part")
	d = g.to_dict()
	d.version = 99
	ok(not g.from_dict(d), "other version")


func test_same_seed_same_game() -> void:
	var a := Game.new()
	var b := Game.new()
	a.start(20261223, 1)
	b.start(20261223, 1)
	eq(a.to_dict(), b.to_dict(), "identical start")


## No card may ever be lost or duplicated, whatever is played.
func _random_games(first: int, count: int) -> void:
	var dice := RandomNumberGenerator.new()
	for s in range(first, first + count):
		dice.seed = s
		var g := Game.new()
		g.start(s, s % 3)
		var guard := 0
		while not g.is_over() and guard < 2000:
			guard += 1
			if not Bot.random_step(g, dice):
				ok(false, "stuck in seed %d" % s)
				break
			var seen := {}
			for pile: Array[int] in [g.deck, g.hand, g.discard]:
				for card in pile:
					seen[card] = true
			if seen.size() != 40 + g.tamed_count or g.deck.size() + g.hand.size() + g.discard.size() != 40 + g.tamed_count:
				ok(false, "cards don't add up in seed %d" % s)
				break
			if g.hand.size() > Beasts.HAND_LIMIT or g.health < 0 or g.health > g.max_health or g.charges < 0 or g.charges > g.max_charges():
				ok(false, "out of range in seed %d" % s)
				break
			if g.phase == Game.Phase.STRIKE and g.hand_total() < g.strike_now() and g.charges == 0:
				ok(false, "dead end in seed %d" % s)
				break
		ok(g.is_over(), "seed %d finishes" % s)
