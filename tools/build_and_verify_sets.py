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
BROKEN_AB_RE = re.compile(r'@|\bthêm\s+%|\btrong\s+giây|\bđi\s+%|\s+/\s+/|\bNone\b|\bnull\b|\(MáuSMPT\)|\(MáuSMCK\)')
BROKEN_TR_RE = re.compile(
    r'@|(?<!\d)%|\bthêm\s+%|\bmất\s+%|\bnhận\s+%|\bcòn\s+%|\btối đa\s+lần|'
    r'\btrong\s+giây|(?<!\d)\s+lần\s+hoặc|\bsau\s+giây|\bxuống\s+dưới\s+%|'
    r'\bđi\s+%|\bđạt\s+%|\+\s*%|\bNone\b|\bnull\b|\.\.\.|'
    r'Lá chắn,\s*giây|\bSMCK\s+SMPT\b|\bTốc đánh\s+Tốc Độ Đánh\b|'
    r'\bHút máu TP\s+Hút Máu Toàn Phần\b|\bTLCM\s+Tỉ Lệ Chí Mạng\b|'
    r'\bSTCM\s+Sát Thương Chí Mạng\b|\bKhuếch đại ST\s+Khuếch Đại Sát Thương\b|'
    r'\bChống chịu\s+Chống Chịu\b|Mốc\s*\(\d+\)\s*kích hoạt hiệu ứng'
)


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


STAT_PATTERNS = {
    'hp': (r'([+-]?\d+)\s*Máu(?!\s*tối đa)', 1.0),
    'ad': (r'([+-]?\d+)\s*SMCK', 1.0),
    'ap': (r'([+-]?\d+)\s*SMPT', 1.0),
    'attackSpeed': (r'([+-]?\d+)%\s*(?:Tốc đánh|TĐ)', 100.0),
    'armor': (r'([+-]?\d+)\s*Giáp', 1.0),
    'mr': (r'([+-]?\d+)\s*(?:Kháng phép|KP)', 1.0),
    'critChance': (r'([+-]?\d+)%\s*(?:Chí mạng|CM)', 100.0),
    'lifesteal': (r'([+-]?\d+)%\s*(?:Hút máu(?:\s*TP|\s*toàn phần)?|HM)', 100.0),
    'startMana': (r'([+-]?\d+)\s*Mana\s*(?:đầu|khởi đầu)', 1.0),
    'manaPerSec': (r'([+-]?\d+)\s*Mana/s', 1.0),
    'damageAmp': (r'([+-]?\d+)%\s*(?:Khuếch đại\s*(?:sát thương|ST)|ST(?![\w]))', 100.0),
    'damageReduction': (r'([+-]?\d+)%\s*Giảm\s*(?:sát thương|ST)', 100.0),
    'shield': (r'([+-]?\d+)\s*(?:Khiên|Lá chắn)', 1.0),
}


def _extract_desc_stat(desc: str, field: str) -> list[int]:
    """Extracts all integer values matching [field] in Vietnamese prose, including paired slash labels."""
    vals: list[int] = []
    pat, _ = STAT_PATTERNS[field]
    for m in re.finditer(pat, desc):
        vals.append(int(m.group(1)))
    # Support paired shorthand: "+35 SMCK/SMPT", "+45 Giáp/KP", "+45 Giáp/Kháng phép", "+20% TĐ/SMPT"
    if field == 'ap':
        for m in re.finditer(r'([+-]?\d+)%?\s*(?:SMCK|TĐ|Tốc đánh)\s*/\s*SMPT', desc):
            vals.append(int(m.group(1)))
    elif field == 'ad':
        for m in re.finditer(r'([+-]?\d+)\s*SMCK\s*/\s*SMPT', desc):
            vals.append(int(m.group(1)))
    elif field == 'mr':
        for m in re.finditer(r'([+-]?\d+)\s*Giáp\s*(?:/|&)\s*(?:Kháng phép|KP)', desc):
            vals.append(int(m.group(1)))
    elif field == 'armor':
        for m in re.finditer(r'([+-]?\d+)\s*Giáp\s*(?:/|&)\s*(?:Kháng phép|KP)', desc):
            vals.append(int(m.group(1)))
    elif field == 'attackSpeed':
        for m in re.finditer(r'([+-]?\d+)%\s*(?:TĐ|Tốc đánh)\s*/\s*SMPT', desc):
            vals.append(int(m.group(1)))
    return vals


def _parse_stat_bonus(st_str: str) -> dict[str, float]:
    out: dict[str, float] = {}
    for m in re.finditer(r'([a-zA-Z]+):\s*(-?[\d.]+)', st_str):
        val = float(m.group(2))
        if abs(val) > 1e-6:
            out[m.group(1)] = val
    return out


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
            ch = txt[p]
            if ch == '(':
                depth += 1
            elif ch == ')':
                depth -= 1
                if depth == 0:
                    blocks.append(txt[pos:p + 1])
                    idx = p + 1
                    break
            p += 1
        else:
            break
    return blocks


def check_items(errors: list[str]) -> int:
    ce_txt = (ROOT / 'lib' / 'engine' / 'combat_engine.dart').read_text(encoding='utf-8')
    usc_txt = (ROOT / 'lib' / 'engine' / 'unit_stat_calculator.dart').read_text(encoding='utf-8')
    gc_txt = (ROOT / 'lib' / 'engine' / 'game_controller.dart').read_text(encoding='utf-8')
    eng_txt = ce_txt + '\n' + usc_txt + '\n' + gc_txt
    # Stat-only passive keys that intentionally act solely via ItemDefinition.stats
    stat_only_pks = {'crown', 'deathblade', 'rabadons'}
    # Item boolean flags that must have at least 1 read outside assignment/reset in combat_engine.dart
    must_read_flags = [
        'hasObsidianCleaver', 'hasWitsEnd', 'hasLichBane', 'hasFishbones',
        'hasBlightingJewel', 'hasInnervatingLocket', 'hasEternalWinter',
        'hasUnendingDespair', 'hasUnstableChemtech', 'hasHullcrusher',
        'hasHorizonFocus', 'hasProwlersClaw', 'hasShadowGargoyle', 'hasMoonstone',
        'hasRfc',
    ]
    for flag in must_read_flags:
        reads = [
            ln for ln in ce_txt.splitlines()
            if re.search(rf'\.{flag}\b', ln)
            and not re.search(rf'\.{flag}\s*=', ln)
        ]
        if not reads:
            errors.append(f'ITEM FLAG {flag}: assigned in combat_engine.dart but never read!')

    total_items = 0
    for rel in ('lib/data/items_data.dart', 'lib/data/seasonal_items_data.dart'):
        txt = (ROOT / rel).read_text(encoding='utf-8')
        for b in _iter_dart_blocks(txt, 'ItemDefinition'):
            mid = re.search(r"id:\s*'([^']+)'", b)
            if not mid:
                continue
            iid = mid.group(1)
            total_items += 1
            mpk = re.search(r"passiveKey:\s*'([^']+)'", b)
            mdesc = re.search(r"description:\s*(?:\n\s*)?'([^']+)'", b)
            mstats = re.search(r'stats:\s*(?:const\s+)?StatBonus\(([^)]*)\)', b)
            desc = mdesc.group(1) if mdesc else ''
            st_map = _parse_stat_bonus(mstats.group(1)) if mstats else {}
            pk = mpk.group(1) if mpk else None

            if pk and pk not in stat_only_pks:
                if f"'{pk}'" not in eng_txt and f'"{pk}"' not in eng_txt:
                    errors.append(f'ITEM {iid}: passiveKey={pk!r} not referenced in combat engine')

            # Skip emblem dynamic suffix / consumable prose checks
            if iid.startswith('emblem_') or iid in ('spatula', 'frying_pan', 'duplicator', 'lesser_duplicator', 'reforger', 'remover', 'tome_of_traits', 'masterwork_upgrade'):
                continue

            # Bidirectional: StatBonus -> description
            for field, val in st_map.items():
                if field not in STAT_PATTERNS:
                    continue
                _, mult = STAT_PATTERNS[field]
                expected = round(val * mult)
                found_vals = _extract_desc_stat(desc, field)
                if not any(abs(fv - expected) <= 1 for fv in found_vals):
                    errors.append(
                        f'ITEM {iid}: StatBonus {field}={expected} missing/mismatched in desc {desc!r} (found {found_vals})'
                    )

            # Bidirectional: static description (before Nội tại:) -> StatBonus
            static_desc = re.split(r'Nội tại[^:]*:', desc)[0]
            # Strip trailing effect clauses after ". " for non-core items so passive numbers aren't mistaken for static stats
            header_desc = re.split(r'\.\s+(?=[A-ZĐÂĂÊÔƠƯ])', static_desc)[0]
            for field, (_, mult) in STAT_PATTERNS.items():
                if field in ('damageAmp',):
                    continue  # covered strictly by StatBonus->desc; prose often writes "sát thương" for conditional procs
                found_vals = _extract_desc_stat(header_desc, field)
                if not found_vals:
                    continue
                actual = round(st_map.get(field, 0.0) * mult)
                # Skip positive "Giảm ST" / "Khiên" / "Mana đầu" only if it's conditional prose (contains "khi"/"sau"/"dưới")
                if re.search(r'(dưới|sau|mỗi|khi|nếu|kẻ địch)', header_desc.lower()) and actual == 0:
                    continue
                if not any(abs(fv - actual) <= 1 for fv in found_vals):
                    errors.append(
                        f'ITEM {iid}: desc {field}={found_vals} != StatBonus {actual} ({header_desc!r})'
                    )

    print(f'  Checked {total_items} items across items_data.dart & seasonal_items_data.dart')
    return total_items


def check_augments(errors: list[str]) -> int:
    gc_txt = (ROOT / 'lib' / 'engine' / 'game_controller.dart').read_text(encoding='utf-8')
    m_apply = re.search(r'void _applyAugment\(PlayerState p, AugmentDefinition aug\)\s*\{([\s\S]*?)\n  \}', gc_txt)
    if not m_apply:
        errors.append('AUGMENT: could not locate _applyAugment in game_controller.dart')
    else:
        body = m_apply.group(1)
        if 'aug.id ==' in body or 'aug.id !=' in body:
            errors.append('AUGMENT: _applyAugment still contains hardcoded aug.id branches!')

    total_augs = 0
    for rel in ('lib/data/augments_data.dart', 'lib/data/seasonal_augments_data.dart'):
        txt = (ROOT / rel).read_text(encoding='utf-8')
        for b in _iter_dart_blocks(txt, 'AugmentDefinition'):
            mid = re.search(r"id:\s*'([^']+)'", b)
            if not mid:
                continue
            aid = mid.group(1)
            total_augs += 1
            mdesc = re.search(r"description:\s*'([^']+)'", b)
            mcb = re.search(r'combatBonus:\s*(?:const\s+)?StatBonus\(([^)]*)\)', b)
            desc = mdesc.group(1) if mdesc else ''
            cb = _parse_stat_bonus(mcb.group(1)) if mcb else {}
            # Bidirectional: combatBonus -> description
            for field, val in cb.items():
                if field not in STAT_PATTERNS:
                    continue
                _, mult = STAT_PATTERNS[field]
                expected = round(val * mult)
                found_vals = _extract_desc_stat(desc, field)
                if not any(abs(fv - expected) <= 1 for fv in found_vals):
                    errors.append(
                        f'AUGMENT {aid}: combatBonus {field}={expected} missing/mismatched in desc {desc!r} (found {found_vals})'
                    )
            # Bidirectional: description stat -> combatBonus
            for field, (_, mult) in STAT_PATTERNS.items():
                found_vals = _extract_desc_stat(desc, field)
                if not found_vals:
                    continue
                # Skip player-HP healing descriptions ("Máu Linh Thú" / "HP")
                if field == 'hp' and 'linh thú' in desc.lower():
                    continue
                actual = round(cb.get(field, 0.0) * mult)
                if actual == 0 and field == 'damageAmp' and 'sát thương' not in desc.lower() and 'st' not in desc.lower():
                    continue
                if not any(abs(fv - actual) <= 1 for fv in found_vals):
                    errors.append(
                        f'AUGMENT {aid}: desc {field}={found_vals} != combatBonus {actual} ({desc!r})'
                    )
    if total_augs < 95:
        errors.append(f'AUGMENT: expected >= 95 augments, found {total_augs}')
    print(f'  Checked {total_augs} augments across augments_data.dart & seasonal_augments_data.dart')
    return total_augs


def check_portals(errors: list[str]) -> int:
    aug_txt = (ROOT / 'lib' / 'data' / 'augments_data.dart').read_text(encoding='utf-8')
    gc_txt = (ROOT / 'lib' / 'engine' / 'game_controller.dart').read_text(encoding='utf-8')
    tm_txt = (ROOT / 'lib' / 'engine' / 'trait_mechanics.dart').read_text(encoding='utf-8')
    eng_txt = gc_txt + '\n' + tm_txt
    portal_ids: list[str] = []
    for b in _iter_dart_blocks(aug_txt, 'HextechPortal'):
        mid = re.search(r"id:\s*'([^']+)'", b)
        if not mid:
            continue
        pid = mid.group(1)
        portal_ids.append(pid)
        if f"'{pid}'" not in eng_txt:
            errors.append(f'PORTAL {pid}: not referenced in game_controller.dart or trait_mechanics.dart')
    print(f'  Checked {len(portal_ids)} portals in augments_data.dart')
    return len(portal_ids)


def check_sets(errors: list[str]) -> tuple[int, int]:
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

            # 4. v8.1.0 SSOT integer & damage-triplet parity guard
            ss = ab.get('starScaling') or []
            if len(ss) < 3:
                errors.append(f"{cid}: starScaling missing or < 3 entries: {ss!r}")
            else:
                if any(float(x) != int(float(x)) for x in ss):
                    errors.append(f"{cid}: non-integer value in starScaling: {ss!r}")
            pwr = float(ab.get('power', 0))
            if pwr != int(pwr):
                errors.append(f"{cid}: non-integer power: {ab.get('power')!r}")
            sh = float(ab.get('shieldPower', 0) or 0)
            if sh != int(sh):
                errors.append(f"{cid}: non-integer shieldPower: {ab.get('shieldPower')!r}")

            dec_dsh_re = re.compile(
                r'(\d+\.\d+)(?:\s*/\s*\d+(?:\.\d+)?){0,2}\s*(?:tổng\s+)?(?:sát thương|st\b|damage|lá chắn|khiên|shield|máu|hp\b)'
                r'|(?:\d+(?:\.\d+)?\s*/\s*){1,2}(\d+\.\d+)\s*(?:tổng\s+)?(?:sát thương|st\b|damage|lá chắn|khiên|shield|máu|hp\b)',
                re.IGNORECASE,
            )
            m_dec = dec_dsh_re.search(desc)
            if m_dec:
                errors.append(f"{cid}: decimal damage/shield/heal in desc: {m_dec.group(0)!r}")

            if ab.get('dealsDamage') is not False and ab.get('type') != 'healTeam' and len(ss) >= 3:
                dmg_trip_re = re.compile(
                    r'(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)\s*(%?)\s*(?:tổng\s+)?(?:sát thương|st\b|damage)',
                    re.IGNORECASE,
                )
                s1, s2, s3 = int(float(ss[0])), int(float(ss[1])), int(float(ss[2]))
                for m_dt in dmg_trip_re.finditer(desc):
                    if m_dt.group(4):
                        continue
                    a, b, v3 = float(m_dt.group(1)), float(m_dt.group(2)), float(m_dt.group(3))
                    if abs(a - s1) <= 1.5 and abs(b - s2) <= 1.5:
                        if int(round(a)) != s1 or int(round(b)) != s2 or int(round(v3)) != s3:
                            errors.append(
                                f"{cid}: desc damage triplet {m_dt.group(0)!r} != starScaling [{s1}, {s2}, {s3}]"
                            )

    print(f'  Checked {total_champs} champions & {total_traits} traits across 19 sets')
    return total_champs, total_traits


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true', help='Read-only validation mode')
    args = parser.parse_args()

    if not args.check:
        changed = apply_registries()
        print(f'Applied SSOT registries -> updated {changed} set JSON file(s).')

    errors: list[str] = []
    n_champs, n_traits = check_sets(errors)
    n_items = check_items(errors)
    n_augs = check_augments(errors)
    n_portals = check_portals(errors)

    if errors:
        print(f'\nPARITY GUARD FAILED: {len(errors)} violation(s):', file=sys.stderr)
        for e in errors[:50]:
            print(f'  - {e}', file=sys.stderr)
        if len(errors) > 50:
            print(f'  ... and {len(errors) - 50} more', file=sys.stderr)
        return 1

    print(
        f'\nPARITY GUARD PASSED: 0 violations across 19 sets, {n_traits} traits, '
        f'{n_champs} champions, {n_items} items, {n_augs} augments, and {n_portals} portals!'
    )
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
