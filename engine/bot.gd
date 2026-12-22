extends RefCounted
## A simple careful player. It sees only what a person would see: its own
## hand, the beast, and how many cards are in the deck and discard pile.

const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")
const Game := preload("res://engine/game.gd")


## Takes one action. Returns false only if it is stuck (a bug).
static func step(g: Game) -> bool:
	match g.phase:
		Game.Phase.PLAY:
			return _play(g)
		Game.Phase.STRIKE:
			return _strike(g)
		Game.Phase.REWARD:
			return g.choose_reward(g.charges >= g.max_charges() or g.deck.size() + g.hand.size() < 14)
	return false


static func _play(g: Game) -> bool:
	var best: Array[int] = []
	var best_score := -INF
	var n := g.hand.size()
	for i in n:
		if g.hand[i] == g.locked:
			continue
		var one: Array[int] = [g.hand[i]]
		var s := _score(g, one)
		if s > best_score:
			best_score = s
			best = one
		for j in range(i + 1, n):
			var two: Array[int] = [g.hand[i], g.hand[j]]
			if g.play_problem(two) != "":
				continue
			s = _score(g, two)
			if s > best_score:
				best_score = s
				best = two
	if g.charges > 0 and (best.is_empty() or best_score < -500.0) and g.deck.size() >= 4:
		return g.refresh()
	if best.is_empty():
		return g.refresh()
	return g.play(best)


static func _score(g: Game, cards: Array[int]) -> float:
	var p := g.preview(cards)
	var s := 0.0
	# Every card is worth keeping: big ones and lamps most of all.
	for c in cards:
		s -= 1.0 + Cards.number_of(c) * 0.55
		if Cards.craft_of(c) == Cards.LAMP:
			s -= 1.5
	var hand_after: int = g.hand.size() - cards.size() + p.draw
	s += p.draw * (3.4 if hand_after <= 5 else 2.4)
	var deck_after: int = g.deck.size() + p.recall - p.draw
	s += p.recall * (1.6 if g.deck.size() < 10 else 0.5)
	if deck_after < 3:
		s -= 4.0
	if p.beaten:
		s += 26.0
		if p.clean:
			s += 14.0
		else:
			s -= (p.damage - g.health) * 0.3
		return s
	s += float(p.damage) * 0.9
	# Anchors pay off once for every turn the fight still lasts.
	var turns_left := clampf(float(p.health_after) / 12.0, 1.0, 4.0)
	s += minf(p.anchor, g.strike_now()) * 0.8 * turns_left
	s -= p.strike * 0.9
	var safe := g.charges > 0
	var likely: float = p.cover + p.draw * (5.0 if safe else 3.5)
	if likely < p.strike:
		s -= 1000.0 - (likely - p.strike) * 5.0
	elif p.cover < p.strike:
		s -= 25.0 if safe else 45.0
	if not safe:
		# With no second chance, value what is left to pay the next strikes.
		s += minf(p.cover + p.draw * 5.0 - p.strike, 30.0) * 0.5
	# Leave the beast on a number we can finish exactly.
	for c in g.hand:
		if not cards.has(c) and Cards.number_of(c) == p.health_after:
			s += 3.0
			break
	return s


## Cheapest set of cards that covers the strike.
static func _strike(g: Game) -> bool:
	var need := g.strike_now()
	if g.hand_total() < need:
		return g.refresh()
	var best: Array[int] = []
	var best_cost := INF
	var n := g.hand.size()
	for mask in range(1, 1 << n):
		var total := 0
		var cost := 0.0
		for i in n:
			if mask & (1 << i):
				var c := g.hand[i]
				var v := Cards.number_of(c)
				total += v
				cost += 2.2 + v * 0.9
				if Cards.craft_of(c) == Cards.LAMP:
					cost += 2.0
		if total >= need and cost < best_cost:
			best_cost = cost
			best = []
			for i in n:
				if mask & (1 << i):
					best.append(g.hand[i])
	return g.take_strike(best)


## Plays anything legal. Used to shake out bugs, not to win.
static func random_step(g: Game, dice: RandomNumberGenerator) -> bool:
	match g.phase:
		Game.Phase.PLAY, Game.Phase.STRIKE:
			if g.charges > 0 and dice.randf() < 0.05:
				return g.refresh()
			if g.phase == Game.Phase.PLAY:
				for attempt in 30:
					var pick: Array[int] = []
					for k in dice.randi_range(1, 2):
						if not g.hand.is_empty():
							pick.append(g.hand[dice.randi_range(0, g.hand.size() - 1)])
					if g.play_problem(pick) == "":
						return g.play(pick)
				return g.refresh()
			if g.hand_total() < g.strike_now():
				return g.refresh()
			var order := g.hand.duplicate()
			var give: Array[int] = []
			while g.discard_total(give) < g.strike_now():
				give.append(order.pop_at(dice.randi_range(0, order.size() - 1)))
			return g.take_strike(give)
		Game.Phase.REWARD:
			return g.choose_reward(g.charges >= g.max_charges() or dice.randf() < 0.5)
	return false
