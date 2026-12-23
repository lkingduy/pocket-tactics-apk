#!/usr/bin/env python3
"""Build crisp 96x96 Option 2A TFT pixel medallion sprites for all 291 champions.

Reads each champion's shopTier (1..5) from assets/sets/*.json and its exact
portrait path from assets/art_manifest.json, producing transparent-exterior
beveled circular tokens in assets/sprites/tft_<champion_id>.png and updating
art_manifest.json['chibi'] for every champion.
"""
import json
import math
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets/sets'
MANIFEST_PATH = ROOT / 'assets/art_manifest.json'
SPRITES_DIR = ROOT / 'assets/sprites'

SIZE = 96
CENTER = 48.0  # pixel center at (x + 0.5, y + 0.5) compared to 48.0
OUTER_R = 43.0
DARK_OUTER_INNER_R = 41.0
RING_INNER_R = 37.0
PORTRAIT_R = 36.0
INNER_DIAM = int(PORTRAIT_R * 2)  # 72

COST_COLORS = {
    1: (0x94, 0xA3, 0xB8),  # #94A3B8
    2: (0x22, 0xC5, 0x5E),  # #22C55E
    3: (0x38, 0xBD, 0xF8),  # #38BDF8
    4: (0xC0, 0x84, 0xFC),  # #C084FC
    5: (0xF5, 0x9E, 0x0B),  # #F59E0B
}

OUTER_DARK = (0x0A, 0x0E, 0x17, 255)  # #0A0E17
INNER_DARK = (0x0F, 0x17, 0x2A, 255)  # #0F172A


def lerp_rgb(a: tuple[int, int, int], b: tuple[int, int, int], t: float) -> tuple[int, int, int, int]:
    return (
        max(0, min(255, int(round(a[0] + (b[0] - a[0]) * t)))),
        max(0, min(255, int(round(a[1] + (b[1] - a[1]) * t)))),
        max(0, min(255, int(round(a[2] + (b[2] - a[2]) * t)))),
        255,
    )


def build_ring_masks(shop_tier: int) -> Image.Image:
    base_rgb = COST_COLORS.get(shop_tier, COST_COLORS[1])
    hi_rgb = lerp_rgb(base_rgb, (255, 255, 255), 0.35)[:3]
    lo_rgb = lerp_rgb(base_rgb, (0, 0, 0), 0.35)[:3]

    ring = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    px = ring.load()
    for y in range(SIZE):
        for x in range(SIZE):
            dx = (x + 0.5) - CENTER
            dy = (y + 0.5) - CENTER
            dist = math.hypot(dx, dy)
            if dist > OUTER_R or dist < PORTRAIT_R:
                continue
            if dist > DARK_OUTER_INNER_R:
                px[x, y] = OUTER_DARK
            elif dist >= RING_INNER_R:
                # 16-bit metallic bevel: top-left highlight, bottom-right shadow.
                # Projected diagonal in [-1, 1] where -1 is top-left, +1 is bottom-right.
                diag = (dx + dy) / (dist * math.sqrt(2.0)) if dist > 0 else 0.0
                if diag < -0.35:
                    px[x, y] = (*hi_rgb, 255)
                elif diag > 0.35:
                    px[x, y] = (*lo_rgb, 255)
                else:
                    # Subtle inner/outer ridge on the metallic band
                    if dist >= RING_INNER_R + 3.0 and diag < 0.0:
                        px[x, y] = lerp_rgb(base_rgb, (255, 255, 255), 0.18)
                    elif dist < RING_INNER_R + 1.0 and diag > 0.0:
                        px[x, y] = lerp_rgb(base_rgb, (0, 0, 0), 0.18)
                    else:
                        px[x, y] = (*base_rgb, 255)
            else:
                # 1px inner dark border [PORTRAIT_R .. RING_INNER_R)
                px[x, y] = INNER_DARK
    return ring


def make_portrait_fill(portrait_path: Path) -> Image.Image:
    im = Image.open(portrait_path).convert('RGBA')
    w, h = im.size
    # Center-crop ~6% inset on each side so champion faces fill the token nicely.
    inset_x = int(round(w * 0.06))
    inset_y = int(round(h * 0.06))
    if w - 2 * inset_x >= 16 and h - 2 * inset_y >= 16:
        im = im.crop((inset_x, inset_y, w - inset_x, h - inset_y))

    # Keep crisp pixel art crisp; downsample larger images cleanly and quantize to 28 colors.
    if im.size[0] <= 96 and im.size[1] <= 96 and portrait_path.name.startswith('v4_'):
        resized = im.resize((INNER_DIAM, INNER_DIAM), Image.NEAREST).convert('RGB')
    else:
        resized = im.convert('RGB').resize((INNER_DIAM, INNER_DIAM), Image.BOX)
    quant = resized.quantize(colors=28, method=Image.MEDIANCUT, dither=Image.NONE).convert('RGBA')
    return quant


def main() -> None:
    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    manifest = json.loads(MANIFEST_PATH.read_text(encoding='utf-8'))

    # Collect shopTier for every champion from all 5 set JSONs.
    shop_tiers: dict[str, int] = {}
    for set_file in sorted(SETS_DIR.glob('*.json')):
        data = json.loads(set_file.read_text(encoding='utf-8'))
        for champ in data['champions']:
            cost = int(champ.get('cost', 1))
            tier = int(champ.get('shopTier', min(5, max(1, cost))))
            shop_tiers[champ['id']] = max(1, min(5, tier))

    # Pre-build circular alpha mask for the inner portrait circle.
    portrait_mask = Image.new('L', (INNER_DIAM, INNER_DIAM), 0)
    pm_px = portrait_mask.load()
    for y in range(INNER_DIAM):
        for x in range(INNER_DIAM):
            dx = (x + 0.5) - (INNER_DIAM / 2.0)
            dy = (y + 0.5) - (INNER_DIAM / 2.0)
            if math.hypot(dx, dy) <= PORTRAIT_R + 0.25:
                pm_px[x, y] = 255

    ring_cache = {t: build_ring_masks(t) for t in range(1, 6)}
    paste_xy = (int(CENTER - PORTRAIT_R), int(CENTER - PORTRAIT_R))  # (12, 12)

    generated = 0
    for cid, entry in manifest.items():
        p_rel = entry['portrait']
        p_path = ROOT / p_rel
        if not p_path.exists():
            raise FileNotFoundError(f'Missing portrait for {cid}: {p_path}')
        tier = shop_tiers.get(cid, 1)
        token = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
        fill = make_portrait_fill(p_path)
        token.paste(fill, paste_xy, portrait_mask)
        token.alpha_composite(ring_cache[tier])

        out_rel = f'assets/sprites/tft_{cid}.png'
        token.save(ROOT / out_rel)
        entry['chibi'] = out_rel
        generated += 1

    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f'Generated {generated} TFT medallion sprites (96x96 RGBA) and updated art_manifest.json')


if __name__ == '__main__':
    main()
