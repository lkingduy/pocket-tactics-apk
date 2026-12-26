#!/usr/bin/env python3
"""Download and normalize 19 official Riot 3D TFT arenas from CommunityDragon
into crisp 960x540 (16:9) PNGs under assets/arenas/<set_id>.png.

Each source 512x512 map skin is cropped vertically to [2%, 72%] so the sky/props,
full 3D island, 4 corners, interest sockets, and front stone rim align on a
shared coordinate frame:
  uLeft = 0.238, uRight = 0.762 (uSpan = 0.524)
  vTop  = 0.278, vBot   = 0.764 (vSpan = 0.486)
"""
from __future__ import annotations

import io
import os
import sys
import urllib.request
from pathlib import Path

from PIL import Image, ImageEnhance, ImageFilter

BASE_URL = (
    "https://raw.communitydragon.org/latest/plugins/rcp-be-lol-game-data/"
    "global/default/assets/loadouts/tftmapskins/"
)

ARENA_MAP: dict[str, str] = {
    "set_01_classic": "square_battlefield_lg_base.png",
    "set_02_elements": "square_battlefield_lg_draconic_infernal.png",
    "set_03_galaxies": "square_battlefield_lg_darkstar_celestial.png",
    "set_04_fates": "square_battlefield_lg_spiritblossom_kami.png",
    "set_05_reckoning": "square_battlefield_lg_reckoning_orderofsanctum.png",
    "set_06_hextech": "square_battlefield_lg_gizmosandgadgets_chemtechplaza.png",
    "set_07_dragons": "square_battlefield_lg_set7_ancientdragon.png",
    "set_08_monsters": "square_battlefield_lg_battlecity.png",
    "set_09_runeterra": "square_battlefield_lg_landmarksofruneterra_day.png",
    "set_10_remix": "square_battlefield_lg_set10_kda.png",
    "set_11_inkborn": "square_battlefield_lg_immortaljourney.png",
    "set_12_magic": "square_battlefield_lg_magicduel.png",
    "set_13_arcane": "square_battlefield_lg_thebridge.png",
    "set_14_cyber": "square_battlefield_lg_cyberpunk.png",
    "set_15_coliseum": "square_battlefield_lg_battlestadium.png",
    "set_16_lore": "square_battlefield_lg_targon.png",
    "set_17_spacegods": "square_battlefield_lg_astronaut.png",
    "set_18_wilds": "square_battlefield_lg_enchantedforest.png",
    "set_19_prismatic": "square_battlefield_lg_ionicsparkarena.png",
}

TARGET_W = 960
TARGET_H = 540
CENTER_W = 772
SIDE_W = (TARGET_W - CENTER_W) // 2  # 94
FEATHER_W = 28


def download_image(filename: str) -> Image.Image:
    url = BASE_URL + filename
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        data = resp.read()
    return Image.open(io.BytesIO(data)).convert("RGB")


def normalize_arena(src: Image.Image) -> Image.Image:
    w, h = src.size
    y0 = int(round(0.02 * h))
    y1 = int(round(0.72 * h))
    cropped = src.crop((0, y0, w, y1))

    center = cropped.resize((CENTER_W, TARGET_H), Image.Resampling.LANCZOS)
    center = center.filter(ImageFilter.UnsharpMask(radius=1.0, percent=80, threshold=2))

    # Mirror-extended, softly blurred & darkened flanks for seamless HUD sides
    left_flank = (
        center.crop((0, 0, SIDE_W, TARGET_H))
        .transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        .filter(ImageFilter.GaussianBlur(radius=8))
    )
    left_flank = ImageEnhance.Brightness(left_flank).enhance(0.78)

    right_flank = (
        center.crop((CENTER_W - SIDE_W, 0, CENTER_W, TARGET_H))
        .transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        .filter(ImageFilter.GaussianBlur(radius=8))
    )
    right_flank = ImageEnhance.Brightness(right_flank).enhance(0.78)

    # Full-width blurred base using flanks + softly blurred center edges
    base = Image.new("RGB", (TARGET_W, TARGET_H))
    base.paste(left_flank, (0, 0))
    base.paste(center.filter(ImageFilter.GaussianBlur(radius=6)), (SIDE_W, 0))
    base.paste(right_flank, (SIDE_W + CENTER_W, 0))
    base = ImageEnhance.Brightness(base).enhance(0.92)

    # Horizontal alpha mask that feathers the inner 28px of the center image
    mask = Image.new("L", (CENTER_W, TARGET_H), 255)
    px = mask.load()
    for x in range(FEATHER_W):
        alpha = int(round(255.0 * (x + 1) / (FEATHER_W + 1)))
        for y in range(TARGET_H):
            px[x, y] = alpha
            px[CENTER_W - 1 - x, y] = alpha

    base.paste(center, (SIDE_W, 0), mask)
    return base


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "assets" / "arenas"
    out_dir.mkdir(parents=True, exist_ok=True)

    failures = []
    for set_id, filename in ARENA_MAP.items():
        out_path = out_dir / f"{set_id}.png"
        try:
            src = download_image(filename)
            norm = normalize_arena(src)
            norm.save(out_path, format="PNG", optimize=True)
            size_kb = out_path.stat().st_size / 1024
            print(f"[OK] {set_id:20s} <- {filename:55s} ({src.size[0]}x{src.size[1]} -> {norm.size[0]}x{norm.size[1]}, {size_kb:.1f} KB)")
        except Exception as exc:
            print(f"[FAIL] {set_id}: {filename} -> {exc}", file=sys.stderr)
            failures.append((set_id, filename, str(exc)))

    if failures:
        print(f"\nFailed {len(failures)} / {len(ARENA_MAP)} arenas.", file=sys.stderr)
        return 1
    print(f"\nDone: generated {len(ARENA_MAP)} official 3D TFT arenas in {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
