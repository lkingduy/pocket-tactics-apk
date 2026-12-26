#!/usr/bin/env python3
"""Generate 100% unique 64x64 RGBA icons for ALL 93 missing/shared special TFT items.

Uses official Riot Data Dragon 14.24.1 + CommunityDragon TFT icons where available,
enhanced with distinct high-craft category frames, tints, crests, and unique procedural
emblems/overlays so all 142 items in ItemsData.allItems have unique SHA-256 hashes.

Requires: pillow.
"""
import hashlib
import io
import json
import math
import os
import re
import urllib.request
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageOps

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'assets' / 'items'
OUT.mkdir(parents=True, exist_ok=True)
SIZE = 64

DD_VER = '14.24.1'
DD_IMG = f'https://ddragon.leagueoflegends.com/cdn/{DD_VER}/img/tft-item'
CD_BASE = 'https://raw.communitydragon.org/latest/game'
CD_JSON = 'https://raw.communitydragon.org/latest/cdragon/tft/en_us.json'

# Known Riot Data Dragon / local fallback mappings
DDRAGON_MAP = {
    'frying_pan': 'TFT_Item_FryingPan',
    'tacticians_cape': 'TFT_Item_TacticiansCape',
    'tacticians_shield': 'TFT_Item_TacticiansShield',
    # Artifacts
    'art_zhonyas': 'TFT_Item_Artifact_ZhonyasParadox',
    'art_deaths_defiance': 'TFT_Item_Artifact_DeathsDefiance',
    'art_manazane': 'TFT_Item_Artifact_Manazane',
    'art_moguls_mail': 'TFT_Item_Artifact_MogulsMail',
    'art_snipers_focus': 'TFT_Item_Artifact_SnipersFocus',
    'art_ludens': 'TFT_Item_Artifact_LudensTempest',
    'art_talisman_ascension': 'TFT_Item_Artifact_TalismanOfAscension',
    'art_hullcrusher': 'TFT_Item_Artifact_Hullcrusher',
    'art_gold_collector': 'TFT_Item_Artifact_TheCollector',
    'art_tricksters_glass': 'TFT_Item_Artifact_TrickstersGlass',
    'art_infinity_force': 'TFT_Item_Artifact_InfinityForce',
    'art_horizon_focus': 'TFT_Item_Artifact_HorizonFocus',
    'art_prowlers_claw': 'TFT_Item_Artifact_ProwlersClaw',
    'art_silvermere_dawn': 'TFT_Item_Artifact_SilvermereDawn',
    # Support
    'sup_zekes': 'TFT_Item_ZekesHerald',
    'sup_locket': 'TFT_Item_LocketOfTheIronSolari',
    'sup_chalice': 'TFT_Item_Chalice',
    'sup_zephyr': 'TFT_Item_Zephyr',
    'sup_shroud': 'TFT_Item_Shroud',
    'sup_randuins': 'TFT_Item_RanduinsOmen',
    'sup_banshees': 'TFT_Item_BansheesClaw',
    'sup_virtue': 'TFT_Item_AegisOfTheLegion',
    # Shimmerscale
    'shim_dravens_axe': 'TFT7_Item_ShimmerscaleDravensAxe',
    'shim_gamblers_blade': 'TFT7_Item_ShimmerscaleGamblersBlade',
    'shim_crown_champions': 'TFT7_Item_ShimmerscaleCrownOfChampions',
    'shim_needlessly_big_gem': 'TFT7_Item_ShimmerscaleNeedlesslyBigGem',
    'shim_moguls_mail': 'TFT7_Item_ShimmerscaleMogulsMail',
    'shim_determined_investor': 'TFT7_Item_ShimmerscaleDeterminedInvestor',
    # Radiant
    'rad_bloodthirster': 'TFT5_Item_BloodthirsterRadiant',
    'rad_guinsoo': 'TFT5_Item_GuinsoosRagebladeRadiant',
    'rad_infinity_edge': 'TFT5_Item_InfinityEdgeRadiant',
    'rad_rabadons': 'TFT5_Item_RabadonsDeathcapRadiant',
    'rad_jeweled_gauntlet': 'TFT5_Item_JeweledGauntletRadiant',
    'rad_spear_shojin': 'TFT5_Item_SpearOfShojinRadiant',
    'rad_blue_buff': 'TFT5_Item_BlueBuffRadiant',
    'rad_warmogs': 'TFT5_Item_WarmogsArmorRadiant',
    'rad_gargoyle': 'TFT5_Item_GargoyleStoneplateRadiant',
    'rad_bramble': 'TFT5_Item_BrambleVestRadiant',
    'rad_dragons_claw': 'TFT5_Item_DragonsClawRadiant',
    'rad_gunblade': 'TFT5_Item_HextechGunbladeRadiant',
    'rad_titans': 'TFT5_Item_TitansResolveRadiant',
    'rad_nashors': 'TFT5_Item_LeviathanRadiant',
    'rad_giantslayer': 'TFT5_Item_GiantSlayerRadiant',
    'rad_sunfire': 'TFT5_Item_SunfireCapeRadiant',
    'rad_archangels': 'TFT5_Item_ArchangelsStaffRadiant',
    'rad_redemption': 'TFT5_Item_RedemptionRadiant',
}

# CommunityDragon name search keywords for newer seasonal items
CDRAGON_KEYWORDS = {
    'ink_bombardment': ['tattoo of bombardment'],
    'ink_fury': ['tattoo of fury'],
    'ink_protection': ['tattoo of protection'],
    'ink_vitality': ['tattoo of vitality'],
    'ink_toxin': ['tattoo of toxin'],
    'ink_force': ['tattoo of force'],
    'chem_executioners_chainblade': ['executioner\'s chainblade', 'chainblade'],
    'chem_flesh_ripper': ['flesh ripper'],
    'chem_shimmer_bloom': ['shimmer bloom'],
    'chem_pill_armor': ['pillaged armor', 'chemtank', 'diminishing'],
    'chem_volatile_flask': ['volatile', 'virulent'],
    'chem_dimensional_heirloom': ['dimensional heirloom'],
    'exo_pulse_stabilizer': ['pulse stabilizer'],
    'exo_cybercoil': ['cybercoil'],
    'exo_flux_capacitor': ['flux capacitor'],
    'exo_holobow': ['holobow'],
    'exo_chassis': ['chassis', 'repulsor'],
    'exo_hyper_fangs': ['hyper fangs'],
    'frying_pan': ['frying pan'],
    'tacticians_cape': ['tactician\'s cape'],
    'tacticians_shield': ['tactician\'s shield'],
    'art_zhonyas': ['zhonya\'s paradox'],
    'art_deaths_defiance': ['death\'s defiance'],
    'art_manazane': ['manazane'],
    'art_moguls_mail': ['mogul\'s mail'],
    'art_snipers_focus': ['sniper\'s focus'],
    'art_ludens': ['luden\'s tempest'],
    'art_talisman_ascension': ['talisman of ascension'],
    'art_hullcrusher': ['hullcrusher'],
    'art_gold_collector': ['the collector'],
    'art_tricksters_glass': ['trickster\'s glass'],
    'art_infinity_force': ['infinity force'],
    'art_horizon_focus': ['horizon focus'],
    'art_prowlers_claw': ['prowler\'s claw'],
    'art_silvermere_dawn': ['silvermere dawn'],
    'sup_zekes': ['zeke\'s herald'],
    'sup_locket': ['locket of the iron solari'],
    'sup_chalice': ['chalice of power'],
    'sup_zephyr': ['zephyr'],
    'sup_shroud': ['shroud of stillness'],
    'sup_randuins': ['randuin\'s omen'],
    'sup_banshees': ['banshee\'s veil'],
    'sup_virtue': ['virtue of the martyr'],
    'shim_dravens_axe': ['draven\'s axe'],
    'shim_gamblers_blade': ['gambler\'s blade'],
    'shim_crown_champions': ['crown of champions'],
    'shim_needlessly_big_gem': ['needlessly big gem'],
    'shim_moguls_mail': ['mogul\'s mail'],
    'shim_determined_investor': ['determined investor'],
}

HEX_RE = re.compile(r'^#([0-9a-fA-F]{6})$')


def hex_rgb(h: str):
    m = HEX_RE.match(h.strip())
    if not m:
        return (245, 158, 11)
    s = m.group(1)
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16))


def fetch_bytes(url: str, timeout: int = 8) -> bytes | None:
    try:
        req = urllib.request.Request(url, headers={'User-Agent': 'PocketTactics/6.1'})
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            if resp.status == 200:
                return resp.read()
    except Exception:
        return None
    return None


def load_cdragon_index() -> dict[str, str]:
    """Map lowercase item name -> icon URL from CommunityDragon."""
    print('Fetching CommunityDragon TFT item index...')
    raw = fetch_bytes(CD_JSON, timeout=25)
    if not raw:
        print('  [warn] CommunityDragon JSON unavailable; using DDragon + local assets.')
        return {}
    try:
        data = json.loads(raw.decode('utf-8'))
    except Exception as e:
        print(f'  [warn] CDragon parse failed: {e}')
        return {}
    idx = {}
    for item in data.get('items', []):
        name = (item.get('name') or '').strip().lower()
        icon = (item.get('icon') or '').strip()
        if name and icon:
            tex = icon.lower().replace('.tex', '.png').replace('.dds', '.png')
            if not tex.startswith('http'):
                tex = f'{CD_BASE}/{tex.lstrip("/")}'
            if name not in idx:
                idx[name] = tex
    print(f'  Loaded {len(idx)} CDragon item icons.')
    return idx


def load_local_icon(icon_key: str) -> Image.Image:
    p = OUT / f'{icon_key}.png'
    if p.exists():
        return Image.open(p).convert('RGBA').resize((SIZE, SIZE), Image.Resampling.LANCZOS)
    img = Image.new('RGBA', (SIZE, SIZE), (30, 41, 59, 255))
    return img


def try_fetch_item_art(item_id: str, cd_index: dict[str, str]) -> tuple[Image.Image | None, str]:
    # 1. Try Data Dragon directly
    dd_key = DDRAGON_MAP.get(item_id)
    if dd_key:
        b = fetch_bytes(f'{DD_IMG}/{dd_key}.png', timeout=8)
        if b:
            try:
                img = Image.open(io.BytesIO(b)).convert('RGBA').resize((SIZE, SIZE), Image.Resampling.LANCZOS)
                return img, f'dd:{dd_key}'
            except Exception:
                pass
    # 2. Try CommunityDragon keyword lookup
    kws = CDRAGON_KEYWORDS.get(item_id, [])
    for kw in kws:
        if kw in cd_index:
            b = fetch_bytes(cd_index[kw], timeout=8)
            if b:
                try:
                    img = Image.open(io.BytesIO(b)).convert('RGBA').resize((SIZE, SIZE), Image.Resampling.LANCZOS)
                    return img, f'cd:{kw}'
                except Exception:
                    pass
        for cname, curl in cd_index.items():
            if kw in cname and 'radiant' not in cname:
                b = fetch_bytes(curl, timeout=8)
                if b:
                    try:
                        img = Image.open(io.BytesIO(b)).convert('RGBA').resize((SIZE, SIZE), Image.Resampling.LANCZOS)
                        return img, f'cd_sub:{cname}'
                    except Exception:
                        pass
    return None, 'local'


def tint_image(img: Image.Image, rgb: tuple[int, int, int], strength: float = 0.35) -> Image.Image:
    base = img.convert('RGBA')
    gray = ImageOps.grayscale(base.convert('RGB'))
    colored = ImageOps.colorize(gray, black=(12, 16, 26), white=rgb).convert('RGBA')
    colored.putalpha(base.split()[3])
    return Image.blend(base, colored, strength)


def draw_star(draw: ImageDraw.ImageDraw, cx: float, cy: float, r_out: float, r_in: float, fill):
    pts = []
    for i in range(8):
        ang = i * math.pi / 4 - math.pi / 2
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + math.cos(ang) * r, cy + math.sin(ang) * r))
    draw.polygon(pts, fill=fill)


def frame_radiant(img: Image.Image, accent_rgb: tuple[int, int, int]) -> Image.Image:
    canvas = Image.new('RGBA', (SIZE, SIZE), (255, 250, 220, 255))
    inner = img.resize((SIZE - 10, SIZE - 10), Image.Resampling.LANCZOS)
    inner = ImageEnhance.Brightness(inner).enhance(1.18)
    inner = ImageEnhance.Color(inner).enhance(1.22)
    inner = ImageEnhance.Contrast(inner).enhance(1.08)
    # Soft warm-gold inner bloom
    glow = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.rectangle([2, 2, SIZE - 3, SIZE - 3], outline=(254, 240, 138, 255), width=6)
    glow = glow.filter(ImageFilter.GaussianBlur(3))
    canvas.alpha_composite(glow)
    canvas.alpha_composite(inner, (5, 5))
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=8, outline=(254, 249, 195, 255), width=3)
    d.rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], radius=5, outline=accent_rgb + (235,), width=2)
    draw_star(d, 10, 10, 7, 2.2, (255, 255, 255, 255))
    draw_star(d, SIZE - 11, SIZE - 11, 5.5, 1.8, (254, 240, 138, 255))
    return canvas


def frame_shadow(img: Image.Image, accent_rgb: tuple[int, int, int]) -> Image.Image:
    corrupted = tint_image(img, (16, 185, 129), 0.42)
    corrupted = tint_image(corrupted, (126, 34, 206), 0.28)
    corrupted = ImageEnhance.Contrast(corrupted).enhance(1.28)
    canvas = Image.new('RGBA', (SIZE, SIZE), (15, 8, 28, 255))
    inner = corrupted.resize((SIZE - 10, SIZE - 10), Image.Resampling.LANCZOS)
    canvas.alpha_composite(inner, (5, 5))
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=7, outline=(168, 85, 247, 255), width=3)
    d.rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], radius=5, outline=(16, 185, 129, 220), width=2)
    # Dark obsidian cracks / shadow wisps at corners
    d.polygon([(0, 0), (14, 0), (0, 14)], fill=(88, 28, 135, 255))
    d.polygon([(SIZE, 0), (SIZE - 14, 0), (SIZE, 14)], fill=(6, 78, 59, 255))
    d.line([(6, 6), (14, 12)], fill=(192, 132, 252, 255), width=2)
    d.line([(SIZE - 6, SIZE - 6), (SIZE - 16, SIZE - 10)], fill=accent_rgb + (255,), width=2)
    return canvas


def frame_artifact(img: Image.Image, accent_rgb: tuple[int, int, int], item_id: str) -> Image.Image:
    canvas = Image.new('RGBA', (SIZE, SIZE), (38, 20, 10, 255))
    inner = img.resize((SIZE - 10, SIZE - 10), Image.Resampling.LANCZOS)
    if item_id == 'art_moguls_mail':
        inner = tint_image(inner, (234, 88, 12), 0.25)
    canvas.alpha_composite(inner, (5, 5))
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=6, outline=(249, 115, 22, 255), width=3)
    d.rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], radius=4, outline=(124, 45, 18, 255), width=2)
    # Hammered forge corner rivets
    for rx, ry in [(6, 6), (SIZE - 7, 6), (6, SIZE - 7), (SIZE - 7, SIZE - 7)]:
        d.ellipse([rx - 3, ry - 3, rx + 3, ry + 3], fill=(254, 215, 170, 255), outline=(124, 45, 18, 255))
    d.ellipse([SIZE - 13, 4, SIZE - 5, 12], fill=accent_rgb + (255,))
    return canvas


def frame_support(img: Image.Image, accent_rgb: tuple[int, int, int]) -> Image.Image:
    canvas = Image.new('RGBA', (SIZE, SIZE), (10, 38, 36, 255))
    inner = img.resize((SIZE - 10, SIZE - 10), Image.Resampling.LANCZOS)
    canvas.alpha_composite(inner, (5, 5))
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=9, outline=(52, 211, 153, 255), width=3)
    d.rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], radius=6, outline=accent_rgb + (220,), width=2)
    # Support diamond crest at top center
    cx = SIZE // 2
    d.polygon([(cx, 0), (cx + 6, 5), (cx, 10), (cx - 6, 5)], fill=(167, 243, 208, 255), outline=(6, 95, 70, 255))
    return canvas


def frame_shimmerscale(img: Image.Image, accent_rgb: tuple[int, int, int], item_id: str) -> Image.Image:
    canvas = Image.new('RGBA', (SIZE, SIZE), (48, 34, 6, 255))
    inner = img.resize((SIZE - 10, SIZE - 10), Image.Resampling.LANCZOS)
    inner = ImageEnhance.Color(inner).enhance(1.15)
    if item_id == 'shim_moguls_mail':
        inner = tint_image(inner, (250, 204, 21), 0.34)
    canvas.alpha_composite(inner, (5, 5))
    d = ImageDraw.Draw(canvas)
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=8, outline=(250, 204, 21, 255), width=3)
    d.rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], radius=5, outline=(254, 249, 195, 255), width=1)
    # Dragon-scale corner gems
    for cx, cy in [(8, 8), (SIZE - 9, 8)]:
        d.polygon([(cx, cy - 5), (cx + 5, cy), (cx, cy + 5), (cx - 5, cy)], fill=(254, 240, 138, 255), outline=(146, 64, 14, 255))
    d.ellipse([SIZE - 14, SIZE - 14, SIZE - 5, SIZE - 5], fill=accent_rgb + (255,), outline=(255, 255, 255, 255))
    return canvas


def draw_ink_motif(d: ImageDraw.ImageDraw, item_id: str, c_rgb, a_rgb):
    cx, cy = SIZE // 2, SIZE // 2
    if item_id == 'ink_bombardment':
        for dy in (-10, 0, 10):
            d.line([(16, cy + dy), (44, cy + dy - 4)], fill=a_rgb + (255,), width=3)
            d.polygon([(48, cy + dy - 4), (40, cy + dy - 9), (40, cy + dy + 1)], fill=c_rgb + (255,))
    elif item_id == 'ink_fury':
        for dx in (-10, 0, 10):
            d.arc([cx + dx - 10, 14, cx + dx + 10, 50], 290, 70, fill=c_rgb + (255,), width=4)
        d.polygon([(cx - 4, 14), (cx + 6, 30), (cx - 6, 30), (cx + 4, 50)], fill=a_rgb + (255,))
    elif item_id == 'ink_protection':
        d.polygon([(cx, 12), (48, 20), (44, 42), (cx, 52), (20, 42), (16, 20)], fill=(15, 23, 42, 220), outline=c_rgb + (255,), width=3)
        d.polygon([(cx, 20), (38, 26), (36, 38), (cx, 44), (28, 38), (26, 26)], fill=a_rgb + (210,))
    elif item_id == 'ink_vitality':
        for ang in range(0, 360, 60):
            rad = math.radians(ang)
            px = cx + math.cos(rad) * 12
            py = cy + math.sin(rad) * 12
            d.ellipse([px - 7, py - 7, px + 7, py + 7], fill=c_rgb + (210,), outline=a_rgb + (255,))
        d.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=a_rgb + (255,))
    elif item_id == 'ink_toxin':
        d.arc([16, 16, 48, 48], 0, 300, fill=c_rgb + (255,), width=6)
        d.ellipse([36, 18, 46, 28], fill=a_rgb + (255,))
        d.ellipse([24, 34, 36, 46], fill=a_rgb + (235,))
    else:  # ink_force
        d.polygon([(18, 24), (36, 14), (48, 28), (38, 46), (22, 46), (14, 34)], fill=c_rgb + (230,), outline=a_rgb + (255,), width=3)
        d.line([(20, 34), (44, 24)], fill=(255, 255, 255, 230), width=3)


def frame_inkshadow(img: Image.Image, item_id: str, c_rgb, a_rgb, authentic: bool) -> Image.Image:
    canvas = Image.new('RGBA', (SIZE, SIZE), (18, 12, 16, 255))
    d = ImageDraw.Draw(canvas)
    if authentic:
        inner = img.resize((SIZE - 10, SIZE - 10), Image.Resampling.LANCZOS)
        canvas.alpha_composite(inner, (5, 5))
    else:
        inner = tint_image(img, c_rgb, 0.50).resize((SIZE - 12, SIZE - 12), Image.Resampling.LANCZOS)
        canvas.alpha_composite(inner, (6, 6))
        d.rectangle([5, 5, SIZE - 6, SIZE - 6], fill=(12, 10, 14, 150))
        draw_ink_motif(d, item_id, c_rgb, a_rgb)
    # Calligraphy crimson-obsidian brush frame
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=5, outline=(220, 38, 38, 255), width=3)
    d.rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], radius=3, outline=a_rgb + (235,), width=2)
    return canvas


def frame_chembaron(img: Image.Image, item_id: str, c_rgb, a_rgb, authentic: bool) -> Image.Image:
    canvas = Image.new('RGBA', (SIZE, SIZE), (10, 24, 10, 255))
    inner = img.resize((SIZE - 10, SIZE - 10), Image.Resampling.LANCZOS)
    if not authentic:
        inner = tint_image(inner, (132, 204, 22), 0.45)
        inner = tint_image(inner, a_rgb, 0.25)
    canvas.alpha_composite(inner, (5, 5))
    d = ImageDraw.Draw(canvas)
    if not authentic:
        # Distinctive Zaun toxic vial / hazard badge per item
        cx, cy = SIZE // 2, SIZE // 2
        if 'flask' in item_id:
            d.polygon([(cx - 4, 14), (cx + 4, 14), (cx + 12, 42), (cx - 12, 42)], fill=a_rgb + (180,), outline=(132, 204, 22, 255), width=2)
        elif 'bloom' in item_id:
            d.ellipse([cx - 11, cy - 11, cx + 11, cy + 11], fill=(217, 70, 239, 175), outline=(132, 204, 22, 255), width=2)
        elif 'chainblade' in item_id:
            d.line([(16, 48), (48, 16)], fill=(132, 204, 22, 255), width=5)
            d.line([(16, 48), (48, 16)], fill=a_rgb + (255,), width=2)
        elif 'ripper' in item_id:
            d.arc([14, 14, 50, 50], 200, 350, fill=(239, 68, 68, 255), width=5)
        elif 'pill_armor' in item_id:
            d.rounded_rectangle([18, 16, 46, 48], radius=8, outline=(132, 204, 22, 255), width=3)
        else:
            d.polygon([(cx, 12), (48, cy), (cx, 52), (16, cy)], outline=(217, 70, 239, 255), width=3)
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=6, outline=(132, 204, 22, 255), width=3)
    d.rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], radius=4, outline=(217, 70, 239, 230), width=2)
    return canvas


def frame_exotech(img: Image.Image, item_id: str, c_rgb, a_rgb, authentic: bool) -> Image.Image:
    canvas = Image.new('RGBA', (SIZE, SIZE), (6, 20, 38, 255))
    inner = img.resize((SIZE - 10, SIZE - 10), Image.Resampling.LANCZOS)
    if not authentic:
        inner = tint_image(inner, (6, 182, 212), 0.45)
        inner = tint_image(inner, a_rgb, 0.25)
    canvas.alpha_composite(inner, (5, 5))
    d = ImageDraw.Draw(canvas)
    # Cyber holographic corner brackets + unique node mark
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=4, outline=(6, 182, 212, 255), width=3)
    d.rounded_rectangle([4, 4, SIZE - 5, SIZE - 5], radius=2, outline=a_rgb + (220,), width=1)
    for (x, y, dx, dy) in [(2, 2, 12, 12), (SIZE - 3, 2, -12, 12), (2, SIZE - 3, 12, -12), (SIZE - 3, SIZE - 3, -12, -12)]:
        d.line([(x, y), (x + dx, y)], fill=(224, 242, 254, 255), width=2)
        d.line([(x, y), (x, y + dy)], fill=(224, 242, 254, 255), width=2)
    if not authentic:
        cx, cy = SIZE // 2, SIZE // 2
        if 'stabilizer' in item_id:
            d.line([(12, cy), (22, cy), (26, 18), (34, 46), (40, cy), (52, cy)], fill=(250, 204, 21, 255), width=2)
        elif 'cybercoil' in item_id:
            d.ellipse([18, 18, 46, 46], outline=(56, 189, 248, 255), width=3)
        elif 'capacitor' in item_id:
            d.line([(26, 16), (26, 48)], fill=(168, 85, 247, 255), width=4)
            d.line([(38, 16), (38, 48)], fill=(34, 211, 238, 255), width=4)
        elif 'holobow' in item_id:
            d.arc([16, 12, 46, 52], 270, 90, fill=(236, 72, 153, 255), width=3)
        elif 'chassis' in item_id:
            d.polygon([(cx, 14), (48, 24), (44, 46), (cx, 52), (20, 46), (16, 24)], outline=(34, 197, 94, 255), width=3)
        else:
            d.polygon([(20, 18), (28, 46), (32, 30)], fill=(249, 115, 22, 255))
            d.polygon([(44, 18), (36, 46), (32, 30)], fill=(254, 215, 170, 255))
    return canvas


def make_emblem(comp_id: str, is_pan: bool, accent_rgb: tuple[int, int, int]) -> Image.Image:
    """Create a distinct 64x64 Spatula or Frying Pan emblem with embedded component icon."""
    canvas = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    cx = SIZE // 2

    if not is_pan:
        # Ornate Golden Shield Crest (Spatula Emblem)
        outer = [(cx, 4), (56, 14), (52, 42), (cx, 60), (12, 42), (8, 14)]
        inner = [(cx, 9), (51, 17), (47, 39), (cx, 54), (17, 39), (13, 17)]
        d.polygon(outer, fill=(250, 204, 21, 255), outline=(120, 53, 15, 255), width=2)
        d.polygon(inner, fill=tuple(max(0, c // 3) for c in accent_rgb) + (255,), outline=accent_rgb + (255,), width=2)
        # Golden Spatula crown notch on top
        d.rectangle([cx - 5, 1, cx + 5, 9], fill=(254, 240, 138, 255), outline=(146, 64, 14, 255))
    else:
        # Distinct Octagonal Cobalt-Bronze Crest (Frying Pan Emblem)
        outer = [(20, 4), (44, 4), (58, 18), (58, 44), (44, 58), (20, 58), (6, 44), (6, 18)]
        inner = [(22, 9), (42, 9), (53, 20), (53, 42), (42, 53), (22, 53), (11, 42), (11, 20)]
        d.polygon(outer, fill=(56, 189, 248, 255), outline=(15, 23, 42, 255), width=2)
        d.polygon(inner, fill=tuple(max(0, c // 4) for c in accent_rgb) + (255,), outline=(245, 158, 11, 255), width=2)
        # Pan handle sticking out top-right corner
        d.line([(46, 14), (59, 3)], fill=(250, 204, 21, 255), width=5)
        d.line([(46, 14), (59, 3)], fill=(120, 53, 15, 255), width=1)

    comp = load_local_icon(comp_id).resize((30, 30), Image.Resampling.LANCZOS)
    comp = tint_image(comp, accent_rgb, 0.25)
    canvas.alpha_composite(comp, ((SIZE - 30) // 2, (SIZE - 30) // 2 + 1))

    # Crisp corner jewel
    d.polygon([(cx, 50), (cx + 5, 55), (cx, 60), (cx - 5, 55)], fill=accent_rgb + (255,), outline=(255, 255, 255, 230))
    return canvas


def make_frying_pan_fallback() -> Image.Image:
    canvas = Image.new('RGBA', (SIZE, SIZE), (26, 20, 12, 255))
    d = ImageDraw.Draw(canvas)
    d.line([(38, 26), (56, 8)], fill=(180, 83, 9, 255), width=8)
    d.line([(38, 26), (56, 8)], fill=(254, 240, 138, 255), width=4)
    d.ellipse([10, 20, 46, 54], fill=(245, 158, 11, 255), outline=(120, 53, 15, 255), width=3)
    d.ellipse([15, 25, 41, 49], fill=(180, 83, 9, 255))
    d.arc([16, 26, 40, 48], 200, 320, fill=(254, 249, 195, 255), width=3)
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=8, outline=(245, 158, 11, 255), width=2)
    return canvas


def make_cape_fallback() -> Image.Image:
    base = load_local_icon('tacticians_crown')
    canvas = Image.new('RGBA', (SIZE, SIZE), (10, 24, 48, 255))
    d = ImageDraw.Draw(canvas)
    d.polygon([(14, 14), (50, 14), (56, 54), (32, 46), (8, 54)], fill=(14, 165, 233, 255), outline=(250, 204, 21, 255), width=3)
    inner = tint_image(base, (56, 189, 248), 0.30).resize((32, 32), Image.Resampling.LANCZOS)
    canvas.alpha_composite(inner, (16, 14))
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=8, outline=(56, 189, 248, 255), width=3)
    return canvas


def make_shield_fallback() -> Image.Image:
    base = load_local_icon('tacticians_crown')
    canvas = Image.new('RGBA', (SIZE, SIZE), (8, 32, 22, 255))
    d = ImageDraw.Draw(canvas)
    d.polygon([(32, 6), (54, 16), (48, 44), (32, 58), (16, 44), (10, 16)], fill=(16, 185, 129, 255), outline=(250, 204, 21, 255), width=3)
    inner = tint_image(base, (34, 197, 94), 0.30).resize((30, 30), Image.Resampling.LANCZOS)
    canvas.alpha_composite(inner, (17, 16))
    d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=8, outline=(34, 197, 94, 255), width=3)
    return canvas


def parse_dart_items(path: Path) -> list[dict]:
    text = path.read_text(encoding='utf-8')
    blocks = re.findall(r'ItemDefinition\((.*?)\n\s*\),', text, re.S)
    items = []
    for b in blocks:
        m_id = re.search(r"id:\s*'([^']+)'", b)
        if not m_id:
            continue
        m_ic = re.search(r"iconKey:\s*'([^']+)'", b)
        m_cl = re.search(r"colorHex:\s*'([^']+)'", b)
        m_ac = re.search(r"accentHex:\s*'([^']+)'", b)
        m_em = re.search(r"emblemComponent:\s*'([^']+)'", b)
        items.append({
            'id': m_id.group(1),
            'iconKey': m_ic.group(1) if m_ic else 'emblem_gold',
            'colorHex': m_cl.group(1) if m_cl else '#F59E0B',
            'accentHex': m_ac.group(1) if m_ac else '#FFFFFF',
            'emblemComponent': m_em.group(1) if m_em else None,
        })
    return items


def main():
    core_items = parse_dart_items(ROOT / 'lib' / 'data' / 'items_data.dart')
    seasonal_items = parse_dart_items(ROOT / 'lib' / 'data' / 'seasonal_items_data.dart')
    all_items = core_items + seasonal_items
    print(f'Parsed {len(core_items)} core + {len(seasonal_items)} seasonal = {len(all_items)} items.')

    cd_index = load_cdragon_index()

    stats = {'fetched': 0, 'styled': 0, 'emblem': 0}

    # 1. Spatula Emblems (8)
    for item in core_items:
        iid = item['id']
        if iid.startswith('emblem_'):
            comp = item['emblemComponent'] or iid.replace('emblem_', '')
            img = make_emblem(comp, is_pan=False, accent_rgb=hex_rgb(item['accentHex']))
            img.save(OUT / f'{iid}.png')
            stats['emblem'] += 1

    # 2. All 85 Seasonal / Special items
    for item in seasonal_items:
        iid = item['id']
        c_rgb = hex_rgb(item['colorHex'])
        a_rgb = hex_rgb(item['accentHex'])

        if iid.startswith('emblem_pan_'):
            comp = item['emblemComponent'] or iid.replace('emblem_pan_', '')
            img = make_emblem(comp, is_pan=True, accent_rgb=a_rgb)
            img.save(OUT / f'{iid}.png')
            stats['emblem'] += 1
            continue

        fetched, src = try_fetch_item_art(iid, cd_index)
        authentic = fetched is not None
        if authentic:
            stats['fetched'] += 1
            base = fetched
        else:
            base = load_local_icon(item['iconKey'])

        if iid == 'frying_pan':
            img = base if authentic else make_frying_pan_fallback()
            if authentic:
                d = ImageDraw.Draw(img)
                d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=6, outline=(245, 158, 11, 255), width=2)
        elif iid == 'tacticians_cape':
            img = base if authentic else make_cape_fallback()
            if authentic:
                d = ImageDraw.Draw(img)
                d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=7, outline=(56, 189, 248, 255), width=2)
        elif iid == 'tacticians_shield':
            img = base if authentic else make_shield_fallback()
            if authentic:
                d = ImageDraw.Draw(img)
                d.rounded_rectangle([1, 1, SIZE - 2, SIZE - 2], radius=7, outline=(34, 197, 94, 255), width=2)
        elif iid.startswith('rad_'):
            img = frame_radiant(base, a_rgb)
        elif iid.startswith('shd_'):
            img = frame_shadow(base, a_rgb)
        elif iid.startswith('art_'):
            img = frame_artifact(base, a_rgb, iid)
        elif iid.startswith('sup_'):
            img = frame_support(base, a_rgb)
        elif iid.startswith('shim_'):
            img = frame_shimmerscale(base, a_rgb, iid)
        elif iid.startswith('ink_'):
            img = frame_inkshadow(base, iid, c_rgb, a_rgb, authentic)
        elif iid.startswith('chem_'):
            img = frame_chembaron(base, iid, c_rgb, a_rgb, authentic)
        elif iid.startswith('exo_'):
            img = frame_exotech(base, iid, c_rgb, a_rgb, authentic)
        else:
            img = frame_shimmerscale(base, a_rgb, iid)

        img.save(OUT / f'{iid}.png')
        stats['styled'] += 1
        print(f'  [{src:22s}] {iid}.png')

    print(f'Generation complete: {stats}')

    # 3. Strict verification: ALL 142 items exist, are valid RGBA, and have UNIQUE SHA-256!
    hashes: dict[str, list[str]] = {}
    missing = []
    for item in all_items:
        iid = item['id']
        p = OUT / f'{iid}.png'
        if not p.exists():
            missing.append(iid)
            continue
        im = Image.open(p)
        assert im.size[0] >= 16 and im.size[1] >= 16, f'Bad size for {iid}: {im.size}'
        h = hashlib.sha256(p.read_bytes()).hexdigest()
        hashes.setdefault(h, []).append(iid)

    dups = {h: ids for h, ids in hashes.items() if len(ids) > 1}
    print(f'Verification: {len(all_items) - len(missing)}/{len(all_items)} present, '
          f'{len(hashes)} unique SHA-256 hashes, {len(dups)} duplicate groups.')
    if missing:
        raise SystemExit(f'MISSING ICONS: {missing}')
    if dups:
        raise SystemExit(f'DUPLICATE ICONS: {dups}')
    print('ALL 142 ITEM ICONS VERIFIED UNIQUE!')


if __name__ == '__main__':
    main()
