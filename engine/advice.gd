extends RefCounted
## Sums a player could do on paper. Nothing here looks at a hidden card, and
## nothing here is a rule: it only helps the screen explain a move.

const Game := preload("res://engine/game.gd")
const Cards := preload("res://engine/cards.gd")
const Beasts := preload("res://engine/beasts.gd")


## The cards that cover the strike for the least total, and among equals the
## fewest cards. Empty if nothing needs covering or the hand can't do it.
static func cheapest_cover(g: Game) -> Array[int]:
	var best: Array[int] = []
	var need := g.strike_now()
	if g.phase != Game.Phase.STRIKE or need <= 0 or g.total_of(g.hand) < need:
		return best
	var best_total := 1 << 30
	for mask in range(1, 1 << g.hand.size()):
		var pick: Array[int] = []
		for i in g.hand.size():
			if mask & (1 << i):
				pick.append(g.hand[i])
		var total := g.total_of(pick)
		if total >= need and (total < best_total or (total == best_total and pick.size() < best.size())):
			best = pick
			best_total = total
	return best


## Why attacking or defending with these cards is certain to end the voyage, or ""
## if it isn't. A play that draws cards is never certain, and nothing is while a
## joker still has a card to draw.
static func certain_loss(g: Game, cards: Array[int]) -> String:
	if g.phase == Game.Phase.STRIKE:
		var saved := g.jokers > 0 and not g.deck.is_empty()
		var all := cards.size() == g.hand.size() and g.total_of(cards) >= g.strike_now()
		return "cards" if all and not saved else ""
	if g.play_problem(cards) != "":
		return ""
	var p := g.preview(cards)
	if p.draw > 0 or (p.beaten and g.tide == g.order.size() - 1):
		return ""
	if g.jokers > 0 and g.deck.size() + p.recall + (1 if p.clean else 0) > 0:
		return ""
	var lowest := 1 << 30
	for c in g.hand:
		if not cards.has(c):
			lowest = mini(lowest, Cards.number_of(c))
	if g.hand.size() == cards.size():
		return "cards"
	if p.beaten or p.strike == 0:
		return ""
	if p.cover < p.strike:
		return "strike"
	# Covering it takes the whole hand, so there is nothing left to play.
	return "cards" if p.cover - lowest < p.strike else ""


## What must still be in the deck: every card that isn't in sight. In order of
## suit and number, because the real order is a secret.
static func left_in_deck(g: Game) -> Array[int]:
	var out: Array[int] = []
	var all := Cards.full_crew()
	for t in g.tide + (1 if g.phase == Game.Phase.WON else 0):
		all.append(Cards.TAMED_BASE + g.order[t])
	for c in all:
		if not g.hand.has(c) and not g.discard.has(c) and not g.in_play.has(c):
			out.append(c)
	return by_suit(out)


static func by_suit(cards: Array[int]) -> Array[int]:
	return _sorted(cards, func(c: int) -> int: return Cards.suit_of(c) * 100 + Cards.number_of(c) + (50 if Cards.is_tamed(c) else 0))


static func by_number(cards: Array[int]) -> Array[int]:
	return _sorted(cards, func(c: int) -> int: return Cards.number_of(c) * 10 + Cards.suit_of(c) + (5 if Cards.is_tamed(c) else 0))


static func _sorted(cards: Array[int], key: Callable) -> Array[int]:
	var out := cards.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool: return key.call(a) < key.call(b))
	return out
