#!/usr/bin/env python3
"""A second set of rules, written from the publisher's text and not from the game's
code. It follows random games move by move and calls out any difference.

referee.py file...      files made by dump_games.gd
"""
import json
import sys
from collections import Counter

CLUBS, DIAMONDS, SPADES, HEARTS = range(4)
PLAY, STRIKE, WON, LOST = range(4)
FACE_SUIT = [2, 1, 0, 3, 2, 0, 3, 1, 3, 1, 0, 2]  # which suit each of the twelve is
seen = Counter()


def value(card):
    return [10, 15, 20][(card - 128) // 4] if card >= 128 else card % 32


def suit(card):
    return FACE_SUIT[card - 128] if card >= 128 else card // 32


def allowed(cards):
    """One card; an ace with any one other; or 2 to 4 of a number, 10 at most."""
    v = [value(c) for c in cards]
    if len(v) == 1:
        return True
    if 1 in v:
        return len(v) == 2
    return len(v) <= 4 and len(set(v)) == 1 and sum(v) <= 10


class Referee:
    def __init__(self, s, game):
        self.s, self.game = s, game
        self.expect(len(s["hand"]) == 8 and len(s["deck"]) == 32, "eight cards dealt from forty")
        self.expect(sorted(s["hand"] + s["deck"]) == sorted(a * 32 + n for a in range(4) for n in range(1, 11)), "an ordinary pack")
        self.expect([o // 4 for o in s["order"]] == [0] * 4 + [1] * 4 + [2] * 4 and len(set(s["order"])) == 12, "jacks, queens, kings")
        self.expect(s["jokers"] == 2 - s["difficulty"] and s["health"] == 20, "jokers and health")

    def expect(self, good, what):
        if not good:
            raise AssertionError(f"game {self.game}: {what}")

    def follow(self, do, cards, new):
        old = self.s
        enemy = old["order"][old["tide"]]
        rank = enemy // 4
        full, hit = [20, 30, 40][rank], [10, 15, 20][rank]
        hand, deck, pile, table = (list(old[k]) for k in ("hand", "deck", "discard", "in_play"))
        health, shield, tide, jokers = old["health"], old["shield"], old["tide"], old["jokers"]
        phase, loose = old["phase"], None  # loose: cards whose place the shuffle decides
        for c in cards:
            self.expect(c in hand, "only cards in hand are used")
            hand.remove(c)
        if do == "play":
            self.expect(phase == PLAY and allowed(cards), f"a legal attack: {cards}")
            total = sum(map(value, cards))
            powers = {suit(c) for c in cards} - {FACE_SUIT[enemy]}
            seen["attack with %d" % len(cards)] += 1
            table += cards
            if HEARTS in powers and pile:  # healing first, face down under the deck
                back = min(total, len(pile))
                left = new["discard"][:len(pile) - back] if back < len(pile) else []
                gone = Counter(pile) - Counter(left)
                self.expect(sum(gone.values()) == back, "hearts return exactly that many")
                loose = (gone, back)
                pile = left
                seen["hearts"] += 1
            size = len(deck) + (loose[1] if loose else 0)
            if DIAMONDS in powers:
                n = min(total, 8 - len(hand), size)
                drawn = new["hand"][len(hand):]
                self.expect(len(drawn) == n, f"diamonds draw {n}")
                top = deck[::-1][:n]
                self.expect(drawn[:len(top)] == top, "from the top of the deck")
                deck = deck[:len(deck) - len(top)]
                if n > len(top):  # drew some of the cards just returned
                    extra = Counter(drawn[len(top):])
                    self.expect(not extra - loose[0], "then the returned ones")
                    loose = (loose[0] - extra, loose[1] - (n - len(top)))
                    seen["drew what hearts returned"] += 1
                hand += drawn
                seen["diamonds"] += 1
            damage = total * 2 if CLUBS in powers else total
            if SPADES in powers:
                shield += total
            if FACE_SUIT[enemy] in {suit(c) for c in cards}:
                seen["immune"] += 1
            health -= damage
            if health <= 0:
                if health == 0:
                    deck.append(128 + enemy)
                    seen["exact"] += 1
                else:
                    pile.append(128 + enemy)
                    seen["past zero"] += 1
                pile, table = pile + table, []
                if tide == 11:
                    phase, health = WON, 0
                    seen["won"] += 1
                else:
                    tide, shield = tide + 1, 0
                    health = [20, 30, 40][old["order"][tide] // 4]
                    phase = PLAY
            else:
                phase = STRIKE if hit > shield else PLAY
                seen["fully shielded" if phase == PLAY else "struck back"] += 1
        elif do == "struck":
            self.expect(phase == STRIKE and sum(map(value, cards)) >= hit - shield, "enough is discarded")
            pile += cards
            phase = PLAY
            seen["discarded for a strike"] += 1
        elif do == "refresh":
            self.expect(jokers > 0 and phase in (PLAY, STRIKE) and not hand, "a joker swaps the whole hand")
            jokers -= 1
            pile += cards
            hand = deck[::-1][:8]
            deck = deck[:len(deck) - len(hand)]
            seen["joker, %s" % ("your turn" if phase == PLAY else "its strike")] += 1
            if len(hand) < 8:
                seen["joker with a short deck"] += 1
        else:
            self.expect(False, f"unknown move {do}")
        # Lost when nothing can be played or the strike can't be covered. A joker
        # is a way out only if there is a card left for it to draw.
        size = len(deck) + (loose[1] if loose else 0)
        if (phase == PLAY and not hand) or (phase == STRIKE and sum(map(value, hand)) < hit - shield):
            if jokers == 0 or size == 0:
                phase = LOST
                seen["lost"] += 1
                if jokers:
                    seen["lost with a joker that can't help"] += 1
        for key, mine in (("hand", hand), ("discard", pile), ("in_play", table), ("health", health), ("shield", shield),
                          ("tide", tide), ("jokers", jokers), ("phase", phase), ("order", old["order"])):
            self.expect(new[key] == mine, f"after {do} {cards}: {key} is {new[key]}, should be {mine}")
        if loose:
            under, rest = new["deck"][:loose[1]], new["deck"][loose[1]:]
            self.expect(rest == deck and Counter(under) == loose[0], "returned cards go under the deck")
        else:
            self.expect(new["deck"] == deck, "the deck is left alone")
        self.s = new


def main():
    moves = games = 0
    bad = []
    for name in [a for a in sys.argv[1:] if a != "-v"]:
        ref = None
        for line in open(name):
            d = {k: v for k, v in json.loads(line, parse_float=lambda x: int(float(x))).items()}
            if "game" in d:
                ref, games = Referee(d["state"], d["game"]), games + 1
            elif ref:
                moves += 1
                try:
                    ref.follow(d["do"], d["cards"], d["state"])
                except AssertionError as e:
                    bad.append(str(e))
                    ref = None
    for b in bad[:8]:
        print("FAIL", b)
    need = ["attack with 1", "attack with 2", "attack with 3", "attack with 4", "hearts", "diamonds", "drew what hearts returned", "immune",
            "exact", "past zero", "won", "lost", "fully shielded", "joker, your turn", "joker, its strike", "joker with a short deck",
            "lost with a joker that can't help"]
    missing = [n for n in need if not seen[n]]
    if missing:
        print("FAIL never saw:", ", ".join(missing))
    print(f"referee: {games} games, {moves} checks, {len(bad) + len(missing)} failures")
    if "-v" in sys.argv or bad:
        print(dict(seen))
    sys.exit(1 if bad or missing else 0)


main()
