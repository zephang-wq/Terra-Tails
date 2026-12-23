# Terra Tails

A small original creature-collecting RPG (Pokémon-like) built in **Godot 4.8**.
You roam a coastal world of seawall and saltgrass marsh, catching and leveling
eight species of tail-creatures, and battling them type-advantage by
type-advantage: fire pups, brine crustaceans, marsh wisps, static rodents and
one slow golem made of scrap and boulders.

## Layout

```
autoload/     GameData, GameState, SaveManager, Encounters, Audio (in that order)
data/         types.json (8x8 chart), moves.json (10 moves), species.json (8 species)
scenes/main/  M0 boot scene (shows data counts + OK)
scripts/battle/  pure logic: stats.gd, type_chart.gd, damage.gd, catch.gd, xp.gd
tests/        GUT suites (type chart, stats, damage, catch, xp, data integrity)
tools/        test runners + placeholder sprite generator
assets/       sprites (placeholder PNGs under assets/sprites/creatures/)
addons/gut    GUT v9.6.1 (bundled, self-contained)
```

## Opening in Godot 4.8

Open the project folder in the Godot 4.8 Project Manager (or
`godot --path <this-folder>`). The boot scene shows "Terra Tails — M0",
the loaded species/move/type counts, and "OK".

## Running the tests

Windows (from anywhere):

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\run_tests.ps1 -Godot "C:\path\to\Godot_v4.8-stable_win64_console.exe"
```

Linux / CI:

```bash
tools/run_tests.sh /path/to/godot
```

Both invoke GUT headless over `res://tests` and exit non-zero on any failure.

## Regenerating placeholder sprites

```bash
godot --headless --path <this-folder> --script tools/gen_placeholders.gd
```

Writes one deterministic 64x64 PNG per species (rounded body in the species
color, 2px darker outline, white eyes, transparent background) to
`assets/sprites/creatures/`.
