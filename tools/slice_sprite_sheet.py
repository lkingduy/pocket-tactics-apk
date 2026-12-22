#!/usr/bin/env python3
"""Slices a 2x2 magenta-background (#FF00FF) pixel-art sheet into:
  - Full-body transparent pixel sprites: assets/sprites/v4_<champ>.png (96x96 RGBA)
  - Framed bust portraits for cards:     assets/portraits/v4_<champ>.png (96x96 RGB)

Uses border flood-fill chroma-keying so pink/purple details inside character
outlines are never erased.
"""
import argparse
import collections
import json
import os
from PIL import Image, ImageDraw

OUT_SPRITES = "assets/sprites"
OUT_PORTRAITS = "assets/portraits"
MANIFEST = "assets/art_manifest.json"


def is_magenta(r, g, b):
    # Tolerant for JPEG compression near pure #FF00FF
    return r > 185 and b > 175 and g < 110 and (r - g) > 90 and (b - g) > 80


def remove_bg_floodfill(img: Image.Image) -> Image.Image:
    rgba = img.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()
    visited = [[False] * w for _ in range(h)]
    q = collections.deque()

    # Seed from all 4 borders
    for x in range(w):
        for y in (0, h - 1):
            r, g, b, _ = px[x, y]
            if is_magenta(r, g, b):
                visited[y][x] = True
                q.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if not visited[y][x]:
                r, g, b, _ = px[x, y]
                if is_magenta(r, g, b):
                    visited[y][x] = True
                    q.append((x, y))

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and not visited[ny][nx]:
                r, g, b, _ = px[nx, ny]
                if is_magenta(r, g, b):
                    visited[ny][nx] = True
                    q.append((nx, ny))

    # Also clear tiny enclosed pure-chroma pockets (e.g., between braids/limbs/weapons)
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0 and r > 220 and b > 205 and g < 45 and (b - g) > 160 and (r - g) > 175:
                px[x, y] = (0, 0, 0, 0)

    # Mild edge despill for magenta-fringed semi-transparent border pixels
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            touches_bg = (
                px[x + 1, y][3] == 0
                or px[x - 1, y][3] == 0
                or px[x, y + 1][3] == 0
                or px[x, y - 1][3] == 0
            )
            if touches_bg and r > 150 and b > 140 and g < 130:
                # Darken/neutralize magenta fringe into dark outline
                px[x, y] = (min(r, g + 35), g, min(b, g + 35), 255)

    return rgba


def fit_sprite(rgba: Image.Image, target=96, pad=4) -> Image.Image:
    bbox = rgba.getbbox()
    if not bbox:
        return Image.new("RGBA", (target, target), (0, 0, 0, 0))
    crop = rgba.crop(bbox)
    cw, ch = crop.size
    inner = target - pad * 2
    scale = min(inner / cw, inner / ch)
    nw = max(1, round(cw * scale))
    nh = max(1, round(ch * scale))
    resized = crop.resize((nw, nh), Image.NEAREST)
    canvas = Image.new("RGBA", (target, target), (0, 0, 0, 0))
    ox = (target - nw) // 2
    oy = target - pad - nh  # ground-aligned at bottom!
    canvas.paste(resized, (ox, oy), resized)
    return canvas


def make_portrait(rgba: Image.Image, bg_hex="#1E293B", target=96) -> Image.Image:
    bbox = rgba.getbbox()
    if not bbox:
        return Image.new("RGB", (target, target), bg_hex)
    crop = rgba.crop(bbox)
    cw, ch = crop.size
    # Upper-body / head-and-shoulders square frame (top ~64% height)
    side = int(max(cw * 0.72, ch * 0.62))
    side = min(side, max(cw, ch))
    cx = cw // 2
    y0 = 0
    x0 = cx - side // 2
    # Paste cropped region onto transparent square canvas
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.paste(crop, (-x0, -y0), crop)
    # Build themed dark gradient backdrop
    h = bg_hex.lstrip("#")
    br, bg_c, bb = int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
    bg = Image.new("RGBA", (target, target), (10, 14, 23, 255))
    draw = ImageDraw.Draw(bg)
    for y in range(target):
        t = y / (target - 1)
        rr = int(br * (0.28 + 0.45 * (1 - t)) + 10 * t)
        gg = int(bg_c * (0.28 + 0.45 * (1 - t)) + 14 * t)
        bb2 = int(bb * (0.28 + 0.45 * (1 - t)) + 23 * t)
        draw.line([(0, y), (target, y)], fill=(rr, gg, bb2, 255))
    # Subtle glow behind head
    draw.ellipse([12, 6, target - 12, target - 14], fill=(min(255, br + 25), min(255, bg_c + 25), min(255, bb + 25), 95))
    fg = square.resize((target, target), Image.NEAREST)
    bg.alpha_composite(fg)
    return bg.convert("RGB")


def process_sheet(sheet_path: str, ids: list[str], colors: list[str]):
    os.makedirs(OUT_SPRITES, exist_ok=True)
    os.makedirs(OUT_PORTRAITS, exist_ok=True)
    img = Image.open(sheet_path)
    w, h = img.size
    hw, hh = w // 2, h // 2
    quads = [
        (0, 0, hw, hh),
        (hw, 0, w, hh),
        (0, hh, hw, h),
        (hw, hh, w, h),
    ]
    manifest = json.load(open(MANIFEST))
    for i, cid in enumerate(ids):
        if not cid:
            continue
        quad = img.crop(quads[i])
        rgba = remove_bg_floodfill(quad)
        sprite = fit_sprite(rgba, target=96, pad=3)
        slug = cid.replace("s1_", "v4_s1_")
        sp_path = f"{OUT_SPRITES}/{slug}.png"
        pt_path = f"{OUT_PORTRAITS}/{slug}.png"
        sprite.save(sp_path)
        bg_hex = colors[i] if i < len(colors) else "#334155"
        portrait = make_portrait(rgba, bg_hex=bg_hex, target=96)
        portrait.save(pt_path)
        manifest[cid] = {"portrait": pt_path, "chibi": sp_path}
        print(f"Saved {cid}: {sp_path} & {pt_path}")
    json.dump(manifest, open(MANIFEST, "w"), indent=2)


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("sheet")
    p.add_argument("ids", help="Comma-separated 4 champion IDs (TL,TR,BL,BR)")
    p.add_argument("--colors", default="#EC4899,#F43F5E,#38BDF8,#EAB308")
    args = p.parse_args()
    process_sheet(args.sheet, args.ids.split(","), args.colors.split(","))
