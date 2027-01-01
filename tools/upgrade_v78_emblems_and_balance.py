#!/usr/bin/env python3
"""Pocket Tactics v7.8.0 comprehensive 19-set data upgrade:
1. Assign 8 distinct Spatula (emblemComponent) + 8 distinct Frying Pan (panEmblemComponent)
   = 16 unique non-overlapping multi-tier emblems per set across ALL 19 sets (0 unique 1-unit traits!).
2. Authentic TFT 4.5 emblems (including Spatula + Rod = Dragonsoul) and Set 1 preserved.
3. Fix ALL 12 monotonic stat-drop traits across 10 sets + Set 4.5 empty/under-tuned traits.
4. Fix ALL 23 false knockupSlam champions (ccType == 'none') across Sets 4-10.
5. Rebalance Set 4.5 champions (Tristana, Sivir, Kayle, Olaf, Vi, Darius, Irelia, Samira, Brand, Wukong, Lulu, Fiora, Jarvan, Pyke).
6. Trim excessive ccDuration (> 2.2s) on 1-3 cost units across all 19 sets.
7. Set S9.5 seasonalItemGroup = 'zaun'.
"""
import glob
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets' / 'sets'
COMPS = ['sword', 'bow', 'rod', 'tear', 'vest', 'cloak', 'belt', 'glove']

# Explicit authentic recipes for Set 1 and Set 4.5
EXPLICIT_SPATULA = {
    1: {
        'sword': 'assassin',
        'bow': 'blademaster',
        'rod': 'sorcerer',
        'tear': 'demon',
        'vest': 'knight',
        'cloak': 'shapeshifter',
        'belt': 'glacial',
        'glove': 'yordle',
    },
    4: {
        'sword': 'divine',
        'bow': 'duelist',
        'rod': 'dragonsoul',
        'tear': 'mage',
        'vest': 'vanguard',
        'cloak': 'elderwood',
        'belt': 'warlord',
        'glove': 'assassin',
    },
}

EXPLICIT_PAN = {
    1: {
        'sword': 'ranger',
        'bow': 'gunslinger',
        'rod': 'elementalist',
        'tear': 'wild',
        'vest': 'guardian',
        'cloak': 'noble',
        'belt': 'brawler',
        'glove': 'imperial',
    },
    4: {
        'sword': 'slayer',
        'bow': 'sharpshooter',
        'rod': 'spirit',
        'tear': 'enlightened',
        'vest': 'brawler',
        'cloak': 'mystic',
        'belt': 'cultist',
        'glove': 'executioner',
    },
}


def is_multi_tier(trait: dict) -> bool:
    return any(tier.get('count', 0) >= 2 for tier in trait.get('tiers', []))


def max_tier(trait: dict) -> int:
    return max((tier.get('count', 0) for tier in trait.get('tiers', [])), default=0)


def assign_emblems(data: dict) -> None:
    sn = data['seasonNumber']
    traits = data['traits']
    by_id = {t['id']: t for t in traits}
    champs = data['champions']
    champ_counts = {}
    for c in champs:
        for tid in c['traits']:
            champ_counts[tid] = champ_counts.get(tid, 0) + 1

    # Clear existing emblem assignments cleanly first
    for t in traits:
        t.pop('emblemComponent', None)
        t.pop('panEmblemComponent', None)

    if sn in EXPLICIT_SPATULA and sn in EXPLICIT_PAN:
        for comp, tid in EXPLICIT_SPATULA[sn].items():
            assert tid in by_id, f"S{sn}: missing spatula trait {tid}"
            by_id[tid]['emblemComponent'] = comp
        for comp, tid in EXPLICIT_PAN[sn].items():
            assert tid in by_id, f"S{sn}: missing pan trait {tid}"
            by_id[tid]['panEmblemComponent'] = comp
        return

    # For all other sets (2, 3, 5-19): preserve existing valid multi-tier Spatula recipes
    # (never unique 1-unit traits, never duplicates)
    multi_traits = [t for t in traits if is_multi_tier(t)]
    orig_spat = {}
    # Note: we reload from git original? No, just use what was loaded before clearing
    # Handled by capturing before loop below.


def assign_emblems_preserving(data: dict, old_spat: dict[str, str]) -> None:
    sn = data['seasonNumber']
    traits = data['traits']
    by_id = {t['id']: t for t in traits}
    champs = data['champions']
    champ_counts = {}
    for c in champs:
        for tid in c['traits']:
            champ_counts[tid] = champ_counts.get(tid, 0) + 1

    for t in traits:
        t.pop('emblemComponent', None)
        t.pop('panEmblemComponent', None)

    if sn in EXPLICIT_SPATULA and sn in EXPLICIT_PAN:
        for comp, tid in EXPLICIT_SPATULA[sn].items():
            assert tid in by_id, f"S{sn}: missing spatula trait {tid}"
            assert is_multi_tier(by_id[tid]), f"S{sn}: {tid} is not multi-tier"
            by_id[tid]['emblemComponent'] = comp
        for comp, tid in EXPLICIT_PAN[sn].items():
            assert tid in by_id, f"S{sn}: missing pan trait {tid}"
            assert is_multi_tier(by_id[tid]), f"S{sn}: {tid} is not multi-tier"
            by_id[tid]['panEmblemComponent'] = comp
        return

    multi_traits = [t for t in traits if is_multi_tier(t)]
    used = set()
    spat_assigned = {}

    # 1. Preserve valid old Spatula assignments
    for comp in COMPS:
        tid = old_spat.get(comp)
        if tid and tid in by_id and tid not in used and is_multi_tier(by_id[tid]):
            spat_assigned[comp] = tid
            used.add(tid)

    # 2. Fill any missing Spatula slot prioritizing Origins with maxTier > champCount
    def need_score(t: dict, prefer_origin: bool) -> tuple:
        mt = max_tier(t)
        cc = champ_counts.get(t['id'], 0)
        needs_emblem = 1 if mt > cc else 0
        type_match = 1 if (t.get('isOrigin', True) == prefer_origin) else 0
        return (needs_emblem, type_match, mt, -cc, t['id'])

    for comp in COMPS:
        if comp not in spat_assigned:
            cands = sorted(
                [t for t in multi_traits if t['id'] not in used],
                key=lambda t: need_score(t, True),
                reverse=True,
            )
            pick = cands[0]['id']
            spat_assigned[comp] = pick
            used.add(pick)

    for comp, tid in spat_assigned.items():
        by_id[tid]['emblemComponent'] = comp

    # 3. Assign 8 distinct Frying Pan recipes prioritizing Classes & traits needing emblem
    pan_cands = sorted(
        [t for t in multi_traits if t['id'] not in used],
        key=lambda t: need_score(t, False),
        reverse=True,
    )
    assert len(pan_cands) >= 8, f"S{sn}: not enough multi-tier traits for pan ({len(pan_cands)})"
    for comp, t in zip(COMPS, pan_cands[:8]):
        t['panEmblemComponent'] = comp
        used.add(t['id'])


def fix_stat_drops(data: dict) -> None:
    sn = data['seasonNumber']
    by_id = {t['id']: t for t in data['traits']}

    def set_tiers_bonus(tid: str, bonuses_by_count: dict[int, dict]):
        if tid not in by_id:
            return
        for tier in by_id[tid]['tiers']:
            cnt = tier['count']
            if cnt in bonuses_by_count:
                tier['bonus'] = bonuses_by_count[cnt]

    if sn == 3:
        set_tiers_bonus('protector', {
            2: {'armor': 22.0, 'mr': 22.0},
            4: {'armor': 42.0, 'mr': 42.0, 'shield': 120.0},
            6: {'armor': 70.0, 'mr': 70.0, 'shield': 240.0},
        })
    elif sn == 4:
        set_tiers_bonus('vanguard', {
            2: {'armor': 100.0, 'mr': 20.0},
            4: {'armor': 220.0, 'mr': 40.0},
            6: {'armor': 400.0, 'mr': 65.0},
            8: {'armor': 700.0, 'mr': 100.0},
        })
        set_tiers_bonus('warlord', {
            3: {'hp': 250.0, 'ap': 25.0},
            6: {'hp': 500.0, 'ap': 50.0},
            9: {'hp': 850.0, 'ap': 85.0},
            11: {'hp': 1400.0, 'ap': 140.0},
        })
        set_tiers_bonus('assassin', {
            2: {'critChance': 0.15, 'damageAmp': 0.10},
            4: {'critChance': 0.30, 'damageAmp': 0.25},
            6: {'critChance': 0.55, 'damageAmp': 0.45},
        })
        set_tiers_bonus('ninja', {
            1: {'ad': 45.0, 'ap': 45.0},
            4: {'ad': 120.0, 'ap': 120.0},
        })
        set_tiers_bonus('divine', {
            2: {},
            4: {},
            6: {},
            8: {},
        })
        set_tiers_bonus('executioner', {
            2: {'critChance': 0.20, 'damageAmp': 0.12},
            3: {'critChance': 0.35, 'damageAmp': 0.22},
            4: {'critChance': 0.55, 'damageAmp': 0.35},
        })
        set_tiers_bonus('duelist', {
            2: {},
            4: {},
            6: {},
            8: {},
        })
        set_tiers_bonus('sharpshooter', {
            2: {},
            4: {},
            6: {},
        })
        set_tiers_bonus('dragonsoul', {
            3: {},
            6: {},
            9: {},
        })
        set_tiers_bonus('elderwood', {
            3: {'armor': 15.0, 'mr': 15.0, 'ad': 8.0, 'ap': 8.0},
            6: {'armor': 30.0, 'mr': 30.0, 'ad': 18.0, 'ap': 18.0},
            9: {'armor': 55.0, 'mr': 55.0, 'ad': 35.0, 'ap': 35.0},
        })
        set_tiers_bonus('spirit', {
            2: {'attackSpeed': 0.15},
            4: {'attackSpeed': 0.30},
            6: {'attackSpeed': 0.50},
        })
        set_tiers_bonus('enlightened', {
            2: {'manaPerSec': 2.0},
            4: {'manaPerSec': 4.0},
            6: {'manaPerSec': 7.0},
            8: {'manaPerSec': 11.0},
        })
        set_tiers_bonus('mage', {
            3: {'ap': 10.0},
            5: {'ap': 30.0},
            7: {'ap': 60.0},
            10: {'ap': 100.0},
        })
        set_tiers_bonus('adept', {
            2: {},
            3: {},
            4: {},
        })
        set_tiers_bonus('brawler', {
            2: {'hp': 400.0, 'ad': 10.0},
            4: {'hp': 750.0, 'ad': 22.0},
            6: {'hp': 1150.0, 'ad': 45.0},
            8: {'hp': 1700.0, 'ad': 80.0},
        })
    elif sn == 6:
        set_tiers_bonus('bodyguard', {
            2: {'armor': 80.0, 'shield': 200.0},
            4: {'armor': 160.0, 'shield': 400.0},
            6: {'armor': 250.0, 'shield': 800.0},
            8: {'armor': 400.0, 'shield': 1800.0},
        })
    elif sn == 7:
        set_tiers_bonus('mystic', {
            2: {'mr': 40.0},
            3: {'mr': 80.0},
            4: {'mr': 150.0},
            5: {'mr': 240.0},
        })
    elif sn == 10:
        set_tiers_bonus('country', {
            3: {'ad': 18.0, 'damageAmp': 0.08},
            5: {'ad': 32.0, 'damageAmp': 0.14, 'armor': 30.0, 'mr': 30.0},
            7: {'ad': 50.0, 'damageAmp': 0.22, 'armor': 60.0, 'mr': 60.0},
        })
        set_tiers_bonus('guardian', {
            2: {'hp': 220.0},
            4: {'hp': 420.0, 'shield': 180.0},
            6: {'hp': 700.0, 'shield': 360.0},
        })
    elif sn == 12:
        set_tiers_bonus('sugarcraft', {
            2: {'ap': 22.0, 'manaPerSec': 1.0},
            4: {'ap': 44.0, 'manaPerSec': 2.0},
            6: {'ap': 72.0, 'manaPerSec': 3.0, 'hp': 150.0},
            8: {'ap': 110.0, 'manaPerSec': 4.0, 'hp': 500.0},
        })
    elif sn == 13:
        set_tiers_bonus('scrap', {
            2: {'hp': 85.0, 'damageAmp': 0.06},
            4: {'hp': 170.0, 'damageAmp': 0.12},
            6: {'hp': 280.0, 'damageAmp': 0.18, 'shield': 180.0},
            9: {'hp': 450.0, 'damageAmp': 0.28, 'shield': 360.0},
        })
        set_tiers_bonus('visionary', {
            2: {'manaPerSec': 2.0, 'ap': 10.0},
            4: {'manaPerSec': 4.0, 'ap': 20.0},
            6: {'manaPerSec': 6.0, 'ap': 30.0},
            8: {'manaPerSec': 8.0, 'ap': 50.0},
        })
    elif sn == 16:
        set_tiers_bonus('gunslinger', {
            2: {'ad': 22.0, 'damageAmp': 0.10},
            4: {'ad': 44.0, 'damageAmp': 0.22},
        })
    elif sn == 17:
        set_tiers_bonus('fateweaver', {
            2: {'critChance': 0.20, 'damageAmp': 0.10},
            4: {'critChance': 0.35, 'damageAmp': 0.22},
        })
    elif sn == 18:
        set_tiers_bonus('hunter', {
            2: {'attackSpeed': 0.20, 'ad': 8.0},
            3: {'attackSpeed': 0.40, 'ad': 16.0},
            4: {'attackSpeed': 0.60, 'ad': 24.0},
            5: {'attackSpeed': 0.75, 'ad': 32.0},
        })

    # Generic safety guarantee: enforce monotonic non-decreasing bonuses across tiers
    for t in data['traits']:
        tiers = t.get('tiers', [])
        for i in range(1, len(tiers)):
            prev_b = tiers[i - 1].get('bonus', {})
            curr_b = tiers[i].setdefault('bonus', {})
            for k, v in prev_b.items():
                if v > 0 and curr_b.get(k, 0) < v:
                    curr_b[k] = v


def fix_champions_and_cc(data: dict) -> tuple[int, int]:
    sn = data['seasonNumber']
    fixed_knockup = 0
    trimmed_cc = 0

    for c in data['champions']:
        ab = c['ability']
        cid = c['id']

        # Fix false knockupSlam (type == knockupSlam but ccType == 'none')
        if ab.get('type') == 'knockupSlam' and ab.get('ccType', 'none') == 'none':
            fixed_knockup += 1
            if ab.get('asBuff', 0) > 0:
                ab['type'] = 'empowerBuff'
            elif c.get('range', 1) >= 3:
                ab['type'] = 'lineShot'
            else:
                ab['type'] = 'singleNuke'

        # Set 4.5 targeted balance & authentic skill corrections
        if sn == 4:
            if cid == 's4_tristana':
                c['maxMana'] = 65
                ab['type'] = 'empowerBuff'
                ab['asBuff'] = 0.35
                ab['power'] = 35
                ab['radius'] = 1
                ab['starScaling'] = [35.0, 55.0, 80.0]
                ab['description'] = 'Nhận 40% Tốc Độ Đánh và bắn thêm sát thương phép trong 3 giây.'
            elif cid == 's4_katarina':
                c['hp'] = 650
                c['startMana'] = 45
                c['maxMana'] = 90
            elif cid == 's4_garen':
                ab['power'] = 350
                ab['starScaling'] = [350.0, 550.0, 900.0]
            elif cid == 's4_sivir':
                c['maxMana'] = 60
                ab['asBuff'] = 0.50
                ab['power'] = 160
                ab['starScaling'] = [160.0, 250.0, 410.0]
            elif cid == 's4_kayle':
                ab['type'] = 'lineShot'
                ab['power'] = 220
                ab['starScaling'] = [220.0, 340.0, 750.0]
                ab['asBuff'] = 0.35
                ab['ccType'] = 'none'
                ab['ccDuration'] = 0.0
            elif cid == 's4_olaf':
                ab['type'] = 'empowerBuff'
                ab['power'] = 180
                ab['starScaling'] = [180.0, 280.0, 620.0]
                ab['asBuff'] = 0.85
                ab['ccType'] = 'none'
                ab['ccDuration'] = 0.0
            elif cid == 's4_vi':
                ab['type'] = 'singleNuke'
                ab['ccType'] = 'none'
                ab['ccDuration'] = 0.0
            elif cid == 's4_darius':
                ab['type'] = 'executeStrike'
                ab['ccType'] = 'none'
                ab['ccDuration'] = 0.0
            elif cid == 's4_irelia':
                ab['power'] = 200
                ab['starScaling'] = [200.0, 320.0, 520.0]
            elif cid == 's4_samira':
                ab['power'] = 180
                ab['starScaling'] = [180.0, 300.0, 750.0]
            elif cid == 's4_brand':
                ab['ccType'] = 'none'
                ab['ccDuration'] = 0.0
            elif cid == 's4_wukong':
                ab['ccType'] = 'none'
                ab['ccDuration'] = 0.0
            elif cid == 's4_lulu':
                ab['type'] = 'shieldBuff'
                ab['shieldPower'] = 400.0
                ab['radius'] = 1
                ab['ccType'] = 'knockup'
                ab['ccDuration'] = 1.0
            elif cid == 's4_fiora':
                ab['ccDuration'] = 1.0
            elif cid == 's4_jarvan':
                ab['ccDuration'] = 1.0
            elif cid == 's4_pyke':
                ab['ccDuration'] = 1.2

        # Trim excessive CC durations on 1-3 cost units across all 19 sets
        if c['cost'] <= 3 and ab.get('ccType', 'none') in ('stun', 'knockup', 'freeze'):
            max_dur = 1.2 if c['cost'] == 1 else (1.4 if c['cost'] == 2 else 1.6)
            if ab.get('ccDuration', 0) > max_dur:
                ab['ccDuration'] = max_dur
                trimmed_cc += 1

    return fixed_knockup, trimmed_cc


def main():
    total_fk = 0
    total_trimmed = 0
    for path in sorted(SETS_DIR.glob('set_*.json')):
        with open(path, encoding='utf-8') as f:
            data = json.load(f)
        sn = data['seasonNumber']

        # Capture existing Spatula assignments before clearing
        old_spat = {}
        for t in data['traits']:
            ec = t.get('emblemComponent')
            if ec in COMPS and ec not in old_spat:
                old_spat[ec] = t['id']

        assign_emblems_preserving(data, old_spat)
        fix_stat_drops(data)
        fk, tc = fix_champions_and_cc(data)
        total_fk += fk
        total_trimmed += tc

        if sn == 9:
            data.setdefault('features', {})['seasonalItemGroup'] = 'zaun'

        # Verify emblems strictly
        spat = {t['emblemComponent']: t['id'] for t in data['traits'] if t.get('emblemComponent')}
        pan = {t['panEmblemComponent']: t['id'] for t in data['traits'] if t.get('panEmblemComponent')}
        assert len(spat) == 8, f"S{sn}: spat={spat}"
        assert len(pan) == 8, f"S{sn}: pan={pan}"
        assert set(spat.values()).isdisjoint(set(pan.values())), f"S{sn}: overlap {set(spat.values()) & set(pan.values())}"
        assert len(set(spat.values()) | set(pan.values())) == 16, f"S{sn}: not 16 unique"

        # Verify 0 stat drops
        for t in data['traits']:
            tiers = t.get('tiers', [])
            for i in range(1, len(tiers)):
                pb = tiers[i - 1].get('bonus', {})
                cb = tiers[i].get('bonus', {})
                for k, v in pb.items():
                    if v > 0 and cb.get(k, 0) < v:
                        raise AssertionError(f"S{sn} {t['id']}.{k} dropped: {v} -> {cb.get(k, 0)}")

        with open(path, 'w', encoding='utf-8') as f:
            json.dump(data, f, ensure_ascii=False, indent=2)
            f.write('\n')

        print(f"OK S{sn:02d} {path.name}: spat={len(spat)} pan={len(pan)} overlap=0 fk_fixed={fk} cc_trimmed={tc}")

    print(f"\nDONE! Fixed {total_fk} false knockupSlam, trimmed {total_trimmed} excessive CCs across 19 sets.")


if __name__ == '__main__':
    main()
