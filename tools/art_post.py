#!/usr/bin/env python3
"""Terra Tails art post-processor for backdrops, tile sheets and UI icons (docs/STYLE.md s.2 / s.8).

Palette and per-pixel helpers are imported from sprite_post.py (single source
of truth). This tool covers the three non-creature art paths:

  --bg     1280x720 backdrop: quantize to the fixed 24-color palette,
           NO re-outline (terrain stays flat per STYLE.md). Fast path:
           vectorized numpy nearest-color lookup, no per-pixel Python loop.
  --sheet  16px cell sheet: per-cell background-strip / crop / fit /
           quantize, 1px re-outline by default (--no-outline for flat
           terrain). Input MUST be exactly cols*16 x rows*16.
  --icon   NxN icon: fit_center, quantize, 2px ink outline,
           transparent background.

Usage:
    python tools/art_post.py --bg IN OUT
    python tools/art_post.py --sheet IN OUT [--cols 8] [--rows 4] [--no-outline]
    python tools/art_post.py --icon IN OUT [--size 32] [--margin 2]
    python tools/art_post.py --selftest

Exit codes: 0 ok; 1 input/validation error; 2 self-test failure.
"""
from __future__ import annotations

import argparse
import os
import shutil
import sys
import tempfile
import time

import numpy as np
from PIL import Image, ImageDraw

# Single source of truth: palette + helpers live in sprite_post.py (same dir).
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sprite_post import PALETTE, INK, remove_background, crop_content, fit_center, re_outline  # noqa: E402

BG_W, BG_H = 1280, 720
CELL = 16
_PAL = np.array(PALETTE, dtype=np.float32)  # (24, 3)


class ArtError(Exception):
    """User-facing input/validation error (clean message, non-zero exit)."""


def open_image(path: str) -> Image.Image:
    if not os.path.exists(path):
        raise ArtError(f"input file not found: {path}")
    try:
        return Image.open(path)
    except Exception as e:  # PIL raises various types
        raise ArtError(f"cannot open {path!r} as an image: {e}")


def quantize_fast(img: Image.Image) -> Image.Image:
    """Nearest-palette quantize, hard alpha (vectorized numpy; fast at 1280x720)."""
    img = img.convert("RGBA")
    a = np.array(img)
    rgb = a[..., :3].astype(np.float32)
    d = ((rgb[..., None, :] - _PAL[None, None, :, :]) ** 2).sum(-1)
    idx = d.argmin(-1)
    out = np.empty(a.shape, dtype=np.uint8)
    out[..., :3] = _PAL[idx].astype(np.uint8)
    out[..., 3] = (a[..., 3] >= 128).astype(np.uint8) * 255
    h, w = a.shape[:2]
    # frombytes (not fromarray): Pillow's fromarray yields a read-only image in
    # recent versions, which breaks in-place pixel writes (e.g. re_outline).
    return Image.frombytes("RGBA", (w, h), out.tobytes())


def outline(img: Image.Image, thickness: int) -> Image.Image:
    """Paint the outer `thickness` pixels of the opaque region ink (vectorized)."""
    a = np.array(img.convert("RGBA"))
    cur = a[..., 3] >= 128
    marked = np.zeros(cur.shape, dtype=bool)
    for _ in range(thickness):
        if not cur.any():
            break
        p = np.pad(cur, 1, mode="constant", constant_values=False)
        all8 = (
            p[:-2, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
            & p[:-2, :-2] & p[:-2, 2:]
            & p[2:, 1:-1] & p[2:, :-2] & p[2:, 2:]
        )
        ring = cur & ~all8  # opaque pixels with at least one transparent neighbor
        marked |= ring
        cur = ring
    a[..., :3] = np.where(marked[..., None], np.array(INK, dtype=np.uint8), a[..., :3])
    return Image.fromarray(a, "RGBA")


def palette_violations(img: Image.Image) -> int:
    """Count opaque pixels whose RGB is not exactly a palette color."""
    a = np.array(img.convert("RGBA"))
    alpha = a[..., 3] >= 128
    if not alpha.any():
        return 0
    rgb = a[..., :3].astype(np.float32)[alpha]
    d = ((rgb[:, None, :] - _PAL[None, :, :]) ** 2).sum(-1).min(-1)
    return int((d > 0).sum())


# ---------------------------------------------------------------- modes


def process_bg(inp: str, outp: str) -> None:
    t0 = time.perf_counter()
    img = open_image(inp)
    w, h = img.size
    if (w, h) != (BG_W, BG_H):
        print(f"note: input {w}x{h} != {BG_W}x{BG_H}; resizing with LANCZOS")
        img = img.resize((BG_W, BG_H), Image.Resampling.LANCZOS)
    img = quantize_fast(img)
    bad = palette_violations(img)
    img.save(outp, "PNG")
    dt = time.perf_counter() - t0
    print(f"bg: input {w}x{h} -> {outp} ({BG_W}x{BG_H}) "
          f"palette_violations={bad} time={dt:.2f}s")


def process_sheet(inp: str, outp: str, cols: int, rows: int,
                  do_outline: bool) -> None:
    """Per 16px cell: crop, quantize, re-outline (1px ink border per tile).

    A terrain tile FILLS its 16x16 cell, so we do NOT flood-fill or crop the
    content (that is the creature/icon pipeline); we only snap the cell to the
    palette and, by default, give each tile a 1px ink border. --no-outline
    keeps flat terrain borderless. Empty (transparent) cells stay transparent.
    """
    if cols < 1 or rows < 1:
        raise ArtError("--cols and --rows must be >= 1")
    W, H = cols * CELL, rows * CELL
    img = open_image(inp).convert("RGBA")
    if img.size != (W, H):
        raise ArtError(
            f"sheet input must be exactly {W}x{H} (cols={cols} x rows={rows}, "
            f"{CELL}px cells); got {img.size[0]}x{img.size[1]}"
        )
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    for r in range(rows):
        for c in range(cols):
            x0, y0 = c * CELL, r * CELL
            cell = img.crop((x0, y0, x0 + CELL, y0 + CELL))  # already 16x16 -> fit is identity
            cell = quantize_fast(cell)
            if do_outline:
                cell = re_outline(cell)
            out.paste(cell, (x0, y0))
    bad = palette_violations(out)
    out.save(outp, "PNG")
    print(f"sheet: input {img.size[0]}x{img.size[1]} -> {outp} ({W}x{H}) "
          f"cells={cols}x{rows} "
          f"outline={'on' if do_outline else 'off'} palette_violations={bad}")


def process_icon(inp: str, outp: str, size: int, margin: int, tol: float) -> None:
    if size < 8 or margin < 0 or 2 * margin >= size:
        raise ArtError(f"icon size {size} too small for margin {margin} "
                       f"(need size >= 8 and size > 2*margin)")
    img = open_image(inp)
    w, h = img.size
    img = remove_background(img, tol)
    try:
        img = crop_content(img)
    except SystemExit:
        raise ArtError("icon rejected: no content found after background removal "
                       "(check the raw source)")
    img = fit_center(img, size, margin)
    img = quantize_fast(img)
    img = outline(img, 2)  # spec: icons get a 2px ink outline
    bad = palette_violations(img)
    img.save(outp, "PNG")
    print(f"icon: input {w}x{h} -> {outp} ({size}x{size}) "
          f"2px_outline transparent_bg palette_violations={bad}")


# -------------------------------------------------------------- selftest


def _selftest() -> int:
    names = ["ink", "slate", "concrete", "mist", "chalk", "snow", "abyss", "tide",
             "lagoon", "foam", "dune", "sand", "shell", "pine", "moss", "meadow",
             "sprout", "steel", "iron", "alloy", "rust", "fire", "spark", "ghost"]
    P = dict(zip(names, PALETTE))
    base = os.path.join(tempfile.gettempdir(), "opencode")
    os.makedirs(base, exist_ok=True)
    tmp = tempfile.mkdtemp(prefix="art_post_", dir=base)
    errors: list[str] = []

    def check(name: str, fn) -> None:
        try:
            fn()
            print(f"  PASS {name}")
        except Exception as e:
            errors.append(f"{name}: {e}")
            print(f"  FAIL {name}: {e}")

    def expect_error(fn) -> None:
        try:
            fn()
        except ArtError:
            return
        raise AssertionError("expected a clean ArtError, got none")

    def verify(path: str, want: tuple) -> None:
        im = Image.open(path).convert("RGBA")
        if im.size != want:
            raise AssertionError(f"{os.path.basename(path)}: size {im.size} != {want}")
        bad = palette_violations(im)
        if bad:
            raise AssertionError(f"{os.path.basename(path)}: {bad} non-palette opaque px")

    print(f"selftest: temp dir {tmp}")

    # (a) 128x64 sheet (8x4) on a flat SNOW background: 6 filled cells, rest empty
    sheet = Image.new("RGBA", (128, 64), P["snow"] + (255,))
    d = ImageDraw.Draw(sheet)
    d.rectangle([1, 1, 14, 14], fill=P["pine"] + (255,))
    d.rectangle([2, 2, 6, 6], fill=P["sprout"] + (255,))
    d.rectangle([17, 1, 30, 14], fill=P["tide"] + (255,))
    d.ellipse([37, 1, 50, 14], fill=P["moss"] + (255,))
    d.rectangle([1, 17, 14, 30], fill=P["dune"] + (255,))
    d.rectangle([17, 33, 30, 46], fill=P["fire"] + (255,))
    d.rectangle([33, 17, 34, 30], fill=P["ghost"] + (255,))
    sheet_path = os.path.join(tmp, "sheet128x64.png")
    sheet.save(sheet_path)

    # 128x32 sheet (8x2) for the second required size
    sheet2 = Image.new("RGBA", (128, 32), P["snow"] + (255,))
    d = ImageDraw.Draw(sheet2)
    d.rectangle([1, 1, 14, 14], fill=P["moss"] + (255,))
    d.ellipse([17, 1, 30, 14], fill=P["tide"] + (255,))
    sheet2_path = os.path.join(tmp, "sheet128x32.png")
    sheet2.save(sheet2_path)

    # wrong-size sheet for the error path
    bad_sheet_path = os.path.join(tmp, "bad_sheet.png")
    Image.new("RGBA", (100, 50), (200, 30, 30, 255)).save(bad_sheet_path)

    # (b) 1280x720 gradient
    xs = np.linspace(0, 255, BG_W).astype(np.uint8)
    ys = np.linspace(0, 255, BG_H).astype(np.uint8)
    g = np.zeros((BG_H, BG_W, 3), dtype=np.uint8)
    g[..., 0] = xs
    g[..., 1] = ys[:, None]
    grad_path = os.path.join(tmp, "bg_raw.png")
    Image.fromarray(g, "RGB").save(grad_path)

    # (c) 64x64 blob on a flat CHALK background
    blob = Image.new("RGBA", (64, 64), P["chalk"] + (255,))
    d = ImageDraw.Draw(blob)
    d.ellipse([14, 10, 50, 52], fill=P["pine"] + (255,))
    d.ellipse([26, 22, 38, 34], fill=P["sprout"] + (255,))
    blob_path = os.path.join(tmp, "blob_raw.png")
    blob.save(blob_path)

    sheet_out = os.path.join(tmp, "sheet_out.png")
    sheet2_out = os.path.join(tmp, "sheet2_out.png")
    bg_out = os.path.join(tmp, "bg_out.png")
    icon_out = os.path.join(tmp, "icon_out.png")

    check("sheet 128x64 (8x4) + outline", lambda: (
        process_sheet(sheet_path, sheet_out, 8, 4, True),
        verify(sheet_out, (128, 64))))
    check("sheet 128x32 (8x2) --no-outline", lambda: (
        process_sheet(sheet2_path, sheet2_out, 8, 2, False),
        verify(sheet2_out, (128, 32))))
    check("sheet wrong size -> clean error", lambda: expect_error(
        lambda: process_sheet(bad_sheet_path, sheet_out, 8, 4, True)))
    check("missing input -> clean error", lambda: expect_error(
        lambda: process_bg(os.path.join(tmp, "nope.png"), bg_out)))
    check("bg 1280x720 gradient", lambda: (
        process_bg(grad_path, bg_out),
        verify(bg_out, (BG_W, BG_H))))
    check("icon 32x32 from 64x64 blob", lambda: (
        process_icon(blob_path, icon_out, 32, 2, 90.0),
        verify(icon_out, (32, 32))))

    shutil.rmtree(tmp, ignore_errors=True)
    print(f"selftest: {'FAIL ' + str(len(errors)) + ' failure(s)' if errors else 'ALL PASS'} "
          f"(temp dir removed)")
    return 2 if errors else 0


# ------------------------------------------------------------------- main


def main() -> int:
    ap = argparse.ArgumentParser(
        description="Terra Tails art post-processor (bg / sheet / icon).",
        epilog="Palette + helpers: sprite_post.py (single source of truth).",
    )
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--bg", nargs=2, metavar=("IN", "OUT"),
                   help="1280x720 backdrop: quantize to 24 colors, no outline")
    g.add_argument("--sheet", nargs=2, metavar=("IN", "OUT"),
                   help="16px cell sheet (default 8x4): per-cell fit/quantize, outline on")
    g.add_argument("--icon", nargs=2, metavar=("IN", "OUT"),
                   help="icon: fit to NxN, quantize, 2px ink outline, transparent bg")
    g.add_argument("--selftest", action="store_true",
                   help="synthetic self-test (temp images, verify, clean up)")
    ap.add_argument("--cols", type=int, default=8, help="sheet: cells across (default 8)")
    ap.add_argument("--rows", type=int, default=4, help="sheet: cells down (default 4)")
    ap.add_argument("--no-outline", action="store_true",
                    help="sheet: skip the 1px re-outline (flat terrain)")
    ap.add_argument("--size", type=int, default=32, help="icon: output size (default 32)")
    ap.add_argument("--margin", type=int, default=2, help="icon: transparent margin (default 2)")
    ap.add_argument("--tol", type=float, default=90.0,
                    help="background flood-fill tolerance (default 90)")
    args = ap.parse_args()

    try:
        if args.selftest:
            return _selftest()
        if args.bg:
            process_bg(args.bg[0], args.bg[1])
        elif args.sheet:
            process_sheet(args.sheet[0], args.sheet[1],
                          args.cols, args.rows, not args.no_outline)
        else:
            process_icon(args.icon[0], args.icon[1], args.size, args.margin, args.tol)
    except ArtError as e:
        print(f"error: {e}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
