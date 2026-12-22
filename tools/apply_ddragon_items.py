#!/usr/bin/env python3
"""Fetch authentic TFT item icons from Riot Data Dragon 14.24.1 and pixelize to 32x32.

Fan project only; art (c) Riot Games. Requires: pillow.
"""
import io
import json
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw, ImageEnhance

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'assets/items'
DD_VER = '14.24.1'
DD_JSON = f'https://ddragon.leagueoflegends.com/cdn/{DD_VER}/data/en_US/tft-item.json'
DD_IMG = f'https://ddragon.leagueoflegends.com/cdn/{DD_VER}/img/tft-item'

# Exact local_id -> Riot Data Dragon 14.24.1 internal key mapping.
ITEM_MAP = {
    # 9 base components
    'sword': 'TFT_Item_BFSword',
    'bow': 'TFT_Item_RecurveBow',
    'rod': 'TFT_Item_NeedlesslyLargeRod',
    'tear': 'TFT_Item_TearOfTheGoddess',
    'vest': 'TFT_Item_ChainVest',
    'cloak': 'TFT_Item_NegatronCloak',
    'belt': 'TFT_Item_GiantsBelt',
    'glove': 'TFT_Item_SparringGloves',
    'spatula': 'TFT_Item_Spatula',
    # 36 combined items (watch Riot's legacy internal names!)
    'deathblade': 'TFT_Item_Deathblade',
    'giantslayer': 'TFT_Item_MadredsBloodrazor',
    'hextech_gunblade': 'TFT_Item_HextechGunblade',
    'spear_shojin': 'TFT_Item_SpearOfShojin',
    'edge_of_night': 'TFT_Item_GuardianAngel',
    'bloodthirster': 'TFT_Item_Bloodthirster',
    'steraks_gage': 'TFT_Item_SteraksGage',
    'infinity_edge': 'TFT_Item_InfinityEdge',
    'red_buff': 'TFT_Item_RapidFireCannon',        # Red Buff!
    'guinsoo': 'TFT_Item_GuinsoosRageblade',
    'statikk_shiv': 'TFT_Item_StatikkShiv',
    'titans_resolve': 'TFT_Item_TitansResolve',
    'runaans': 'TFT_Item_RunaansHurricane',
    'nashors': 'TFT_Item_Leviathan',
    'last_whisper': 'TFT_Item_LastWhisper',
    'rabadons': 'TFT_Item_RabadonsDeathcap',
    'archangels': 'TFT_Item_ArchangelsStaff',
    'crownguard': 'TFT_Item_Crownguard',
    'ionic_spark': 'TFT_Item_IonicSpark',
    'morellonomicon': 'TFT_Item_Morellonomicon',
    'jeweled_gauntlet': 'TFT_Item_JeweledGauntlet',
    'blue_buff': 'TFT_Item_BlueBuff',
    'protectors_vow': 'TFT_Item_FrozenHeart',
    'adaptive_helm': 'TFT_Item_AdaptiveHelm',
    'redemption': 'TFT_Item_Redemption',
    'hand_of_justice': 'TFT_Item_UnstableConcoction',
    'bramble_vest': 'TFT_Item_BrambleVest',
    'gargoyle': 'TFT_Item_GargoyleStoneplate',
    'sunfire': 'TFT_Item_RedBuff',                 # Sunfire Cape!
    'steadfast_heart': 'TFT_Item_NightHarvester',
    'dragons_claw': 'TFT_Item_DragonsClaw',
    'evenshroud': 'TFT_Item_SpectralGauntlet',
    'quicksilver': 'TFT_Item_Quicksilver',
    'warmogs': 'TFT_Item_WarmogsArmor',
    'guardbreaker': 'TFT_Item_PowerGauntlet',
    'thiefs_gloves': 'TFT_Item_ThiefsGloves',
    # Crown & Consumables
    'tacticians_crown': 'TFT_Item_ForceOfNature',
    'duplicator': 'TFT_Consumable_NeekosHelp',
    'remover': 'TFT_Consumable_ItemRemover',
    'reforger': 'TFT_Consumable_ItemReroller',
}

GOLD_FRAME_IDS = {'spatula', 'tacticians_crown', 'emblem_gold'}


def fetch(url: str) -> bytes:
    req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
    with urllib.request.urlopen(req, timeout=20) as resp:
        return resp.read()


def find_emblem_key(dd_data: dict) -> tuple[str, str]:
    # Prefer a golden emblem icon from DD 14.24.1
    candidates = [
        'TFT13_EmblemItems/TFT13_Item_AutomataEmblemItem',
        'TFT13_EmblemItems/TFT13_Item_WarbandEmblemItem',
        'TFT13_EmblemItems/TFT13_Item_AmbusherEmblemItem',
        'TFT13_EmblemItems/TFT13_Item_AcademyEmblemItem',
    ]
    for key in candidates:
        ent = dd_data.get(key)
        if ent and ent.get('image', {}).get('full'):
            return key, ent['image']['full']
    for key, ent in dd_data.items():
        if 'EmblemItem' in key and ent.get('image', {}).get('full'):
            return key, ent['image']['full']
    raise RuntimeError('No EmblemItem found in DD 14.24.1 tft-item.json')


def pixelize_item(raw_bytes: bytes, is_gold: bool = False) -> Image.Image:
    img = Image.open(io.BytesIO(raw_bytes)).convert('RGB')
    w, h = img.size
    # Slight inner crop to remove blurry outer border
    pad = max(2, min(w, h) // 32)
    img = img.crop((pad, pad, w - pad, h - pad))

    # Boost saturation & contrast so pixel icons pop clearly
    img = ImageEnhance.Color(img).enhance(1.18)
    img = ImageEnhance.Contrast(img).enhance(1.12)

    # Downsample to 30x30 with BOX filter, quantize to 24 clean colors (no dithering)
    small = img.resize((30, 30), Image.BOX)
    quant = small.quantize(colors=24, method=Image.MEDIANCUT, dither=Image.NONE).convert('RGBA')

    canvas = Image.new('RGBA', (32, 32), (0, 0, 0, 0))
    canvas.paste(quant, (1, 1))
    px = canvas.load()

    if is_gold:
        outer = (250, 204, 21, 255)   # #FACC15
        corner = (120, 83, 12, 255)
        hi = (254, 240, 138, 255)
        sh = (180, 125, 10, 255)
        for i in range(32):
            px[i, 0] = outer
            px[i, 31] = sh if i > 0 else outer
            px[0, i] = outer
            px[31, i] = sh if i > 0 else outer
        for cx, cy in ((0, 0), (31, 0), (0, 31), (31, 31)):
            px[cx, cy] = corner
        # Subtle inner top-left highlight
        for i in range(1, 31):
            r, g, b, a = px[i, 1]
            px[i, 1] = (min(255, int(r * 0.75 + hi[0] * 0.25)),
                        min(255, int(g * 0.75 + hi[1] * 0.25)),
                        min(255, int(b * 0.75 + hi[2] * 0.25)), a)
    else:
        border = (17, 22, 34, 255)    # #111622
        bevel_hi = (90, 108, 138, 255)
        bevel_lo = (10, 14, 22, 255)
        for i in range(32):
            px[i, 0] = border
            px[i, 31] = bevel_lo
            px[0, i] = border
            px[31, i] = bevel_lo
        for i in range(1, 31):
            # Subtle top-left bevel tint
            r, g, b, a = px[i, 1]
            px[i, 1] = (min(255, int(r * 0.78 + bevel_hi[0] * 0.22)),
                        min(255, int(g * 0.78 + bevel_hi[1] * 0.22)),
                        min(255, int(b * 0.78 + bevel_hi[2] * 0.22)), a)
            r, g, b, a = px[1, i]
            px[1, i] = (min(255, int(r * 0.80 + bevel_hi[0] * 0.20)),
                        min(255, int(g * 0.80 + bevel_hi[1] * 0.20)),
                        min(255, int(b * 0.80 + bevel_hi[2] * 0.20)), a)

    return canvas


def build_contact_sheet(results: list[tuple[str, str, Image.Image]], out_path: Path) -> None:
    cols = 10
    rows = (len(results) + cols - 1) // cols
    cell_w, cell_h = 116, 128
    sheet = Image.new('RGBA', (cols * cell_w + 16, rows * cell_h + 16), (18, 24, 38, 255))
    draw = ImageDraw.Draw(sheet)
    for idx, (local_id, dd_name, im) in enumerate(results):
        r, c = divmod(idx, cols)
        x = 8 + c * cell_w
        y = 8 + r * cell_h
        up = im.resize((96, 96), Image.NEAREST)
        sheet.alpha_composite(up, (x + 10, y + 6))
        draw.text((x + 4, y + 104), local_id[:16], fill=(241, 245, 249, 255))
        draw.text((x + 4, y + 115), dd_name[:16], fill=(148, 163, 184, 255))
    sheet.save(out_path)


def main() -> int:
    OUT.mkdir(parents=True, exist_ok=True)
    dd_data = json.loads(fetch(DD_JSON))['data']
    emblem_key, emblem_file = find_emblem_key(dd_data)
    print(f'Using emblem: {emblem_key} ({dd_data[emblem_key].get("name")}) -> {emblem_file}')

    jobs = []
    for local_id, dd_key in ITEM_MAP.items():
        ent = dd_data.get(dd_key)
        if not ent:
            raise RuntimeError(f'Missing DD key for {local_id}: {dd_key}')
        img_file = ent['image']['full']
        dd_name = ent.get('name', dd_key)
        jobs.append((local_id, dd_key, dd_name, f'{DD_IMG}/{img_file}'))

    jobs.append(('emblem_gold', emblem_key, dd_data[emblem_key].get('name', 'Emblem'), f'{DD_IMG}/{emblem_file}'))

    def work(job):
        local_id, dd_key, dd_name, url = job
        try:
            raw = fetch(url)
            im = pixelize_item(raw, is_gold=(local_id in GOLD_FRAME_IDS))
            if local_id == 'emblem_gold':
                # Slightly warm golden tint to harmonize emblem as generic gold emblem
                r, g, b, a = im.split()
                r = r.point(lambda v: min(255, int(v * 1.10 + 14)))
                g = g.point(lambda v: min(255, int(v * 1.04 + 6)))
                b = b.point(lambda v: int(v * 0.72))
                im = Image.merge('RGBA', (r, g, b, a))
                # Re-apply crisp gold border on emblem
                px = im.load()
                outer = (250, 204, 21, 255)
                sh = (180, 125, 10, 255)
                corner = (120, 83, 12, 255)
                for i in range(32):
                    px[i, 0] = outer
                    px[i, 31] = sh
                    px[0, i] = outer
                    px[31, i] = sh
                for cx, cy in ((0, 0), (31, 0), (0, 31), (31, 31)):
                    px[cx, cy] = corner
            im.save(OUT / f'{local_id}.png')
            return (local_id, dd_name, im, None)
        except Exception as exc:  # noqa: BLE001
            return (local_id, dd_name, None, f'{url}: {exc}')

    with ThreadPoolExecutor(8) as ex:
        results = list(ex.map(work, jobs))

    errors = [r for r in results if r[3] is not None]
    ok_results = [(r[0], r[1], r[2]) for r in results if r[2] is not None]
    print(f'Generated {len(ok_results)}/{len(jobs)} TFT item icons (32x32) in {OUT}')
    for local_id, dd_name, _, err in errors:
        print(f'  ERROR {local_id} ({dd_name}): {err}')

    # Print key verification mappings
    for local_id, dd_key, dd_name, _ in jobs:
        if local_id in ('red_buff', 'sunfire', 'edge_of_night', 'giantslayer', 'nashors', 'protectors_vow',
                        'hand_of_justice', 'steadfast_heart', 'evenshroud', 'guardbreaker', 'tacticians_crown',
                        'duplicator', 'remover', 'reforger', 'emblem_gold'):
            print(f'  [verify] {local_id:18s} <- {dd_key:46s} "{dd_name}"')

    preview_path = Path('/tmp/items_preview_32x32.png')
    build_contact_sheet(ok_results, preview_path)
    print(f'Preview contact sheet: {preview_path}')
    return 1 if errors else 0


if __name__ == '__main__':
    sys.exit(main())
