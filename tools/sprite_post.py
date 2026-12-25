#!/usr/bin/env python3
"""Terra Tails sprite post-processor (docs/STYLE.md, section 8).

Turns a raw generated image (any size, usually on a solid flat background)
into a shippable sprite:

  1. background removal  flood-fill from the four corners, color-tolerant
  2. crop                to the content bounding box
  3. scale + center      fit to (size - 2*margin), centered with margin
  4. palette quantize    nearest of the fixed 24-color palette
  5. re-outline          opaque pixels adjacent to transparency -> ink

Usage:
    python tools/sprite_post.py INPUT OUTPUT [--size 64] [--margin 4]

INPUT/OUTPUT may be any format Pillow can read/write (png, jpg, ...).
Exits 2 with a warning if content coverage looks wrong (sprite rejected,
fix the raw source instead of shipping it).
"""
from __future__ import annotations

import argparse
import math
import sys
from collections import deque

from PIL import Image

# docs/STYLE.md section 2 - the fixed 24-color palette.
PALETTE: list[tuple[int, int, int]] = [
    (0x14, 0x16, 0x1F),  # ink
    (0x2A, 0x2D, 0x3E),  # slate
    (0x6B, 0x72, 0x80),  # concrete
    (0x9A, 0xA3, 0xB2),  # mist
    (0xD7, 0xDD, 0xE6),  # chalk
    (0xF2, 0xF4, 0xF8),  # snow
    (0x12, 0x3A, 0x5C),  # abyss
    (0x2A, 0x6F, 0x97),  # tide
    (0x53, 0xA3, 0xB8),  # lagoon
    (0xBF, 0xE3, 0xE0),  # foam
    (0xC9, 0xA8, 0x6A),  # dune
    (0xE3, 0xC9, 0x8F),  # sand
    (0xF0, 0xDD, 0xB0),  # shell
    (0x2F, 0x5D, 0x3A),  # pine
    (0x4A, 0x7C, 0x48),  # moss
    (0x7F, 0xAE, 0x60),  # meadow
    (0xA8, 0xC9, 0x7E),  # sprout
    (0x3D, 0x44, 0x51),  # steel
    (0x5C, 0x66, 0x75),  # iron
    (0x8B, 0x95, 0xA5),  # alloy
    (0xA4, 0x55, 0x2F),  # rust
    (0xE2, 0x57, 0x4C),  # fire
    (0xF2, 0xC1, 0x4E),  # spark
    (0x7A, 0x6C, 0x9E),  # ghost
]
INK = PALETTE[0]


def _dist(a: tuple, b: tuple) -> float:
    return math.sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)


def remove_background(img: Image.Image, tol: float) -> Image.Image:
    """Flood-fill background from the four corners (color-tolerant).

    Only pixels CONNECTED to a corner that match the corner reference
    color are removed, so light interior colors (foam, snow, chalk) that
    happen to sit near the background color are preserved.
    """
    img = img.convert("RGBA")
    w, h = img.size
    px = img.load()
    corners = [px[0, 0], px[w - 1, 0], px[0, h - 1], px[w - 1, h - 1]]
    opaque_corners = [c for c in corners if c[3] >= 250]
    if not opaque_corners:
        return img  # source already carries real alpha; nothing to strip
    ref = tuple(
        int(round(sum(c[i] for c in opaque_corners) / len(opaque_corners)))
        for i in range(3)
    )
    visited = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()
    for (x, y) in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)):
        c = px[x, y]
        if c[3] < 250 or _dist(c[:3], ref) <= tol:
            visited[y][x] = True
            q.append((x, y))
    while q:
        x, y = q.popleft()
        c = px[x, y]
        if c[3] >= 250:
            px[x, y] = (c[0], c[1], c[2], 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                nc = px[nx, ny]
                if nc[3] < 250 or _dist(nc[:3], ref) <= tol:
                    visited[ny][nx] = True
                    q.append((nx, ny))
    return img


def crop_content(img: Image.Image) -> Image.Image:
    bbox = img.getbbox()
    if bbox is None:
        raise SystemExit("sprite rejected: no content after background removal")
    return img.crop(bbox)


def fit_center(img: Image.Image, size: int, margin: int) -> Image.Image:
    target = size - 2 * margin
    w, h = img.size
    scale = min(target / w, target / h)
    nw, nh = max(1, round(w * scale)), max(1, round(h * scale))
    resample = Image.NEAREST if (nw > w or nh > h) else Image.LANCZOS
    img = img.resize((nw, nh), resample)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(img, ((size - nw) // 2, (size - nh) // 2))
    return canvas


def quantize(img: Image.Image) -> Image.Image:
    """Nearest-palette-color, hard alpha (retro-crisp edges)."""
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 128:
                px[x, y] = (r, g, b, 0)
                continue
            best, bd = 0, None
            for i, (pr, pg, pb) in enumerate(PALETTE):
                d = (r - pr) ** 2 + (g - pg) ** 2 + (b - pb) ** 2
                if bd is None or d < bd:
                    bd, best = d, i
            pr, pg, pb = PALETTE[best]
            px[x, y] = (pr, pg, pb, 255)
    return img


def re_outline(img: Image.Image) -> Image.Image:
    """Any opaque pixel touching transparency (or the canvas edge) -> ink."""
    px = img.load()
    w, h = img.size
    mark: list[list[bool]] = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            if px[x, y][3] < 128:
                continue
            edge = False
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    if dx == 0 and dy == 0:
                        continue
                    nx, ny = x + dx, y + dy
                    if nx < 0 or ny < 0 or nx >= w or ny >= h or px[nx, ny][3] < 128:
                        edge = True
                        break
                if edge:
                    break
            if edge:
                mark[y][x] = True
    for y in range(h):
        for x in range(w):
            if mark[y][x]:
                px[x, y] = INK + (255,)
    return img


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("input")
    ap.add_argument("output")
    ap.add_argument("--size", type=int, default=64, help="output canvas (default 64)")
    ap.add_argument("--margin", type=int, default=4, help="transparent margin (default 4)")
    ap.add_argument("--tol", type=float, default=90.0, help="background flood-fill tolerance")
    args = ap.parse_args()

    img = Image.open(args.input)
    img = remove_background(img, args.tol)
    img = crop_content(img)
    img = fit_center(img, args.size, args.margin)
    img = quantize(img)
    img = re_outline(img)
    img.save(args.output, "PNG")

    total = args.size * args.size
    content = sum(1 for p in img.getdata() if p[3] >= 128)
    pct = 100.0 * content / total
    print(f"{args.output}: {args.size}x{args.size} content {pct:.1f}%")
    if pct < 4.0 or pct > 92.0:
        print(
            f"WARNING: content coverage {pct:.1f}% outside 4-92%; "
            "background removal likely failed or source is scenery-heavy",
            file=sys.stderr,
        )
        sys.exit(2)


if __name__ == "__main__":
    main()
