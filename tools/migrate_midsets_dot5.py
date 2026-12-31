#!/usr/bin/env python3
"""Migrates Sets 3–9 in assets/sets/ to their authentic mid-set (.5) versions:
  - set_03_galaxies.json   -> Set 3.5 (57 champs, 24 traits)
  - set_04_fates.json      -> Set 4.5 Festival of Beasts (58 champs, 27 traits)
  - set_05_reckoning.json  -> Set 5.5 Dawn of Heroes (57 champs, 26 traits)
  - set_06_hextech.json    -> Set 6.5 Neon Nights (59 champs, 27 traits)
  - set_07_dragons.json    -> Set 7.5 Uncharted Realms (59 champs incl. 12 Dragons, 29 traits)
  - set_08_monsters.json   -> Set 8.5 Glitched Out!! (59 champs, 28 traits)
  - set_09_runeterra.json  -> Set 9.5 Horizonbound (59 champs, 28 traits)
"""
from __future__ import annotations

import html
import json
import pathlib
import re
from typing import Any

ROOT = pathlib.Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets' / 'sets'
CDRAGON_DIR = pathlib.Path(
    '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/'
    '26bebf82-6bb1-49ce-b667-ec65c91d9ba2/scratch/cdragon_midsets'
)

# ---------------------------------------------------------------------------
# Normalization & Cleaning Helpers
# ---------------------------------------------------------------------------

def norm(s: str) -> str:
    return re.sub(r'[^a-z0-9]', '', re.sub(r'\(.*?\)', '', (s or '').lower()))


def to_snake(s: str) -> str:
    s = re.sub(r'\(.*?\)', '', (s or '').strip())
    s = s.replace("'", '').replace('&', 'and').replace('/', '_').replace('-', '_').replace('.', '').replace(':', '_')
    s = re.sub(r'[^a-zA-Z0-9]+', '_', s).strip('_').lower()
    return s or 'trait'


def fmt_num(val: Any) -> str:
    if isinstance(val, (int, float)):
        if abs(val - round(val)) < 1e-6:
            return str(int(round(val)))
        return f'{val:.1f}'.rstrip('0').rstrip('.')
    return str(val)


ICON_MAP = {
    'scaleap': 'SMPT',
    'scalead': 'SMCK',
    'scalehealth': 'Máu',
    'scaleas': 'Tốc đánh',
    'scalearmor': 'Giáp',
    'scalemr': 'KP',
    'scaleda': 'Khuếch đại ST',
    'scaledr': 'Chống chịu',
    'scalecrit': 'TLCM',
    'scalecritmult': 'STCM',
    'scalemana': 'Mana',
    'scalesv': 'Hút máu TP',
    'scalelevel': 'Cấp',
    'scalegold': 'Vàng',
    'scalesize': 'Kích thước',
    'scaleshield': 'Khiên',
    'scalerange': 'Tầm đánh',
    'scaledamage': 'Sát thương',
    'scaleomnivamp': 'Hút máu TP',
}

STYLE_TO_TIER = {
    1: 'bronze',
    2: 'silver',
    3: 'gold',
    4: 'gold',
    5: 'prismatic',
    6: 'prismatic',
}

COLOR_PALETTE = [
    '#38BDF8', '#F59E0B', '#A855F7', '#EF4444', '#10B981', '#EC4899',
    '#6366F1', '#14B8A6', '#F97316', '#84CC16', '#EAB308', '#8B5CF6',
    '#06B6D4', '#F43F5E', '#60A5FA', '#C084FC', '#2DD4BF', '#FB923C',
]

EMBLEM_COMPS = ['sword', 'bow', 'rod', 'tear', 'vest', 'cloak', 'belt', 'glove']

ORIGIN_HINTS = {
    # 4.5
    'cultist', 'elderwood', 'warlord', 'spirit', 'enlightened', 'divine',
    'dragonsoul', 'fabled', 'fortune', 'ninja', 'exile', 'emperor', 'daredevil', 'boss',
    # 5.5
    'abomination', 'dawnbringer', 'draconic', 'forgotten', 'hellion', 'ironclad',
    'nightbringer', 'redeemed', 'revenant', 'sentinel', 'victorious', 'cruel', 'inanimate',
    # 6.5
    'chemtech', 'clockwork', 'debonair', 'enforcer', 'hextech', 'mercenary',
    'mutant', 'scrap', 'socialite', 'syndicate', 'yordle', 'yordle_lord', 'rival',
    # 7.5
    'astral', 'darkflight', 'guild', 'jade', 'lagoon', 'mirage', 'monolith',
    'ragewing', 'scalescorn', 'shimmerscale', 'tempest', 'whispers', 'prodigy',
    # 8.5
    'admin', 'anima_squad', 'corrupted', 'forecaster', 'gadgeteen', 'infiniteam',
    'lasercorps', 'mecha_prime', 'ox_force', 'parallel', 'riftwalker',
    'star_guardian', 'supers', 'threat', 'underground',
    # 9.5
    'bilgewater', 'darkin', 'demacia', 'freljord', 'ionia', 'ixtal', 'noxus',
    'piltover', 'shurima', 'targon', 'void', 'wanderer', 'zaun', 'empress', 'reaver_king', 'technogenius',
}

TEAMWIDE_TRAITS = {
    4: {'cultist', 'spirit', 'adept', 'mystic', 'keeper', 'syphoner'},
    5: {'ironclad', 'mystic', 'knight', 'invoker'},
    6: {'clockwork', 'enforcer', 'scrap', 'socialite', 'enchanter', 'scholar'},
    7: {'guild', 'jade', 'mystic', 'tempest', 'monolith'},
    8: {'aegis', 'forecaster', 'heart', 'mascot'},
    9: {'freljord', 'invoker', 'targon', 'strategist'},
}

# Exact authentic mechanicKey mapping per season (all must exist in TraitMechanics.registeredMechanicKeys)
TRAIT_MECH_KEY: dict[tuple[int, str], str] = {
    # Set 4.5
    (4, 'cultist'): 'cultist',
    (4, 'elderwood'): 'elderwood',
    (4, 'warlord'): 'warlord',
    (4, 'spirit'): 'spirit',
    (4, 'enlightened'): 'enlightened',
    (4, 'divine'): 'divine',
    (4, 'dragonsoul'): 'dragonsoul',
    (4, 'fabled'): 'fabled',
    (4, 'fortune'): 'econ_fortune',
    (4, 'ninja'): 'ninja',
    (4, 'exile'): 'exile_lone',
    (4, 'emperor'): 'emperor',
    (4, 'daredevil'): 'daredevil',
    (4, 'boss'): 'boss',
    (4, 'vanguard'): 'vanguard',
    (4, 'mage'): 'mage',
    (4, 'sharpshooter'): 'sharpshooter',
    (4, 'assassin'): 'assassin',
    (4, 'adept'): 'adept',
    (4, 'mystic'): 'mystic',
    (4, 'keeper'): 'keeper',
    (4, 'brawler'): 'brawler',
    (4, 'duelist'): 'duelist',
    (4, 'slayer'): 'slayer',
    (4, 'executioner'): 'executioner',
    (4, 'syphoner'): 'syphoner',
    (4, 'blacksmith'): 'periodic_blacksmith',
    # Set 5.5
    (5, 'abomination'): 'abomination',
    (5, 'dawnbringer'): 'dawnbringer',
    (5, 'draconic'): 'econ_draconic',
    (5, 'forgotten'): 'stack_forgotten',
    (5, 'hellion'): 'hellion',
    (5, 'ironclad'): 'ironclad_s5',
    (5, 'nightbringer'): 'nightbringer',
    (5, 'redeemed'): 'redeemed',
    (5, 'revenant'): 'revenant',
    (5, 'sentinel'): 'sentinel_s5',
    (5, 'victorious'): 'victorious',
    (5, 'cruel'): 'cruel',
    (5, 'inanimate'): 'inanimate',
    (5, 'assassin'): 'assassin',
    (5, 'brawler'): 'brawler',
    (5, 'cannoneer'): 'cannoneer',
    (5, 'caretaker'): 'caretaker',
    (5, 'cavalier'): 'cavalier',
    (5, 'invoker'): 'ocean',
    (5, 'knight'): 'knight',
    (5, 'legionnaire'): 'legionnaire',
    (5, 'mystic'): 'mystic',
    (5, 'ranger'): 'ranger',
    (5, 'renewer'): 'renewer',
    (5, 'skirmisher'): 'skirmisher',
    (5, 'spellweaver'): 'arcanist',
    # Set 6.5
    (6, 'chemtech'): 'chemtech',
    (6, 'clockwork'): 'clockwork',
    (6, 'debonair'): 'debonair',
    (6, 'enforcer'): 'enforcer',
    (6, 'hextech'): 's6_hextech',
    (6, 'mercenary'): 'econ_mercenary',
    (6, 'mutant'): 'mutant',
    (6, 'scrap'): 'scrap',
    (6, 'socialite'): 'socialite',
    (6, 'syndicate'): 'syndicate',
    (6, 'yordle'): 'yordle_free_unit',
    (6, 'rival'): 'rival',
    (6, 'arcanist'): 'arcanist',
    (6, 'assassin'): 'assassin',
    (6, 'bodyguard'): 'bodyguard',
    (6, 'bruiser'): 'bruiser',
    (6, 'challenger'): 'challenger',
    (6, 'colossus'): 'colossus',
    (6, 'enchanter'): 'enchanter',
    (6, 'glutton'): 'glutton',
    (6, 'innovator'): 'innovator',
    (6, 'mastermind'): 'mastermind',
    (6, 'scholar'): 'ocean',
    (6, 'sniper'): 'sniper',
    (6, 'striker'): 'striker',
    (6, 'transformer'): 'form_swapper',
    (6, 'twinshot'): 'sharpshooter',
    # Set 7.5
    (7, 'astral'): 'astral',
    (7, 'darkflight'): 'darkflight',
    (7, 'guild'): 'guild',
    (7, 'jade'): 'jade',
    (7, 'lagoon'): 'econ_lagoon',
    (7, 'mirage'): 'mirage',
    (7, 'monolith'): 'monolith_s7',
    (7, 'ragewing'): 'duelist',
    (7, 'scalescorn'): 'scalescorn',
    (7, 'shimmerscale'): 'econ_shimmerscale',
    (7, 'tempest'): 'tempest',
    (7, 'whispers'): 'whispers',
    (7, 'prodigy'): 'prodigy_s7',
    (7, 'assassin'): 'assassin',
    (7, 'bard'): 'bard',
    (7, 'bruiser'): 'bruiser',
    (7, 'cannoneer'): 'cannoneer',
    (7, 'cavalier'): 'cavalier',
    (7, 'dragon'): 's7_dragon',
    (7, 'dragonmancer'): 'dragonmancer',
    (7, 'evoker'): 'ocean',
    (7, 'guardian'): 'guardian_shield',
    (7, 'mage'): 'mage',
    (7, 'mystic'): 'mystic',
    (7, 'shapeshifter'): 'shapeshifter_transform',
    (7, 'spell_thief'): 'spellthief',
    (7, 'starcaller'): 'starcaller',
    (7, 'swiftshot'): 'sniper',
    (7, 'warrior'): 'warrior',
    # Set 8.5
    (8, 'admin'): 'admin',
    (8, 'anima_squad'): 'stack_anima_fame',
    (8, 'corrupted'): 'corrupted',
    (8, 'forecaster'): 'forecaster',
    (8, 'gadgeteen'): 'gadgeteen',
    (8, 'infiniteam'): 'infiniteam',
    (8, 'lasercorps'): 'lasercorps',
    (8, 'mecha_prime'): 'mecha_prime',
    (8, 'ox_force'): 'ox_force',
    (8, 'parallel'): 'parallel',
    (8, 'riftwalker'): 'riftwalker',
    (8, 'star_guardian'): 'star_guardian',
    (8, 'supers'): 'supers',
    (8, 'threat'): 'threat',
    (8, 'underground'): 'econ_underground',
    (8, 'ace'): 'ace',
    (8, 'aegis'): 'mystic',
    (8, 'brawler'): 'brawler',
    (8, 'defender'): 'defender',
    (8, 'duelist'): 'duelist',
    (8, 'hacker'): 'assassin',
    (8, 'heart'): 'stack_heart_ap',
    (8, 'mascot'): 'mascot',
    (8, 'prankster'): 'prankster',
    (8, 'quickdraw'): 'quickdraw',
    (8, 'renegade'): 'renegade',
    (8, 'spellslinger'): 'spellslinger',
    (8, 'sureshot'): 'sureshot',
    # Set 9.5
    (9, 'bilgewater'): 'bilgewater_s9',
    (9, 'darkin'): 'darkin',
    (9, 'demacia'): 'demacia',
    (9, 'freljord'): 'freljord',
    (9, 'ionia'): 'ionia',
    (9, 'ixtal'): 'ixtal',
    (9, 'noxus'): 'noxus',
    (9, 'piltover'): 'econ_piltover',
    (9, 'shurima'): 'shurima',
    (9, 'targon'): 'targon',
    (9, 'void'): 'void_summon',
    (9, 'wanderer'): 'wanderer',
    (9, 'zaun'): 'zaun',
    (9, 'bastion'): 'bastion',
    (9, 'bruiser'): 'bruiser',
    (9, 'challenger'): 'challenger',
    (9, 'empress'): 'empress',
    (9, 'gunner'): 'stack_gunner_ad',
    (9, 'invoker'): 'ocean',
    (9, 'juggernaut'): 'juggernaut',
    (9, 'multicaster'): 'multicaster',
    (9, 'reaver_king'): 'reaver_king',
    (9, 'rogue'): 'rogue',
    (9, 'slayer'): 'slayer',
    (9, 'sorcerer'): 'arcanist',
    (9, 'strategist'): 'strategist',
    (9, 'technogenius'): 'technogenius',
    (9, 'vanquisher'): 'vanquisher',
}

CUSTOM_HANDLER_FALLBACK = {
    'blitzcrank': 'blitzcrank_hook',
    'lee sin': 'leesin_kick',
    "k'sante": 'ksante_knockout',
    'mordekaiser': 'mordekaiser_realm',
    'azir': 'azir_soldiers',
    'zed': 'zed_clone',
    'veigar': 'veigar_perm_ap',
    "cho'gath": 'chogath_feast_hp',
    'heimerdinger': 'heimer_turret_upgrade',
    'tahm kench': 'tahm_kench_devour',
    'kassadin': 'kassadin_mana_steal',
    "rek'sai": 'reksai_burrow',
    'elise': 'elise_spider_form',
    'nidalee': 'nidalee_cougar_form',
    'pyke': 'pyke_phantom_stun',
    'urgot': 'urgot_grind',
    'thresh': 'thresh_lantern_pull',
    'sett': 'sett_showstopper',
    'singed': 'singed_fling',
    'viego': 'viego_possess',
    'warwick': 'warwick_hunt',
}

# Champions whose ability is NOT the classic custom handler in that specific .5 set
NON_HANDLER_OVERRIDES = {
    (8, 'blitzcrank'),   # Set 8.5 Blitzcrank is shield tank, NOT hook!
    (6, 'mordekaiser'),
    (7, 'syfen'),
    (9, 'mordekaiser'),  # S9.5 Mordekaiser grants shield + range/on-hit, not realm
    (6, 'kassadin'),     # S6.5 Kassadin is mana-reave cone/shield, fine to keep or check
    (9, 'kassadin'),
    (8, 'warwick'),      # S8.5 Warwick is AS/heal melee bruiser
    (7, 'pyke'),         # S7.5 removed Pyke anyway
    (4, 'pyke'),
    (5, 'pyke'),
    (8, 'pyke'),
}

# Set 7.5: Dragon exact origin-first order + canonical costs (shopTier 3->6g, 4->7g, 5->8g)
S75_DRAGONS = {
    'nomsy':    (6, 3, ['prodigy', 'dragon', 'mage']),
    'zippy':    (6, 3, ['guild', 'dragon']),
    'daeja':    (7, 4, ['mirage', 'dragon']),
    'idas':     (7, 4, ['shimmerscale', 'dragon', 'guardian']),
    'shiohyu':  (7, 4, ['jade', 'dragon', 'mystic']),
    'sohm':     (7, 4, ['lagoon', 'dragon', 'mage']),
    'swain':    (7, 4, ['darkflight', 'dragon']),
    'syfen':    (7, 4, ['whispers', 'dragon', 'bruiser']),
    'aoshin':   (8, 5, ['tempest', 'dragon']),
    'aurelionsol': (8, 5, ['astral', 'dragon', 'evoker']),
    'shyvana':  (8, 5, ['ragewing', 'dragon', 'shapeshifter']),
    'terra':    (8, 5, ['monolith', 'dragon']),
}

# Check TraitMechanics.registeredMechanicKeys to guarantee zero unregistered keys
def load_registered_keys() -> set[str]:
    tm = (ROOT / 'lib' / 'engine' / 'trait_mechanics.dart').read_text(encoding='utf-8')
    m = re.search(r'registeredMechanicKeys\s*=\s*\{([^}]+)\}', tm, re.S)
    return set(re.findall(r"'([^']+)'", m.group(1))) if m else set()


def clean_text_base(text: str) -> str:
    if not text:
        return ''
    s = html.unescape(text)
    s = s.replace('\r\n', '\n').replace('\r', '\n')
    s = re.sub(r'<br\s*/?>', '\n', s, flags=re.I)
    s = s.replace('&nbsp;', ' ').replace('&#x27;', "'")
    return s


def resolve_ability_var(var_map: dict[str, list[float]], token: str) -> str:
    t = token.strip()
    # Handle ModifiedX or TotalX aliases
    candidates = [t]
    if t.startswith('Modified'):
        candidates.append(t[len('Modified'):])
    if t.startswith('Total'):
        candidates.append(t[len('Total'):])
    mult = 1.0
    m = re.match(r'^([A-Za-z0-9_.\-]+)\s*\*\s*(-?[0-9.]+)$', t)
    if m:
        base_tok, mult = m.group(1), float(m.group(2))
        candidates = [base_tok]
        if base_tok.startswith('Modified'):
            candidates.append(base_tok[len('Modified'):])
        if base_tok.startswith('Total'):
            candidates.append(base_tok[len('Total'):])
    for cand in candidates:
        vals = var_map.get(cand.lower())
        if vals and len(vals) >= 4:
            s1, s2, s3 = vals[1], vals[2], vals[3]
            if s1 == 0 and s2 == 0 and s3 == 0:
                continue
            v1, v2, v3 = s1 * mult, s2 * mult, s3 * mult
            if abs(v1 - v2) < 1e-4 and abs(v2 - v3) < 1e-4:
                return fmt_num(v1)
            return f'{fmt_num(v1)} / {fmt_num(v2)} / {fmt_num(v3)}'
        elif vals and len(vals) >= 1:
            v0 = vals[0] * mult
            if v0 != 0:
                return fmt_num(v0)
    return ''


def clean_ability_desc(desc: str, variables: list[dict] | None) -> tuple[str, dict[str, list[float]]]:
    var_map: dict[str, list[float]] = {}
    for v in (variables or []):
        nm = (v.get('name') or '').strip().lower()
        val = v.get('value')
        if nm and isinstance(val, list):
            var_map[nm] = [float(x) if isinstance(x, (int, float)) else 0.0 for x in val]

    s = clean_text_base(desc)
    s = re.sub(r'%i:([A-Za-z0-9_]+)%', lambda m: ICON_MAP.get(m.group(1).lower(), ''), s)
    s = re.sub(r'@([^@\n]+)@', lambda m: resolve_ability_var(var_map, m.group(1)), s)
    s = re.sub(r'<[^>]+>', ' ', s)
    s = s.replace('\u00a0', ' ').replace('@', '').replace('<', '').replace('>', '').replace('%i:', '')
    s = re.sub(r'\(\s*\)', '', s)
    s = re.sub(r'\(\s*/\s*\)', '', s)
    s = re.sub(r'[ \t]+', ' ', s)
    s = re.sub(r'\n{2,}', ' ', s)
    s = s.replace('\n', ' ')
    s = re.sub(r'\s+([,.;:])', r'\1', s)
    s = re.sub(r'([,.;:])\s*([,.;:])', r'\1', s)
    s = s.strip(' \t:,-')
    if len(s) > 420:
        s = s[:417].rsplit(' ', 1)[0] + '...'
    return s, var_map


def clean_trait_text(raw_desc: str, variables: dict | None = None, min_units: int | None = None) -> str:
    s = clean_text_base(raw_desc)
    vars_lower = {k.lower(): v for k, v in (variables or {}).items() if isinstance(v, (int, float))}
    if min_units is not None:
        vars_lower.setdefault('minunits', float(min_units))

    def repl_at(m: re.Match) -> str:
        expr = m.group(1).strip()
        mm = re.match(r'^([A-Za-z0-9_.\-]+)\s*\*\s*(-?[0-9.]+)$', expr)
        if mm:
            key, mult = mm.group(1).lower(), float(mm.group(2))
            if key in vars_lower:
                return fmt_num(vars_lower[key] * mult)
        if expr.lower() in vars_lower:
            return fmt_num(vars_lower[expr.lower()])
        return ''

    s = re.sub(r'%i:([A-Za-z0-9_]+)%', lambda m: ICON_MAP.get(m.group(1).lower(), ''), s)
    s = re.sub(r'@([^@\n]+)@', repl_at, s)
    s = re.sub(r'<[^>]+>', ' ', s)
    s = s.replace('\u00a0', ' ').replace('@', '').replace('<', '').replace('>', '').replace('%i:', '')
    s = re.sub(r'\(\s*\)', '', s)
    s = re.sub(r'[ \t]+', ' ', s)
    s = re.sub(r'\n{2,}', '\n', s)
    s = re.sub(r' \n|\n ', '\n', s)
    s = re.sub(r'\s+([,.;:])', r'\1', s)
    s = re.sub(r'([,.;:])\s*([,.;:])', r'\1', s)
    return s.strip(' \n\t:,-')


def extract_tier_label_and_bonus(raw_desc: str, eff: dict, tid: str) -> tuple[str, dict[str, float]]:
    mu = int(eff.get('minUnits') or 1)
    variables = eff.get('variables') or {}
    # Find row matching this minUnits in raw_desc
    label = ''
    for line in clean_trait_text(raw_desc, variables, min_units=mu).split('\n'):
        ln = line.strip()
        m = re.match(r'^\((\d+)\)\s*(.+)$', ln)
        if m and int(m.group(1)) == mu:
            label = m.group(2).strip(' -:')
            break
    # Extract numeric StatBonus conservatively from effect variables
    bonus: dict[str, float] = {}
    vl = {k.lower(): float(v) for k, v in variables.items() if isinstance(v, (int, float)) and v > 0}
    def pick(*keys: str) -> float:
        for k in keys:
            if k in vl:
                return vl[k]
        return 0.0

    hp = pick('bonushealth', 'health', 'flathealth', 'hp', 'bonushp', 'maxhealth')
    if 0 < hp <= 2500:
        bonus['hp'] = round(hp, 1)
    ad = pick('bonusad', 'ad', 'attackdamage', 'bonusattackdamage')
    if 0 < ad <= 180:
        bonus['ad'] = round(ad, 1)
    elif 0 < ad <= 2.5:
        bonus['ad'] = round(ad * 60, 1)
    ap = pick('bonusap', 'ap', 'bonussp', 'abilitypower', 'spellpower')
    if 0 < ap <= 220:
        bonus['ap'] = round(ap, 1)
    as_v = pick('bonusas', 'attackspeed', 'bonusattackspeed', 'as')
    if as_v > 0:
        val = as_v / 100.0 if as_v > 3.0 else as_v
        if 0 < val <= 1.8:
            bonus['attackSpeed'] = round(val, 2)
    armor = pick('bonusarmor', 'armor', 'armormr', 'armorandmr', 'resistances', 'resists')
    if 0 < armor <= 250:
        bonus['armor'] = round(armor, 1)
    mr = pick('bonusmr', 'mr', 'magicresist', 'armormr', 'armorandmr', 'resistances', 'resists')
    if 0 < mr <= 250:
        bonus['mr'] = round(mr, 1)
    shield = pick('shieldamount', 'shield', 'shieldvalue', 'bonusshield')
    if 0 < shield <= 1800:
        bonus['shield'] = round(shield, 1)
    ls = pick('omnivamp', 'lifesteal', 'traitomnivamppercent', 'alliedomnivamppercent', 'lifestealbase')
    if ls > 0:
        val = ls / 100.0 if ls > 1.0 else ls
        bonus['lifesteal'] = round(min(0.65, val), 2)
    crit = pick('critchance', 'bonuscritchance', 'crit')
    if crit > 0:
        val = crit / 100.0 if crit > 1.0 else crit
        bonus['critChance'] = round(min(1.0, val), 2)
    da = pick('damageamp', 'bonusdamage', 'bonusdamagebase', 'bonusdmg')
    if da > 0:
        val = da / 100.0 if da > 2.0 else da
        if 0 < val <= 1.2:
            bonus['damageAmp'] = round(val, 2)
    dr = pick('damagereduction', 'durability')
    if dr > 0:
        val = dr / 100.0 if dr > 1.0 else dr
        bonus['damageReduction'] = round(min(0.60, val), 2)

    if not label:
        parts = []
        if bonus.get('hp'): parts.append(f"+{int(bonus['hp'])} Máu")
        if bonus.get('ad'): parts.append(f"+{int(bonus['ad'])} SMCK")
        if bonus.get('ap'): parts.append(f"+{int(bonus['ap'])} SMPT")
        if bonus.get('attackSpeed'): parts.append(f"+{int(round(bonus['attackSpeed']*100))}% TĐ")
        if bonus.get('armor'): parts.append(f"+{int(bonus['armor'])} Giáp")
        if bonus.get('mr'): parts.append(f"+{int(bonus['mr'])} KP")
        if bonus.get('shield'): parts.append(f"+{int(bonus['shield'])} Khiên")
        if bonus.get('lifesteal'): parts.append(f"+{int(round(bonus['lifesteal']*100))}% HM")
        if bonus.get('critChance'): parts.append(f"+{int(round(bonus['critChance']*100))}% CM")
        if bonus.get('damageAmp'): parts.append(f"+{int(round(bonus['damageAmp']*100))}% ST")
        if bonus.get('damageReduction'): parts.append(f"+{int(round(bonus['damageReduction']*100))}% Chống chịu")
        label = ', '.join(parts) if parts else f'Mốc ({mu}) kích hoạt hiệu ứng'
    if len(label) > 120:
        label = label[:117].rsplit(' ', 1)[0] + '...'
    return label, bonus


def guess_archetype(name: str) -> str:
    n = norm(name)
    if any(k in n for k in ['aurelion', 'shyvana', 'gnar', 'aoshin', 'daeja', 'idas', 'shiohyu', 'syfen', 'sohm', 'terra', 'zippy', 'nomsy']):
        return 'dragon'
    if any(k in n for k in ['chogath', 'reksai', 'khazix', 'velkoz', 'belveth', 'kogmaw', 'skarner', 'zac', 'tahm', 'naafiri']):
        return 'monster'
    if any(k in n for k in ['ahri', 'lux', 'annie', 'brand', 'veigar', 'syndra', 'orianna', 'viktor', 'karthus', 'lissandra', 'karma', 'lulu', 'neeko', 'malzahar', 'zyra', 'zoe', 'cassiopeia', 'ryze', 'twistedfate', 'taliyah', 'renata', 'silco', 'morgana', 'fiddlesticks', 'leblanc', 'swain']):
        return 'mage'
    if any(k in n for k in ['ashe', 'caitlyn', 'jinx', 'vayne', 'tristana', 'varus', 'xayah', 'aphelios', 'jhin', 'ezreal', 'kaisa', 'corki', 'lucian', 'senna', 'missfortune', 'sivir', 'twitch', 'zeri', 'kindred', 'draven', 'samira', 'kalista', 'akshan', 'quinn', 'nilah']):
        return 'archer'
    if any(k in n for k in ['zed', 'akali', 'katarina', 'shaco', 'talon', 'pyke', 'evelynn', 'diana', 'kayn', 'qiyana', 'ekko', 'fizz', 'nocturne', 'viego', 'camille', 'rengar', 'gwen']):
        return 'assassin'
    if any(k in n for k in ['vi', 'sett', 'leesin', 'warwick', 'volibear', 'mundo', 'gragas', 'illaoi', 'jax', 'olaf', 'trundle', 'udyr', 'wukong', 'renekton', 'kled', 'riven', 'urgot', 'tryndamere', 'aatrox', 'fiora', 'irelia', 'yasuo', 'yone', 'kayle', 'pantheon', 'gangplank', 'darius', 'garen', 'jarvan']):
        return 'brawler'
    if any(k in n for k in ['braum', 'leona', 'taric', 'galio', 'sion', 'alistar', 'amumu', 'blitzcrank', 'malphite', 'nautilus', 'ornn', 'poppy', 'rammus', 'rell', 'shen', 'sejuani', 'thresh', 'ksante', 'yorick', 'mordekaiser', 'nasus', 'maokai', 'hecarim', 'elise', 'nunu', 'singed', 'ivern']):
        return 'tank'
    if any(k in n for k in ['jayce', 'heimer', 'ziggs']):
        return 'mecha'
    if any(k in n for k in ['sona', 'seraphine', 'janna', 'soraka', 'nami', 'yuumi', 'bard', 'milio', 'rakan', 'zilean']):
        return 'idol'
    return 'knight'


def extract_power_and_scaling(var_map: dict[str, list[float]], cost: int, ab_desc: str) -> tuple[int, list[float], float, float]:
    damage_keys = [
        'damage', 'basedamage', 'magicdamage', 'physicaldamage', 'spelldamage',
        'totaldamage', 'baseexplodedamage', 'primarydamage', 'missile_damage',
        'shimmerdamagepersec', 'burstdamage', 'abilitydamage', 'arrowdamage',
        'bolt_damage', 'wave_damage', 'beam_damage', 'explosiondamage',
    ]
    shield_keys = ['shield', 'shieldamount', 'shieldhealth', 'baseshield', 'shieldvalue']
    heal_keys = ['heal', 'healing', 'baseheal', 'healamount', 'allyheal']
    as_keys = ['attackspeed', 'asbuff', 'bonusas', 'bonusattackspeed']

    power_vals = None
    for k in damage_keys:
        v = var_map.get(k)
        if v and len(v) >= 4 and v[1] >= 15 and v[3] >= v[1]:
            power_vals = [v[1], v[2], v[3]]
            break
    if not power_vals:
        # fallback: pick any variable with values in [40, 2000] ascending
        for k, v in var_map.items():
            if any(skip in k for skip in ['mana', 'duration', 'radius', 'count', 'num', 'hex', 'range', 'percent', 'ratio', 'chance', 'speed', 'mult', 'sec', 'armor', 'mr', 'health', 'hp', 'shield', 'heal']):
                continue
            if len(v) >= 4 and 35 <= v[1] <= 2500 and v[3] >= v[1]:
                power_vals = [v[1], v[2], v[3]]
                break

    shield_power = 0.0
    for k in shield_keys:
        v = var_map.get(k)
        if v and len(v) >= 4 and v[1] >= 40:
            shield_power = round(v[1], 1)
            break

    heal_power = 0.0
    for k in heal_keys:
        v = var_map.get(k)
        if v and len(v) >= 4 and v[1] >= 30:
            heal_power = round(v[1], 1)
            break

    as_buff = 0.0
    for k in as_keys:
        v = var_map.get(k)
        if v and len(v) >= 4 and v[1] > 0:
            raw = v[1]
            as_buff = round(raw / 100.0 if raw > 2.5 else raw, 2)
            as_buff = min(1.5, as_buff)
            break

    default_p = {1: 185, 2: 245, 3: 325, 4: 430, 5: 575, 6: 650, 7: 780, 8: 920}.get(cost, 260)
    if not power_vals:
        # Try regex triple in description
        m = re.search(r'(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)', ab_desc)
        if m:
            v1, v2, v3 = float(m.group(1)), float(m.group(2)), float(m.group(3))
            if v1 >= 40 and v3 >= v1:
                power_vals = [v1, v2, v3]
    if not power_vals:
        p = int(shield_power or heal_power or default_p)
        power_vals = [float(p), round(p * 1.5, 1), round(p * 2.25, 1)]

    # Ensure strictly sensible 3-element ascending scaling
    s1, s2, s3 = [round(max(20.0, float(x)), 1) for x in power_vals]
    if s2 < s1:
        s2 = round(s1 * 1.5, 1)
    if s3 < s2:
        s3 = round(s2 * 1.6, 1)
    return int(round(s1)), [s1, s2, s3], shield_power, as_buff


def classify_ability(season: int, champ_name: str, traits: list[str], ab_name: str, ab_desc: str, arch: str, shield_power: float, as_buff: float) -> tuple[str, bool, str, float, bool, bool, bool, bool, str, str | None]:
    dl = (ab_desc + ' ' + ab_name).lower()
    nl = champ_name.lower()

    is_true = 'sát thương chuẩn' in dl
    is_magic = ('sát thương phép' in dl) or ('sát thương vật lý' not in dl and arch in ('mage', 'idol', 'dragon'))
    sunder = any(k in dl for k in ['phá giáp', 'giảm giáp', 'cào xé giáp'])
    shred = any(k in dl for k in ['phá kháng phép', 'giảm kháng phép', 'cào xé kháng phép'])
    wound = any(k in dl for k in ['vết thương sâu', 'giảm hồi máu', 'thiêu đốt'])

    cc_type = 'none'
    cc_dur = 0.0
    if 'hất tung' in dl:
        cc_type, cc_dur = 'knockup', 1.5
    elif 'làm choáng' in dl or 'choáng' in dl:
        cc_type, cc_dur = 'stun', 1.5
    elif 'đóng băng' in dl:
        cc_type, cc_dur = 'freeze', 1.5
    elif 'khiêu khích' in dl:
        cc_type, cc_dur = 'taunt', 2.0
    elif 'tê tái' in dl or 'giảm tốc độ đánh' in dl:
        cc_type, cc_dur = 'chill', 3.0

    # Determine ability type
    if season == 8 and 'ezreal tối thượng' in nl:
        ab_type = 'laserBeam'
    elif season == 4 and 'neeko' in nl:
        ab_type = 'aoeBlast'
    elif any(k in dl for k in ['triệu hồi', 'ụ súng', 'lính cát', 'golem', 'tibbers']) and arch in ('tank', 'mecha', 'mage', 'brawler', 'idol'):
        ab_type = 'summonUnit'
    elif any(k in dl for k in ['hồi máu cho', 'hồi phục cho đồng minh', 'hồi sinh đồng minh']) and 'đồng minh' in dl:
        ab_type = 'healTeam'
    elif (shield_power >= 120 or 'nhận lá chắn' in dl or 'tạo lá chắn' in dl) and 'vào kẻ địch' not in dl[:40] and arch in ('tank', 'brawler', 'knight', 'idol'):
        ab_type = 'shieldBuff'
    elif 'assassin' in traits and 'nhảy' in dl:
        ab_type = 'assassinStrike'
    elif any(k in dl for k in ['kết liễu', 'máu thấp nhất']) and 'trên đường' not in dl:
        ab_type = 'executeStrike'
    elif any(k in dl for k in ['tia laser', 'bắn tia', 'chùm tia', 'luồng sáng']):
        ab_type = 'laserBeam'
    elif any(k in dl for k in ['thiên thạch', 'mưa ', 'giáng xuống', 'pháo kích']):
        ab_type = 'meteorStrike'
    elif any(k in dl for k in ['xoay', 'cơn lốc', 'bão kiếm']):
        ab_type = 'spinWhirlwind'
    elif any(k in dl for k in ['sét', 'giật', 'nảy sang']):
        ab_type = 'chainLightning'
    elif any(k in dl for k in ['đập mạnh', 'hất tung', 'địa chấn']):
        ab_type = 'knockupSlam'
    elif any(k in dl for k in ['lướt', 'lao tới', 'xung phong']):
        ab_type = 'dashStrike'
    elif any(k in dl for k in ['đường thẳng', 'xuyên qua', 'phóng sóng']):
        ab_type = 'lineShot'
    elif any(k in dl for k in ['bắn ra', 'loạt đạn', 'mũi tên', 'phi tiêu']) and ('nhiều' in dl or 'ngẫu nhiên' in dl):
        ab_type = 'multiShot'
    elif any(k in dl for k in ['gần đó', 'xung quanh', 'diện rộng', 'khu vực', 'phát nổ', 'các ô', 'bùng nổ']):
        ab_type = 'aoeBlast'
    elif as_buff > 0 and 'tăng' in dl and 'sát thương' not in dl[:45]:
        ab_type = 'empowerBuff'
    else:
        fallback = {
            'mage': 'aoeBlast', 'archer': 'multiShot', 'assassin': 'assassinStrike',
            'tank': 'shieldBuff', 'brawler': 'knockupSlam', 'dragon': 'meteorStrike',
            'idol': 'healTeam', 'monster': 'executeStrike', 'mecha': 'laserBeam',
            'knight': 'dashStrike',
        }
        ab_type = fallback.get(arch, 'singleNuke')

    targeting = None
    if 'xa nhất' in dl:
        targeting = 'farthest'
    elif 'thấp máu nhất' in dl:
        targeting = 'lowestHpAlly' if 'đồng minh' in dl.split('thấp máu')[0][-20:] else 'lowestHp'
    elif 'nhiều máu nhất' in dl or 'máu cao nhất' in dl:
        targeting = 'highestHp'
    elif 'đông kẻ địch nhất' in dl or 'cụm' in dl:
        targeting = 'densestCluster'
    elif ab_type == 'healTeam':
        targeting = 'lowestHpAlly'
    elif ab_type == 'shieldBuff':
        targeting = 'self'

    vfx = 'default'
    if any(k in dl for k in ['lửa', 'thiêu', 'nham thạch', 'hỏa', 'cháy']): vfx = 'fire'
    elif any(k in dl for k in ['băng', 'tuyết', 'hàn']): vfx = 'ice'
    elif any(k in dl for k in ['sét', 'điện', 'bão']): vfx = 'lightning'
    elif any(k in dl for k in ['bóng tối', 'hắc ám', 'linh hồn', 'hư không']): vfx = 'shadow'
    elif any(k in dl for k in ['ánh sáng', 'thần thánh', 'vàng']): vfx = 'light'
    elif any(k in dl for k in ['nước', 'thủy', 'sóng']): vfx = 'ice'
    elif any(k in dl for k in ['độc', 'hóa chất', 'hoa', 'rừng', 'hạt']): vfx = 'nature'

    return ab_type, is_magic, cc_type, cc_dur, sunder, shred, wound, is_true, vfx, targeting


def default_spec_for_trait(t: dict, season: int) -> dict:
    mk = t.get('mechanicKey') or ''
    tid = t['id']
    spec_map = {
        'cultist': ('summon_golem', 'team', 'combatStart'),
        'abomination': ('summon_golem', 'team', 'combatStart'),
        'innovator': ('summon_golem', 'team', 'combatStart'),
        'void_summon': ('summon_void', 'team', 'combatStart'),
        'riftwalker': ('summon_golem', 'team', 'combatStart'),
        'infiniteam': ('summon_clone', 'team', 'combatStart'),
        'prodigy_s7': ('summon_pet', 'team', 'combatStart'),
        'periodic_blacksmith': ('econ_item_grant', 'team', 'postRound'),
        'econ_fortune': ('econ_cashout', 'team', 'postRound'),
        'econ_draconic': ('econ_periodic_reward', 'team', 'postRound'),
        'econ_mercenary': ('econ_cashout', 'team', 'postRound'),
        'econ_shimmerscale': ('econ_item_grant', 'team', 'postRound'),
        'econ_lagoon': ('econ_periodic_reward', 'team', 'postRound'),
        'econ_underground': ('econ_cashout', 'team', 'postRound'),
        'econ_piltover': ('econ_cashout', 'team', 'postRound'),
        'bilgewater_s9': ('periodic_wraith_strike', 'team', 'periodic'),
        's6_hextech': ('start_shield_team', 'trait', 'periodic'),
        'dragonsoul': ('on_attack_extra_strike', 'trait', 'onAttack'),
        'sentinel_s5': ('start_shield_team', 'trait', 'combatStart'),
        'mastermind': ('start_spotlight_buff', 'team', 'combatStart'),
        'daredevil': ('on_attack_extra_strike', 'trait', 'onAttack'),
        'inanimate': ('start_shield_team', 'team', 'combatStart'),
        'victorious': ('on_kill_immortal_stack', 'trait', 'onKill'),
        'monolith_s7': ('start_shield_front_back', 'team', 'combatStart'),
        'yordle_free_unit': ('econ_reroll_round', 'team', 'postRound'),
        'astral': ('econ_reroll_round', 'team', 'postRound'),
        'keeper': ('start_shield_team', 'team', 'combatStart'),
        'scrap': ('start_shield_team', 'team', 'combatStart'),
        'guardian_shield': ('start_shield_front_back', 'trait', 'combatStart'),
        'tempest': ('periodic_wraith_strike', 'team', 'periodic'),
        'freljord': ('start_emp_slow', 'team', 'combatStart'),
        'enforcer': ('start_detain_enemy', 'team', 'combatStart'),
        'mage': ('on_cast_double_cast', 'trait', 'onCast'),
        'multicaster': ('on_cast_double_cast', 'trait', 'onCast'),
        'vanquisher': ('stat_crit_spell', 'trait', 'static'),
        'assassin': ('stat_crit_spell', 'trait', 'static'),
        'exile_lone': ('stat_solo_empowered', 'trait', 'static'),
    }
    if mk in spec_map:
        atom, scope, trigger = spec_map[mk]
    elif t.get('teamWide'):
        atom, scope, trigger = ('stat_team', 'team', 'static')
    else:
        atom, scope, trigger = ('stat_bonus', 'trait', 'static')

    spec: dict[str, Any] = {'atom': atom}
    if scope != 'trait':
        spec['scope'] = scope
    if trigger != 'static':
        spec['trigger'] = trigger
    if tid in ('ninja', 'ace'):
        spec['exactCounts'] = [1, 4]
    elif tid == 'rival':
        spec['exactCounts'] = [1]
    return spec


def assign_emblems(traits: list[dict], champions: list[dict]) -> None:
    for t in traits:
        t.pop('emblemComponent', None)
    cnt = {t['id']: sum(1 for c in champions if t['id'] in c['traits']) for t in traits}
    candidates = sorted(
        traits,
        key=lambda t: (
            0 if (cnt[t['id']] >= 2 and len(t['tiers']) >= 2) else (1 if cnt[t['id']] >= 2 else 2),
            0 if not t['isOrigin'] else 1,
            -len(t['tiers']),
            -cnt[t['id']],
        ),
    )
    origins = [t for t in candidates if t['isOrigin'] and cnt[t['id']] >= 2][:4]
    classes = [t for t in candidates if not t['isOrigin'] and cnt[t['id']] >= 2][:4]
    picked: list[dict] = []
    for t in origins + classes + candidates:
        if len(picked) >= 8:
            break
        if t not in picked:
            picked.append(t)
    for comp, t in zip(EMBLEM_COMPS, picked):
        t['emblemComponent'] = comp


# Set 7.5 Dragon trait explicit authentic tiers (1..6 Dragons)
S75_DRAGON_TRAIT_OVERRIDE = {
    'description': 'Rồng chiếm 2 ô đội hình và cộng +3 cho Tộc nguyên tố đầu tiên. Ra sân nhiều Rồng sẽ nhận thêm hiệu ứng thưởng, đặc biệt mốc 4 Rồng cho +1 ô đội hình!',
    'teamWide': False,
    'tiers': [
        {'count': 1, 'label': '+450 Máu cho Rồng', 'tier': 'bronze', 'bonus': {'hp': 450}},
        {'count': 2, 'label': '+25 Giáp & Kháng phép cho Rồng', 'tier': 'bronze', 'bonus': {'hp': 450, 'armor': 25, 'mr': 25}},
        {'count': 3, 'label': '+12% Khuếch đại ST cho Rồng', 'tier': 'silver', 'bonus': {'hp': 450, 'armor': 25, 'mr': 25, 'damageAmp': 0.12}},
        {'count': 4, 'label': '+1 ô đội hình & +180 Máu', 'tier': 'gold', 'bonus': {'hp': 630, 'armor': 25, 'mr': 25, 'damageAmp': 0.12}},
        {'count': 5, 'label': '+20% Tốc đánh cho Rồng', 'tier': 'gold', 'bonus': {'hp': 630, 'armor': 25, 'mr': 25, 'damageAmp': 0.12, 'attackSpeed': 0.20}},
        {'count': 6, 'label': 'Thăng Hoa: +25% ST & +25% Tốc đánh', 'tier': 'prismatic', 'bonus': {'hp': 680, 'armor': 30, 'mr': 30, 'damageAmp': 0.37, 'attackSpeed': 0.45}},
    ],
}

# Set 9.5 Darkin authentic tiers (1 and 2 — Aatrox & Naafiri)
S95_DARKIN_OVERRIDE = {
    'description': 'Khi tướng Darkin bị hạ gục, vũ khí Darkin nhập vào đồng minh gần nhất, tăng Máu/Hút máu và kích hoạt hiệu ứng Darkin. Mốc 2 tăng 50% hiệu ứng.',
    'tiers': [
        {'count': 1, 'label': 'Chuyển giao vũ khí Darkin (+300 Máu, +15% HM)', 'tier': 'gold', 'bonus': {'hp': 300, 'lifesteal': 0.15}},
        {'count': 2, 'label': 'Cường hóa Darkin +50% (+500 Máu, +25% HM)', 'tier': 'prismatic', 'bonus': {'hp': 500, 'lifesteal': 0.25}},
    ],
}

# Clean Vietnamese trait overrides where CDragon left sparse descriptions
TRAIT_TIER_FALLBACKS: dict[tuple[int, str], list[tuple[int, str, str, dict[str, float]]]] = {
    (4, 'fabled'): [
        (3, 'prismatic', 'Cường hóa kỹ năng Truyền Thuyết (+35% SMPT, +20% ST)', {'ap': 35, 'damageAmp': 0.20}),
    ],
    (4, 'dragonsoul'): [
        (3, 'bronze', '1 đồng minh Long Tộc: +40% TĐ, +40 SMPT & Lửa Rồng', {'attackSpeed': 0.40, 'ap': 40}),
        (6, 'gold', '3 đồng minh Long Tộc: +80% TĐ, +80 SMPT & Lửa Rồng', {'attackSpeed': 0.80, 'ap': 80}),
        (9, 'prismatic', '6 đồng minh Long Tộc: +140% TĐ, +140 SMPT & Lửa Rồng', {'attackSpeed': 1.40, 'ap': 140}),
    ],
    (4, 'syphoner'): [
        (2, 'bronze', 'Đội +10% HM; Hấp Huyết +40% HM', {'lifesteal': 0.10}),
        (4, 'gold', 'Đội +25% HM; Hấp Huyết +100% HM', {'lifesteal': 0.25}),
    ],
    (4, 'blacksmith'): [
        (1, 'gold', 'Ornn rèn 1 Tạo Tác Ornn mỗi 3 vòng', {'hp': 150, 'armor': 20}),
    ],
    (4, 'daredevil'): [
        (1, 'gold', 'Samira lướt & bắn bồi sau mỗi 2 đòn đánh', {'ad': 25, 'attackSpeed': 0.25}),
    ],
    (5, 'sentinel'): [
        (3, 'bronze', 'Khiên 200 & +25% TĐ (chuyển khi vỡ)', {'shield': 200, 'attackSpeed': 0.25}),
        (6, 'gold', 'Khiên 800 & +90% TĐ (chuyển khi vỡ)', {'shield': 800, 'attackSpeed': 0.90}),
        (9, 'prismatic', 'Khiên 2000 & +250% TĐ (chuyển khi vỡ)', {'shield': 2000, 'attackSpeed': 1.50}),
    ],
    (5, 'inanimate'): [
        (1, 'gold', 'Gwen & đồng minh liền kề giảm 40% ST trong 5s đầu', {'damageReduction': 0.25}),
    ],
    (5, 'victorious'): [
        (1, 'gold', 'Đòn đánh sau khi hạ gục gây thêm 35% máu đã mất', {'ad': 20, 'damageAmp': 0.15}),
    ],
    (6, 'hextech'): [
        (2, 'bronze', 'Mỗi 4s tạo 140 Khiên & thêm ST phép khi đánh', {'shield': 140, 'ap': 15}),
        (4, 'silver', 'Mỗi 4s tạo 220 Khiên & thêm ST phép khi đánh', {'shield': 220, 'ap': 25}),
        (6, 'gold', 'Mỗi 4s tạo 360 Khiên & thêm ST phép khi đánh', {'shield': 360, 'ap': 40}),
        (8, 'prismatic', 'Mỗi 4s tạo 600 Khiên & thêm ST phép cực mạnh', {'shield': 600, 'ap': 65}),
    ],
    (6, 'debonair'): [
        (3, 'bronze', '+200 Máu & +20 SMPT (VIP nhận thêm)', {'hp': 200, 'ap': 20}),
        (5, 'silver', '+450 Máu & +45 SMPT (VIP nhận thêm)', {'hp': 450, 'ap': 45}),
        (7, 'prismatic', '+800 Máu & +80 SMPT (VIP nhận thêm)', {'hp': 800, 'ap': 80}),
    ],
    (6, 'striker'): [
        (2, 'bronze', '+30 SMCK', {'ad': 30}),
        (4, 'gold', '+65 SMCK', {'ad': 65}),
        (6, 'prismatic', '+110 SMCK', {'ad': 110}),
    ],
    (6, 'mastermind'): [
        (1, 'gold', 'Đầu trận ban +40 Mana cho 2 đồng minh phía trước', {'manaPerSec': 4, 'ap': 20}),
    ],
    (6, 'rival'): [
        (1, 'gold', 'Chỉ kích hoạt với đúng 1 Đối Thủ (Jinx/Vi cường hóa)', {'ad': 25, 'hp': 200}),
    ],
    (7, 'lagoon'): [
        (3, 'bronze', '+15 SMPT & TĐ; tích điểm Đá Biển nhận kho báu', {'ap': 15, 'attackSpeed': 0.15}),
        (6, 'silver', '+30 SMPT & TĐ; thưởng Đá Biển nhanh hơn', {'ap': 30, 'attackSpeed': 0.30}),
        (9, 'gold', '+55 SMPT & TĐ; mưa trang bị Đá Biển', {'ap': 55, 'attackSpeed': 0.55}),
        (12, 'prismatic', '+120 SMPT & TĐ; kho báu Kim Cương', {'ap': 120, 'attackSpeed': 1.00}),
    ],
    (7, 'darkflight'): [
        (2, 'bronze', '+450 Máu & +18 SMCK/SMPT từ Hiến Tế', {'hp': 450, 'ad': 18, 'ap': 18}),
        (4, 'silver', '+700 Máu & +30 SMCK/SMPT từ Hiến Tế', {'hp': 700, 'ad': 30, 'ap': 30}),
        (6, 'gold', '+1050 Máu & +48 SMCK/SMPT từ Hiến Tế', {'hp': 1050, 'ad': 48, 'ap': 48}),
        (8, 'prismatic', '+1500 Máu & +75 SMCK/SMPT từ Hiến Tế', {'hp': 1500, 'ad': 75, 'ap': 75}),
    ],
    (7, 'monolith'): [
        (3, 'gold', '3 ô Monolith: đồng minh đứng trên giảm 18% ST nhận vào', {'damageReduction': 0.18, 'hp': 200}),
    ],
    (7, 'prodigy'): [
        (1, 'gold', 'Nomsy +30 SMPT và triệu hồi 1 Huấn Luyện Viên hỗ trợ', {'ap': 30}),
    ],
    (8, 'infiniteam'): [
        (3, 'bronze', 'Mở 1 cổng triệu hồi bản sao (50% Máu/ST)', {'hp': 120, 'ad': 15}),
        (5, 'gold', 'Mở 2 cổng triệu hồi bản sao (60% Máu/ST)', {'hp': 240, 'ad': 25}),
        (7, 'prismatic', 'Mở 2 cổng triệu hồi bản sao tối thượng (90% Máu/ST)', {'hp': 420, 'ad': 45}),
    ],
    (8, 'riftwalker'): [
        (3, 'prismatic', 'Triệu hồi Zac Lữ Khách Hư Không chiến đấu tuyến đầu', {'hp': 250, 'ap': 25}),
    ],
    (9, 'bilgewater'): [
        (3, 'bronze', 'Đánh dấu kẻ địch & dội đại bác 140 ST vật lý (+35%)', {'ad': 15}),
        (5, 'silver', 'Đánh dấu kẻ địch & dội đại bác 300 ST vật lý (+55%)', {'ad': 25}),
        (7, 'gold', 'Đánh dấu kẻ địch & dội đại bác 525 ST vật lý (+75%)', {'ad': 40}),
        (9, 'prismatic', 'Đánh dấu kẻ địch & dội đại bác 1000 ST vật lý (+125%)', {'ad': 65}),
    ],
    (9, 'vanquisher'): [
        (2, 'bronze', 'Kỹ năng chí mạng, +15% CM & +10% STCM', {'critChance': 0.15}),
        (4, 'silver', 'Kỹ năng chí mạng, +35% CM & +25% STCM', {'critChance': 0.35}),
        (6, 'gold', 'Kỹ năng chí mạng, +55% CM & +45% STCM', {'critChance': 0.55}),
    ],
    (9, 'reaver_king'): [
        (1, 'gold', 'Hàng trước +45 Giáp/KP; hàng sau +2 Tầm & +25% TĐ', {'ad': 25, 'hp': 200}),
    ],
}


def migrate_set(
    season: int,
    filename: str,
    prefix: str,
    new_name: str,
    new_subtitle: str,
    cd_file: str,
    mutator: str,
    exclude_apis: set[str] | None = None,
    name_overrides: dict[str, tuple[str, str]] | None = None,  # apiName -> (id, displayName)
    reg_keys: set[str] | None = None,
    feature_overrides: dict[str, Any] | None = None,
) -> None:
    path = SETS_DIR / filename
    data = json.loads(path.read_text(encoding='utf-8'))
    cd_vi = json.loads((CDRAGON_DIR / f'{cd_file}_vi.json').read_text(encoding='utf-8'))
    cd_en = json.loads((CDRAGON_DIR / f'{cd_file}_en.json').read_text(encoding='utf-8'))

    sd_vi = next(x for x in cd_vi['setData'] if x.get('mutator') == mutator)
    sd_en = next(x for x in cd_en['setData'] if x.get('mutator') == mutator)

    excl = exclude_apis or set()
    overrides = name_overrides or {}

    en_champ_by_api = {c['apiName']: c for c in sd_en['champions']}
    vi_champ_by_api = {c['apiName']: c for c in sd_vi['champions']}
    vi_trait_by_api = {t['apiName']: t for t in sd_vi['traits']}
    en_trait_by_api = {t['apiName']: t for t in sd_en['traits']}

    # Preserve existing champ metadata (colors, customHandlerKey if valid) keyed by normalized name
    prev_by_norm: dict[str, dict] = {}
    prev_by_id: dict[str, dict] = {}
    for c in data['champions']:
        prev_by_norm[norm(c['name'])] = c
        prev_by_id[c['id']] = c

    playable_en = [
        c for c in sd_en['champions']
        if c.get('traits')
        and (c.get('cost') or 0) in (1, 2, 3, 4, 5, 6, 7, 8, 10)
        and c['apiName'] not in excl
    ]

    # Map EN trait name -> canonical snake trait id
    used_en_traits: set[str] = set()
    for c in playable_en:
        for tn in c['traits']:
            used_en_traits.add(tn.strip())

    en_to_tid: dict[str, str] = {}
    for tn in sorted(used_en_traits):
        tid = to_snake(tn)
        if tid == 'the_boss':
            tid = 'boss'
        elif tid == 'mecha_prime':
            tid = 'mecha_prime'
        en_to_tid[tn] = tid

    # Build champions
    champs_out: list[dict] = []
    seen_ids: set[str] = set()
    for ce in sorted(playable_en, key=lambda x: (x['cost'], x['name'])):
        api = ce['apiName']
        cv = vi_champ_by_api.get(api, ce)
        if api in overrides:
            cid, cname = overrides[api]
        else:
            cname = ce['name'].strip()
            if cname == 'Nunu & Willump':
                cname = 'Nunu'
            elif cname == 'Wukong':
                cname = 'Wukong'
            cid = f'{prefix}_{to_snake(cname)}'
            if cid == f'{prefix}_jarvan_iv':
                cid = f'{prefix}_jarvan'
            elif cid == f'{prefix}_nunu_and_willump':
                cid = f'{prefix}_nunu'
            elif cid == f'{prefix}_chogath':
                cid = f'{prefix}_chogath'
            elif cid == f'{prefix}_khazix':
                cid = f'{prefix}_khazix'
            elif cid == f'{prefix}_reksai':
                cid = f'{prefix}_reksai'
            elif cid == f'{prefix}_velkoz':
                cid = f'{prefix}_velkoz'
            elif cid == f'{prefix}_belveth':
                cid = f'{prefix}_belveth'
            elif cid == f'{prefix}_kogmaw':
                cid = f'{prefix}_kogmaw'
            elif cid == f'{prefix}_ksante':
                cid = f'{prefix}_ksante'
            elif cid == f'{prefix}_syfen':
                cid = f'{prefix}_syfen'

        # Avoid ID collision
        base_id = cid
        sfx = 2
        while cid in seen_ids:
            cid = f'{base_id}_{sfx}'
            sfx += 1
        seen_ids.add(cid)

        tids = [en_to_tid[tn.strip()] for tn in ce['traits'] if tn.strip() in en_to_tid]
        cost = int(ce['cost'])
        shop_tier = max(1, min(5, cost))
        slots = 1
        trait_bonus_count = 1
        arch = guess_archetype(cname)

        # Set 6.5 Colossus = 2 slots
        if season == 6 and 'colossus' in tids:
            slots = 2

        # Set 7.5 Dragons override
        nk = norm(cname)
        if season == 7 and 'dragon' in tids and nk in S75_DRAGONS:
            cost, shop_tier, tids = S75_DRAGONS[nk]
            slots = 2
            trait_bonus_count = 3
            arch = 'dragon'

        stats = ce.get('stats') or {}
        hp = int(round(float(stats.get('hp') or (550 + shop_tier * 120))))
        ad = int(round(float(stats.get('damage') or (40 + shop_tier * 9))))
        ad = max(20, min(200, ad))
        atk_spd = round(max(0.45, min(1.5, float(stats.get('attackSpeed') or 0.75))), 2)
        rng = max(1, min(6, int(round(float(stats.get('range') or 1)))))
        armor = int(round(float(stats.get('armor') or 30)))
        mr = int(round(float(stats.get('magicResist') or armor)))
        max_mana = max(20, int(round(float(stats.get('mana') or 70))))
        start_mana = max(0, min(max_mana, int(round(float(stats.get('initialMana') or 0)))))

        prev = prev_by_id.get(cid) or prev_by_norm.get(nk)
        if prev:
            primary_color = prev.get('primaryColor', data.get('themePrimary', '#38BDF8'))
            secondary_color = prev.get('secondaryColor', '#1E293B')
            accent_color = prev.get('accentColor', '#FACC15')
            if season != 7 or slots == 1:
                arch = prev.get('spriteArchetype', arch)
        else:
            primary_color = data.get('themePrimary', '#38BDF8')
            secondary_color = '#1E293B'
            accent_color = '#FACC15'

        # Ability extraction from CDragon VI (fallback EN)
        ab_vi = cv.get('ability') or {}
        ab_en = ce.get('ability') or {}
        ab_name = (ab_vi.get('name') or ab_en.get('name') or cname).strip()
        raw_desc = ab_vi.get('desc') or ab_en.get('desc') or ''
        ab_vars = ab_vi.get('variables') or ab_en.get('variables') or []
        clean_desc, var_map = clean_ability_desc(raw_desc, ab_vars)
        if not clean_desc or len(clean_desc) < 10:
            clean_desc = f'Thi triển {ab_name} gây hiệu ứng đặc trưng lên mục tiêu.'

        power, star_scaling, shield_power, as_buff = extract_power_and_scaling(var_map, cost, clean_desc)
        ab_type, is_magic, cc_type, cc_dur, sunder, shred, wound, is_true, vfx, targeting = classify_ability(
            season, cname, tids, ab_name, clean_desc, arch, shield_power, as_buff
        )

        # Preserve authentic customHandlerKey if applicable
        custom_handler = None
        if (season, nk) not in NON_HANDLER_OVERRIDES:
            ck = CUSTOM_HANDLER_FALLBACK.get(cname.lower())
            if ck:
                custom_handler = ck

        ab_obj: dict[str, Any] = {
            'name': ab_name,
            'type': ab_type,
            'description': clean_desc,
            'power': power,
            'isMagic': is_magic,
            'radius': 2 if ab_type in ('aoeBlast', 'meteorStrike', 'multiShot', 'healTeam', 'spinWhirlwind') else 1,
            'ccType': cc_type,
            'ccDuration': cc_dur,
            'sunder': sunder,
            'shred': shred,
            'wound': wound,
            'isTrueDamage': is_true,
            'shieldPower': shield_power,
            'asBuff': as_buff,
            'vfxStyle': vfx,
            'starScaling': star_scaling,
        }
        if targeting:
            ab_obj['targeting'] = targeting
        if custom_handler:
            ab_obj['customHandlerKey'] = custom_handler

        # Keep existing ability object when it's a returning champion in Set 4.5..9.5 AND already well-tuned?
        # Wait: abilities change between X.0 and X.5 for some champs (e.g. Swain, Vi, Corki), so CDragon .5 is the source of truth!
        # Only ensure s8_ultimate_ezreal keeps laserBeam.
        if season == 8 and cid == 's8_ultimate_ezreal':
            ab_obj['type'] = 'laserBeam'
            ab_obj['radius'] = 2

        champ_obj: dict[str, Any] = {
            'id': cid,
            'name': cname,
            'cost': cost,
            'shopTier': shop_tier,
            'traits': tids,
            'hp': hp,
            'ad': ad,
            'attackSpeed': atk_spd,
            'range': rng,
            'armor': armor,
            'mr': mr,
            'startMana': start_mana,
            'maxMana': max_mana,
            'spriteArchetype': arch,
            'primaryColor': primary_color,
            'secondaryColor': secondary_color,
            'accentColor': accent_color,
            'ability': ab_obj,
        }
        if slots > 1:
            champ_obj['slots'] = slots
        if trait_bonus_count > 1:
            champ_obj['traitBonusCount'] = trait_bonus_count
        champs_out.append(champ_obj)

    # Sort champions nicely by cost, name
    champs_out.sort(key=lambda c: (c['cost'], c['name']))

    # Build traits
    traits_out: list[dict] = []
    seen_tids: set[str] = set()
    used_en_norm = {norm(k): v for k, v in en_to_tid.items()}

    for idx, te in enumerate(sd_en['traits']):
        en_name = (te.get('name') or '').strip()
        tid = en_to_tid.get(en_name) or used_en_norm.get(norm(en_name))
        if not tid or tid in seen_tids:
            continue
        seen_tids.add(tid)
        tv = vi_trait_by_api.get(te['apiName'], te)
        t_name = (tv.get('name') or en_name).strip()
        raw_desc = tv.get('desc') or te.get('desc') or ''
        is_origin = tid in ORIGIN_HINTS
        is_teamwide = tid in TEAMWIDE_TRAITS.get(season, set())
        mk = TRAIT_MECH_KEY.get((season, tid), tid)
        if reg_keys and mk not in reg_keys:
            raise ValueError(f'Unregistered mechanicKey for S{season}/{tid}: {mk}')

        if season == 7 and tid == 'dragon':
            tobj = {
                'id': tid,
                'name': t_name,
                'description': S75_DRAGON_TRAIT_OVERRIDE['description'],
                'color': COLOR_PALETTE[idx % len(COLOR_PALETTE)],
                'isOrigin': False,
                'teamWide': False,
                'tiers': S75_DRAGON_TRAIT_OVERRIDE['tiers'],
                'mechanicKey': mk,
                'mechanicSpec': {'atom': 'stat_bonus', 'trigger': 'combatStart'},
            }
            traits_out.append(tobj)
            continue

        if season == 9 and tid == 'darkin':
            tobj = {
                'id': tid,
                'name': t_name,
                'description': S95_DARKIN_OVERRIDE['description'],
                'color': '#991B1B',
                'isOrigin': True,
                'teamWide': False,
                'tiers': S95_DARKIN_OVERRIDE['tiers'],
                'mechanicKey': mk,
                'mechanicSpec': {'atom': 'on_death_darkin_possess', 'trigger': 'onDeath'},
            }
            traits_out.append(tobj)
            continue

        # Base description (summary lines without (N) breakpoint lines)
        clean_lines = []
        for ln in clean_trait_text(raw_desc).split('\n'):
            ln = ln.strip()
            if not ln or re.match(r'^\(\d+', ln) or len(ln) < 4:
                continue
            if ln not in clean_lines:
                clean_lines.append(ln)
        base_desc = ' '.join(clean_lines).strip()
        if len(base_desc) > 280:
            base_desc = base_desc[:277].rsplit(' ', 1)[0] + '...'
        if not base_desc:
            base_desc = f'Kích hoạt hiệu ứng đặc trưng của {t_name}.'

        tiers = []
        if (season, tid) in TRAIT_TIER_FALLBACKS:
            for cnt_v, tier_name, lbl, bon in TRAIT_TIER_FALLBACKS[(season, tid)]:
                tiers.append({'count': cnt_v, 'label': lbl, 'tier': tier_name, 'bonus': bon})
        else:
            for eff in (tv.get('effects') or te.get('effects') or []):
                mu = int(eff.get('minUnits') or 0)
                if mu <= 0:
                    continue
                style = int(eff.get('style') or 1)
                t_tier = STYLE_TO_TIER.get(style, 'bronze')
                lbl, bon = extract_tier_label_and_bonus(raw_desc, eff, tid)
                tiers.append({'count': mu, 'label': lbl, 'tier': t_tier, 'bonus': bon})
            tiers.sort(key=lambda x: x['count'])
            # Deduplicate identical counts
            dedup = []
            seen_cnt = set()
            for t_item in tiers:
                if t_item['count'] not in seen_cnt:
                    seen_cnt.add(t_item['count'])
                    dedup.append(t_item)
            tiers = dedup

        if not tiers:
            tiers = [{'count': 1, 'label': base_desc[:80], 'tier': 'gold', 'bonus': {}}]

        tobj = {
            'id': tid,
            'name': t_name,
            'description': base_desc,
            'color': COLOR_PALETTE[idx % len(COLOR_PALETTE)],
            'isOrigin': is_origin,
            'teamWide': is_teamwide,
            'tiers': tiers,
            'mechanicKey': mk,
        }
        tobj['mechanicSpec'] = default_spec_for_trait(tobj, season)
        traits_out.append(tobj)

    assign_emblems(traits_out, champs_out)

    # Sort traits: origins first, then classes
    traits_out.sort(key=lambda t: (0 if t['isOrigin'] else 1, t['name']))

    data['name'] = new_name
    data['subtitle'] = new_subtitle
    data['traits'] = traits_out
    data['champions'] = champs_out
    if feature_overrides:
        feats = dict(data.get('features') or {})
        feats.update(feature_overrides)
        data['features'] = feats

    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f'Migrated S{season}.5 ({filename}): {len(champs_out)} champs, {len(traits_out)} traits')


def update_set_03() -> None:
    path = SETS_DIR / 'set_03_galaxies.json'
    data = json.loads(path.read_text(encoding='utf-8'))
    data['name'] = 'Mùa 3.5: Vô Hạn Thiên Hà - Trở Về Các Vì Sao'
    data['subtitle'] = '10 Thiên Hà • Phi Hành Gia • Cỗ Máy Chiến Đấu • Thánh Mẫu'
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f'Updated S3.5 (set_03_galaxies.json): {len(data["champions"])} champs, {len(data["traits"])} traits')


def main() -> None:
    reg_keys = load_registered_keys()
    print(f'Loaded {len(reg_keys)} registered mechanicKeys from trait_mechanics.dart')

    update_set_03()

    migrate_set(
        season=4,
        filename='set_04_fates.json',
        prefix='s4',
        new_name='Mùa 4.5: Định Mệnh - Lễ Hội Quái Thú',
        new_subtitle='Tinh Anh (Chosen) • Lồng Đèn May Mắn • Lò Rèn Ornn',
        cd_file='15.10',
        mutator='TFTSet4_Act2',
        reg_keys=reg_keys,
        feature_overrides={'hasArtifactArmory': True},
    )

    migrate_set(
        season=5,
        filename='set_05_reckoning.json',
        prefix='s5',
        new_name='Mùa 5.5: Ngày Phán Quyết - Ánh Bình Minh',
        new_subtitle='Trang Bị Ánh Sáng • Phúc Lành Thần Thánh (≤40 HP)',
        cd_file='15.10',
        mutator='TFTSet5_Stage2',
        reg_keys=reg_keys,
        feature_overrides={'hasRadiantArmory': True, 'hasShadowArmory': False},
    )

    migrate_set(
        season=6,
        filename='set_06_hextech.json',
        prefix='s6',
        new_name='Mùa 6.5: Công Nghệ - Thành Phố Ngầm',
        new_subtitle='Lõi Công Nghệ • Công Nghệ Hextech • VIP Thanh Lịch',
        cd_file='13.7',
        mutator='TFTSet6_Stage2',
        exclude_apis={'TFT6_Veigar'},
        name_overrides={'TFT6b_Vi': ('s6_vi', 'Vi')},
        reg_keys=reg_keys,
    )

    migrate_set(
        season=7,
        filename='set_07_dragons.json',
        prefix='s7',
        new_name='Mùa 7.5: Vùng Đất Rồng - Vùng Đất Vô Định',
        new_subtitle='12 Long Thần (1–6 Rồng) • Rồng Kho Báu • Kim Long',
        cd_file='13.7',
        mutator='TFTSet7_Stage2',
        exclude_apis={
            'TFT7b_Heimerdinger', 'TFT7b_Lulu', 'TFT7b_Tristana',
            'TFT7_NomsyCannoneer', 'TFT7_NomsyEvoker',
        },
        name_overrides={
            'TFT7_NomsyMage': ('s7_nomsy', 'Nomsy'),
            'TFT7_DragonGuild': ('s7_zippy', 'Zippy'),
            'TFT7_AquaticDragon': ('s7_sohm', 'Sohm'),
            'TFT7_DragonEarth': ('s7_terra', 'Terra'),
            'TFT7_DragonSwain': ('s7_swain', 'Swain'),
            'TFT7_DragonBlue': ('s7_daeja', 'Daeja'),
            'TFT7_DragonGold': ('s7_idas', 'Idas'),
            'TFT7_DragonGreen': ('s7_shiohyu', 'Shi Oh Yu'),
            'TFT7_DragonPurple': ('s7_syfen', "Sy'fen"),
        },
        reg_keys=reg_keys,
    )

    migrate_set(
        season=8,
        filename='set_08_monsters.json',
        prefix='s8',
        new_name='Mùa 8.5: Quái Vật Tấn Công!: Hỗn Loạn!!',
        new_subtitle='Lõi Anh Hùng • Biệt Đội Vô Cực • Lữ Khách Hư Không',
        cd_file='13.7',
        mutator='TFTSet8_Stage2',
        name_overrides={
            'TFT8_EzrealFuture': ('s8_ultimate_ezreal', 'Ezreal Tối Thượng'),
            'TFT8_GnarBig': ('s8_gnar', 'Gnar'),
            'TFT8b_Sivir': ('s8_sivir', 'Sivir'),
        },
        reg_keys=reg_keys,
    )

    migrate_set(
        season=9,
        filename='set_09_runeterra.json',
        prefix='s9',
        new_name='Mùa 9.5: Runeterra Tái Hợp - Chân Trời Mới',
        new_subtitle='Cổng Vùng Đất (Bilgewater & Ixtal) • 8 Huyền Thoại',
        cd_file='13.19',
        mutator='TFTSet9_Stage2',
        exclude_apis={
            'TFT9_RyzeDemacia', 'TFT9_RyzeBandleCity', 'TFT9_RyzeFreljord',
            'TFT9_RyzeIonia', 'TFT9_RyzeNoxus', 'TFT9_RyzePiltover',
            'TFT9_RyzeShadowIsles', 'TFT9_RyzeShurima', 'TFT9_RyzeTargon',
            'TFT9_RyzeZaun', 'TFT9_RyzeBilgewater', 'TFT9_RyzeIxtal',
        },
        name_overrides={'TFT9b_Aatrox': ('s9_aatrox', 'Aatrox')},
        reg_keys=reg_keys,
    )


if __name__ == '__main__':
    main()
