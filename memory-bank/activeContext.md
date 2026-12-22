# Active context

Last update: 2026-12-23

## Now

Engine follows the official solo rules. Music and effects are made. Next: main menu, table screen with attack animations, settings with volume, then the APK.

## Decisions

- The first version had its own rules (beast traits, any two cards up to 10, a reward choice). The user rejected that, so it was replaced. The old engine is in git history before the "official solo rules" commit.
- Played cards sit in `in_play` until the beast is beaten, so a Bell can't return them.
- A beaten beast goes to the deck top on exact damage, else to the discard pile.
