#!/usr/bin/env python3
"""Shared dimension + palette checker for Terra Tails art tools (docs/STYLE.md).

Palette source of truth: sprite_post.PALETTE (24 colors). The same counting
convention as art_post.palette_violations: opaque pixels (alpha >= 128) whose
RGB is not exactly a palette color.

Used by:
  check_art.ps1       per-category dimension + palette checks
  postprocess_all.ps1 sheet grid derivation (size subcommand)

Usage:
    python check_art_helper.py check <tiles|battle|ui> <image>
    python check_art_helper.py size <image>

Output: one line.
    check -> "PASS <W>x<H> palette-ok" or "FAIL <reason> ; <reason> ..."
    size  -> "<W> <H>"
Exit codes: 0 ok; 1 check failed or image unreadable; 2 usage error.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

import numpy as np  # noqa: E402
from PIL import Image  # noqa: E402
from sprite_post import PALETTE  # noqa: E402

PAL = np.array(PALETTE, dtype=np.float32)  # (24, 3)


def palette_violations(a: np.ndarray) -> int:
    """Count opaque pixels (alpha >= 128) whose RGB is not exactly a palette color."""
    alpha = a[..., 3] >= 128
    if not alpha.any():
        return 0
    rgb = a[..., :3].astype(np.float32)[alpha]
    d = ((rgb[:, None, :] - PAL[None, :, :]) ** 2).sum(-1).min(-1)
    return int((d > 0).sum())


def main(argv) -> int:
    if len(argv) < 2:
        print("FAIL usage: check_art_helper.py <check|size> ...")
        return 2
    cmd = argv[1]
    if cmd == "size":
        if len(argv) != 3:
            print("FAIL usage: check_art_helper.py size <image>")
            return 2
        img = Image.open(argv[2]).convert("RGBA")
        print(f"{img.width} {img.height}")
        return 0
    if cmd != "check":
        print(f"FAIL unknown command {cmd!r}")
        return 2
    if len(argv) != 4:
        print("FAIL usage: check_art_helper.py check <tiles|battle|ui> <image>")
        return 2
    cat, path = argv[2], argv[3]
    try:
        img = Image.open(path).convert("RGBA")
        a = np.array(img)
    except Exception as exc:
        print(f"FAIL unreadable image: {exc}")
        return 1
    w, h = img.size
    reasons = []
    if cat == "tiles":
        if w != 128:
            reasons.append(f"width {w} != 128")
        if h not in (32, 64):
            reasons.append(f"height {h} not 32 or 64")
    elif cat == "battle":
        if (w, h) != (1280, 720):
            reasons.append(f"size {w}x{h} != 1280x720")
    elif cat == "ui":
        if w % 8 or h % 8:
            reasons.append(f"size {w}x{h} not a multiple of 8")
    else:
        print(f"FAIL unknown category {cat!r}")
        return 2
    bad = palette_violations(a)
    if bad:
        reasons.append(f"palette violations {bad}")
    if reasons:
        print("FAIL " + " ; ".join(reasons))
        return 1
    print(f"PASS {w}x{h} palette-ok")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
