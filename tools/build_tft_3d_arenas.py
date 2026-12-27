#!/usr/bin/env python3
"""Download and normalize 19 official Riot 3D TFT arenas from CommunityDragon
into crisp Full HD 1920x1080 (16:9) WebP assets under assets/arenas/<set_id>.webp.

Each source 512x512 map skin is cropped vertically to [2%, 72%] so the sky/props,
full 3D island, 4 corners, interest sockets, and front stone rim align on a
shared coordinate frame:
  uLeft = 0.238, uRight = 0.762 (uSpan = 0.524)
  vTop  = 0.278, vBot   = 0.764 (vSpan = 0.486)
"""
from __future__ import annotations

import io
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

TARGET_W = 1920
TARGET_H = 1080
CENTER_W = 1544
SIDE_W = (TARGET_W - CENTER_W) // 2  # 188
FEATHER_W = 44


def download_image(filename: str) -> Image.Image:
    url = BASE_URL + filename
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        data = resp.read()
    return Image.open(io.BytesIO(data)).convert("RGB")


def _apply_horizontal_vignette(img: Image.Image, *, left_outer: bool) -> Image.Image:
    """Crisp mirrored flank darkened smoothly from 1.0 (inner edge) to 0.76 (outer edge)."""
    w, h = img.size
    out = img.copy()
    px = out.load()
    denom = max(1, w - 1)
    for x in range(w):
        t = (1.0 - x / denom) if left_outer else (x / denom)
        factor = 1.0 - 0.24 * (t ** 1.15)
        for y in range(h):
            r, g, b = px[x, y]
            px[x, y] = (int(r * factor), int(g * factor), int(b * factor))
    return out


def normalize_arena(src: Image.Image) -> Image.Image:
    w, h = src.size
    y0 = int(round(0.02 * h))
    y1 = int(round(0.72 * h))
    cropped = src.crop((0, y0, w, y1))

    # Stage 1: 2x Lanczos super-resolution + local contrast & mild sharpening
    s1_w = cropped.width * 2
    s1_h = cropped.height * 2
    stage1 = cropped.resize((s1_w, s1_h), Image.Resampling.LANCZOS)
    stage1 = stage1.filter(ImageFilter.UnsharpMask(radius=1.2, percent=125, threshold=2))
    stage1 = ImageEnhance.Contrast(stage1).enhance(1.07)
    stage1 = ImageEnhance.Color(stage1).enhance(1.05)

    # Stage 2: Full HD 1544x1080 Lanczos + crisp detail enhancement
    center = stage1.resize((CENTER_W, TARGET_H), Image.Resampling.LANCZOS)
    center = center.filter(ImageFilter.UnsharpMask(radius=1.0, percent=145, threshold=2))
    detail = center.filter(ImageFilter.DETAIL)
    center = Image.blend(center, detail, 0.30)
    center = ImageEnhance.Sharpness(center).enhance(1.18)

    # Crisp mirrored flanks (NO Gaussian blur!) with subtle smooth outer edge vignette
    left_flank = _apply_horizontal_vignette(
        center.crop((0, 0, SIDE_W, TARGET_H)).transpose(Image.Transpose.FLIP_LEFT_RIGHT),
        left_outer=True,
    )
    right_flank = _apply_horizontal_vignette(
        center.crop((CENTER_W - SIDE_W, 0, CENTER_W, TARGET_H)).transpose(
            Image.Transpose.FLIP_LEFT_RIGHT
        ),
        left_outer=False,
    )

    base = Image.new("RGB", (TARGET_W, TARGET_H))
    base.paste(left_flank, (0, 0))
    base.paste(center, (SIDE_W, 0))
    base.paste(right_flank, (SIDE_W + CENTER_W, 0))

    # Soft feather strictly over the mirror seam so center-to-flank transition is invisible
    mask = Image.new("L", (CENTER_W, TARGET_H), 255)
    mpx = mask.load()
    for x in range(FEATHER_W):
        alpha = int(round(255.0 * (x + 1) / (FEATHER_W + 1)))
        for y in range(TARGET_H):
            mpx[x, y] = alpha
            mpx[CENTER_W - 1 - x, y] = alpha

    base.paste(center, (SIDE_W, 0), mask)
    return base


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "assets" / "arenas"
    out_dir.mkdir(parents=True, exist_ok=True)

    failures = []
    for set_id, filename in ARENA_MAP.items():
        out_path = out_dir / f"{set_id}.webp"
        try:
            src = download_image(filename)
            norm = normalize_arena(src)
            norm.save(out_path, format="WEBP", quality=92, method=6)
            old_png = out_dir / f"{set_id}.png"
            if old_png.exists():
                old_png.unlink()
            size_kb = out_path.stat().st_size / 1024
            print(
                f"[OK] {set_id:20s} <- {filename:55s} "
                f"({src.size[0]}x{src.size[1]} -> {norm.size[0]}x{norm.size[1]}, {size_kb:.1f} KB)"
            )
        except Exception as exc:
            print(f"[FAIL] {set_id}: {filename} -> {exc}", file=sys.stderr)
            failures.append((set_id, filename, str(exc)))

    if failures:
        print(f"\nFailed {len(failures)} / {len(ARENA_MAP)} arenas.", file=sys.stderr)
        return 1
    print(f"\nDone: generated {len(ARENA_MAP)} Full HD crisp 3D TFT arenas in {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
