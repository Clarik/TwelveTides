extends RefCounted
## A simple careful player, for testing. It sees only what a person would see.

const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")
const Game := preload("res://engine/game.gd")


## Takes one action. Returns false only if it is stuck (a bug).
static func step(g: Game) -> bool:
	if g.phase == Game.Phase.PLAY:
		return _play(g)
	if g.phase == Game.Phase.STRIKE:
		return _strike(g)
	return false


static func _play(g: Game) -> bool:
	var best: Array[int] = []
	var best_score := -INF
	for pick: Array[int] in g.legal_plays():
		var s := _score(g, pick)
		if s > best_score:
			best_score = s
			best = pick
	if best.is_empty() or (best_score < -500.0 and g.jokers > 0 and g.deck.size() >= 5):
		return g.refresh()
	return g.play(best)


static func _score(g: Game, cards: Array[int]) -> float:
	var p := g.preview(cards)
	var s := 0.0
	for c in cards:
		s -= 1.0 + Cards.number_of(c) * 0.55
		if Cards.suit_of(c) == Cards.DIAMONDS and g.beast_suit() != Cards.DIAMONDS:
			s -= 1.5
	var hand_after: int = g.hand.size() - cards.size() + p.draw
	s += p.draw * (3.6 if hand_after <= 5 else 2.6)
	s += p.recall * (1.6 if g.deck.size() < 12 else 0.6)
	if p.beaten:
		return s + (44.0 if p.clean else 26.0 - (p.damage - g.health) * 0.3)
	s += float(p.damage) * 0.9
	# Spades pay off once for every turn the fight still lasts.
	s += minf(p.weaken, g.strike_now()) * 0.8 * clampf(p.health_after / 11.0, 1.0, 4.0)
	s -= p.strike * 0.9
	var likely: float = p.cover + p.draw * (5.0 if g.jokers > 0 else 4.0)
	if likely < p.strike:
		s -= 1000.0 - (likely - p.strike) * 5.0
	elif p.cover < p.strike:
		s -= 30.0
	if g.jokers == 0:
		s += minf(p.cover + p.draw * 5.0 - p.strike, 30.0) * 0.4
	for c in g.hand:
		if not cards.has(c) and Cards.number_of(c) == p.health_after:
			s += 4.0
			break
	return s


## Cheapest set of cards that covers the strike.
static func _strike(g: Game) -> bool:
	var need := g.strike_now()
	if g.total_of(g.hand) < need:
		return g.refresh()
	var best: Array[int] = []
	var best_cost := INF
	var n := g.hand.size()
	for mask in range(1, 1 << n):
		var pick: Array[int] = []
		var cost := 0.0
		for i in n:
			if mask & (1 << i):
				pick.append(g.hand[i])
				cost += 2.2 + Cards.number_of(g.hand[i]) * 0.9 + (2.0 if Cards.suit_of(g.hand[i]) == Cards.DIAMONDS else 0.0)
		if cost < best_cost and g.total_of(pick) >= need:
			best_cost = cost
			best = pick
	return g.take_strike(best)


## Plays anything legal. Used to shake out bugs, not to win.
static func random_step(g: Game, dice: RandomNumberGenerator) -> bool:
	if g.jokers > 0 and (g.hand.is_empty() or dice.randf() < 0.05):
		return g.refresh()
	if g.phase == Game.Phase.PLAY:
		var plays := g.legal_plays()
		return false if plays.is_empty() else g.play(plays[dice.randi_range(0, plays.size() - 1)])
	if g.phase == Game.Phase.STRIKE:
		if g.total_of(g.hand) < g.strike_now():
			return g.refresh()
		var left := g.hand.duplicate()
		var give: Array[int] = []
		while g.total_of(give) < g.strike_now():
			give.append(left.pop_at(dice.randi_range(0, left.size() - 1)))
		return g.take_strike(give)
	return false
