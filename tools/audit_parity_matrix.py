#!/usr/bin/env python3
"""Read-only per-set SSOT parity audit matrix across all 19 sets, items, augments, and portals."""
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets' / 'sets'

BROKEN_DESC_RE = re.compile(r'@|\bthêm\s+%|\btrong\s+giây|\bđi\s+%|\s+/\s+/|\bNone\b|\.\.\.')


def _iter_dart_blocks(txt: str, ctor_name: str) -> list[str]:
    blocks: list[str] = []
    idx = 0
    needle = f'{ctor_name}('
    while True:
        pos = txt.find(needle, idx)
        if pos == -1:
            break
        start = pos + len(needle) - 1
        depth = 0
        p = start
        while p < len(txt):
            if txt[p] == '(':
                depth += 1
            elif txt[p] == ')':
                depth -= 1
                if depth == 0:
                    blocks.append(txt[pos:p + 1])
                    idx = p + 1
                    break
            p += 1
        else:
            break
    return blocks


def main() -> int:
    tm_txt = (ROOT / 'lib' / 'engine' / 'trait_mechanics.dart').read_text(encoding='utf-8')
    spawn_m = re.search(r'static void applySpawnStats\(([\s\S]*?)static void applyBoardStart', tm_txt)
    spawn_txt = spawn_m.group(1) if spawn_m else ''
    tm_flat_mechs = set(re.findall(r"jsonHas\('([a-z0-9_]+)'", spawn_txt))

    print(f"{'Set':<10} | {'Champs':>6} | {'Broken':>6} | {'ExpSig':>6} | {'Custom':>6} | {'Traits':>6} | {'SpecTP':>6} | {'TrDupG':>6} | {'Embl':>4}")
    print('-' * 82)

    tot = [0] * 8
    for path in sorted(SETS_DIR.glob('set_*.json')):
        d = json.loads(path.read_text(encoding='utf-8'))
        sn = d['seasonNumber']
        champs = d['champions']
        traits = d['traits']
        broken = sum(1 for c in champs if BROKEN_DESC_RE.search(c['ability'].get('description', '')))
        exp_sig = sum(1 for c in champs if c['ability'].get('signatureKey'))
        custom = sum(1 for c in champs if c['ability'].get('customHandlerKey'))
        spec_tp = sum(1 for t in traits if (t.get('mechanicSpec') or {}).get('tierParams'))
        dup_g = sum(1 for t in traits if t.get('mechanicKey') in tm_flat_mechs and any(tier.get('bonus') for tier in t.get('tiers', [])))
        embl = sum(1 for t in traits if t.get('emblemComponent')) + sum(1 for t in traits if t.get('panEmblemComponent'))
        row = [len(champs), broken, exp_sig, custom, len(traits), spec_tp, dup_g, embl]
        tot = [a + b for a, b in zip(tot, row)]
        print(f"Set {sn:<6} | {row[0]:>6} | {row[1]:>6} | {row[2]:>6} | {row[3]:>6} | {row[4]:>6} | {row[5]:>6} | {row[6]:>6} | {row[7]:>4}")

    print('-' * 82)
    print(f"{'TOTAL':<10} | {tot[0]:>6} | {tot[1]:>6} | {tot[2]:>6} | {tot[3]:>6} | {tot[4]:>6} | {tot[5]:>6} | {tot[6]:>6} | {tot[7]:>4}")

    def count_defs(rel: str, ctor: str) -> int:
        txt = (ROOT / rel).read_text(encoding='utf-8')
        return sum(1 for b in _iter_dart_blocks(txt, ctor) if re.search(r"id:\s*'[^']+'", b))

    n_items = count_defs('lib/data/items_data.dart', 'ItemDefinition') + count_defs('lib/data/seasonal_items_data.dart', 'ItemDefinition')
    n_augs = count_defs('lib/data/augments_data.dart', 'AugmentDefinition') + count_defs('lib/data/seasonal_augments_data.dart', 'AugmentDefinition')
    n_portals = count_defs('lib/data/augments_data.dart', 'HextechPortal')
    print(f"\nGlobal SSOT Registries: Items={n_items} | Augments={n_augs} | Portals={n_portals} | Emblems={tot[7]} (16/set)")
    print("Legend: Broken=broken ability desc, ExpSig=explicit signatureKey, Custom=customHandlerKey,")
    print("        SpecTP=traits with mechanicSpec.tierParams, TrDupG=traits guarded by jsonHas against double-dip.")
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
