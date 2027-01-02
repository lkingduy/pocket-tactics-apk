#!/usr/bin/env python3
"""v8.1.0 SSOT normalization script:
1. Bake canonical integer [1★, 2★, 3★] starScaling (including the 4g/5g 3★ combat floor)
   into all 19 set JSONs using ROUND_HALF_UP (matching Dart .round()).
2. Fix dual shield+damage champions whose starScaling pointed at shield instead of damage.
3. Sync the matching damage/heal triplet in ability.description to [s1, s2, s3].
4. Fix broken decimal damage ratios missing '%' (s4_olaf, s9_quinn, s7_bard, s9_nilah, s11_yasuo,
   s10_viego, s13_urgot) and out-of-sync prose (s4_irelia, s9_milio).
5. Round all remaining decimal damage, shield, heal, and large stat (>=10) numbers in
   ability descriptions while preserving decimal durations (s/giây) and attack speeds.
6. Sync tools/data/champion_overrides.json so build_and_verify_sets.py stays 100% idempotent.
"""
from decimal import Decimal, ROUND_HALF_UP
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets' / 'sets'
OVERRIDES_PATH = ROOT / 'tools' / 'data' / 'champion_overrides.json'


def rhu(val: float | int | str) -> int:
    """Round half up, matching Dart's double.round() (unlike Python banker's round())."""
    return int(Decimal(str(val)).quantize(Decimal('1'), rounding=ROUND_HALF_UP))


def star_skill_mult(star_level: int, cost: int, is_magic: bool) -> float:
    if star_level == 2:
        return 1.55 if is_magic else 1.50
    if star_level == 3:
        if cost >= 5:
            return 10.50 if is_magic else 9.00
        if cost == 4:
            return 5.20 if is_magic else 4.60
        if cost == 3:
            return 3.20 if is_magic else 2.95
        return 2.55 if is_magic else 2.35
    return 1.0


def old_effective_power(ab: dict, star_level: int, cost: int) -> float:
    power = float(ab.get('power', 160))
    is_magic = bool(ab.get('isMagic', True))
    fb = power * star_skill_mult(star_level, cost, is_magic)
    ss = ab.get('starScaling')
    if ss:
        if star_level <= 1:
            return float(ss[0])
        if star_level == 2:
            return float(ss[1]) if len(ss) >= 2 else float(ss[0]) * 1.55
        s3 = float(ss[2]) if len(ss) >= 3 else float(ss[-1]) * 1.6
        if star_level == 3:
            return max(s3, fb) if cost >= 4 else s3
    return fb


def fmt_triplet(vals: list[int], sep: str) -> str:
    return sep.join(str(v) for v in vals)


# Regexes
TRIPLET_RE = re.compile(r'(\d+(?:\.\d+)?)(\s*/\s*)(\d+(?:\.\d+)?)(\s*/\s*)(\d+(?:\.\d+)?)(\s*%)?')
DMG_AFTER_RE = re.compile(r'^\s*(?:tổng\s+)?(?:sát thương|st\b|damage)', re.IGNORECASE)
SHIELD_AFTER_RE = re.compile(r'^\s*(?:lá chắn|khiên|shield)', re.IGNORECASE)
HEAL_AFTER_RE = re.compile(r'^\s*(?:máu|hp\b)', re.IGNORECASE)
DUR_AFTER_RE = re.compile(r'^\s*(?:giây|s(?:\b|[^a-zà-ỹ]))', re.IGNORECASE)

# Explicit dual shield+damage overrides: map id -> (raw_dmg_s1, raw_dmg_s2, raw_dmg_s3)
# (4g/5g 3★ prestige floor will still be applied cleanly after!)
DUAL_SHIELD_DMG_TARGETS = {
    's5_udyr': (150, 150, 165),
    's6_morgana': (80, 125, 175),
    's7_seraphine': (15, 25, 45),
    's11_chogath': (200, 300, 450),
    's11_ornn': (300, 450, 1500),
    's11_udyr': (300, 450, 4800),
    's11_yasuo': (200, 300, 450),
    's16_sylas': (300, 475, 1000),
    's17_urgot': (85, 125, 200),
}

# Explicit description text fixes for broken decimal ratios & direct out-of-sync prose
DESC_EXACT_REPLACEMENTS = {
    's4_olaf': [('0.5 sát thương vật lý', '50% sát thương vật lý')],
    's9_quinn': [('0.1 sát thương nhận vào', '10% sát thương nhận vào')],
    's7_bard': [('0.2 / 0.2 / 100 sát thương', '20 / 20 / 100% sát thương')],
    's9_nilah': [('0.6 / 0.6 / 1 sát thương vật lý', '60 / 60 / 100% sát thương vật lý')],
    's11_yasuo': [('0.3/0.4/0.7 sát thương phép', '30/40/70% sát thương phép')],
    's10_viego': [('1.5/3 sát thương vật lý', '150/300% sát thương vật lý')],
    's13_urgot': [
        ('3/3.1 sát thương vật lý', '300/310% sát thương vật lý'),
        ('1.5/1.5 sát thương vật lý', '150/150% sát thương vật lý'),
    ],
    's4_irelia': [('150 / 200 / 250 sát thương phép', '200 / 320 / 520 sát thương phép')],
    's9_milio': [
        (
            'gây sát thương phép và Làm Choáng trong 1.5 giây',
            'gây 190 / 285 / 425 sát thương phép và Làm Choáng trong 1.5 giây',
        )
    ],
    's4_elise': [('0.4 / 0.6 / 0.8 Máu tối đa', '40 / 60 / 80% Máu tối đa')],
    's4_yuumi': [('0.3 / 0.4 / 0.5 Máu đã mất', '30 / 40 / 50% Máu đã mất')],
    's4_sett': [
        ('0.2 / 0.3 / 4 Máu tối đa', '20 / 30 / 400% Máu tối đa'),
        ('0.1 / 0.2 / 2 Máu tối đa', '10 / 20 / 200% Máu tối đa'),
    ],
    's5_kled': [('0.8 Máu tối đa', '80% Máu tối đa')],
    's5_garen': [
        ('0.2 / 0.3 / 4 Máu tối đa', '20 / 30 / 400% Máu tối đa'),
        ('0.3 / 0.3 / 2 (SMPTMáu) Máu tối đa', '30 / 30 / 200% Máu tối đa'),
    ],
    's6_warwick': [('0.1 / 0.1 / 0.1 máu hiện tại', '10 / 10 / 10% máu hiện tại')],
    's7_zac': [('0.1 / 0.1 / 0.2 Máu tối đa', '10 / 10 / 20% Máu tối đa')],
    's16_ryze': [('dưới 0.1 Máu', 'dưới 10% Máu')],
}


def apply_exact_desc_fixes(cid: str, desc: str) -> str:
    for old, new in DESC_EXACT_REPLACEMENTS.get(cid, ()):
        desc = desc.replace(old, new)
    return desc


def round_decimal_groups_in_desc(desc: str) -> str:
    """Round decimal damage/shield/heal/large-stat numbers to integers.
    Never modifies durations (s/giây), percentages with small decimal ratios, or attack speeds.
    """
    # 1. Handle slash groups of 2 or 3 numbers (a/b or a/b/c)
    slash_re = re.compile(r'(\d+(?:\.\d+)?(?:\s*/\s*\d+(?:\.\d+)?){1,2})')

    def repl_slash(m: re.Match) -> str:
        raw = m.group(1)
        if '.' not in raw:
            return raw
        after = desc[m.end():m.end() + 25]
        # Never touch durations (s/giây) or percents (%)
        if DUR_AFTER_RE.match(after) or after.lstrip().startswith('%'):
            return raw
        parts = re.split(r'(\s*/\s*)', raw)
        nums = [float(p) for p in parts[::2]]
        # Never round small fractional ratios (< 2) like 0.4 / 0.6 / 0.8 or 0.8/1 attack speed
        is_target_unit = bool(
            DMG_AFTER_RE.match(after)
            or SHIELD_AFTER_RE.match(after)
            or HEAL_AFTER_RE.match(after)
        )
        if min(nums) < 2.0:
            return raw
        if is_target_unit or max(nums) >= 10.0:
            for i in range(0, len(parts), 2):
                parts[i] = str(rhu(parts[i]))
            return ''.join(parts)
        return raw

    desc = slash_re.sub(repl_slash, desc)

    # 2. Handle standalone decimal numbers immediately followed by sát thương / ST / Lá Chắn / Khiên / Máu
    standalone_re = re.compile(
        r'(?<![/\d.])(\d+\.\d+)(?![/\d.])(\s*(?:tổng\s+)?(?:sát thương|st\b|lá chắn|khiên|máu))',
        re.IGNORECASE,
    )

    def repl_standalone(m: re.Match) -> str:
        num = float(m.group(1))
        if num < 2.0:
            return m.group(0)
        return f'{rhu(m.group(1))}{m.group(2)}'

    desc = standalone_re.sub(repl_standalone, desc)
    return desc


def sync_matching_triplet(
    desc: str,
    old_s1: float,
    old_s2: float,
    new_vals: list[int],
    kind: str,  # 'damage' or 'heal'
) -> tuple[str, bool]:
    """Replace all triplets in desc matching (old_s1, old_s2) within ±1.5."""
    unit_re = DMG_AFTER_RE if kind == 'damage' else HEAL_AFTER_RE
    changed = False

    # Pass 1: replace every triplet explicitly followed by damage (or heal) label
    def _replace_labeled(m: re.Match) -> str:
        nonlocal changed
        if m.group(6):  # skip %
            return m.group(0)
        after = desc[m.end():m.end() + 25]
        if DUR_AFTER_RE.match(after) or not unit_re.match(after):
            return m.group(0)
        a, b = float(m.group(1)), float(m.group(3))
        if abs(a - old_s1) <= 1.5 and abs(b - old_s2) <= 1.5:
            changed = True
            sep = m.group(2)
            return f'{new_vals[0]}{sep}{new_vals[1]}{m.group(4)}{new_vals[2]}'
        return m.group(0)

    desc = TRIPLET_RE.sub(_replace_labeled, desc)
    if changed:
        return desc, True

    # Pass 2: fallback for damage triplet written without immediate label (e.g. "gây 460/690/5000, chia đều")
    if kind == 'damage':
        def _replace_unlabeled(m: re.Match) -> str:
            nonlocal changed
            if m.group(6):
                return m.group(0)
            after = desc[m.end():m.end() + 25]
            if DUR_AFTER_RE.match(after) or SHIELD_AFTER_RE.match(after) or HEAL_AFTER_RE.match(after):
                return m.group(0)
            a, b = float(m.group(1)), float(m.group(3))
            if abs(a - old_s1) <= 1.5 and abs(b - old_s2) <= 1.5:
                changed = True
                sep = m.group(2)
                return f'{new_vals[0]}{sep}{new_vals[1]}{m.group(4)}{new_vals[2]}'
            return m.group(0)

        desc = TRIPLET_RE.sub(_replace_unlabeled, desc)
    return desc, changed


def main() -> int:
    overrides = json.loads(OVERRIDES_PATH.read_text(encoding='utf-8'))
    changed_sets = 0
    total_champs = 0
    synced_triplets = 0
    dual_fixed = 0
    override_updates = 0
    desc_rounded_champs = 0
    ss_updated_champs = 0

    for path in sorted(SETS_DIR.glob('set_*.json')):
        raw = path.read_text(encoding='utf-8')
        data = json.loads(raw)
        sn = data['seasonNumber']

        for c in data['champions']:
            total_champs += 1
            cid = c['id']
            cost = int(c.get('cost', 1))
            ab = c['ability']
            is_magic = bool(ab.get('isMagic', True))
            old_ss = list(ab.get('starScaling') or [])
            old_power = float(ab.get('power', 0))
            old_shield = float(ab.get('shieldPower', 0) or 0)
            old_desc = ab.get('description', '')
            ov_key = f's{sn}:{cid}'

            # Apply exact prose fixes first (ratios, out-of-sync text)
            desc = apply_exact_desc_fixes(cid, old_desc)

            # Determine pre-update [old_s1, old_s2] for matching triplet in desc
            if cid in DUAL_SHIELD_DMG_TARGETS:
                t1, t2, t3 = DUAL_SHIELD_DMG_TARGETS[cid]
                ab_for_calc = dict(ab, power=t1, starScaling=[t1, t2, t3])
                s1 = rhu(t1)
                s2 = rhu(t2)
                s3 = rhu(old_effective_power(ab_for_calc, 3, cost))
                match_s1, match_s2 = float(t1), float(t2)
                ab['power'] = s1
                dual_fixed += 1
            else:
                if len(old_ss) >= 3:
                    match_s1, match_s2 = float(old_ss[0]), float(old_ss[1])
                else:
                    match_s1 = old_power
                    match_s2 = old_power * (1.55 if is_magic else 1.50)
                s1 = rhu(old_effective_power(ab, 1, cost))
                s2 = rhu(old_effective_power(ab, 2, cost))
                s3 = rhu(old_effective_power(ab, 3, cost))
                if ab.get('dealsDamage') is False and ab.get('type') != 'healTeam':
                    ab['power'] = rhu(old_power)
                else:
                    ab['power'] = s1

            new_ss = [s1, s2, s3]
            if new_ss != ab.get('starScaling'):
                ss_updated_champs += 1
            ab['starScaling'] = new_ss

            if old_shield > 0:
                ab['shieldPower'] = rhu(old_shield)
            elif 'shieldPower' in ab and ab['shieldPower'] != 0:
                ab['shieldPower'] = rhu(old_shield)

            # Sync matching damage/heal triplet in description (skip non-damaging non-heal abilities)
            if ab.get('type') == 'healTeam':
                desc, ok = sync_matching_triplet(desc, match_s1, match_s2, new_ss, 'heal')
                if ok:
                    synced_triplets += 1
            elif ab.get('dealsDamage') is not False:
                desc, ok = sync_matching_triplet(desc, match_s1, match_s2, new_ss, 'damage')
                if ok:
                    synced_triplets += 1

            # Round ALL remaining decimal damage, shield, heal, and large stat (>=10) numbers
            desc = round_decimal_groups_in_desc(desc)

            if desc != old_desc:
                desc_rounded_champs += 1
                ab['description'] = desc

            # Keep champion_overrides.json in sync so build_and_verify_sets.py is idempotent
            if ov_key in overrides:
                ov = overrides[ov_key]
                if 'description' in ov and ov['description'] != ab['description']:
                    ov['description'] = ab['description']
                    override_updates += 1
                if 'power' in ov and ov['power'] != ab['power']:
                    ov['power'] = ab['power']
                    override_updates += 1
                if 'starScaling' in ov and ov['starScaling'] != ab['starScaling']:
                    ov['starScaling'] = ab['starScaling']
                    override_updates += 1
                if 'shieldPower' in ov and float(ov['shieldPower']) > 0 and ov['shieldPower'] != ab.get('shieldPower', 0):
                    ov['shieldPower'] = ab['shieldPower']
                    override_updates += 1

        out = json.dumps(data, ensure_ascii=False, indent=2) + '\n'
        if out != raw:
            path.write_text(out, encoding='utf-8')
            changed_sets += 1

    OVERRIDES_PATH.write_text(
        json.dumps(overrides, ensure_ascii=False, indent=2) + '\n',
        encoding='utf-8',
    )

    print(
        f'Normalized {total_champs} champions across 19 sets ({changed_sets} files changed).\n'
        f'  starScaling updated (int + 4g/5g 3★ floor): {ss_updated_champs}\n'
        f'  dual shield+damage separated: {dual_fixed}\n'
        f'  description triplets synced to starScaling: {synced_triplets}\n'
        f'  descriptions modified (sync/round/fix): {desc_rounded_champs}\n'
        f'  champion_overrides.json fields synced: {override_updates}'
    )
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
