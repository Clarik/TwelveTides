# Twelve Tides: plan

Working title. A solo, offline card game for your own Android phone. Non-commercial, no store, no accounts, no ads.

It is an original game in the style of Regicide: you fight a line of bosses with a hand of cards, and those same cards are your health. The name, world, bosses, art, rules text and several of the rules are its own.

Written 2026-12-23.

## 1. What the research showed

**The kind of game**

- In Regicide you play numbered cards at twelve bosses. A card's number is its damage and its suit is its power. You then discard cards to survive the boss's hit. ([official rules](https://www.regicidegame.com/site_files/33132/upload_files/RegicideRulesA4.pdf))
- The appeal is one repeated choice: spend a strong card now, or keep it to absorb a hit.

**What players say is weak, which this game should do better**

| Complaint | Source | Our answer |
| --- | --- | --- |
| Very hard. One reviewer won 4 of nearly 50 runs. | [Meeple Mountain](https://www.meeplemountain.com/reviews/regicide-legacy/) | Three difficulty levels, tuned with a simulator |
| If you stop drawing cards, you lose slowly with no way out. | [Dao of Board Gaming](https://daoofboardgaming.home.blog/2022/03/27/regicide) | Beacon charges can be earned back |
| Nothing to aim for after the first few wins. | [Gameward Bound](https://gamewardbound.com/regicide-solo-first-impressions) | Bosses with their own traits, daily voyage, records |

**Rights**

- US copyright does not cover the idea of a game or how it is played. It can cover rules text and artwork. ([US Copyright Office](https://www.copyright.gov/register/tx-games.html))
- So this game uses none of Regicide's name, characters, art or wording.

**If you want Regicide itself**

- The official [Regicide Companion](https://play.google.com/store/apps/details?id=com.bfm.regicidecompanion) app has a solo mode as a one-off purchase. I did not confirm whether it works offline.

## 2. The game

You keep the last lighthouse on the coast. Twelve sea beasts come in on twelve tides. Hold the light until morning.

### Your crew: 40 cards

Four crafts, each numbered 1 to 10. Each craft has its own colour **and** shape, so it does not rely on colour alone.

| Craft | Power, where N is the number played |
| --- | --- |
| Harpoon | Deals double damage |
| Lamp | Draw N cards, up to your hand limit |
| Anchor | Lowers this beast's strike by N for the rest of the fight |
| Bell | Shuffles N random discarded cards back under the deck |

### A turn

1. **Play** one card, or any two cards that add up to 10 or less. With two cards, both powers use the combined number.
2. **Powers** happen. Bell always goes before Lamp.
3. **Damage** equal to the number played hits the beast.
4. **Strike.** If the beast is still up, discard cards worth at least its strike. If you can't, the light goes out and the run ends.

You must play something each turn. With an empty hand and no beacon charge, the run ends.

### Beacon

Charges are this game's jokers. You start with 2 on Easy, 1 on Medium and none on Hard. Spend one before playing or before a strike to discard your hand and draw a full one.

### Clean finish

Bring a beast to exactly 0 and you choose one reward:

- **Tame it.** It goes on top of your deck as a powerful card.
- **Relight** one beacon charge, up to the number you started with. If none are missing, the beast is tamed without asking.

### The twelve beasts

Three waves of four, in random order inside each wave. The trait is always shown on screen.

| Wave | Beast | Trait |
| --- | --- | --- |
| Shallows | Old Barnacle | Harpoons don't double |
| Shallows | The Gulper | Lamps draw half |
| Shallows | Slack Eel | Anchors work at half strength |
| Shallows | The Gull Court | Bells return nothing |
| Deep | Ferry Crab | Heals 3 after each strike |
| Deep | Widow Ray | Every third strike is 50% stronger, with a warning |
| Deep | The Drowned Choir | Hand limit is 1 lower |
| Deep | Glass Squid | A craft used last turn has no power this turn |
| Abyss | Mother Kelp | Heals 5 after each strike |
| Abyss | The Blind Pilot | Strike grows by 2 each turn |
| Abyss | The Bell Below | Locks one card in your hand each turn |
| Abyss | The Undertow | Copies two traits from beasts you already beat |

**Numbers, tuned with the simulator (same on every difficulty; hand limit is always 8):**

| Wave | Health | Strike | Value when tamed |
| --- | --- | --- | --- |
| Shallows | 16 | 8 | 11 |
| Deep | 30 | 13 | 14 |
| Abyss | 50 | 20 | 18 |

### Modes

- **Voyage:** a random run on Easy (2 charges), Medium (1) or Hard (0).
- **Daily voyage:** the date sets the shuffle, so it needs no internet.
- **Records:** wins, streak, furthest beast, charges left at the end.

### Not in version 1

Multiplayer, iPhone, online leaderboards, accounts.

## 3. How it will be built

**Godot 4.8** (chosen 2026-12-23 instead of Flutter), with the Compatibility renderer so it runs on the widest range of phones.

```
twelve-tides/
  engine/        rules only, no screen code
  data/          saved run, settings
  ui/            screens, cards, beasts, animation
  audio/         music and sound effects, made by tool/
  tool/          balance simulator, music maker
  test/
```

- **Engine:** plain GDScript. It takes a state and an action and returns a new state. The same seed always gives the same game, which makes bugs repeatable.
- **Storage:** local files. The run saves after every action, so a phone call or closed app never loses it.
- **Offline:** the release app will not ask for internet permission at all.
- **Art:** drawn in code as vector shapes, original to this game. No downloaded images.
- **Music and sound:** composed and synthesised for this game by a script in `tool/`. No samples.
- **Text:** bundled open-licence font.

### Screens (portrait, one-handed)

1. **Home:** continue, new voyage, daily, records, settings
2. **Table:** beast, health, next strike and trait on top; play area in the middle; hand and beacon at the bottom
3. **How to play:** a short guided fight
4. **Results** and **Records**
5. **Settings:** sound, vibration, animation speed, larger text

The table previews every move before you confirm it: damage, cards drawn, and the strike that follows. It also marks a clean finish.

## 4. Steps

Each step ends with passing tests and its own commit.

| # | Step | Done when |
| --- | --- | --- |
| 1 | Project and rules engine | Every rule and all twelve traits have tests. No card is ever lost or duplicated across thousands of random games. |
| 2 | Bot and balance | A simulator plays thousands of runs per difficulty in about a minute. Numbers tuned to the targets below. |
| 3 | Playable table, **first APK** | You can play a full run on your phone with plain visuals. |
| 4 | Save and resume, records, daily, guided fight | Closing the app mid-strike returns to the same moment. |
| 5 | Beast art, card motion, sound, vibration | Fits small and large phones, and large text. |
| 6 | Final APK | Release build checked for permissions, then played on your phone in airplane mode. |

**Measured with the bot (4,000 games each):** see `memory-bank/progress.md`. A good human should beat the bot on Hard.

Added on 2026-12-23 at the user's request, so steps 3 and 5 are built together: attack animations, music, volume settings and a main menu.

Step 3 comes early on purpose: if the game isn't fun with plain cards, we change the rules before spending effort on art.

## 5. Getting it on your phone

1. I build one APK for 64-bit ARM, which covers nearly all current phones.
2. You copy it over by USB or a cloud drive and tap it.
3. Android asks you to allow installs from that app. Allow it once.

**Things to know**

- **Newer Android rule.** Google now requires verified developers for apps installed outside the store. It started on 30 September 2026 in Brazil, Indonesia, Singapore and Thailand, and is due to go worldwide from 2027. Installing over USB with ADB still works for your own devices. ([Google's guide](https://developer.android.com/developer-verification/guides), [FAQ](https://support.google.com/android-developer-console/answer/16561738))
- **Signing key.** The app gets its own key, kept out of the project's git history. Back it up. Without it, a new version can't install over the old one and your records would be lost.
- **No emulator here.** I can test rules and screens on this machine, but touch feel, sound and vibration need your phone.

## 6. Risks

| Risk | Plan |
| --- | --- |
| Two-card plays may be too strong | The simulator tests limits of 8, 9 and 10 |
| Some beast orders may be unwinnable | The simulator reports win rate by beast and by order |
| Traits are hard to remember | Always on screen, and included in the move preview |
