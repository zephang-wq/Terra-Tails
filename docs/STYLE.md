# Terra Tails — Art & Style Guide

This is the single source of truth for all pixel art in the project. Every
sprite, tile, and UI element must follow these rules. When generating art
(AI or hand-drawn), the output must be post-processed to conform to this
document before it is allowed into `assets/`.

The project targets a **modern coastal/industrial** setting (the Crestport
region: city, seawall, marsh, foundry, quarry, stadium). All art reads as
"clean, slightly stylized modern" — not retro-8-bit, not watercolor.

---

## 1. Grid & scale

- **Base tile:** 16×16 px. All overworld tiles are 16×16.
- **Rendering zoom:** 3× (a 16×16 tile occupies 48×48 screen pixels) at the
  1280×720 design resolution. Integer zoom keeps 16px tiles crisp under
  nearest-neighbour scaling.
- **Battle sprites:** 64×64 px (a 4×4 grid of base tiles), drawn to sit on a
  flat ground line in the lower third of the frame.
- **Overworld characters (player + NPCs):** 16×32 px (one tile wide, two
  tiles tall), drawn upright and bottom-anchored on the tile they stand on.
  Each sheet is a 4×2 grid of 8 facing frames (one pose per direction).
- **Alignment rule:** anything that must line up (tile edges, character
  feet, battle ground line) snaps to a **multiple of 16 px** in the source
  asset. Internal detail may use any pixel.
- **Safe margin:** battle sprites keep at least 4 px of transparent margin
  around the artwork so attack animations don't clip.
- **2.5D layering (z-index):** the overworld is layered FireRed-style.
  `z_index` is per-CanvasItem in Godot 4 and set explicitly on each node
  (lowest drawn first):
  - `0` — ground tiles + portal markers
  - `1` — background props (tall trees, houses, fences), drawn *behind* the
    character so their canopy/roof overlaps the tile row above
  - `5` — the player and NPCs, reading on top of background props
  - `10` — an optional foreground layer (e.g. tall grass) that overdraws the
    character
- **Props:** overworld objects are Sprite2D children (not TileMapLayer cells),
  bottom-anchored on the base tile they sit on, sized to their source sprite.
  Each prop also marks its base-row tile(s) solid via `solid_pos`, so the
  character collides with the footprint instead of walking through it; a
  prop's `"solid_w"` (clamped to `[1, width]`) sets how many base-row tiles
  are blocked.

## 2. Palette

A fixed **24-color palette**. No other colors may appear in shipped art.
Generated art is quantized to this palette (nearest-color, ordered dither
only where a gradient would be jarring).

### Neutrals (6)
| Name      | Hex       | Use                                  |
|-----------|-----------|--------------------------------------|
| ink       | `#14161F` | Outlines, text, deepest shadow       |
| slate     | `#2A2D3E` | Deep shadow, night sky, hair         |
| concrete  | `#6B7280` | Mid gray, roads, machinery           |
| mist      | `#9AA3B2` | Light gray, fog, clouds              |
| chalk     | `#D7DDE6` | Walls, foam, highlights              |
| snow      | `#F2F4F8` | Specular highlights, UI white        |

### Water (4)
| Name    | Hex       | Use                                  |
|---------|-----------|--------------------------------------|
| abyss   | `#123A5C` | Deep sea, depth                      |
| tide    | `#2A6F97` | Main sea color, water creatures      |
| lagoon  | `#53A3B8` | Shallow water, tidepools             |
| foam    | `#BFE3E0` | Waves, spray, water highlights       |

### Sand & earth (3)
| Name    | Hex       | Use                                  |
|---------|-----------|--------------------------------------|
| dune    | `#C9A86A` | Sand shadow, dirt, rock              |
| sand    | `#E3C98F` | Beach, ground                        |
| shell   | `#F0DDB0` | Sand highlight, light stone          |

### Greens (4)
| Name    | Hex       | Use                                  |
|---------|-----------|--------------------------------------|
| pine    | `#2F5D3A` | Deep foliage, shadow grass           |
| moss    | `#4A7C48` | Main grass, leaves                   |
| meadow  | `#7FAE60` | Fresh grass, plant highlights        |
| sprout  | `#A8C97E` | New growth, tall-grass tips          |

### Metal & rust (3)
| Name    | Hex       | Use                                  |
|---------|-----------|--------------------------------------|
| steel   | `#3D4451` | Dark metal, structural shadow        |
| iron    | `#5C6675` | Main metal, pipes, beams             |
| alloy   | `#8B95A5` | Bright metal, highlights             |

### Accents (4)
| Name   | Hex       | Use                                  |
|--------|-----------|--------------------------------------|
| rust   | `#A4552F` | Rust, terracotta, warm shadow        |
| fire   | `#E2574C` | Fire type, warm accents, UI red      |
| spark  | `#F2C14E` | Electric type, gold, UI highlight    |
| ghost  | `#7A6C9E` | Ghost type, dusk accents             |

### Type → palette mapping (8 core types)
| Type      | Palette color |
|-----------|---------------|
| normal    | mist          |
| fire      | fire          |
| water     | tide          |
| grass     | moss          |
| electric  | spark         |
| steel     | alloy         |
| rock      | dune          |
| ghost     | ghost         |

## 3. Lighting

- **Fixed light source: top-left.** Every shape shades with light from the
  upper-left: highlight edge on top and left, shadow edge on bottom and
  right.
- **Three-value shading** per surface: base / shadow (one step darker in the
  palette) / highlight (one step lighter). Do not invent intermediate
  colors outside the palette.
- No rim light, no bloom, no gradients outside of 2–3 px dither steps.

## 4. Outlines

- Every character, creature, and foreground object uses a **2-pixel outline**
  in `ink` (`#14161F`).
- 1-pixel outlines are allowed only for very small details (eyes, claws).
- Background tiles (water, sand, grass) have **no outline** — they read as
  flat color with dither texture.
- Outlines close fully around the shape; no open or broken outline strokes.

## 5. Creature design language

- Silhouette first: each species must be recognizable at 16×16 by shape
  alone (ear tufts, tail, carapace, etc.).
- Faces minimal: two 4×4 or 2×2 eye blocks (white with 1-px ink pupil) is
  the default — see the M0 placeholder generator, which is the minimum bar.
- One "identity part" per creature: the thing that defines it (anvil
  shoulder, ember tail, brine shell).
- Evolution stages keep the silhouette family and change scale/proportion,
  not species concept.

## 6. Animation

- **Overworld:** 8 facing frames per character (a 4×2 grid), 16×32 each. The
  "walk" is position movement (4 tiles/s, 8 tiles/s while SHIFT is held); the
  facing frame swaps to match the last direction moved.
- **Battle:** idle ×2, attack ×2, hurt ×1, faint ×1 — 64×64 frames; battle
  animations run on their own per-action timing.
- Water, sand and tall grass: 2-frame loop (tile animation).
- **Tile-animation cadence:** each frame holds for `ANIM_TICKS_PER_FRAME`
  ticks (currently **40**) on the 60 Hz clock (`ANIM_FPS`) — ~0.67 s per
  frame, so a full 2-frame wave takes ~1.3 s. This is a gentle sway, not the
  old fast flicker.
- **Ripple:** tiles no longer flip in unison. Each tile's loop is
  phase-shifted by `((tx + ty) * ANIM_RIPPLE_STEP)` ticks (currently **4**
  per diagonal tile), so a 10-tile-wide diagonal band of the second frame
  sweeps across the zone at 15 tiles/s (FireRed-style shimmer). Pure integer
  math — no RNG, no shaders — so it is deterministic and mobile-cheap.
  `ANIM_TICKS_PER_FRAME` sets the wave speed, `ANIM_RIPPLE_STEP` the sweep
  width; the portal pulse runs on a separate timer and is unaffected.

## 7. UI language (Black-style)

- Flat, dark, low-contrast panels; no bevels or drop shadows.
- Panels: `ink`/`slate` fill, 2-px `mist` border, right-angle or 2-px
  rounded corners (never more).
- Text: `snow` on dark, `ink` on light; one accent color per screen from the
  type mapping above.
- Bottom-anchored dialogue/action panels; buttons are flat rectangles with
  a 2-px border that brightens one palette step on hover/select.
- Touch targets ≥ 44×44 screen px for the Android build (a comfortable finger
  target, independent of the 3× render zoom).

## 8. Pipeline

1. Generate the raw frame (AI or hand-drawn) at 2× the target size, or at
   target size.
2. Post-process (`tools/sprite_post.py`, planned M3): downscale to grid,
   palette-quantize to the 24 colors above, ordered-dither, re-outline.
3. Verify: palette audit (no off-palette pixels), grid alignment check,
   outline closure.
4. Ship to `assets/` under the standard layout:
   `assets/sprites/creatures/`, `assets/sprites/player/`, `assets/tiles/`,
   `assets/ui/`.

The M0 placeholder generator (`tools/gen_placeholders.gd`) is the reference
implementation of rules 1, 3, and 4 for creatures: 64×64, species base color
+ 2-px `ink`-style dark outline, transparent background, 4-px eye blocks.
