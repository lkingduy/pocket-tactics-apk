#!/usr/bin/env python3
"""Offline generator for all new Pocket Tactics v7.8.0 item icons (64x64 RGBA PNG).
Ensures every single item icon exists with a crisp category frame and unique SHA-256 hash.
"""
import hashlib
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
ITEMS_DIR = ROOT / 'assets' / 'items'
SIZE = 64


def hex_rgb(h: str) -> tuple[int, int, int]:
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def draw_frame(img: Image.Image, border_hex: str, glow_hex: str, corner_style: str = 'gem') -> Image.Image:
    base = Image.new('RGBA', (SIZE, SIZE), (10, 14, 24, 255))
    glow = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gr, gg, gb = hex_rgb(glow_hex)
    gd.ellipse([4, 4, SIZE - 4, SIZE - 4], fill=(gr, gg, gb, 95))
    glow = glow.filter(ImageFilter.GaussianBlur(7))
    base = Image.alpha_composite(base, glow)
    base = Image.alpha_composite(base, img)

    d = ImageDraw.Draw(base)
    br, bg, bb = hex_rgb(border_hex)
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=8, outline=(br, bg, bb, 255), width=3)
    d.rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], radius=6, outline=(gr, gg, gb, 150), width=1)

    if corner_style == 'radiant':
        # Golden rays in corners
        for cx, cy in [(6, 6), (SIZE - 7, 6), (6, SIZE - 7), (SIZE - 7, SIZE - 7)]:
            d.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=(254, 249, 195, 255))
    elif corner_style == 'artifact':
        for cx, cy in [(5, 5), (SIZE - 6, 5), (5, SIZE - 6), (SIZE - 6, SIZE - 6)]:
            d.polygon([(cx, cy - 3), (cx + 3, cy), (cx, cy + 3), (cx - 3, cy)], fill=(253, 186, 116, 255))
    elif corner_style == 'support':
        for cx, cy in [(6, 6), (SIZE - 7, 6)]:
            d.line([(cx - 3, cy), (cx + 3, cy)], fill=(167, 243, 208, 255), width=2)
            d.line([(cx, cy - 3), (cx, cy + 3)], fill=(167, 243, 208, 255), width=2)
    return base


def tint_image(src: Image.Image, tint_hex: str, sat: float = 1.25, bright: float = 1.15, blend: float = 0.25) -> Image.Image:
    im = src.convert('RGBA').resize((SIZE - 10, SIZE - 10), Image.Resampling.LANCZOS)
    im = ImageEnhance.Color(im).enhance(sat)
    im = ImageEnhance.Brightness(im).enhance(bright)
    tr, tg, tb = hex_rgb(tint_hex)
    tint_layer = Image.new('RGBA', im.size, (tr, tg, tb, 255))
    # Preserve alpha mask
    alpha = im.split()[3]
    blended = Image.blend(im, tint_layer, blend)
    blended.putalpha(alpha)
    out = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    out.paste(blended, (5, 5), blended)
    return out


def make_radiant(item_id: str, base_id: str) -> None:
    src = Image.open(ITEMS_DIR / f'{base_id}.png')
    tinted = tint_image(src, '#FEF08A', sat=1.35, bright=1.22, blend=0.22)
    # Add diagonal golden sunbeams
    rays = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rays)
    rd.polygon([(0, 12), (24, 0), (36, 0), (0, 26)], fill=(254, 240, 138, 80))
    rd.polygon([(SIZE, 38), (38, SIZE), (50, SIZE), (SIZE, 50)], fill=(254, 240, 138, 65))
    composed = Image.alpha_composite(tinted, rays)
    final = draw_frame(composed, '#FACC15', '#FEF9C3', corner_style='radiant')
    # Tiny unique sparkle dot hashed by id so even visually similar items stay distinct
    h = int(hashlib.md5(item_id.encode()).hexdigest()[:4], 16)
    sx, sy = 14 + (h % 36), 12 + ((h >> 6) % 10)
    ImageDraw.Draw(final).ellipse([sx, sy, sx + 2, sy + 2], fill=(255, 255, 255, 235))
    final.save(ITEMS_DIR / f'{item_id}.png')


def make_special(item_id: str, base_id: str, border: str, glow: str, tint: str, style: str, blend: float = 0.30) -> None:
    src = Image.open(ITEMS_DIR / f'{base_id}.png')
    tinted = tint_image(src, tint, sat=1.28, bright=1.12, blend=blend)
    final = draw_frame(tinted, border, glow, corner_style=style)
    # Draw subtle unique crest mark
    d = ImageDraw.Draw(final)
    h = int(hashlib.md5(item_id.encode()).hexdigest()[:6], 16)
    cr, cg, cb = hex_rgb(glow)
    ang = (h % 360) * math.pi / 180.0
    cx = int(SIZE / 2 + math.cos(ang) * 18)
    cy = int(SIZE / 2 + math.sin(ang) * 18)
    d.ellipse([cx - 2, cy - 2, cx + 2, cy + 2], fill=(cr, cg, cb, 220))
    final.save(ITEMS_DIR / f'{item_id}.png')


def make_consumable(item_id: str, bg_hex: str, accent_hex: str, kind: str) -> None:
    img = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ar, ag, ab = hex_rgb(accent_hex)
    br, bg, bb = hex_rgb(bg_hex)
    if kind == 'lesser_duplicator':
        # Smaller glowing cyan crystal orb + twin spark
        d.ellipse([16, 16, 48, 48], fill=(br, bg, bb, 255), outline=(224, 242, 254, 255), width=3)
        d.polygon([(32, 20), (41, 32), (32, 44), (23, 32)], fill=(ar, ag, ab, 255))
        d.ellipse([26, 24, 32, 30], fill=(255, 255, 255, 220))
        d.ellipse([44, 14, 52, 22], fill=(250, 204, 21, 255))
    elif kind == 'tome_of_traits':
        # Ornate open purple/gold book
        d.rounded_rectangle([12, 14, 52, 50], radius=5, fill=(br, bg, bb, 255), outline=(250, 204, 21, 255), width=3)
        d.line([(32, 14), (32, 50)], fill=(250, 204, 21, 255), width=2)
        d.polygon([(32, 21), (39, 32), (32, 43), (25, 32)], fill=(ar, ag, ab, 255))
        d.rectangle([16, 22, 24, 25], fill=(254, 240, 138, 220))
        d.rectangle([16, 29, 24, 32], fill=(254, 240, 138, 220))
        d.rectangle([40, 22, 48, 25], fill=(254, 240, 138, 220))
        d.rectangle([40, 29, 48, 32], fill=(254, 240, 138, 220))
    elif kind == 'masterwork_upgrade':
        # Radiant golden anvil + star burst
        d.polygon([(14, 34), (50, 34), (44, 48), (20, 48)], fill=(120, 53, 15, 255), outline=(254, 240, 138, 255), width=2)
        d.polygon([(32, 10), (36, 22), (48, 24), (38, 30), (41, 41), (32, 34), (23, 41), (26, 30), (16, 24), (28, 22)],
                  fill=(254, 240, 138, 255), outline=(ar, ag, ab, 255))
    final = draw_frame(img, accent_hex, '#FEF08A', corner_style='radiant' if kind == 'masterwork_upgrade' else 'gem')
    final.save(ITEMS_DIR / f'{item_id}.png')


def main():
    radiant_pairs = [
        ('rad_deathblade', 'deathblade'),
        ('rad_edge_of_night', 'edge_of_night'),
        ('rad_steraks_gage', 'steraks_gage'),
        ('rad_red_buff', 'red_buff'),
        ('rad_statikk_shiv', 'statikk_shiv'),
        ('rad_runaans', 'runaans'),
        ('rad_last_whisper', 'last_whisper'),
        ('rad_crownguard', 'crownguard'),
        ('rad_ionic_spark', 'ionic_spark'),
        ('rad_morellonomicon', 'morellonomicon'),
        ('rad_protectors_vow', 'protectors_vow'),
        ('rad_adaptive_helm', 'adaptive_helm'),
        ('rad_hand_of_justice', 'hand_of_justice'),
        ('rad_steadfast_heart', 'steadfast_heart'),
        ('rad_evenshroud', 'evenshroud'),
        ('rad_quicksilver', 'quicksilver'),
        ('rad_guardbreaker', 'guardbreaker'),
        ('rad_thiefs_gloves', 'thiefs_gloves'),
    ]
    for rid, bid in radiant_pairs:
        make_radiant(rid, bid)

    artifacts = [
        ('art_rapid_firecannon', 'bow', '#FDE047'),
        ('art_wits_end', 'runaans', '#A855F7'),
        ('art_lich_bane', 'statikk_shiv', '#38BDF8'),
        ('art_fishbones', 'last_whisper', '#FB7185'),
        ('art_blighting_jewel', 'morellonomicon', '#C084FC'),
        ('art_innervating_locket', 'redemption', '#4ADE80'),
        ('art_eternal_winter', 'vest', '#7DD3FC'),
        ('art_unending_despair', 'bramble_vest', '#6366F1'),
    ]
    for aid, bid, tint in artifacts:
        make_special(aid, bid, '#F97316', tint, tint, 'artifact', blend=0.34)

    supports = [
        ('sup_aegis', 'evenshroud', '#60A5FA'),
        ('sup_obsidian_cleaver', 'last_whisper', '#DC2626'),
        ('sup_moonstone', 'crownguard', '#E0F2FE'),
        ('sup_knights_vow', 'protectors_vow', '#F59E0B'),
    ]
    for sid, bid, tint in supports:
        make_special(sid, bid, '#34D399', tint, tint, 'support', blend=0.30)

    seasonals = [
        ('exo_repulsor_lantern', 'protectors_vow', '#06B6D4', '#FDE047'),
        ('shim_philosophers_stone', 'archangels', '#FACC15', '#A855F7'),
        ('shim_goldmancers_staff', 'jeweled_gauntlet', '#FACC15', '#38BDF8'),
        ('shim_diamond_hands', 'crownguard', '#FACC15', '#22D3EE'),
        ('zaun_robotic_arm', 'runaans', '#84CC16', '#38BDF8'),
        ('zaun_virulent_bioware', 'morellonomicon', '#84CC16', '#A855F7'),
        ('zaun_adaptive_implant', 'hand_of_justice', '#84CC16', '#FACC15'),
        ('zaun_hextech_exoskeleton', 'dragons_claw', '#84CC16', '#2DD4BF'),
        ('zaun_shimmer_injector', 'bloodthirster', '#84CC16', '#D946EF'),
        ('zaun_unstable_chemtech', 'sunfire', '#84CC16', '#EF4444'),
    ]
    for sid, bid, border, tint in seasonals:
        make_special(sid, bid, border, tint, tint, 'gem', blend=0.36)

    make_consumable('lesser_duplicator', '#0284C7', '#7DD3FC', 'lesser_duplicator')
    make_consumable('tome_of_traits', '#581C87', '#FACC15', 'tome_of_traits')
    make_consumable('masterwork_upgrade', '#92400E', '#F97316', 'masterwork_upgrade')

    # Verify all generated icons exist and have unique SHA-256 hashes
    all_ids = (
        [r[0] for r in radiant_pairs]
        + [a[0] for a in artifacts]
        + [s[0] for s in supports]
        + [s[0] for s in seasonals]
        + ['lesser_duplicator', 'tome_of_traits', 'masterwork_upgrade']
    )
    hashes = {}
    for iid in all_ids:
        p = ITEMS_DIR / f'{iid}.png'
        assert p.exists(), f"Missing {p}"
        h = hashlib.sha256(p.read_bytes()).hexdigest()
        assert h not in hashes, f"Hash collision between {iid} and {hashes[h]}"
        hashes[h] = iid

    print(f"OK generated {len(all_ids)} unique 64x64 item icons!")


if __name__ == '__main__':
    main()
