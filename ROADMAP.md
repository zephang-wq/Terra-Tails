# Terra Tails — Roadmap of Record

> A FireRed-structure creature-collector, **151 original creatures** in the region of **Crestport**,
> built on Godot 4.8-stable, 2D pixel art, targeting Windows + Android.
>
> Status: **PLAN (locked).** Last updated: 2026-12-25.
> Mandate: 100% original creatures. `pocketbeasts` and any prior "carryover" art/data stay untouched.

---

## 1. Locked scope

| Axis | Decision |
|---|---|
| Roster | **151 original creatures** (Crestport dex), FireRed's *structure* |
| Type chart | **FireRed's canonical 17×17** chart |
| Battle | **PP + physical/special split + status conditions** (poison / burn / sleep / freeze / paralysis) |
| Narrative | **Original villain team + rival + 8 gyms + badges + Elite Four + Champion** |
| Slice depth | **4-gym opening act** (a real "first third of the game") |
| Art | AI pixel art for key species + trainer portraits; procedural placeholders for the long tail |
| Platform | Windows + Android (Mobile renderer, 1280×720, nearest-neighbor). No runtime `Image.load*` file loads. |

Roster total after full build: **151** (8 exist today, carried forward and re-balanceable).

---

## 2. The world (invented — locked 2026-12-24)

| Role | Name | Note |
|---|---|---|
| Region | **Crestport** | Established world; harbor/marsh coast |
| Professor | **Professor Marlowe** | Gives you the starter in Portmery |
| Rival | **Corin** | Portmery native; races you to each gym |
| Villain team | **The Undertow** | Drains creatures' life-force; symbol = a spiral |
| Villain boss | **The Tidewright** | Mysterious leader, revealed across the arc |

### Gyms (all 8 + endgame)

| # | Type | Leader | Zone |
|---|---|---|---|
| 1 | Rock | **Garrick**, quarry foreman | Crestgate Quarry |
| 2 | Water | **Nessa**, harbor master | Brinemouth Docks |
| 3 | Electric | **Maren**, gridwright | Gridhall |
| 4 | Ghost | **Widow Vell**, ruin-keeper | Saltgrass Hollow |
| 5 | Grass | **Bramble**, grove-keeper | Verdmere Grove |
| 6 | Fighting | **Doran**, den-challenger | Brawlgate Den |
| 7 | Psychic | **Oria**, spire-reader | Lucid Spire |
| 8 | Dragon | **Veyra**, peak-warden | Wyrmkeep Peak |
| — | (boss) | **The Tidewright** (brineshield ace) | Tidewright Sanctum |
| — | (four) | **Orrin / Sable / Piper / Yara** | Champion Hall |
| — | (champ) | **Valerius** (drakewing ace) | Champion Hall |

### Zones (13)

Portmery (hub) → Seawall Route → Crestgate Quarry → Brinemouth Docks → Gridhall →
Saltgrass Marsh → Saltgrass Hollow (gated) → Verdmere Grove → Brawlgate Den → Lucid Spire →
Wyrmkeep Peak → Tidewright Sanctum → Champion Hall (terminus).

Approx. FireRed's Pallet→Champion span.

---

## 3. Roster shape (151)

Structure mirrors Kanto conventions:
- **3 starter lines** (start → evolve at L16), types fire / water / grass
- **~13 base→evolved pairs**
- **A few 3-stage lines**
- **~25 singles** (no evolution)
- **3–5 legendaries / mythicals** (endgame, M-3)

Stat budget follows Kanto convention: most species **300–380** base total; legendaries **580–680**.

**Slice (M-2) carries ~48 species**: 3 starter lines, ~13 pairs, ~12 singles, 4 gym-boss species.
The other **~103** species land in M-3.

Existing 8 (carry forward, re-balance onto the 17-type chart in M-1):
cinderpup→blazeclaw (fire), tidepinch→brineshield (water), marshwisp→reedstallion (grass),
staticrat (electric), anvil_golem (steel/rock).

---

## 4. Type & battle system

### 4.1 Types
FireRed's canonical **17**: normal, fire, water, electric, grass, ice, fighting, poison,
ground, flying, psychic, bug, rock, ghost, dragon, dark, steel.
→ Full 17×17 effectiveness chart (no invention; well-documented).

### 4.2 Moves
Each move: `name`, `type`, `category` (physical | special | status), `power`, `accuracy`,
`pp`, `priority`, `effect` (status/none).
- **M-1** designs a **~40-move starter pool** (enough for the 4 gym types + starters + early routes).
- **M-3** scales to the full pool (Kanto-sized; a curated subset of the FireRed move set).

### 4.3 Status conditions (M-1)
poison, burn, sleep, freeze, paralysis — apply on hit / status move; turn-based healing, decay,
and effect on damage/accuracy/speed.

### 4.4 Formulas (extend, don't rewrite what works)
- Damage: physical (uses ATK) vs special (uses SPATK); type effectiveness from the 17-chart;
  random + critical multiplier.
- **Stats:** `floor(base*level/50)+5`; HP `floor(base_hp*level/50)+level+10`.
- **XP:** `xp_to_reach(L)=12*L*L` (0 for L≤1); gain `=(enemy_level*base_xp)/5+10`.
- **Catch:** `chance = clamp((1 - hp_fraction) * base_catch * ball_bonus, 0.02, 0.95)`
  (hp_fraction = *remaining* HP fraction; balls 80/200/400).
- **Evolution:** starters `evolve.to` at L16; the evolved creature adopts the **target's `learnset`**
  (the data field is `learnset`, NOT `moves`; the creature dict stores copies under `moves`).

### 4.5 Creature dict (shape to preserve + extend for v4)
```
{ species_id, level, xp, hp, max_hp,
  stats { atk, def, spatk, spd, ... },
  moves: Array[String],
  // v4 adds: pp tracking per move, status condition field }
```

---

## 5. Save format & data

- **v3 → v4** in M-1: add 17-type enum, per-move PP, status-condition field; migrate existing saves.
- Save doc: `{ "version": 4, "state": { party, box, bag, gold, flags, dex_seen, dex_caught, player } }`.
- Economy: win reward `30 + enemy_level×10` gold; starting 5 Drift Ball + 2 Silt Balm + 300 gold;
  balls 80/200/400, heals 60/150.
- Box: party full (6) → box (60 slots). **Box UI lands in M-2.**
- Encounter rule: one roll every 2 steps, 10% chance.

---

## 6. Milestones

Each milestone: build → **GUT green** → headless import scan → smoke run → commit → push → **CI green**.

### M-1 · Foundations *(first buildable, self-contained + testable)*
- Type chart **8 → 17** (FireRed canonical); re-balance the 8 existing species onto it.
- **Move system** fields + **~40-move starter pool** (physical/special/status).
- **Status conditions**: poison, burn, sleep, freeze, paralysis (apply + per-turn decay/heal).
- **Damage formula** rewrite (phys vs spec, crit, 17-chart effectiveness).
- **Save v4** + **v3→v4 migration** (existing saves must load).
- `game_data.gd` validation + **GUT suite** (target: green; CI green).
- **Step 0 (first commit):** sync this ROADMAP into `terra-tails/ROADMAP.md`; update
  `README.md` from "8 species" to the 151-species reality.

### M-2 · Vertical slice (4-gym opening act)
- 7 zones above; **4 gyms + badges**; Corin races (2+); The Undertow intro arc (steal/encounter beat).
- **Trainer-battle mode** (multi-creature, no catching) — new system.
- **Box UI + touch/mobile controls + 151-entry Pokédex UI** (introduced on the ~48 slice species).
- AI art for the ~48 slice species + trainer portraits (Marlowe, Corin, 4 leaders, Undertow grunt);
  procedural placeholders for the rest.
- Save v4 in the wild; re-verify baseline (extend beyond 52 tests).

### M-3 · Scale-out
- ✅ ~~Gyms 5–8 + **Elite Four + Champion**~~ — **shipped** (`2a90fbe`, 2026-12-25): gyms 5–8 (Grass/Fighting/Psychic/Dragon), Tidewright boss, Elite Four, Champion Hall.
- ✅ ~~**Full 151 roster**~~ — shipped (`e1fabd5`); move pool **LOCKED at 40**; 6 endgame zones shipped with gyms 5–8.
- Legendaries ✅ shipped (`3bcaf35`); **remaining AI art / sprite pass → deferred to Step 4 (paid)**.
- ✅ ~~Balance pass across the full dex~~ — shipped (`4a3b3b9`).

### M-final · Ship
- Polish + full sprite consistency pass.
- **Android export + APK** (export templates must be installed first — see §8).
- Release checklist.

---

## 7. Technical constraints & conventions

- Godot **4.8-stable**, 2D pixel art, **1280×720 Mobile renderer**, nearest-neighbor.
- **Single scene** `res://scenes/main/Main.tscn` (bare Node + `main.gd`; everything built in code).
- Autoloads: `GameData`, `GameState`, `SaveManager`, `Encounters`, `Audio`.
- Battle math in `scripts/battle/`; JSON data in `data/`.
- **Android-safe:** no runtime `Image.load*` file loads; load via PackedImage / resource.
- **Sprites:** creatures `res://assets/sprites/creatures/<species_id>.png`; NPCs 4×2 grids 16×16.
- **Player input:** currently reads **raw physical keys** (`Input.is_physical_key_pressed`) — M-2 touch
  work needs a small input-abstraction layer; **keep the keyboard path for headless testing**.
- **Testing:** GUT suites; runner `tools/run_tests.ps1 -Godot "<path>"`.
  - Baseline at `7efdb44`: **52/52 tests, 350 asserts** (extend each milestone).
  - Gotcha: headless Godot with no `.godot/` class cache silently exits 0 — **verify the GUT summary line appears**.
- **CI:** GitHub Actions; Godot asset `Godot_v4.8-stable_linux.x86_64.zip`; runner hardening:
  pass→0, fail→1, no-summary→ABORT 3.
- **Git:** user `zepha`/`zepha@local`; origin `https://github.com/zephang-wq/Terra-Tails.git`;
  clean at `7efdb44`. PowerShell 5.1: use `;` not `&&`.
- **Typed-array gotcha:** JSON-derived untyped `Array` → typed `Array[String]` fails; build with `str()`.
- **JSON round-trip returns floats** — `int()`-coerce creature-dict reads.

---

## 8. Known blockers / risks

- **Android export templates NOT installed** — a ~1 GB `4.8-stable` pack must be downloaded before any
  APK can build (M-final).
- **Art volume:** ~151 sprites; mitigate via AI-for-key + placeholders (see scope).
- **`player.gd` raw-key input** — touch refactor must preserve the headless-testable keyboard path.
- **CI log text** currently unreadable unauthenticated (metadata/conclusion OK) — optional; needs a
  `actions:read` GitHub token.
- **Scale discipline:** 151 of *original* design is the biggest workstream; de-risk via the 4-gym slice.

---

## 9. Decisions log

| Date | Decision |
|---|---|
| 2026-12-24 | Scope re-anchored from "8-species demo" to a **full 151-species FireRed-structure game** |
| 2026-12-24 | Roster = **151 ORIGINAL** creatures (not literal Kanto dex) — IP-safe |
| 2026-12-24 | Type chart = **FireRed's full 17** (not the current 8) |
| 2026-12-24 | Art = **AI for ~50 key + placeholders** for the rest |
| 2026-12-24 | Order = **vertical slice first**, then scale to 151 |
| 2026-12-24 | Narrative = **FireRed structure** (villain + rival + 8 gyms + Elite Four + Champion) |
| 2026-12-24 | Slice depth = **4 gyms** |
| 2026-12-24 | Battle = **PP + physical/special + status conditions** |
| 2026-12-24 | World names **locked**: Marlowe / Corin / The Undertow / The Tidewright / Garrick / Nessa / Maren / Widow Vell |
| 2026-12-25 | **Step 1 — Legendaries shipped** (`3bcaf35`): 5 originals (blazeclaw / brineshield / boltanvil / drakewing / umbrahowl); wild-banned except drakewing on seawall_route |
| 2026-12-25 | **Step 2 — Balance pass shipped** (`4a3b3b9`): full-dex re-balance; CI 103/103, 2763 asserts |
| 2026-12-25 | **Step 3 lineup locked** (user-approved): Gym 5 Grass L21–23 → Gym 6 Fighting L24–26 → Gym 7 Psychic L27–29 → Gym 8 Dragon L30–32 (non-legendary ace) → Tidewright L34–38 (brineshield ace) → Elite Four L38–42 → Champion Valerius L44–46 (drakewing ace) |
| 2026-12-25 | **Step 3 zones + gates locked**: 6 new 32×24 zones (Verdmere Grove / Brawlgate Den / Lucid Spire / Wyrmkeep Peak / Tidewright Sanctum / Champion Hall); gated badge chain Hollow→Grove→Den→Spire→Peak→Sanctum→Hall; Hall = terminus, back portal only; leaders Bramble / Doran / Oria / Veyra; Tidewright + Elite Four + Champion award no badge (hall battles use optional-badge path) |
| 2026-12-25 | **Step 3 art = placeholders**: reuse existing NPC sprites + tilesets; real AI art deferred to Step 4 (paid) |
| 2026-12-25 | **Step 3 shipped** (`2a90fbe`): 13 zones, 6 new encounter tables (Lv 20+), 9 badge names; CI 103/103, 3646 asserts |

---

## 10. Open items (revisit)

- ~~Slice species list (the concrete ~48)~~ — **closed** (M-2 shipped).
- ~~Gyms 5–8 types + leaders~~ — **closed 2026-12-25** (Step 3, `2a90fbe`).
- ~~Legendary set (3–5)~~ — **closed 2026-12-25** (5 originals, `3bcaf35`).
- ~~Full move pool (M-3) — size + list~~ — **closed**: pool **LOCKED at 40**.
- ~~Rival/team rosters per gym~~ — **closed 2026-12-25** (all 8 leader teams + boss + Elite Four + Champion defined).
- **Step 4 — real AI art** (paid): 151 creature sprites, NPC/trainer portraits, tileset pass; replaces the placeholder sprites/tilesets in the 6 endgame zones.
