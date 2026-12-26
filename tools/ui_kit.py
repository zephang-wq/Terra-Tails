#!/usr/bin/env python3
"""Terra Tails W8 UI kit generator (docs/STYLE.md section 8; plan W8).

Code-generates the ENTIRE UI kit from scratch so every opaque pixel is, by
construction, an exact member of the fixed 24-color palette (0 violations).
No raw AI images, no post-processing, no anti-aliasing -- only integer
primitives (rectangle / ellipse / polygon / line). A 1px ink edge is added
to each icon for crisp retro separation on the slate panels.

Outputs (all committed):
    assets/ui/panel.png        64x64 nine-slice panel (slate fill, 2px mist border)
    assets/ui/cursor.png       16x16 selection arrow (snow on ink)
    assets/ui/icons/<name>.png 26 icons, each 16x16, transparent background

Icon set (26):
    balls : drift_ball  crest_ball  storm_ball
    heals : silt_balm   shore_balm
    types : normal fire water grass electric steel rock ghost ice
            fighting poison ground flying psychic bug dark dragon
    misc  : coin  hp_cap  level_badge  gym_badge

A non-shipping preview sheet is also written to the system temp dir so the
kit can be eyeballed before it is applied to the game screens.

The palette is imported from sprite_post.PALETTE (single source of truth).
Every named color drawn here is validated to be an exact palette member at
import time; a mismatch aborts before any asset is written.

Run:
    python tools/ui_kit.py
"""
from __future__ import annotations

import math
import os
import sys
import tempfile

from PIL import Image, ImageDraw

# --- palette (single source of truth) -------------------------------------
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sprite_post  # noqa: E402

# name -> expected RGB. Each value MUST exist in sprite_post.PALETTE exactly;
# the check below aborts otherwise, so this file can never drift from the
# canonical palette.
NAMES: dict[str, tuple[int, int, int]] = {
    "ink": (0x14, 0x16, 0x1F), "slate": (0x2A, 0x2D, 0x3E),
    "concrete": (0x6B, 0x72, 0x80), "mist": (0x9A, 0xA3, 0xB2),
    "chalk": (0xD7, 0xDD, 0xE6), "snow": (0xF2, 0xF4, 0xF8),
    "abyss": (0x12, 0x3A, 0x5C), "tide": (0x2A, 0x6F, 0x97),
    "lagoon": (0x53, 0xA3, 0xB8), "foam": (0xBF, 0xE3, 0xE0),
    "dune": (0xC9, 0xA8, 0x6A), "sand": (0xE3, 0xC9, 0x8F),
    "shell": (0xF0, 0xDD, 0xB0), "pine": (0x2F, 0x5D, 0x3A),
    "moss": (0x4A, 0x7C, 0x48), "meadow": (0x7F, 0xAE, 0x60),
    "sprout": (0xA8, 0xC9, 0x7E), "steel": (0x3D, 0x44, 0x51),
    "iron": (0x5C, 0x66, 0x75), "alloy": (0x8B, 0x95, 0xA5),
    "rust": (0xA4, 0x55, 0x2F), "fire": (0xE2, 0x57, 0x4C),
    "spark": (0xF2, 0xC1, 0x4E), "ghost": (0x7A, 0x6C, 0x9E),
}
for _n, _rgb in NAMES.items():
    if _rgb not in sprite_post.PALETTE:
        raise SystemExit(f"palette drift: {_n} {_rgb} not in sprite_post.PALETTE")


def C(name: str) -> tuple[int, int, int, int]:
    """Named palette color as opaque RGBA."""
    r, g, b = NAMES[name]
    return (r, g, b, 255)


INK = C("ink")
S = 16  # icon canvas size (multiple of 8, per the ui art gate)


# --- small drawing helpers -------------------------------------------------
def canvas() -> Image.Image:
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def poly(d: ImageDraw.ImageDraw, pts, name: str) -> None:
    d.polygon(pts, fill=C(name))


def hexpts(cx: float, cy: float, r: float) -> list[tuple[int, int]]:
    return [
        (round(cx + r * math.cos(math.radians(60 * i - 90))),
         round(cy + r * math.sin(math.radians(60 * i - 90))))
        for i in range(6)
    ]


def erase_circle(img: Image.Image, cx: float, cy: float, r: float) -> None:
    p = img.load()
    r2 = r * r
    for y in range(img.height):
        for x in range(img.width):
            if (x - cx) ** 2 + (y - cy) ** 2 <= r2:
                p[x, y] = (0, 0, 0, 0)


def clip_circle(img: Image.Image, cx: float, cy: float, r: float) -> None:
    """Make every pixel OUTSIDE the circle transparent (trim corner overhangs)."""
    p = img.load()
    r2 = r * r
    for y in range(img.height):
        for x in range(img.width):
            if p[x, y][3] >= 128 and (x - cx) ** 2 + (y - cy) ** 2 > r2:
                p[x, y] = (0, 0, 0, 0)


def ink_edge(img: Image.Image) -> Image.Image:
    """1px ink edge: any opaque pixel touching transparency (or the canvas) -> ink."""
    img = img.convert("RGBA")
    w, h = img.size
    p = img.load()
    mark = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if p[x, y][3] < 128:
                continue
            edge = False
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dx == 0 and dy == 0:
                        continue
                    nx, ny = x + dx, y + dy
                    if nx < 0 or ny < 0 or nx >= w or ny >= h or p[nx, ny][3] < 128:
                        edge = True
                        break
                if edge:
                    break
            if edge:
                mark[y][x] = True
    for y in range(h):
        for x in range(w):
            if mark[y][x]:
                p[x, y] = INK
    return img


# --- the 26 icons ----------------------------------------------------------
# Each function draws on a fresh 16x16 canvas. Colors are palette names.

def i_normal(img):
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 12, 12], fill=C("mist"))
    d.ellipse([5, 5, 7, 7], fill=C("chalk"))


def i_fire(img):
    d = ImageDraw.Draw(img)
    poly(d, [(8, 2), (11, 6), (10, 9), (12, 11), (8, 13), (4, 11), (6, 9), (5, 6)], "fire")
    poly(d, [(8, 7), (10, 10), (8, 12), (6, 10)], "spark")


def i_water(img):
    d = ImageDraw.Draw(img)
    d.ellipse([4, 6, 12, 14], fill=C("tide"))
    poly(d, [(8, 2), (5, 9), (11, 9)], "tide")
    d.ellipse([5, 8, 7, 10], fill=C("foam"))


def i_grass(img):
    d = ImageDraw.Draw(img)
    poly(d, [(8, 2), (12, 8), (8, 13), (4, 8)], "moss")
    d.line([(8, 3), (8, 12)], fill=C("sprout"), width=1)
    d.line([(8, 6), (6, 8)], fill=C("sprout"), width=1)
    d.line([(8, 6), (10, 8)], fill=C("sprout"), width=1)


def i_electric(img):
    d = ImageDraw.Draw(img)
    poly(d, [(10, 2), (5, 8), (8, 8), (7, 14), (12, 7), (9, 7), (11, 2)], "spark")
    d.ellipse([6, 10, 8, 12], fill=C("shell"))


def i_steel(img):
    d = ImageDraw.Draw(img)
    poly(d, hexpts(8, 8, 6), "alloy")
    d.ellipse([5, 5, 11, 11], fill=C("steel"))


def i_rock(img):
    d = ImageDraw.Draw(img)
    poly(d, [(1, 13), (7, 4), (13, 13)], "dune")
    poly(d, [(9, 13), (12, 9), (14, 13)], "dune")
    poly(d, [(7, 4), (5, 7), (9, 7)], "chalk")


def i_ghost(img):
    d = ImageDraw.Draw(img)
    d.ellipse([3, 2, 13, 13], fill=C("ghost"))
    erase_circle(img, 8, 16, 6)          # flatten the bottom into a dome
    d.ellipse([5, 6, 7, 9], fill=C("ink"))
    d.ellipse([9, 6, 11, 9], fill=C("ink"))


def i_ice(img):
    d = ImageDraw.Draw(img)
    for i in range(3):
        a = math.radians(60 * i)
        x1, y1 = round(8 - 5 * math.cos(a)), round(8 - 5 * math.sin(a))
        x2, y2 = round(8 + 5 * math.cos(a)), round(8 + 5 * math.sin(a))
        d.line([(x1, y1), (x2, y2)], fill=C("lagoon"), width=1)
    d.ellipse([6, 6, 9, 9], fill=C("foam"))


def i_fighting(img):
    d = ImageDraw.Draw(img)
    d.rectangle([3, 6, 12, 10], fill=C("rust"))
    poly(d, [(12, 5), (14, 8), (12, 11)], "rust")
    d.line([(6, 6), (6, 10)], fill=C("ink"), width=1)
    d.line([(9, 6), (9, 10)], fill=C("ink"), width=1)


def i_poison(img):
    d = ImageDraw.Draw(img)
    d.ellipse([4, 3, 12, 11], fill=C("meadow"))
    d.rectangle([6, 10, 10, 13], fill=C("meadow"))
    d.ellipse([5, 6, 7, 9], fill=C("ink"))
    d.ellipse([9, 6, 11, 9], fill=C("ink"))
    d.line([(7, 11), (7, 13)], fill=C("ink"), width=1)
    d.line([(9, 11), (9, 13)], fill=C("ink"), width=1)


def i_ground(img):
    d = ImageDraw.Draw(img)
    d.ellipse([2, 4, 14, 16], fill=C("sand"))
    d.rectangle([2, 12, 14, 14], fill=C("dune"))
    d.ellipse([4, 7, 6, 9], fill=C("dune"))
    d.ellipse([10, 7, 12, 9], fill=C("dune"))


def i_flying(img):
    d = ImageDraw.Draw(img)
    poly(d, [(2, 11), (8, 3), (14, 7), (8, 13)], "chalk")
    d.line([(8, 5), (10, 8)], fill=C("mist"), width=1)
    d.line([(8, 7), (11, 9)], fill=C("mist"), width=1)


def i_psychic(img):
    d = ImageDraw.Draw(img)
    poly(d, [(8, 2), (10, 6), (14, 8), (10, 10), (8, 14), (6, 10), (2, 8), (6, 6)], "ghost")
    d.ellipse([7, 7, 9, 9], fill=C("spark"))


def i_bug(img):
    d = ImageDraw.Draw(img)
    d.ellipse([5, 4, 11, 12], fill=C("pine"))
    d.ellipse([6, 3, 10, 7], fill=C("pine"))
    for y0, y1 in ((6, 4), (9, 9), (11, 13)):
        d.line([(5, y0), (2, y1)], fill=C("pine"), width=1)
        d.line([(11, y0), (14, y1)], fill=C("pine"), width=1)
    d.ellipse([6, 4, 7, 5], fill=C("ink"))
    d.ellipse([9, 4, 10, 5], fill=C("ink"))


def i_dark(img):
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 13, 13], fill=C("slate"))
    erase_circle(img, 11, 6, 4.5)        # crescent (moon)


def i_dragon(img):
    d = ImageDraw.Draw(img)
    poly(d, [(2, 8), (8, 5), (12, 5), (13, 9), (9, 12), (4, 11)], "fire")
    poly(d, [(10, 5), (11, 2), (12, 5)], "fire")
    d.ellipse([9, 6, 11, 8], fill=C("spark"))
    d.line([(3, 9), (2, 10)], fill=C("ink"), width=1)


def i_drift_ball(img):
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 13, 13], fill=C("tide"))
    d.rectangle([3, 8, 13, 16], fill=C("snow"))
    clip_circle(img, 8, 8, 5)
    d.rectangle([3, 7, 13, 9], fill=C("ink"))
    clip_circle(img, 8, 8, 5)
    d.ellipse([6, 6, 10, 10], fill=C("ink"))
    d.ellipse([7, 7, 9, 9], fill=C("spark"))


def i_crest_ball(img):
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 13, 13], fill=C("rust"))
    d.rectangle([3, 8, 13, 16], fill=C("snow"))
    clip_circle(img, 8, 8, 5)
    d.rectangle([3, 7, 13, 9], fill=C("ink"))
    clip_circle(img, 8, 8, 5)
    d.ellipse([6, 6, 10, 10], fill=C("ink"))
    d.ellipse([7, 7, 9, 9], fill=C("tide"))


def i_storm_ball(img):
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 13, 13], fill=C("spark"))
    d.rectangle([3, 8, 13, 16], fill=C("abyss"))
    clip_circle(img, 8, 8, 5)
    d.rectangle([3, 7, 13, 9], fill=C("ink"))
    clip_circle(img, 8, 8, 5)
    d.ellipse([6, 6, 10, 10], fill=C("ink"))
    d.ellipse([7, 7, 9, 9], fill=C("fire"))


def i_silt_balm(img):
    d = ImageDraw.Draw(img)
    d.rectangle([6, 2, 10, 4], fill=C("dune"))
    d.rectangle([7, 4, 9, 6], fill=C("moss"))
    d.rectangle([4, 6, 12, 14], fill=C("moss"))
    d.rectangle([5, 7, 6, 13], fill=C("sprout"))


def i_shore_balm(img):
    d = ImageDraw.Draw(img)
    d.rectangle([6, 2, 10, 4], fill=C("spark"))
    d.rectangle([7, 4, 9, 6], fill=C("lagoon"))
    d.rectangle([4, 6, 12, 14], fill=C("lagoon"))
    d.rectangle([5, 7, 6, 13], fill=C("foam"))


def i_coin(img):
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 13, 13], fill=C("spark"))
    d.ellipse([5, 5, 11, 11], fill=C("dune"))
    d.ellipse([6, 6, 10, 10], fill=C("spark"))
    d.ellipse([5, 4, 7, 6], fill=C("shell"))


def i_hp_cap(img):
    d = ImageDraw.Draw(img)
    d.ellipse([3, 4, 8, 9], fill=C("fire"))
    d.ellipse([8, 4, 13, 9], fill=C("fire"))
    poly(d, [(3, 6), (13, 6), (8, 14)], "fire")
    d.ellipse([5, 5, 7, 7], fill=C("spark"))


def i_level_badge(img):
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 13, 13], fill=C("iron"))
    d.ellipse([5, 5, 11, 11], fill=C("steel"))
    poly(d, [(8, 4), (11, 8), (5, 8)], "snow")
    d.rectangle([7, 8, 9, 12], fill=C("snow"))


def i_gym_badge(img):
    d = ImageDraw.Draw(img)
    poly(d, hexpts(8, 8, 6), "spark")
    poly(d, hexpts(8, 8, 3), "fire")
    d.ellipse([6, 5, 8, 7], fill=C("shell"))


ICONS: dict[str, callable] = {
    "drift_ball": i_drift_ball, "crest_ball": i_crest_ball, "storm_ball": i_storm_ball,
    "silt_balm": i_silt_balm, "shore_balm": i_shore_balm,
    "normal": i_normal, "fire": i_fire, "water": i_water, "grass": i_grass,
    "electric": i_electric, "steel": i_steel, "rock": i_rock, "ghost": i_ghost,
    "ice": i_ice, "fighting": i_fighting, "poison": i_poison, "ground": i_ground,
    "flying": i_flying, "psychic": i_psychic, "bug": i_bug, "dark": i_dark,
    "dragon": i_dragon,
    "coin": i_coin, "hp_cap": i_hp_cap, "level_badge": i_level_badge,
    "gym_badge": i_gym_badge,
}


# --- panel + cursor --------------------------------------------------------
def make_panel() -> Image.Image:
    """64x64 nine-slice: 2px mist border, 1px ink inner line, slate fill."""
    p = Image.new("RGBA", (64, 64), C("slate"))
    d = ImageDraw.Draw(p)
    d.rectangle([0, 0, 63, 63], outline=C("mist"), width=2)
    d.rectangle([2, 2, 61, 61], outline=INK, width=1)
    return p


def make_cursor() -> Image.Image:
    """16x16 right-arrow selection cursor: snow body, 1px ink edge."""
    img = canvas()
    d = ImageDraw.Draw(img)
    poly(d, [(4, 3), (12, 8), (4, 13)], "snow")
    return ink_edge(img)


# --- output ----------------------------------------------------------------
def main() -> None:
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ui = os.path.join(root, "assets", "ui")
    icons = os.path.join(ui, "icons")
    os.makedirs(icons, exist_ok=True)

    expected = 26
    if len(ICONS) != expected:
        raise SystemExit(f"icon count {len(ICONS)} != {expected}; list is canonical")

    made = 0

    panel = make_panel()
    panel.save(os.path.join(ui, "panel.png"), "PNG")
    made += 1

    cursor = make_cursor()
    cursor.save(os.path.join(ui, "cursor.png"), "PNG")
    made += 1

    for name, fn in ICONS.items():
        img = canvas()
        fn(img)
        img = ink_edge(img)
        out = os.path.join(icons, f"{name}.png")
        img.save(out, "PNG")
        made += 1

    # --- preview sheet (temp dir, NOT committed, so the art gate ignores it)
    preview_path = make_preview(icons)

    print(f"W8 UI kit generated: {made} assets")
    print(f"  panel   assets/ui/panel.png   {panel.size[0]}x{panel.size[1]}")
    print(f"  cursor  assets/ui/cursor.png  {cursor.size[0]}x{cursor.size[1]}")
    print(f"  icons   assets/ui/icons/      {len(ICONS)} files @16x16")
    print(f"  preview {preview_path}")


def make_preview(icons_dir: str) -> str:
    """Lay out all icons on a slate sheet with name labels (eyeball only)."""
    names = list(ICONS.keys())
    cols = 7
    rows = (len(names) + cols - 1) // cols
    cw, ch = 44, 54
    pad = 12
    W = pad * 2 + cols * cw
    H = pad * 2 + rows * ch
    sheet = Image.new("RGBA", (W, H), C("slate"))
    d = ImageDraw.Draw(sheet)
    try:
        from PIL import ImageFont
        font = ImageFont.load_default()
    except Exception:
        font = None
    for idx, name in enumerate(names):
        col, row = idx % cols, idx // cols
        x = pad + col * cw
        y = pad + row * ch
        icon = Image.open(os.path.join(icons_dir, f"{name}.png"))
        sheet.alpha_composite(icon, (x + (cw - S) // 2, y + 4))
        if font is not None:
            tw = d.textlength(name, font=font)
            d.text((x + (cw - tw) / 2, y + 24), name, fill=C("snow"), font=font)
        else:
            d.text((x + 4, y + 26), name, fill=C("snow"))
    out = os.path.join(tempfile.gettempdir(), "opencode", "ui_kit_preview.png")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    sheet.save(out, "PNG")
    return out


if __name__ == "__main__":
    main()
