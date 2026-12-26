#!/usr/bin/env python3
"""Patch missing mechanicKeys for stacking/reward/econ traits across all 19 TFT sets."""
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets' / 'sets'

PATCHES = {
    'set_05_reckoning.json': {
        'forgotten': 'stack_forgotten',
    },
    'set_08_monsters.json': {
        'anima_squad': 'stack_anima_fame',
        'heart': 'stack_heart_ap',
    },
    'set_09_runeterra.json': {
        'gunner': 'stack_gunner_ad',
        'redeemer': 'stack_redeemer_as',
    },
    'set_10_remix.json': {
        '8bit': 'stack_8bit',
    },
    'set_11_inkborn.json': {
        'dryad': 'stack_dryad',
        'inkshadow': 'grant_inkshadow',
    },
    'set_12_magic.json': {
        'bat_queen': 'reward_bat_queen',
        'ravenous': 'stack_ravenous',
    },
    'set_13_arcane.json': {
        'dominator': 'stack_dominator',
        'junker_king': 'periodic_junker_king',
    },
    'set_14_cyber.json': {
        'exotech': 'grant_exotech',
        'god_of_the_net': 'periodic_god_net',
        'soul_killer': 'reward_soul_killer',
        'marksman': 'stack_marksman',
    },
    'set_15_coliseum.json': {
        'soul_fighter': 'stack_soul_fighter',
        'the_champ': 'reward_the_champ',
        'the_crew': 'stack_the_crew',
    },
    'set_16_lore.json': {
        'blacksmith': 'periodic_blacksmith',
        'caretaker': 'reward_caretaker',
        'chronokeeper': 'stack_chronokeeper',
        'glutton': 'stack_glutton',
        'star_forger': 'stack_star_forger',
    },
    'set_17_spacegods.json': {
        'anima': 'econ_anima_s17',
        'commander': 'periodic_commander',
        'divine_duelist': 'reward_divine_duelist',
        'factory_new': 'stack_factory_new',
        'oracle': 'periodic_oracle',
        'psionic': 'grant_psionic',
    },
    'set_18_wilds.json': {
        'blossom': 'stack_blossom',
        'bounty_seeker': 'quest_bounty_seeker',
        'old_growth': 'stack_old_growth',
    },
    'set_19_prismatic.json': {
        '8_bit': 'stack_8bit',
        'freestyle': 'reward_freestyle',
        'gu_feng': 'stack_gu_feng',
        'indie': 'reward_indie',
        'record_mogul': 'periodic_record_mogul',
    },
}


def main():
    updated = 0
    for fname, mapping in sorted(PATCHES.items()):
        path = SETS_DIR / fname
        data = json.loads(path.read_text(encoding='utf-8'))
        changed = False
        found = set()
        for t in data['traits']:
            tid = t['id']
            if tid in mapping:
                found.add(tid)
                if t.get('mechanicKey') != mapping[tid]:
                    print(f'  {fname}: {tid} mechanicKey {t.get("mechanicKey")!r} -> {mapping[tid]!r}')
                    t['mechanicKey'] = mapping[tid]
                    changed = True
                    updated += 1
        missing = set(mapping.keys()) - found
        if missing:
            print(f'  [warn] {fname} missing traits: {sorted(missing)}')
        if changed:
            path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print(f'Patched {updated} mechanicKeys across 19 sets.')


if __name__ == '__main__':
    main()
