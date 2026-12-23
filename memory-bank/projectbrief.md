# Project brief

Twelve Tides is a solo, offline card game for the user's own Android phone. Full design: `../PLAN.md`.

- **Rules of play: the same as Regicide's official solo rules.** User, 2026-12-23: "I want the game same with regicide. Don't change the rules." Never add or change a rule.
- Everything else is original: name, beasts, art, look, music, wording. Do not use Regicide's name or art in the app.
- Non-commercial, installed from an APK. No store, accounts, ads or internet permission.
- Built with Godot (user's choice, 2026-12-23).

## What the user asked for

- 2026-12-23: "I'll leave you overnight, please use godot and build playable APK." Agreed scope: plan steps 1 to 3.
- Difficulty: easy 2 jokers, medium 1, hard 0. The game calls them jokers.
- **A normal deck of cards.** User, 2026-12-23: "Why dont use normal suits, it's a normal deck of cards". Clubs, diamonds, spades and hearts, A to 10, beasts are J, Q and K, jokers are jokers. Don't rename what everyone already knows from playing cards.
- **PC version.** User, 2026-12-23: "make another version using index.html for offline experience in pc". One `index.html` that opens from disk, built from the same project, so the two never drift apart.
- Good animation (attacks and so on), music, volume settings, a main menu at the start.
- Keep this memory bank updated in case tokens run out.
- Use git. Commit every major step once it is tested.
- Slow commands: split into independent parts and run them at the same time. Never skip a test to save time.
