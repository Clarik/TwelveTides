# Twelve Tides: plan

Working title. A solo, offline card game for your own Android phone. Non-commercial, no store, no accounts, no ads.

It is an original game in the style of Regicide: you fight a line of bosses with a hand of cards, and those same cards are your health. It plays by the same rules, but its name, world, bosses, art, music and wording are its own.

Written 2026-12-23.

## 1. What the research showed

**The kind of game**

- In Regicide you play numbered cards at twelve bosses. A card's number is its damage and its suit is its power. You then discard cards to survive the boss's hit. ([official rules](https://www.regicidegame.com/site_files/33132/upload_files/RegicideRulesA4.pdf))
- The appeal is one repeated choice: spend a strong card now, or keep it to absorb a hit.

**Rights**

- US copyright does not cover the idea of a game or how it is played. It can cover rules text and artwork. ([US Copyright Office](https://www.copyright.gov/register/tx-games.html))
- So this game uses none of Regicide's name, characters, art or wording.

**If you want Regicide itself**

- The official [Regicide Companion](https://play.google.com/store/apps/details?id=com.bfm.regicidecompanion) app has a solo mode as a one-off purchase. I did not confirm whether it works offline.

## 2. The game

You keep the last lighthouse on the coast. Twelve sea beasts come in on twelve tides. Hold the light until morning.

**The rules of play are the same as Regicide's official solo rules, at the user's request (2026-12-23).** Nothing is added or changed, except that the difficulty level sets how many jokers you start with. The name, world, beasts, art, music and all wording are this game's own.

### Your crew: 40 cards

A normal deck of cards: ace to 10 in clubs, diamonds, spades and hearts, in black and red. An ace counts as 1. (Version 1.0.0 had four invented symbols instead; the user asked for the normal suits.)

| Suit | Power at attack value N |
| --- | --- |
| Clubs | Deals double damage |
| Diamonds | Draw N cards, up to 8 in hand |
| Spades | Lowers this beast's strike by N until it is beaten |
| Hearts | Shuffles the discard pile and puts N cards under the deck |

### A turn

1. **Play** one card, a set of the same number adding up to 10 or less, or an ace with any one other card.
2. **Powers** happen at the combined value. Hearts always go before diamonds. A beast is immune to the power of its own suit, but not to the damage.
3. **Damage** equal to the combined value.
4. **Strike.** If the beast is still up, discard cards worth at least its strike. If you can't, the run ends.

Played cards stay on the table until the beast is beaten. A beast brought to exactly 0 goes on top of your deck; otherwise it goes to the discard pile. Either way it is worth its strike when you draw it. After beating a beast you go straight on to the next.

### Jokers

Discard your hand and draw 8, before playing or before a strike. Easy has 2, Medium 1, Hard 0.

### The twelve beasts

The jacks, queens and kings. Three waves of four, one of each suit, in random order inside each wave.

| Wave | Cards | Health | Strike | Beasts |
| --- | --- | --- | --- | --- |
| Shallows | Jacks | 20 | 10 | Old Barnacle, The Gulper, Slack Eel, The Gull Court |
| Deep | Queens | 30 | 15 | Ferry Crab, Widow Ray, The Drowned Choir, Glass Squid |
| Abyss | Kings | 40 | 20 | Mother Kelp, The Blind Pilot, The Bell Below, The Undertow |

### On a computer

The same game as one file, `build/pc/index.html`, asked for by the user on 2026-12-23. It opens by double-clicking, with no server and no internet. Wide windows get their own layout: the whole hand in one row and the controls in a centred column. The browser keeps the saved voyage, separately from the phone.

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
2. **Table:** beast, health, next strike and trait on top; play area in the middle; hand and joker at the bottom
3. **How to play:** a short guided fight
4. **Results** and **Records**
5. **Settings:** sound, vibration, animation speed, larger text

The table previews every move before you confirm it: damage, cards drawn, and the strike that follows. It also marks a clean finish.

## 4. Steps

Each step ends with passing tests and its own commit.

| # | Step | Done when |
| --- | --- | --- |
| 1 | Project and rules engine | Every rule has tests. No card is ever lost or duplicated across thousands of random games. |
| 2 | Bot and simulator | A bot plays thousands of runs per difficulty as a stress test. |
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
