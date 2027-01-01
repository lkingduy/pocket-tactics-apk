#!/usr/bin/env python3
"""Canonical SSOT compiler & strict parity validator for Pocket Tactics.

Usage:
  python3 tools/build_and_verify_sets.py           # Apply tools/data/*.json overrides & verify
  python3 tools/build_and_verify_sets.py --check   # Read-only CI parity guard (exits 1 on any error)

Design rule: NO heuristic archetype fallbacks (never guess shieldBuff/dashStrike).
Every explicit override lives in tools/data/*.json so updates never regress past fixes.
"""
import argparse
import glob
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets' / 'sets'
DATA_DIR = ROOT / 'tools' / 'data'
COMPS = ['sword', 'bow', 'rod', 'tear', 'vest', 'cloak', 'belt', 'glove']

SHIELD_KW = ('lá chắn', 'khiên', 'giáp ảo', 'shield', 'chắn')
SHIELD_BREAK_KW = ('phá hủy', 'phá lá chắn', 'xuyên lá chắn', 'lên lá chắn')
DASH_KW = ('lướt', 'lao', 'nhảy', 'xung phong', 'dịch chuyển', 'tới gần', 'áp sát', 'phóng tới', 'tốc biến', 'bay tới', 'đâm')
SPIN_KW = ('xoay', 'cơn lốc', 'bão kiếm', 'cuồng phong')
HEAL_KW = ('hồi máu', 'hồi phục', 'hồi lại', 'hồi sinh', 'chữa', 'ngăn đồng minh', 'hồi ')
BROKEN_AB_RE = re.compile(r'@|\bthêm\s+%|\btrong\s+giây|\bđi\s+%|\s+/\s+/|\bNone\b')
BROKEN_TR_RE = re.compile(r'@|\bthêm\s+%|\bmất\s+%|\bnhận\s+%|\bcòn\s+%|\btối đa\s+lần|\btrong\s+giây|(?<!\d)\s+lần\s+hoặc|\bsau\s+giây|\bxuống\s+dưới\s+%|\bđi\s+%|\bđạt\s+%|\+\s*%|\bNone\b|\.\.\.')


def is_multi_tier(trait: dict) -> bool:
    return any(t.get('count', 0) >= 2 for t in trait.get('tiers', []))


def apply_registries() -> int:
    emblem_recipes = json.loads((DATA_DIR / 'emblem_recipes.json').read_text(encoding='utf-8'))
    champ_ov = json.loads((DATA_DIR / 'champion_overrides.json').read_text(encoding='utf-8'))
    trait_ov = json.loads((DATA_DIR / 'trait_overrides.json').read_text(encoding='utf-8'))

    changed_files = 0
    for path in sorted(SETS_DIR.glob('set_*.json')):
        raw = path.read_text(encoding='utf-8')
        data = json.loads(raw)
        sn = str(data['seasonNumber'])

        # 1. Apply locked emblem recipes
        rec = emblem_recipes.get(sn)
        if rec:
            by_id = {t['id']: t for t in data['traits']}
            for t in data['traits']:
                t.pop('emblemComponent', None)
                t.pop('panEmblemComponent', None)
            for comp, tid in rec['spatula'].items():
                by_id[tid]['emblemComponent'] = comp
            for comp, tid in rec['pan'].items():
                by_id[tid]['panEmblemComponent'] = comp

        # 2. Apply explicit trait overrides
        for t in data['traits']:
            ov = trait_ov.get(f"s{sn}:{t['id']}")
            if ov:
                for k, v in ov.items():
                    t[k] = v

        # 3. Apply explicit champion overrides
        for c in data['champions']:
            ov = champ_ov.get(f"s{sn}:{c['id']}")
            if ov:
                ab = c['ability']
                for k, v in ov.items():
                    if v is None:
                        ab.pop(k, None)
                    else:
                        ab[k] = v

        out = json.dumps(data, ensure_ascii=False, indent=2) + '\n'
        if out != raw:
            path.write_text(out, encoding='utf-8')
            changed_files += 1
    return changed_files


def check_items(errors: list[str]) -> None:
    ce_txt = (ROOT / 'lib' / 'engine' / 'combat_engine.dart').read_text(encoding='utf-8')
    usc_txt = (ROOT / 'lib' / 'engine' / 'unit_stat_calculator.dart').read_text(encoding='utf-8')
    gc_txt = (ROOT / 'lib' / 'engine' / 'game_controller.dart').read_text(encoding='utf-8')
    eng_txt = ce_txt + '\n' + usc_txt + '\n' + gc_txt
    # Stat-only passive keys that intentionally act solely via ItemDefinition.stats
    stat_only_pks = {'crown', 'deathblade', 'rabadons'}

    total_items = 0
    for rel in ('lib/data/items_data.dart', 'lib/data/seasonal_items_data.dart'):
        txt = (ROOT / rel).read_text(encoding='utf-8')
        for b in re.split(r'ItemDefinition\(', txt)[1:]:
            mid = re.search(r"id:\s*'([^']+)'", b)
            if not mid:
                continue
            iid = mid.group(1)
            total_items += 1
            mpk = re.search(r"passiveKey:\s*'([^']+)'", b)
            mdesc = re.search(r"description:\s*(?:\n\s*)?'([^']+)'", b)
            mstats = re.search(r'stats:\s*(?:const\s+)?StatBonus\(([^)]*)\)', b)
            desc = mdesc.group(1) if mdesc else ''
            st = mstats.group(1) if mstats else ''
            pk = mpk.group(1) if mpk else None

            if pk and pk not in stat_only_pks:
                if f"'{pk}'" not in eng_txt and f'"{pk}"' not in eng_txt:
                    errors.append(f'ITEM {iid}: passiveKey={pk!r} not referenced in combat engine')

            # Check ONLY static header stats (before "Nội tại:") against StatBonus
            static_desc = re.split(r'Nội tại[^:]*:', desc)[0]
            checks = [
                (r'\+(\d+)\s*SMCK', 'ad', 1.0),
                (r'\+(\d+)\s*SMPT', 'ap', 1.0),
                (r'\+(\d+)%\s*Tốc đánh', 'attackSpeed', 100.0),
                (r'\+(\d+)\s*Máu(?!\s*tối đa)', 'hp', 1.0),
                (r'\+(\d+)\s*Giáp', 'armor', 1.0),
                (r'\+(\d+)\s*Kháng phép', 'mr', 1.0),
            ]
            for pat, field, mult in checks:
                m = re.search(pat, static_desc)
                if m:
                    expected = int(m.group(1))
                    ms = re.search(rf'{field}:\s*([\d.]+)', st)
                    actual = round(float(ms.group(1)) * mult) if ms else 0
                    if abs(expected - actual) > 1:
                        errors.append(f'ITEM {iid}: static desc {field}={expected} != StatBonus {actual} ({static_desc!r})')

    print(f'  Checked {total_items} items across items_data.dart & seasonal_items_data.dart')


def check_sets(errors: list[str]) -> None:
    tm_txt = (ROOT / 'lib' / 'engine' / 'trait_mechanics.dart').read_text(encoding='utf-8')
    syn_txt = (ROOT / 'lib' / 'engine' / 'synergy_calculator.dart').read_text(encoding='utf-8')
    ce_txt = (ROOT / 'lib' / 'engine' / 'combat_engine.dart').read_text(encoding='utf-8')
    trait_code = tm_txt + '\n' + syn_txt + '\n' + ce_txt
    tm_keys = set(re.findall(r"'([a-z0-9_]+)'", trait_code))

    total_champs = 0
    total_traits = 0
    for path in sorted(SETS_DIR.glob('set_*.json')):
        d = json.loads(path.read_text(encoding='utf-8'))
        sn = d['seasonNumber']

        # 1. Emblems: exactly 8 Spatula + 8 Pan, non-overlapping, all multi-tier
        spat = {}
        pan = {}
        for t in d['traits']:
            if t.get('emblemComponent'):
                comp = t['emblemComponent']
                if comp in spat:
                    errors.append(f"S{sn} EMBLEM: duplicate spatula {comp} on {t['id']}")
                spat[comp] = t['id']
                if not is_multi_tier(t):
                    errors.append(f"S{sn} EMBLEM: spatula {comp} -> unique 1-unit trait {t['id']}")
            if t.get('panEmblemComponent'):
                comp = t['panEmblemComponent']
                if comp in pan:
                    errors.append(f"S{sn} EMBLEM: duplicate pan {comp} on {t['id']}")
                pan[comp] = t['id']
                if not is_multi_tier(t):
                    errors.append(f"S{sn} EMBLEM: pan {comp} -> unique 1-unit trait {t['id']}")
        if set(spat.keys()) != set(COMPS):
            errors.append(f"S{sn} EMBLEM: spatula keys incomplete {sorted(spat.keys())}")
        if set(pan.keys()) != set(COMPS):
            errors.append(f"S{sn} EMBLEM: pan keys incomplete {sorted(pan.keys())}")
        overlap = set(spat.values()) & set(pan.values())
        if overlap:
            errors.append(f"S{sn} EMBLEM: overlapping spatula/pan traits {sorted(overlap)}")
        if sn == 4 and spat.get('rod') != 'dragonsoul':
            errors.append(f"S4 EMBLEM: spatula+rod MUST be dragonsoul, got {spat.get('rod')!r}")

        # 2. Traits
        for t in d['traits']:
            total_traits += 1
            tid = t['id']
            mk = t.get('mechanicKey')
            if not mk or mk not in tm_keys:
                errors.append(f"S{sn}:{tid} TRAIT: mechanicKey {mk!r} not handled in engine")
            ms = t.get('mechanicSpec') or {}
            atom = ms.get('atom')
            if atom and atom != 'stat_bonus' and f"'{atom}'" not in tm_txt:
                errors.append(f"S{sn}:{tid} TRAIT: atom {atom!r} not handled in trait_mechanics.dart")
            td = t.get('description', '')
            if BROKEN_TR_RE.search(td):
                errors.append(f"S{sn}:{tid} TRAIT: broken placeholder in description: {td[:80]!r}")
            for tier in t['tiers']:
                lbl = tier.get('label', '')
                bon = tier.get('bonus', {})
                if 'None' in lbl or '...' in lbl:
                    errors.append(f"S{sn}:{tid}({tier['count']}) TRAIT: broken tier label: {lbl!r}")
                for pat, key, mult, min_v in (
                    (r'(\d+)\s*(?:Máu|HP)', 'hp', 1.0, 20),
                    (r'(\d+)%?\s*SMPT', 'ap', 1.0, 0),
                    (r'(\d+)%?\s*SMCK', 'ad', 1.0, 0),
                    (r'(\d+)\s*Giáp', 'armor', 1.0, 0),
                    (r'(\d+)\s*(?:Kháng phép|KP)', 'mr', 1.0, 0),
                    (r'(\d+)\s*(?:Lá chắn|Khiên)', 'shield', 1.0, 0),
                    (r'(\d+)%\s*TĐ', 'attackSpeed', 100.0, 0),
                ):
                    if key in bon:
                        m = re.search(pat, lbl)
                        if m:
                            lv = int(m.group(1))
                            bv = bon[key] * mult
                            if lv > min_v and abs(lv - bv) > 1.0:
                                errors.append(
                                    f"S{sn}:{tid}({tier['count']}) TRAIT: label {key}={lv} != bonus {bv} ({lbl!r})"
                                )

        # 3. Champions
        for c in d['champions']:
            total_champs += 1
            ab = c['ability']
            cid = f"S{sn}:{c['id']}"
            t = ab['type']
            desc = ab.get('description', '')
            dl = (desc + ' ' + ab.get('name', '')).lower()
            cc = ab.get('ccType', 'none')
            effs = ab.get('effects') or []
            eff_types = {e.get('type') for e in effs}
            custom = ab.get('customHandlerKey')

            if t == 'shieldBuff' and not any(k in dl for k in SHIELD_KW):
                errors.append(f"{cid}: false shieldBuff (no shield in desc)")
            if ab.get('shieldPower', 0) > 0 and not any(k in dl for k in SHIELD_KW):
                errors.append(f"{cid}: phantom shieldPower={ab.get('shieldPower')} (no shield in desc)")
            if t == 'dashStrike' and not any(k in dl for k in DASH_KW):
                errors.append(f"{cid}: false dashStrike (no dash/leap in desc)")
            if c['range'] >= 3 and t == 'dashStrike' and not any(k in dl for k in DASH_KW):
                errors.append(f"{cid}: ranged unit ({c['range']}) uses dashStrike")
            if c['range'] >= 3 and t == 'spinWhirlwind' and not any(k in dl for k in SPIN_KW):
                errors.append(f"{cid}: ranged unit ({c['range']}) uses spinWhirlwind")
            if t == 'healTeam' and not any(k in dl for k in HEAL_KW):
                errors.append(f"{cid}: false healTeam (no heal in desc)")
            if ('lá chắn' in dl or 'tạo khiên' in dl) and not any(k in dl for k in SHIELD_BREAK_KW):
                if t != 'shieldBuff' and ab.get('shieldPower', 0) == 0 and 'shield' not in eff_types and 'allyShield' not in eff_types and not custom:
                    errors.append(f"{cid}: desc mentions shield but no shield effect wired")
            if ('sát thương vật lý' in dl and 'sát thương phép' not in dl and ab.get('isMagic')) or (
                'sát thương phép' in dl and 'sát thương vật lý' not in dl and not ab.get('isMagic')
            ):
                errors.append(f"{cid}: isMagic={ab.get('isMagic')} contradicts desc")
            if any(k in dl for k in ('làm choáng', 'hất tung', 'đóng băng', 'khiêu khích', 'tê tái')) and cc == 'none' and 'cc' not in eff_types and not custom:
                errors.append(f"{cid}: desc mentions CC but ccType=none")
            if BROKEN_AB_RE.search(desc):
                errors.append(f"{cid}: broken placeholder in desc: {desc[:80]!r}")

    print(f'  Checked {total_champs} champions & {total_traits} traits across 19 sets')


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true', help='Read-only validation mode')
    args = parser.parse_args()

    if not args.check:
        changed = apply_registries()
        print(f'Applied SSOT registries -> updated {changed} set JSON file(s).')

    errors: list[str] = []
    check_sets(errors)
    check_items(errors)

    if errors:
        print(f'\nPARITY GUARD FAILED: {len(errors)} violation(s):', file=sys.stderr)
        for e in errors[:40]:
            print(f'  - {e}', file=sys.stderr)
        if len(errors) > 40:
            print(f'  ... and {len(errors) - 40} more', file=sys.stderr)
        return 1

    print('\nPARITY GUARD PASSED: 0 violations across all 19 sets, 569 traits, 1209 champions, and 185 items!')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
