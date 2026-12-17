# Kizashi

Kizashi is a turn-based tactical roguelite for mobile, played in portrait. You go down a dungeon one fight at a time, on a small grid. Enemies announce their attacks in advance (the *kizashi*, the omens), and nothing is randomly hidden from you.

The game is built with **Godot 4.7** (GDScript) for iPhone and Android. It is a prototype for now.

## What to install

| Tool | Why | Where |
|---|---|---|
| **Godot 4.7.x**, *standard* build (not .NET) | Edit and run the game | [godotengine.org/download](https://godotengine.org/download) |
| **Godot 4.7.x export templates** | Export to iOS or Android | In Godot: *Editor > Manage Export Templates… > Download and Install* |
| **Xcode** (Mac only) | Install the game on an iPhone | Mac App Store |
| **Git** | Get the project | Already on macOS (`git --version`) |

On a Mac, drag `Godot.app` into **Applications**. The game uses no plugins and no external dependencies.

## Get the project

```bash
git clone git@github.com:Eliawyn/Kizashi.git kizashi
```

## Open and run the game

1. Open Godot. In the Project Manager, click **Import**, pick the `project.godot` file in the `kizashi` folder, then **Import & Edit**.
2. On first open, Godot imports the assets. This takes a few seconds.
3. Press **F5** or the ▶ button at the top right. A phone-shaped window (540×960) opens. The mouse stands in for your finger.

**Controls**
- **Move:** press your character, drag to a blue tile, then release.
- **Cast a spell:** press a spell card, drag onto a highlighted tile, then release.
- Releasing anywhere else cancels.
- **End Turn** lets the enemy act.

## Run the tests

The combat logic has its own tests, with no UI. From the project folder:

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_grid_state.gd
```

```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . --script res://tests/test_combat_state.gd
```

Each test prints `all passed` when everything is fine. On Windows or Linux, use the path to your own Godot executable.

## Test on an iPhone

In short:
1. Once, set up Xcode, your Apple account and Developer Mode on the iPhone.
2. Then in Godot: *Project > Export… > iOS > Export Project*. This creates the Xcode project in `export/`.
3. Open `export/kizashi.xcodeproj`, pick your team under *Signing & Capabilities*, select the plugged-in iPhone, then press ▶ (Run).

With a free Apple account, the app stops opening after 7 days. Press Run again in Xcode to fix it.

Every step in detail is in [docs/TESTING.md](docs/TESTING.md).

The `export/` folder is ignored by git, so exports never end up in commits.

## Project layout

```
project.godot        Project settings (portrait 1080×1920, Mobile renderer)
main.tscn            Main scene: the battle screen
src/combat/          Game rules with no display: grid, units, turns, enemies
src/spells/          What a spell is (SpellData)
src/battle/          Display and input: board, tiles, characters, cards, screens
data/spells/         Spells you can win as rewards, one .tres file each
data/starters/       Starting spells
data/ultimates/      The ultimate spell
data/enemies/        Enemy types (EnemyData)
tests/               Combat logic tests
docs/                Documentation (testing on Mac and iPhone)
export_presets.cfg   iOS export preset
```

**Principles to keep**
- **Combat state is separate from display.** `CombatState` (in `src/combat/`) knows nothing about nodes. It returns events that `src/battle/battle.gd` plays back on screen. This keeps the rules testable without running the game.
- **Spells and enemies are data.** To add one, create a `.tres` file in `data/` without touching code. You can edit it in Godot's inspector.
- **Enemy intent is never hidden or random:** every attack is shown on the grid before it lands.
