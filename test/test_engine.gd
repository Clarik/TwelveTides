extends SceneTree
## Rules tests. godot --headless --path . -s test/test_engine.gd [-- part=rules|random0|random1|...]

const Game := preload("res://engine/game.gd")
const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")
const Bot := preload("res://engine/bot.gd")
const Advice := preload("res://engine/advice.gd")
const Challenge := preload("res://engine/challenge.gd")

const C := Cards.CLUBS
const D := Cards.DIAMONDS
const S := Cards.SPADES
const H := Cards.HEARTS

# One Shallows beast per suit: health 20, strike 10.
const EEL := 2      # clubs
const GULPER := 1   # diamonds
const BARNACLE := 0 # spades
const GULLS := 3    # hearts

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
	if part == "all" or part == "shuffle":
		current = "shuffle"
		_fair_shuffle()
	if part == "all" or part == "losing":
		current = "losing"
		_loss_with_jokers()
		_loss_while_defending()
	for k in 2:
		if part == "all" or part == "goals%d" % k:
			current = "goals%d" % k
			_goals_in_play(900000 + k * 10000, 150)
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


func c(suit: int, number: int) -> int:
	return Cards.crew(suit, number)


func ints(a: Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(a)
	return out


## First fight, against a chosen beast, with a known hand. The rest is in the deck.
func fight(id: int, cards: Array, in_discard: Array = []) -> Game:
	var g := Game.new()
	g.start(7, Beasts.EASY)
	var at := g.order.find(id)
	g.order[at] = g.order[at / 4 * 4]
	g.order[at / 4 * 4] = id
	g.tide = at / 4 * 4
	g._begin_fight()
	g.hand = ints(cards)
	g.discard = ints(in_discard)
	g.deck.clear()
	for card in Cards.full_crew():
		if not g.hand.has(card) and not g.discard.has(card):
			g.deck.append(card)
	return g


func test_setup() -> void:
	for level in 3:
		var g := Game.new()
		g.start(level + 1, level)
		eq(g.hand.size(), 8, "eight cards")
		eq(g.deck.size(), 32, "the other thirty-two")
		eq(g.jokers, [2, 1, 0][level], "easy 2, medium 1, hard none")
		for t in 12:
			eq(Beasts.wave_of(g.order[t]), t / 4, "waves in order")
		for wave in 3:
			var suits := {}
			for t in 4:
				suits[Beasts.SUIT[g.order[wave * 4 + t]]] = true
			eq(suits.size(), 4, "one beast of each suit per wave")


func test_beast_numbers() -> void:
	for pair: Array in [[EEL, 20, 10], [5, 30, 15], [10, 40, 20]]:
		var g := fight(pair[0], [c(D, 2)])
		eq(g.health, pair[1], "health")
		eq(g.strike_now(), pair[2], "strike")
		eq(Cards.number_of(Cards.TAMED_BASE + pair[0]), pair[2], "worth its strike in hand")


func test_clubs_double() -> void:
	var g := fight(GULPER, [c(C, 7), c(S, 10)])
	ok(g.play(ints([c(C, 7)])), "plays")
	eq(g.health, 6, "14 damage")
	eq(g.phase, Game.Phase.STRIKE, "it strikes back")


func test_diamonds_draw_to_limit() -> void:
	var g := fight(EEL, [c(D, 3), c(S, 10)])
	g.play(ints([c(D, 3)]))
	eq(g.hand.size(), 4, "drew three")
	eq(g.health, 17, "3 damage")
	g = fight(EEL, [c(D, 9), c(S, 10), c(S, 9), c(S, 8), c(S, 7), c(S, 6)])
	g.play(ints([c(D, 9)]))
	eq(g.hand.size(), 8, "stops at eight")


func test_diamonds_with_empty_deck() -> void:
	var g := fight(EEL, [c(D, 5), c(S, 10)])
	g.deck.clear()
	g.play(ints([c(D, 5)]))
	eq(g.hand.size(), 1, "nothing to draw, no reshuffle")


func test_spades_add_up_and_last() -> void:
	var g := fight(EEL, [c(S, 4), c(S, 3), c(C, 6), c(D, 10)])
	g.play(ints([c(S, 4)]))
	eq(g.strike_now(), 6, "strike lowered")
	ok(g.take_strike(ints([c(C, 6)])), "exact cover is enough")
	g.play(ints([c(S, 3)]))
	eq(g.strike_now(), 3, "spades add up")


func test_spades_reset_for_next_beast() -> void:
	var g := fight(EEL, [c(S, 10), c(H, 10), c(D, 2)])
	g.play(ints([c(S, 10)]))
	eq(g.phase, Game.Phase.PLAY, "nothing to pay at strike 0")
	g.play(ints([c(H, 10)]))
	eq(g.tide, 1, "next beast")
	eq(g.strike_now(), 10, "full strength")


func test_hearts_before_diamonds() -> void:
	var g := fight(EEL, [c(H, 1), c(D, 6), c(S, 10)], [c(C, 1), c(C, 2), c(C, 3)])
	g.deck.clear()
	g.play(ints([c(H, 1), c(D, 6)]))
	eq(g.hand.size(), 4, "drew the three cards the hearts returned")
	eq(g.discard.size(), 0, "discard emptied")


func test_hearts_go_under_deck() -> void:
	var g := fight(EEL, [c(H, 2), c(S, 10)], [c(C, 1), c(C, 2), c(C, 3)])
	var top: int = g.deck.back()
	var size := g.deck.size()
	g.play(ints([c(H, 2)]))
	eq(g.deck.back(), top, "top card unchanged")
	eq(g.deck.size(), size + 2, "two cards back")
	eq(g.discard.size(), 1, "one left behind")
	ok(Cards.suit_of(g.deck[0]) == C and Cards.number_of(g.deck[0]) <= 3, "at the bottom")


func test_played_cards_stay_until_beaten() -> void:
	var g := fight(GULPER, [c(C, 5), c(H, 9), c(S, 10), c(C, 8)])
	g.play(ints([c(C, 5)]))
	eq(g.discard.size(), 0, "still on the table")
	eq(g.in_play.size(), 1, "in play")
	g.take_strike(ints([c(S, 10)]))
	g.play(ints([c(H, 9)]))
	eq(g.tide, 0, "one health left")
	eq(g.discard.size(), 0, "the hearts returned only the card that paid the strike")
	ok(g.deck.has(c(S, 10)) and not g.deck.has(c(C, 5)), "cards in play can't be returned")
	g.phase = Game.Phase.PLAY
	g.play(ints([c(C, 8)]))
	eq(g.in_play.size(), 0, "table cleared")
	eq(g.discard.size(), 4, "three played cards and the beast")


func test_immunity() -> void:
	var g := fight(EEL, [c(C, 7), c(S, 10)])
	g.play(ints([c(C, 7)]))
	eq(g.health, 13, "clubs beast: not doubled, still hurts")
	g = fight(GULPER, [c(D, 5), c(S, 10)])
	g.play(ints([c(D, 5)]))
	eq(g.hand.size(), 1, "diamonds beast: no cards drawn")
	eq(g.health, 15, "still hurts")
	g = fight(BARNACLE, [c(S, 5), c(C, 10)])
	g.play(ints([c(S, 5)]))
	eq(g.strike_now(), 10, "spades beast: strike unchanged")
	g = fight(GULLS, [c(H, 5), c(C, 10)], [c(C, 1), c(C, 2)])
	g.play(ints([c(H, 5)]))
	eq(g.discard.size(), 2, "hearts beast: nothing returned")


func test_immunity_only_blocks_its_own_suit() -> void:
	var g := fight(EEL, [c(C, 3), c(S, 3), c(D, 10)])
	g.play(ints([c(C, 3), c(S, 3)]))
	eq(g.health, 14, "6 damage, not doubled")
	eq(g.strike_now(), 4, "spades still works for the full 6")


func test_sets() -> void:
	var g := fight(EEL, [c(C, 3), c(S, 3), c(D, 3), c(H, 3), c(C, 5), c(S, 5), c(D, 6), c(H, 6)])
	eq(g.play_problem(ints([c(C, 3), c(S, 3)])), "", "pair of 3s")
	eq(g.play_problem(ints([c(C, 3), c(S, 3), c(D, 3)])), "", "three 3s")
	ok(g.play_problem(ints([c(C, 3), c(S, 3), c(D, 3), c(H, 3)])) != "", "four 3s is 12")
	eq(g.play_problem(ints([c(C, 5), c(S, 5)])), "", "pair of 5s is exactly 10")
	ok(g.play_problem(ints([c(D, 6), c(H, 6)])) != "", "pair of 6s is 12")
	ok(g.play_problem(ints([c(C, 3), c(C, 5)])) != "", "different numbers")
	ok(g.play_problem(ints([c(C, 3), c(C, 3)])) != "", "same card twice")
	ok(g.play_problem(ints([])) != "", "nothing")
	ok(g.play_problem(ints([c(H, 9)])) != "", "not in hand")
	g = fight(EEL, [c(C, 2), c(S, 2), c(D, 2), c(H, 2)])
	eq(g.play_problem(g.hand), "", "four 2s")


func test_set_uses_total_for_every_power() -> void:
	var g := fight(GULLS, [c(D, 3), c(S, 3), c(C, 3), c(H, 10)])
	g.play(ints([c(D, 3), c(S, 3), c(C, 3)]))
	eq(g.health, 2, "9 doubled")
	eq(g.strike_now(), 1, "9 of spades power")
	eq(g.hand.size(), 8, "9 of diamonds power, up to the limit")


func test_aces() -> void:
	var g := fight(EEL, [c(D, 1), c(S, 1), c(H, 8), c(C, 2), c(S, 2)])
	eq(g.play_problem(ints([c(D, 1)])), "", "alone")
	eq(g.play_problem(ints([c(D, 1), c(H, 8)])), "", "with any card")
	eq(g.play_problem(ints([c(D, 1), c(S, 1)])), "", "with another ace")
	ok(g.play_problem(ints([c(D, 1), c(C, 2), c(S, 2)])) != "", "not added to a set")
	g.hand.append(Cards.TAMED_BASE + GULPER)
	eq(g.play_problem(ints([c(S, 1), Cards.TAMED_BASE + GULPER])), "", "with a tamed beast")
	eq(g.preview(ints([c(S, 1), Cards.TAMED_BASE + GULPER])).attack, 11, "10 + 1")
	g.play(ints([c(D, 1), c(H, 8)]))
	eq(g.health, 11, "9 damage")


func test_same_suit_counts_once() -> void:
	var g := fight(GULPER, [c(C, 1), c(C, 8), c(S, 10)])
	eq(g.preview(ints([c(C, 1), c(C, 8)])).damage, 18, "9 doubled once")


## Every challenge, done by hand once and just missed once.
func test_challenges() -> void:
	var goal := func(g: Game, id: String, have := 0, level := 2) -> Challenge:
		g.challenge = Challenge.make(id, level)
		g.challenge.have = have
		return g.challenge
	var news := func(g: Game) -> int:
		return g.events.filter(func(e: Dictionary) -> bool: return e.kind == "challenge").size()
	const OPEN := Challenge.State.OPEN
	const DONE := Challenge.State.DONE
	const MISSED := Challenge.State.MISSED

	var g := fight(EEL, [c(H, 10), c(C, 10), c(C, 9), c(S, 5), c(D, 2)])
	g.jokers = 1
	var a: Challenge = goal.call(g, "exact", 2)
	g.play(ints([c(H, 10)]))
	ok(a.state == OPEN and a.have == 2 and news.call(g) == 0, "nothing beaten yet, so no news")
	g.take_strike(ints([c(C, 9), c(S, 5)]))
	g.play(ints([c(C, 10)]))
	ok(a.state == DONE and a.have == 3 and news.call(g) == 1, "exactly 0 for the third time")
	var kinds: Array = g.events.map(func(e: Dictionary) -> String: return e.kind)
	ok(kinds.find("challenge") == kinds.find("beaten") + 1 and kinds.find("arrive") > kinds.find("challenge"), "told before the next beast rises: %s" % [kinds])
	g.play(ints([c(D, 2)]))
	ok(a.state == DONE and news.call(g) == 0, "and only once")

	g = fight(GULLS, [c(C, 10), c(C, 1), c(C, 9), c(S, 10)])
	a = goal.call(g, "exact", 2)
	g.play(ints([c(C, 10), c(C, 1)]))
	ok(g.tide == 1 and a.have == 2, "22 damage to 20 health isn't exact")
	g = fight(GULLS, [c(C, 10), c(C, 1), c(C, 9), c(S, 10)])
	a = goal.call(g, "single")
	g.play(ints([c(C, 10)]))
	ok(a.state == DONE, "beaten with the first attack")
	g = fight(GULLS, [c(S, 10), c(C, 10), c(C, 9)])
	a = goal.call(g, "single")
	g.play(ints([c(S, 10)]))
	g.play(ints([c(C, 10)]))
	ok(g.tide == 1 and a.state == OPEN, "not with the second")
	g = fight(GULLS, [c(S, 10), c(S, 9), c(C, 10), c(C, 9)])
	a = goal.call(g, "hold")
	g.play(ints([c(S, 10)]))
	ok(a.have == 1 and a.state == OPEN, "one strike down to 0")
	g.play(ints([c(S, 9)]))
	ok(a.have == 1, "the same beast doesn't count twice")
	for used in [7, 8]:
		g = fight(GULLS, [c(C, 10), c(C, 9), c(C, 8)])
		a = goal.call(g, "quick", 3)
		a.turns = used
		g.play(ints([c(C, 10)]))
		ok(a.state == DONE, "beaten in time on turn %d of 9" % (used + 1))
		g = fight(GULLS, [c(C, 5), c(C, 9), c(C, 8), c(H, 10)])
		a = goal.call(g, "quick", 3)
		a.turns = used
		g.play(ints([c(C, 5)]))
		ok(a.state == (MISSED if used == 8 else OPEN) and news.call(g) == int(used == 8), "turn %d of 9 without beating it" % (used + 1))
	g = fight(GULLS, [c(S, 10), c(C, 2), c(D, 2), c(C, 9), c(S, 1), c(H, 7)])
	a = goal.call(g, "together", 1)
	g.play(ints([c(S, 10)]))
	ok(a.have == 1, "one card alone doesn't count")
	g.play(ints([c(C, 2), c(D, 2)]))
	ok(a.have == 2, "a pair counts")
	g.play(ints([c(S, 1), c(C, 9)]))
	ok(a.state == DONE, "an ace with another card counts")
	for n in [9, 10]:
		g = fight(GULLS, [c(C, n), c(H, 10), c(S, 10)])
		a = goal.call(g, "heavy")
		g.play(ints([c(C, n)]))
		ok(a.state == (DONE if n == 10 else OPEN), "%d damage of 20" % (n * 2))
	g = fight(EEL, [c(C, 10), c(H, 10), c(S, 10)])
	a = goal.call(g, "heavy")
	g.play(ints([c(C, 10)]))
	ok(a.state == OPEN, "an immune beast takes only 10")
	g = fight(GULLS, [Cards.TAMED_BASE + 1, c(H, 10), c(S, 10)])
	a = goal.call(g, "allies")
	g.play(ints([Cards.TAMED_BASE + 1]))
	ok(a.state == DONE, "a beaten beast attacks")
	for n in [4, 5]:
		g = fight(GULLS, [c(D, n), c(H, 10)])
		a = goal.call(g, "draw")
		g.play(ints([c(D, n)]))
		ok(a.state == (DONE if n == 5 else OPEN), "drew %d of 5" % n)
	g = fight(GULLS, [c(D, 4), c(H, 10)])
	g.jokers = 1
	a = goal.call(g, "draw")
	g.refresh()
	ok(a.state == OPEN, "a joker's cards don't count as an attack's")
	for n in [7, 8]:
		var pile: Array = []
		for k in n:
			pile.append(c(C, k + 1))
		g = fight(EEL, [c(H, 10), c(S, 10)], pile)
		a = goal.call(g, "return")
		g.play(ints([c(H, 10)]))
		ok(a.state == (DONE if n == 8 else OPEN), "returned %d of 8" % n)
	for last in [c(D, 10), c(C, 5)]:
		g = fight(GULLS, [c(H, 10), last, c(S, 10)])
		a = goal.call(g, "red")
		g.play(ints([c(H, 10)]))
		g.take_strike(ints([c(S, 10)]))
		g.play(ints([last]))
		ok(g.tide == 1 and a.state == (DONE if last == c(D, 10) else OPEN), "red cards only, then %s" % Cards.label(last))
	for given in [c(S, 10), Cards.TAMED_BASE + 4]:
		g = fight(GULLS, [c(H, 9), given, c(C, 3)])
		a = goal.call(g, "neat", 2)
		g.play(ints([c(H, 9)]))
		ok(g.take_strike(ints([given])) and a.state == (DONE if given == c(S, 10) else OPEN), "blocked 10 with %s" % Cards.label(given))
	g = fight(GULLS, [c(C, 10), c(H, 10), c(C, 9), c(D, 10), c(S, 10), c(C, 8)])
	g.order = ints([GULLS, BARNACLE, EEL, GULPER, 4, 5, 6, 7, 8, 9, 10, 11])   # none immune to clubs next
	a = goal.call(g, "untouched")
	g.play(ints([c(C, 10)]))
	ok(a.have == 1, "beaten before it struck")
	g.play(ints([c(C, 9)]))
	g.take_strike(ints([c(D, 10)]))
	g.play(ints([c(C, 8)]))
	ok(g.tide == 2 and a.have == 1, "the next one struck first")
	g = fight(GULLS, [c(S, 10), c(D, 1), c(H, 2), c(C, 1), c(C, 9)])
	a = goal.call(g, "suits")
	for card in [c(S, 10), c(D, 1), c(H, 2)]:
		g.play(ints([card]))
	ok(a.state == OPEN, "three suits")
	g.play(ints([c(C, 1)]))
	ok(a.state == DONE, "the fourth, and hearts counted though it is immune to them")
	g = fight(GULLS, [c(C, 10), c(H, 10), c(S, 10)])
	a = goal.call(g, "beasts", 4)
	g.play(ints([c(C, 10)]))
	ok(a.state == DONE, "one more beast")
	g = fight(GULLS, [c(C, 10), c(H, 10), c(S, 10)])
	g.jokers = 1
	a = goal.call(g, "calm", 3, 1)
	g.play(ints([c(C, 10)]))
	ok(a.state == DONE, "the queens, and no joker played")
	g.refresh()
	ok(a.state == DONE and news.call(g) == 0, "a joker afterwards changes nothing")
	g = fight(GULLS, [c(C, 10), c(H, 10), c(S, 10)])
	g.jokers = 1
	a = goal.call(g, "calm", 3, 1)
	g.refresh()
	ok(a.state == MISSED and news.call(g) == 1, "a joker too early")
	ok(not Challenge.for_level(2).has("calm") and Challenge.for_level(0).size() == Challenge.ALL.size(), "nothing about jokers where there are none")

	# What can't be reached any more is said at once, on the last beasts
	g = fight(GULLS, [c(C, 10), c(C, 1), c(H, 10), c(S, 10)])
	a = goal.call(g, "exact", 1)
	g.order = ints(range(12))
	g.tide = 10
	g.health = 5
	g.play(ints([c(C, 10), c(C, 1)]))
	ok(g.tide == 11 and a.state == MISSED, "two to go and one beast left")

	# Picking
	var came := {}
	var recent: Array = []
	for i in 400:
		var id := Challenge.pick(i % 3, recent, i * 7919)
		ok(not recent.has(id) and Challenge.for_level(i % 3).has(id), "%s is new and fits the level" % id)
		recent = (recent + [id]).slice(-5)
		came[id] = true
	ok(came.size() == Challenge.ALL.size(), "all of them come up")
	for id: String in Challenge.ALL:
		for level in 3:
			a = Challenge.make(id, level)
			ok(not a.name().contains("%") and a.how().length() > 20 and a.goal >= 1, "%s has its words: %s" % [id, a.name()])


## A damaged challenge is dropped, and the game goes on without it.
func test_challenge_saving() -> void:
	var g := Game.new()
	g.start(11, 0)
	g.challenge = Challenge.make("neat", 0)
	Bot.step(g)
	var good := g.to_dict()
	for wrong: Array in [["id", "nothing"], ["id", 3], ["n", 0], ["n", 2.5], ["have", -1], ["have", 7], ["state", 1], ["state", 9], ["suits", 16], ["turns", "x"], ["held", null]]:
		var d := good.duplicate(true)
		d.challenge[wrong[0]] = wrong[1]
		var back := Game.new()
		ok(back.from_dict(d) and back.challenge == null and back.hand == g.hand, "%s = %s" % wrong)
	for odd: Variant in [null, 5, "x", [], {}]:
		var d := good.duplicate(true)
		d.challenge = odd
		var back := Game.new()
		ok(back.from_dict(d) and back.challenge == null, "a challenge of %s" % [odd])
	var plain := Game.new()
	plain.start(11, 0)
	ok(not plain.to_dict().has("challenge"), "a game without one saves none")
	ok(plain.from_dict(good) and plain.challenge != null, "read")
	plain.start(12, 0)
	ok(plain.challenge == null, "a new game starts without one")


## Whole games with a challenge: the same game move for move as without it, and the
## same result as a count made here on its own. Saved and read back all the way.
func _goals_in_play(from: int, games: int) -> void:
	var reached := {}
	var dice := RandomNumberGenerator.new()
	dice.seed = from
	for i in games:
		for level in 3:
			var id: String = Challenge.for_level(level)[(i + from / 10000) % Challenge.for_level(level).size()]
			var plain := Game.new()
			plain.start(from + i, level)
			var g := Game.new()
			g.start(from + i, level)
			g.challenge = Challenge.make(id, level)
			var need: int = Challenge.ALL[id].n[level]
			var got := 0       # how often it happened, counted here
			var most := 0      # or how much at once
			var fight := {"attacks": 0, "strikes": 0, "suits": {}, "held": false, "four": false}
			var on_time := 0
			var early := true  # no joker yet
			var told := 0
			while not plain.is_over():
				Bot.step(plain)
				Bot.step(g)
				var attack := false
				for e in plain.events:
					match e.kind:
						"play":
							attack = true
							fight.attacks += 1
							for card: int in e.cards:
								fight.suits[Cards.suit_of(card)] = true
								got += int(id == "allies" and card >= Cards.TAMED_BASE)
							got += int(id == "together" and e.cards.size() > 1)
							if fight.suits.size() == 4 and not fight.four:
								fight.four = true
								got += int(id == "suits")
						"draw":
							if id == "draw" and attack:
								most = maxi(most, e.cards.size())
						"recall":
							if id == "return":
								most = maxi(most, e.n)
						"damage":
							if id == "heavy":
								most = maxi(most, e.n)
						"weaken":
							if e.strike == 0 and not fight.held:
								fight.held = true
								got += int(id == "hold")
						"struck":
							fight.strikes += 1
							got += int(id == "neat" and plain.total_of(ints(e.cards)) == e.n)
						"refresh":
							early = early and plain.tide >= 4
						"beaten":
							got += int((id == "exact" and e.clean) or (id == "single" and fight.attacks == 1) or (id == "untouched" and fight.strikes == 0) or id == "beasts"
								or (id == "red" and not fight.suits.has(0) and not fight.suits.has(2)) or (id == "calm" and early))
							on_time += int(id == "quick" and plain.turns_total <= need)
							fight = {"attacks": 0, "strikes": 0, "suits": {}, "held": false, "four": false}
				told += g.events.filter(func(e: Dictionary) -> bool: return e.kind == "challenge" and e.state != 0).size()
				var a := g.to_dict()
				a.erase("challenge")
				ok(a == plain.to_dict(), "%s changes nothing in game %d" % [id, from + i])
				if dice.randf() < 0.3 and not g.is_over():
					var before := JSON.stringify(g.to_dict())
					var back := Game.new()
					ok(back.from_dict(JSON.parse_string(before)) and JSON.stringify(back.to_dict()) == before, "saved and read back")
					g = back
			var done: bool = most >= need if id in ["draw", "return", "heavy"] else (on_time >= 4 if id == "quick" else got >= need)
			ok((g.challenge.state == Challenge.State.DONE) == done, "%s on level %d in game %d: %s, but counted %d, %d, %d" % [id, level, from + i, g.challenge.count_text(), got, most, on_time])
			ok(told <= 1, "decided once")
			reached[id] = reached.get(id, 0) + int(done)
	ok(reached.values().all(func(times: int) -> bool: return times > 0), "every one can be done: %s" % [reached])


func test_strike_rules() -> void:
	var g := fight(GULPER, [c(C, 1), c(S, 5), c(D, 6), c(H, 3)])
	g.play(ints([c(C, 1)]))
	ok(not g.take_strike(ints([c(S, 5)])), "too little")
	ok(not g.take_strike(ints([c(S, 5), c(S, 5)])), "same card twice")
	eq(g.hand.size(), 3, "a refused discard changes nothing")
	ok(g.take_strike(ints([c(S, 5), c(D, 6)])), "more than enough is fine")
	eq(g.hand.size(), 1, "cards gone")
	eq(g.discard.size(), 2, "to the discard pile")


func test_losing() -> void:
	var g := fight(GULPER, [c(C, 1), c(S, 5)])
	g.jokers = 0
	g.play(ints([c(C, 1)]))
	eq(g.phase, Game.Phase.LOST, "can't cover the strike")
	g = fight(GULPER, [c(C, 1), c(S, 10)])
	g.jokers = 0
	g.play(ints([c(C, 1)]))
	g.take_strike(ints([c(S, 10)]))
	eq(g.phase, Game.Phase.LOST, "no card left to play")
	g = fight(GULPER, [c(C, 1), c(S, 10)])
	g.play(ints([c(C, 1)]))
	g.take_strike(ints([c(S, 10)]))
	eq(g.phase, Game.Phase.PLAY, "an empty hand is fine with a joker left")
	g = fight(GULPER, [c(C, 1), c(S, 10)])
	g.play(ints([c(C, 1)]))
	g.deck.clear()
	g.take_strike(ints([c(S, 10)]))
	eq(g.phase, Game.Phase.LOST, "unless the deck has nothing for it to draw")
	g = fight(GULPER, [c(C, 1), c(S, 5)])
	g.deck.clear()
	g.play(ints([c(C, 1)]))
	eq(g.phase, Game.Phase.LOST, "nor can that joker help against a strike")
	g = fight(GULPER, [c(C, 1), c(S, 5)])
	g.deck = ints([c(H, 10)])
	g.play(ints([c(C, 1)]))
	eq(g.phase, Game.Phase.STRIKE, "one card in the deck is still a chance")
	ok(g.refresh() and g.take_strike(ints([c(H, 10)])), "and it can save you")


func test_joker() -> void:
	var g := fight(GULPER, [c(C, 1), c(S, 5)])
	g.play(ints([c(C, 1)]))
	eq(g.phase, Game.Phase.STRIKE, "a joker gives a last chance")
	ok(g.refresh(), "before taking the strike")
	eq(g.hand.size(), 8, "eight new cards, even against a diamonds beast")
	ok(g.discard.has(c(S, 5)), "old hand discarded")
	eq(g.phase, Game.Phase.STRIKE, "the strike still comes")
	eq(g.jokers, 1, "one left")
	eq(g.jokers_used, 1, "counted")
	g = fight(GULPER, [c(D, 5), c(S, 5)])
	ok(g.refresh(), "before playing")
	eq(g.phase, Game.Phase.PLAY, "still your turn")
	eq(g.health, 20, "beast untouched")
	g.refresh()
	ok(not g.refresh(), "only two")
	var hard := Game.new()
	hard.start(5, Beasts.HARD)
	ok(not hard.refresh(), "none on hard")


func test_joker_keeps_immunity() -> void:
	var g := fight(EEL, [c(D, 5)])
	g.refresh()
	eq(g.preview(ints([g.hand[0]])).blocked == C, Cards.suit_of(g.hand[0]) == C, "still immune")


func test_clean_finish() -> void:
	var g := fight(GULPER, [c(C, 10), c(S, 10)])
	g.play(ints([c(C, 10)]))
	eq(g.deck.back(), Cards.TAMED_BASE + GULPER, "exact damage puts it on top of the deck")
	eq(g.clean_total, 1, "counted")
	eq(g.phase, Game.Phase.PLAY, "no strike, straight on")
	eq(g.tide, 1, "next beast")
	eq(g.hand.size(), 1, "nothing drawn between beasts")


func test_overkill() -> void:
	var g := fight(GULPER, [c(C, 9), c(C, 8), c(S, 10)])
	g.play(ints([c(C, 9)]))
	g.phase = Game.Phase.PLAY
	g.play(ints([c(C, 8)]))
	ok(g.discard.has(Cards.TAMED_BASE + GULPER), "goes to the discard pile instead")
	eq(g.phase, Game.Phase.PLAY, "a beaten beast doesn't strike")


func test_last_beast_wins() -> void:
	var g := Game.new()
	g.start(3, Beasts.EASY)
	g.tide = 11
	g._begin_fight()
	g.health = 1
	g.play(ints([g.hand[0]]))
	eq(g.phase, Game.Phase.WON, "won")


func test_preview_matches_play() -> void:
	for s in 60:
		var g := Game.new()
		g.start(s, s % 3)
		while not g.is_over():
			if g.phase == Game.Phase.PLAY:
				for pick: Array[int] in g.legal_plays():
					var p := g.preview(pick)
					var copy := Game.new()
					copy.from_dict(g.to_dict())
					copy.play(pick)
					if p.beaten:
						ok(copy.tide == g.tide + 1 or copy.phase == Game.Phase.WON, "beaten as promised")
						eq(copy.clean_total > g.clean_total, p.clean, "clean as promised")
					else:
						eq(copy.health, p.health_after, "health as promised")
						eq(copy.strike_now(), p.strike, "strike as promised")
						eq(copy.hand.size(), g.hand.size() - pick.size() + p.draw, "draw as promised")
			if not Bot.step(g):
				ok(false, "bot stuck")
				break


func test_save_round_trip() -> void:
	for s in 60:
		var g := Game.new()
		g.start(s, s % 3)
		for i in s % 23:
			if not g.is_over():
				Bot.step(g)
		var copy := Game.new()
		ok(copy.from_dict(JSON.parse_string(JSON.stringify(g.to_dict()))), "loads")
		while not g.is_over():
			Bot.step(g)
			Bot.step(copy)
		eq(JSON.stringify(copy.to_dict()), JSON.stringify(g.to_dict()), "plays on identically")


func test_card_names() -> void:
	eq([Cards.corner(c(S, 1)), Cards.corner(c(H, 7)), Cards.corner(c(D, 10))], ["A", "7", "10"], "corners")
	eq(Cards.label(c(S, 1)), "Ace of spades", "ace")
	eq(Cards.label(c(H, 10)), "10 of hearts", "number card")
	var faces := {}
	for id in 12:
		eq(Cards.corner(Cards.TAMED_BASE + id), ["J", "Q", "K"][id / 4], "face card corner")
		faces[Cards.face_name(id)] = true
	eq(faces.size(), 12, "twelve different face cards")
	for want in ["Jack of spades", "Queen of hearts", "King of clubs"]:
		ok(faces.has(want), want)


## Every way to cover a strike, tried one by one.
func _covers(g: Game) -> Array:
	var out: Array = []
	for mask in range(1, 1 << g.hand.size()):
		var pick: Array[int] = []
		for i in g.hand.size():
			if mask & (1 << i):
				pick.append(g.hand[i])
		if g.total_of(pick) >= g.strike_now():
			out.append(pick)
	return out


func _copy(g: Game) -> Game:
	var copy := Game.new()
	copy.from_dict(g.to_dict())
	return copy


func test_cheapest_cover() -> void:
	var g := fight(GULPER, [c(C, 1), c(S, 9), c(S, 4), c(C, 6), c(H, 10)])
	eq(Advice.cheapest_cover(g), ints([]), "nothing to cover on your own turn")
	g.play(ints([c(C, 1)]))
	eq(Advice.cheapest_cover(g), ints([c(H, 10)]), "one 10 rather than 6 and 4")
	g = fight(GULPER, [c(C, 1), c(S, 3)])
	g.play(ints([c(C, 1)]))
	eq(Advice.cheapest_cover(g), ints([]), "nothing if the hand can't do it")
	for s in 80:
		g = Game.new()
		g.start(s, s % 3)
		while not g.is_over():
			if g.phase == Game.Phase.STRIKE:
				var pick := Advice.cheapest_cover(g)
				var all := _covers(g)
				eq(pick.is_empty(), all.is_empty(), "finds a cover when there is one")
				if not pick.is_empty():
					var total := g.total_of(pick)
					ok(all.all(func(o: Array) -> bool:
						var t := g.total_of(ints(o))
						return t > total or (t == total and o.size() >= pick.size())), "no cheaper cover")
					ok(_copy(g).take_strike(pick), "and the game accepts it")
			Bot.step(g)


## The warning must be right both ways: always lost when it warns, and always a
## way on when it doesn't and no card is drawn.
func test_certain_loss() -> void:
	var warned := {"": 0, "strike": 0, "cards": 0}
	for s in 700:
		var g := Game.new()
		g.start(s, Beasts.HARD)
		while not g.is_over():
			if g.phase == Game.Phase.PLAY and g.hand.size() <= 6:
				for pick: Array[int] in g.legal_plays():
					var why := Advice.certain_loss(g, pick)
					if why == "" and g.preview(pick).draw > 0:
						continue
					warned[why] += 1
					var after := _copy(g)
					after.play(pick)
					var alive := after.phase == Game.Phase.PLAY or after.phase == Game.Phase.WON
					if after.phase == Game.Phase.STRIKE:
						for cover: Array in _covers(after):
							var end := _copy(after)
							end.take_strike(ints(cover))
							alive = alive or end.phase == Game.Phase.PLAY
							if alive:
								break
					eq(alive, why == "", "seed %d, hand %s, played %s" % [s, g.hand, pick])
			Bot.step(g)
	for why: String in warned:
		ok(warned[why] > 50, "met '%s' often enough (%d)" % [why, warned[why]])
	var safe := fight(GULPER, [c(C, 1), c(S, 2)])
	eq(Advice.certain_loss(safe, ints([c(C, 1)])), "", "never with a joker left")


## With a joker left only an empty deck makes a loss certain.
func _loss_with_jokers() -> void:
	var dice := RandomNumberGenerator.new()
	var warned := 0
	for s in 150:
		dice.seed = s
		var g := Game.new()
		g.start(s, Beasts.EASY)
		g.discard = g.deck.slice(s % 7)   # the deck is nearly used up
		g.deck = g.deck.slice(0, s % 7)
		while not g.is_over():
			if g.phase == Game.Phase.PLAY and g.jokers > 0:
				for pick: Array[int] in g.legal_plays():
					var why := Advice.certain_loss(g, pick)
					if why == "" and g.preview(pick).draw > 0:
						continue
					var after := _copy(g)
					after.play(pick)
					var alive := not after.is_over() or after.phase == Game.Phase.WON
					if after.phase == Game.Phase.STRIKE and after.deck.is_empty():
						alive = _covers(after).any(func(cover: Array) -> bool:
							var end := _copy(after)
							end.take_strike(ints(cover))
							return not end.is_over())
					eq(alive, why == "", "joker, seed %d, hand %s, deck %d, played %s" % [s, g.hand, g.deck.size(), pick])
					warned += 1 if why != "" else 0
			Bot.random_step(g, dice)
	ok(warned > 50, "met often enough (%d)" % warned)


## Defending with the whole hand leaves nothing to play.
func _loss_while_defending() -> void:
	var dice := RandomNumberGenerator.new()
	var warned := 0
	for s in 200:
		dice.seed = s
		var g := Game.new()
		g.start(s, s % 3)
		while not g.is_over():
			if g.phase == Game.Phase.STRIKE and g.hand.size() <= 5:
				for cover: Array in _covers(g):
					var why := Advice.certain_loss(g, ints(cover))
					var end := _copy(g)
					end.take_strike(ints(cover))
					eq(end.phase == Game.Phase.LOST, why != "", "defending, seed %d, hand %s, gave %s" % [s, g.hand, cover])
					warned += 1 if why != "" else 0
			Bot.random_step(g, dice)
	ok(warned > 50, "met often enough while defending (%d)" % warned)


func test_left_in_deck() -> void:
	for s in 40:
		var g := Game.new()
		g.start(s, s % 3)
		while not g.is_over():
			eq(Advice.left_in_deck(g), Advice.by_suit(g.deck), "what's out of sight is what's in the deck")
			Bot.step(g)


func test_sorting() -> void:
	var tamed := Cards.TAMED_BASE + GULPER   # jack of diamonds, worth 10
	var hand := ints([c(H, 3), tamed, c(D, 10), c(C, 9), c(S, 3)])
	eq(Advice.by_suit(hand), ints([c(C, 9), c(D, 10), tamed, c(S, 3), c(H, 3)]), "by suit")
	eq(Advice.by_number(hand), ints([c(S, 3), c(H, 3), c(C, 9), c(D, 10), tamed]), "by number")
	eq(hand[0], c(H, 3), "the hand itself is left alone")


func test_recall_shows_the_new_top() -> void:
	var g := fight(EEL, [c(H, 2), c(S, 10)], [c(C, 1), c(C, 2), c(C, 3)])
	g.play(ints([c(H, 2)]))
	var e: Dictionary = g.events.filter(func(x: Dictionary) -> bool: return x.kind == "recall")[0]
	eq(e.top, g.discard.back(), "the card left on top")
	g = fight(EEL, [c(H, 5), c(S, 10)], [c(C, 1), c(C, 2)])
	g.play(ints([c(H, 5)]))
	e = g.events.filter(func(x: Dictionary) -> bool: return x.kind == "recall")[0]
	eq(e.top, -1, "an emptied pile has none")


## Voyages saved by version 1.0.0 must still open.
func test_old_saves_open() -> void:
	for level in 3:
		var g := Game.new()
		g.start(40 + level, level)
		for i in 5:
			if not g.is_over():
				Bot.step(g)
		var old := g.to_dict()
		old["version"] = 2
		old["charges"] = old["jokers"]
		old["charges_used"] = old["jokers_used"]
		old.erase("jokers")
		old.erase("jokers_used")
		var copy := Game.new()
		ok(copy.from_dict(JSON.parse_string(JSON.stringify(old))), "loads")
		eq(copy.to_dict(), g.to_dict(), "the same voyage")
		ok(old.has("charges") and old["version"] == 2, "the old data is left alone")
		old.erase("charges")
		ok(not copy.from_dict(old), "refused if the jokers are missing")


func test_bad_saves_are_refused() -> void:
	var g := Game.new()
	g.start(1, 1)
	var good := g.to_dict()
	ok(not g.from_dict({}), "empty")
	ok(_copy(g) != null and Game.new().from_dict(good), "a good one is taken")
	var twice: Array = good.deck.duplicate()
	twice[0] = twice[1]
	for change: Array in [["hand", null], ["version", 1], ["tide", 12], ["deck", "x"], ["phase", 9], ["order", [1, 2]], ["health", "full"], ["hand", [1, 1]],
			["version", null], ["version", []], ["version", "3"], ["phase", 1.5], ["phase", Game.Phase.WON], ["order", [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]],
			["order", [4, 5, 6, 7, 0, 1, 2, 3, 8, 9, 10, 11]], ["deck", []], ["deck", twice], ["deck", [999]], ["hand", []], ["hand", [-5]], ["discard", [128]],
			["health", 0], ["health", 21], ["health", NAN], ["health", INF], ["shield", -1], ["jokers", 3], ["jokers", -1], ["tide", 1], ["rng_seed", 5], ["rng_state", "x"]]:
		var d := good.duplicate(true)
		if change[1] == null:
			d.erase(change[0])
		else:
			d[change[0]] = change[1]
		ok(not g.from_dict(d), "bad %s" % change[0])
	var stuck := good.duplicate(true)
	stuck.phase = Game.Phase.STRIKE
	ok(Game.new().from_dict(stuck), "a strike to cover")
	stuck.shield = 10
	ok(not Game.new().from_dict(stuck), "but not one of nothing")
	eq(g.to_dict(), good, "and the game is untouched")


## The longest suit in the first eight cards, and in the eight after a joker, must
## come up as often as in a fair shuffle of 40 cards.
func _fair_shuffle() -> void:
	var fair := {2: 0.053321, 3: 0.592630, 4: 0.295894, 5: 0.053215}   # exact; 6 or more is 0.0049
	var n := 8000
	var got := [PackedInt32Array(), PackedInt32Array()]
	for list: PackedInt32Array in got:
		list.resize(9)
	var dealt := PackedInt32Array()
	dealt.resize(4)
	for s in n:
		var g := Game.new()
		g.start(s * 7919 + (1766600000 << 20), 0)   # as the menu makes them: a time and a number
		for hand in 2:
			var suits := [0, 0, 0, 0]
			for card in g.hand:
				suits[Cards.suit_of(card)] += 1
				dealt[Cards.suit_of(card)] += 1
			got[hand][suits.max()] += 1
			if hand == 0:
				g.refresh()
	for hand in 2:
		for most: int in fair:
			var want: float = n * fair[most]
			ok(absf(got[hand][most] - want) < 5 * sqrt(want), "hand %d: %d of one suit %d times, fair is %d" % [hand + 1, most, got[hand][most], want])
		ok(got[hand][6] + got[hand][7] + got[hand][8] < n * 0.0075, "hand %d: six or more of a suit is rare" % (hand + 1))
	for suit in 4:
		ok(absf(dealt[suit] - n * 4) < n * 0.03, "%s come as often as the others (%d)" % [Cards.SUIT_NAMES[suit], dealt[suit]])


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
			var count_all := 0
			for pile: Array[int] in [g.deck, g.hand, g.discard, g.in_play]:
				count_all += pile.size()
				for card in pile:
					seen[card] = true
			var want := 40 + g.tide + (1 if g.phase == Game.Phase.WON else 0)
			if seen.size() != want or count_all != want:
				ok(false, "cards don't add up in seed %d" % s)
				break
			if g.hand.size() > 8 or g.health < 0 or g.health > g.max_health() or g.jokers < 0:
				ok(false, "out of range in seed %d" % s)
				break
			if g.phase == Game.Phase.STRIKE and g.total_of(g.hand) < g.strike_now() and g.jokers == 0:
				ok(false, "dead end in seed %d" % s)
				break
		ok(g.is_over(), "seed %d finishes" % s)
