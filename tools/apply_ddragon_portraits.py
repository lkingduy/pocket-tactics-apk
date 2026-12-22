#!/usr/bin/env python3
"""Builds pixel-art champion portraits from Riot Data Dragon tile art (fan project).

For every champion in assets/sets/*.json that is a real LoL champion it:
  * downloads  https://ddragon.leagueoflegends.com/cdn/img/champion/tiles/<Key>_0.jpg
  * crops/pixelizes to 64x64 (24 colors, no dithering) and upscales x2 (nearest) -> 128x128
  * writes assets/portraits/dd_<champion_id>.png and points art_manifest.json at it
Champions that already have a hand-made v4 portrait are skipped (use --force to replace).
Art (c) Riot Games - not an official product.
"""
import io
import json
import re
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / 'assets/art_manifest.json'
OUT = ROOT / 'assets/portraits'
DD = 'https://ddragon.leagueoflegends.com'


def fetch(url):
    return urllib.request.urlopen(url, timeout=30).read()


def norm(s):
    return re.sub(r'[^a-z0-9]', '', s.lower())


def pixelize(img, base=64, colors=24):
    img = img.convert('RGB').crop((20, 10, 360, 350)).resize((base, base), Image.BOX)
    img = img.quantize(colors=colors, method=Image.MEDIANCUT, dither=Image.NONE).convert('RGB')
    return img.resize((base * 2, base * 2), Image.NEAREST)


def main():
    force = '--force' in sys.argv
    ver = json.loads(fetch(f'{DD}/api/versions.json'))[0]
    champs = json.loads(fetch(f'{DD}/cdn/{ver}/data/en_US/champion.json'))['data']
    lookup = {}
    for key, c in champs.items():
        lookup[norm(c['name'])] = key
        lookup[norm(key)] = key
    manifest = json.loads(MANIFEST.read_text())
    jobs, missing = [], []
    for f in sorted((ROOT / 'assets/sets').glob('*.json')):
        for ch in json.loads(f.read_text())['champions']:
            cid, name = ch['id'], ch['name']
            if not force and 'v4_' in manifest.get(cid, {}).get('portrait', ''):
                continue
            key = lookup.get(norm(re.sub(r'\(.*?\)', '', name)))
            if not force and (OUT / f'dd_{cid}.png').exists():
                manifest.setdefault(cid, {})['portrait'] = f'assets/portraits/dd_{cid}.png'
                continue
            if key is None:
                missing.append(f'{cid} ({name})')
            else:
                jobs.append((cid, key))

    def work(job):
        cid, key = job
        try:
            img = Image.open(io.BytesIO(fetch(f'{DD}/cdn/img/champion/tiles/{key}_0.jpg')))
            pixelize(img).save(OUT / f'dd_{cid}.png')
            return cid, None
        except Exception as e:  # noqa: BLE001
            return cid, str(e)

    with ThreadPoolExecutor(6) as ex:
        results = list(ex.map(work, jobs))
    ok = 0
    for cid, err in results:
        if err:
            missing.append(f'{cid} ERR {err}')
            continue
        ent = manifest.setdefault(cid, {})
        ent['portrait'] = f'assets/portraits/dd_{cid}.png'
        ok += 1
    MANIFEST.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + '\n')
    print(f'portraits written: {ok}; skipped/missing: {len(missing)}')
    for m in missing:
        print('  -', m)


if __name__ == '__main__':
    main()
