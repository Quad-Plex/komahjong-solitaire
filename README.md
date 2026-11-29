# Mahjong Solitaire for KOReader

A native Mahjong Solitaire (Shanghai) plugin for KOReader, optimized for e-ink devices.

## Features

- **24 layouts:** Turtle, Spider, Bridge, Ziggurat, Cloud, Tic-Tac-Toe, Red
  Dragon, Overpass, Pyramid's Walls, Confounding Cross, Taipei, Crab, Hare,
  Horse, Tiger, Ram, Monkey, Rooster, Dog, Snake, Boar, Ox, Wedges, and
  Hourglass. The first twelve are GNOME Mahjongg maps and the twelve compact
  multi-layer layouts are from PySolFC. A full-screen paged layout
  picker lets you choose one to start a game. Picker cards
  show a thumbnail schematic, a win-count badge, and — once earned — a
  best-score trophy chip and a fastest-time chip per layout.
- **3D Board:** Renders the 144-tile stack as an outward-bevel 3D structure
  with portrait tiles and per-layer up-left offsets; bevels step cleanly onto
  the tiles beneath.
- **E-ink Optimized:** High-contrast tile symbols and crisp bevels designed for grayscale screens. Faces and bevel segments render independently, so tile clears refresh only the changed face/bevel ink within the board canvas; terminal dialogs wait for the final tile repaint to settle so they cannot leave stale board pixels behind.
- **Adaptive Sizing:** Automatically fits the board to your device's screen resolution.
- **Core Gameplay:** Tap matching free tiles to remove them. Flowers match any flower, and seasons match any season.
- **Scoring:** 10 points per pair, +50 chain bonus for consecutive same-group matches, and escalating fast-clear combos (+10, then +15, then +20 within 5 seconds); hint and shuffle cost score penalties.
- **Undo / Hint / Shuffle:** Undo restores a pair (and its score), a hint highlights a matching free pair, and dead boards offer a confirm-gated reshuffle. The no-moves prompt pauses the clock while recovery evaluates 15 candidate shuffles in the background and keeps the one with the most available matching free pairs, with bounded auto-repeat if all candidates remain stuck.
- **Auto-solve:** Long-press the Hint button to let the solver clear the board automatically.
- **Failure recognition:** Provably-dead boards (e.g. two identical tiles stacked) trigger a loss dialog instead of an endless shuffle loop.
- **Pause:** Freeze the game clock behind a tap-consuming overlay.
- **Persistence:** Game state and settings are saved and restored on relaunch; lifetime stats (wins, times) survive across sessions.
- **Selection behavior:** The Settings dialog controls whether tapping empty
  board space clears the selected tile. `Deselect on empty` is enabled by
  default; disabling it preserves the selection until it is matched or
  replaced by another viable tile.
- **Win summary + stats:** A win dialog and a lifetime-stats screen, with a confirm-gated reset.
- **Localization:** The available language files are discovered automatically and appear in
  Mahjong's Settings. English, German, and Spanish are bundled. On first launch, a matching
  KOReader locale selects that language; English is the fallback for all others.

## Installation

### Install from a store (recommended)

The community stores discover Mahjong Solitaire through GitHub's `koreader-plugin`
topic. Open **Tools -> App Store** or **Tools -> Storefront** in KOReader, search for
"Mahjong", install, and restart KOReader. If a store has an older cache, refresh it
before searching.

### Install a release

1. Download the latest `mahjong.koplugin-vX.Y.zip` from the project's
   [GitHub releases](https://github.com/Quad-Plex/komahjong-solitaire/releases/latest).
2. Unzip it directly into your KOReader `plugins/` folder. The archive already contains the
   complete `mahjong.koplugin/` directory.
3. Fully restart KOReader.
4. Launch the game from the menu: **Tools → Mahjong Solitaire**.

### Manual installation

Copy the complete `mahjong.koplugin` directory into your KOReader `plugins/` folder on your
device, then fully restart KOReader.

## Compatibility

- Designed with jailbroken Kindles, including the Kindle Touch, in mind; the board and
  dialogs also adapt to larger KOReader screens.
- Runs on KOReader-supported e-ink devices using only KOReader's Lua UI APIs. No
  device-specific binaries, shell commands, or network services are required.
- The headless regression suite covers phone, Kindle, PW12, and short-landscape canvas sizes.

## Rules

- A tile is **free** if it has no tile on top of it AND has at least one of its left or right sides open.
- Match two identical tiles to remove them.
- **Special Tiles:**
    - Any **Flower** matches any other Flower.
    - Any **Season** matches any other Season.
- The goal is to clear the entire board.

## Scoring

- **Base Score:** 10 points per matched pair.
- **Chain Bonus:** +50 when two consecutive matches are the same tile face, or are any two
  flowers / any two seasons (a "tile group"). Different numbers of the same suit do not chain.
- **Penalties:** 5 per hint session and 10 per manual shuffle. Penalties may
  reduce the score below zero and are not refunded by undo.

## Adding a Translation

Language definitions live in `translations/` inside this plugin. To add a language, copy
`translations/en.lua` to `translations/<code>.lua`, set the language `code`, native display
`name`, and KOReader `locales`, then translate every entry in the `strings` table. Preserve
all catalog keys and `%d` / `%s` placeholders.

Adding the file is enough: the loader discovers it automatically, and the language appears in
the Settings language cycle without changes elsewhere. Run `tests/run.sh`, add the new file to
the repository, install the complete `mahjong.koplugin/` directory on the Kindle, and restart
KOReader. Missing keys fall back to English, but contributions should include the complete catalog.

## License

GNU GPLv3 (or later). See [LICENSE](LICENSE).
