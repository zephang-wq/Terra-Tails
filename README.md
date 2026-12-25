# Terra Tails

An original creature-collecting RPG (Pokémon-like) built in **Godot 4.8**.
Terra Tails takes FireRed's *structure* — a 17-type chart, a physical/special
move split, a full trainer ladder — and populates it with an entirely
original world and roster.

**Target shape:** 151 original creatures, 17×17 type chart, a 40-move pool,
5 status conditions, 8 gyms + badges, Elite Four, Champion, a rival (Corin)
and a villain team (The Undertow, boss The Tidewright). Windows + Android.

**Current state (vertical slice):** the 8-species slice of the coastal
region — Portmery town and Seawall Route — with the full battle ruleset,
catching, XP/evolution, a shop, and a save system that migrates old saves.
The roster scales to 151 in M-3.

## Layout

```
autoload/     GameData, GameState, SaveManager, Encounters, Audio (in that order)
data/         types.json (17x17 FireRed chart), moves.json (40 moves),
              species.json (8 species so far), items.json (3 balls + 2 healing),
              zones/      portmery.json, seawall_route.json (tile maps + encounters)
scenes/       boot scene, world, battle and UI scenes
scripts/battle/  pure logic: stats.gd, type_chart.gd, damage.gd, catch.gd, xp.gd
                 plus battle_layer.gd (the battle UI/state machine)
scripts/ui/   dialogue_box.gd, shop.gd
scripts/world/ player.gd, npc.gd, zone.gd
tests/        GUT suites (type chart, stats, damage, catch, xp, evolution,
              items, shop, data integrity, save migration, battle script load)
tools/        test runners, placeholder-sprite / tile / zone generators
assets/       sprites (placeholder PNGs under assets/sprites/creatures/)
addons/gut    GUT v9.6.1 (bundled, self-contained)
docs/STYLE.md style guide; ROADMAP.md milestone plan
```

## Battle rules

- **PP** on every move; the battle layer spends PP centrally for whichever
  side acts. Max PP always comes from `data/moves.json`.
- **Physical / special** split per move; damage per the standard formula
  (level, power, attack/defense, STAB, type multiplier, random), with a
  6.25% critical-hit roll (×1.5).
- **Accuracy** per move, rolled each use.
- **5 status conditions:** poison, burn (1/8 max HP per turn, halves
  physical attack), sleep (1–3 turns), freeze (20% thaw per turn),
  paralyze (25% stuck per turn, speed halved). Status only applies if the
  target is healthy.
- **Stat stages** (guard up / attack down) live on the creature dict as
  `atk_buff` / `def_buff` (±2 max), apply as 1.3× per stage, and reset when
  a creature switches out or the battle ends.

## The world (locked)

- Professor **Marlowe** (starter handout), rival **Corin**, villain group
  **The Undertow** led by **The Tidewright**.
- Slice zones: Portmery → Seawall Route → Crestgate Quarry → Brinemouth
  Docks → Gridhall → Saltgrass Marsh → Saltgrass Hollow.
- Gyms: **Garrick (Rock)**, **Nessa (Water)**, **Maren (Electric)**,
  **Widow Vell (Ghost)** in the slice; 8 gyms + Elite Four + Champion overall.

## Opening in Godot 4.8

Open the project folder in the Godot 4.8 Project Manager (or
`godot --path <this-folder>`). The boot scene shows the loaded
species/move/type counts and "OK".

## Running the tests

Windows (from anywhere):

```powershell
powershell -ExecutionPolicy Bypass -File .\tools\run_tests.ps1 -Godot "C:\path\to\Godot_v4.8-stable_win64_console.exe"
```

Linux / CI:

```bash
tools/run_tests.sh /path/to/godot
```

Both build the `.godot/` class cache first (a fresh checkout has none, and
headless Godot would otherwise exit 0 running nothing), then invoke GUT
headless over `res://tests` and exit non-zero on any failure. GitHub
Actions runs the same suite on push.

## Regenerating assets (headless)

```bash
godot --headless --path <this-folder> --script tools/gen_placeholders.gd  # creature sprites
godot --headless --path <this-folder> --script tools/gen_tiles.gd         # tile set
godot --headless --path <this-folder> --script tools/gen_zones.gd         # zone tile maps
```

`gen_placeholders.gd` writes one deterministic 64x64 PNG per species
(rounded body in the species color, 2px darker outline, white eyes,
transparent background) to `assets/sprites/creatures/`.

## Milestones

- **M-1 Foundations** — data layer, battle math, save migration (this state)
- **M-2 Vertical slice** — the 4-gym slice end to end (zones, gyms, rival,
  villain intro, saving)
- **M-3 Scale-out** — 151 species, 8 gyms, Elite Four, Champion
- **M-final Ship** — polish + Android export
