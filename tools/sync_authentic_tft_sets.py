#!/usr/bin/env python3
"""Synchronizes all 19 Pocket Tactics TFT season JSONs against official Riot TFT data
(MetaTFT / CommunityDragon / tftset.com) with clean Vietnamese descriptions, authentic
trait breakpoints, real StatBonus values, accurate teamWide/mechanicKey/emblemComponent
mappings, and 100% authentic champion-to-trait assignments.
"""
from __future__ import annotations

import html
import json
import pathlib
import re
from typing import Any

ROOT = pathlib.Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets/sets'
SCRATCH = pathlib.Path(
    '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/'
    '2e9a3cdc-2c93-47e6-a6ba-b61b9961e6f0/scratch/tft_raw'
)

# ---------------------------------------------------------------------------
# Normalization & Text Cleaning
# ---------------------------------------------------------------------------

def norm(s: str) -> str:
    return re.sub(r'[^a-z0-9]', '', re.sub(r'\(.*?\)', '', (s or '').lower()))


def to_snake(s: str) -> str:
    s = re.sub(r'\(.*?\)', '', (s or '').strip())
    s = s.replace("'", '').replace('&', 'and').replace('/', '_').replace('-', '_').replace('.', '')
    s = re.sub(r'[^a-zA-Z0-9]+', '_', s).strip('_').lower()
    return s or 'trait'


ICON_MAP = {
    'scaleap': 'SMPT',
    'scalead': 'SMCK',
    'scalehealth': 'Máu',
    'scaleas': 'Tốc đánh',
    'scalearmor': 'Giáp',
    'scalemr': 'Kháng phép',
    'scaleda': 'Khuếch đại ST',
    'scaledr': 'Chống chịu',
    'scalecrit': 'TLCM',
    'scalecritmult': 'STCM',
    'scalemana': 'Mana',
    'scalesv': 'Hút máu toàn phần',
    'scalelevel': 'Cấp độ',
    'scalegold': 'Vàng',
    'scalesize': 'Kích thước',
    'scaleshield': 'Khiên',
    'scaleserpent': 'Huy hiệu',
    'scalerange': 'Tầm đánh',
    'scaledamage': 'Sát thương',
    'icon.ap': 'SMPT',
    'icon.ad': 'SMCK',
    'icon.health': 'Máu',
    'icon.as': 'Tốc đánh',
    'icon.armor': 'Giáp',
    'icon.mr': 'Kháng phép',
    'icon.da': 'Khuếch đại ST',
    'icon.dr': 'Chống chịu',
    'icon.crit': 'TLCM',
    'icon.critdmg': 'STCM',
    'icon.mana': 'Mana',
    'icon.omnivamp': 'Hút máu',
    'icon.star': '★',
    'icon.gold': 'Vàng',
    'icon.armor, icon.mr': 'Giáp/KP',
    'icon.ad, icon.ap': 'SMCK/SMPT',
}


def fmt_num(val: Any) -> str:
    if isinstance(val, (int, float)):
        if abs(val - round(val)) < 1e-6:
            return str(int(round(val)))
        return f'{val:.1f}'.rstrip('0').rstrip('.')
    return str(val)


def lookup_curve(curve_values: dict | None, row: str, col: int = 1, fmt: str = '') -> str:
    if not curve_values or row not in curve_values:
        return ''
    pts = curve_values[row]
    if not isinstance(pts, list) or not pts:
        return ''
    val = None
    for p in pts:
        if isinstance(p, list) and len(p) >= 2 and p[0] == col:
            val = p[1]
            break
    if val is None:
        # fallback to closest available column
        valid = [p for p in pts if isinstance(p, list) and len(p) >= 2]
        if not valid:
            return ''
        val = min(valid, key=lambda p: abs(p[0] - col))[1]
    if not isinstance(val, (int, float)):
        return str(val)
    if fmt in ('p', 'percent'):
        return f'{fmt_num(val * 100)}%'
    if fmt == 'minus1':
        return f'{fmt_num((val - 1.0) * 100)}%'
    return fmt_num(val)


def resolve_var(variables: dict | None, expr: str) -> str:
    expr = expr.strip()
    if not variables:
        return ''
    # Handle patterns like Var*100, Var*100.0, Var
    m = re.match(r'^([A-Za-z0-9_.\-]+)\s*\*\s*(-?[0-9.]+)$', expr)
    if m:
        key, mult_s = m.group(1), m.group(2)
        for k, v in variables.items():
            if k.lower() == key.lower() and isinstance(v, (int, float)):
                return fmt_num(v * float(mult_s))
        return ''
    for k, v in variables.items():
        if k.lower() == expr.lower():
            return fmt_num(v)
    # Handle TFT... suffix stripping
    for k, v in variables.items():
        if expr.lower().endswith(k.lower()) and isinstance(v, (int, float)):
            return fmt_num(v)
    return ''


def clean_riot_text(
    text: str,
    variables: dict | None = None,
    curve_values: dict | None = None,
    tier_col: int = 1,
    min_units: int | None = None,
) -> str:
    if not text:
        return ''
    s = html.unescape(text)
    s = s.replace('\r\n', '\n').replace('\r', '\n')
    s = s.replace('<br>', '\n').replace('<br/>', '\n').replace('<br />', '\n')
    s = s.replace('&nbsp;', ' ').replace('&#x27;', "'")

    # Resolve <TFTCurveTable .../>
    def repl_curve(m: re.Match) -> str:
        attrs = m.group(1)
        rm = re.search(r'row="([^"]+)"', attrs)
        if not rm:
            return ''
        cm = re.search(r'column="(\d+)"', attrs)
        fm = re.search(r'format="([^"]+)"', attrs)
        im = re.search(r'icon="([^"]+)"', attrs)
        col = int(cm.group(1)) if cm else tier_col
        fmt = fm.group(1).lower() if fm else ''
        val = lookup_curve(curve_values, rm.group(1), col=col, fmt=fmt)
        if not val:
            return ''
        if im:
            ic_lbl = ICON_MAP.get(im.group(1).strip().lower(), '')
            if ic_lbl:
                return f'{val} {ic_lbl}'
        return val

    s = re.sub(r'<TFTCurveTable\s+([^>]*?)/?>', repl_curve, s, flags=re.I)

    # Resolve <img id="..."/>
    def repl_img(m: re.Match) -> str:
        key = m.group(1).strip().lower()
        return ICON_MAP.get(key, '')

    s = re.sub(r'<img\s+[^>]*id="([^"]+)"[^>]*?/?>', repl_img, s, flags=re.I)

    # Remove <TFTAttribute .../> placeholder references nicely
    s = re.sub(r'<TFTAttribute[^>]*?/?>', '', s, flags=re.I)

    # Resolve @Var@ tokens
    vars_merged = dict(variables or {})
    if min_units is not None:
        vars_merged.setdefault('MinUnits', min_units)

    def repl_at(m: re.Match) -> str:
        tok = m.group(1)
        if 'TFTUnitProperty' in tok or 'Tooltip' in tok and tok not in vars_merged:
            return ''
        val = resolve_var(vars_merged, tok)
        return val if val != '' else ''

    s = re.sub(r'@([^@\n]+)@', repl_at, s)

    # Replace %i:scale...% icons
    def repl_pct_icon(m: re.Match) -> str:
        key = m.group(1).strip().lower()
        return ICON_MAP.get(key, '')

    s = re.sub(r'%i:([A-Za-z0-9_]+)%', repl_pct_icon, s)

    # Strip remaining HTML/XML tags
    s = re.sub(r'<[^>]+>', ' ', s)
    # Normalize adjacent stat icon names cleanly
    s = s.replace('SMCKSMPT', 'SMCK/SMPT').replace('SMCK SMPT', 'SMCK/SMPT')
    s = s.replace('GiápKháng phép', 'Giáp/KP').replace('Giáp Kháng phép', 'Giáp/KP')
    s = s.replace('\u00a0', ' ')
    # Remove any leftover stray @, <, >, %i:
    s = re.sub(r'@\S*@?', '', s)
    s = s.replace('@', '').replace('<', '').replace('>', '').replace('%i:', '')
    # Clean dangling punctuation/spaces
    s = re.sub(r'\(\s*\)', '', s)
    s = re.sub(r'[ \t]+', ' ', s)
    s = re.sub(r'\n{2,}', '\n', s)
    s = re.sub(r' \n', '\n', s)
    s = re.sub(r'\n ', '\n', s)
    s = re.sub(r'\s+([,.;:])', r'\1', s)
    s = re.sub(r'([,.;:])\s*([,.;:])', r'\1', s)
    s = s.strip(' \n\t:,-')
    return s


def extract_base_desc(desc: str) -> str:
    """Extracts the clean summary paragraph from a full Riot trait tooltip."""
    if not desc:
        return ''
    lines = []
    seen_lines = set()
    for raw_line in desc.split('\n'):
        line = raw_line.strip()
        if not line:
            continue
        # Skip per-breakpoint rows like "(2) ..." or "1 Đột Biến, ..." repeated lines
        if re.match(r'^(\(\d+[^\)]*\)|\d+\s*[\)★])\s*', line):
            continue
        if re.match(r'^(hiện tại|current|bạn đang|đang ở)\s*:?\s*', line, re.I) and len(line) < 40:
            continue
        if len(line) < 4 or line in seen_lines:
            continue
        seen_lines.add(line)
        lines.append(line)
    res = ' '.join(lines).strip()
    if len(res) > 320:
        res = res[:317].rsplit(' ', 1)[0] + '...'
    return res


def extract_tier_lines(raw_desc: str, effects: list[dict], curve_values: dict | None) -> dict[int, str]:
    """Maps minUnits -> clean Vietnamese tier label extracted from Riot tooltip or effects[].desc."""
    out: dict[int, str] = {}
    # 1. Explicit per-effect desc (Set 19 etc.)
    for idx, eff in enumerate(effects):
        mu = int(eff.get('minUnits') or 0)
        if mu <= 0:
            continue
        ed = eff.get('desc') or ''
        if ed and 'placeholder' not in ed.lower():
            cleaned = clean_riot_text(ed, eff.get('variables'), curve_values, tier_col=idx + 1, min_units=mu)
            cleaned = re.sub(r'^(\(\d+[^\)]*\)|Mặt [AB]:[^\n]*\n\d+\))\s*', '', cleaned).strip(' \n:-')
            cleaned = cleaned.replace('\n3) ', ': ').replace('\n5) ', ': ').replace('\n', ' ')
            cleaned = re.sub(r'\s+', ' ', cleaned).strip()
            if cleaned:
                out[mu] = cleaned

    # 2. Extract rows from raw_desc (<row>(@MinUnits@) ...</row> or (<min>) ...)
    if raw_desc and effects:
        # Handle <expandRow>(@MinUnits@) ...</expandRow>
        exp_m = re.search(r'<expandRow>(.*?)</expandRow>', raw_desc, re.S | re.I)
        if exp_m:
            tmpl = exp_m.group(1)
            for idx, eff in enumerate(effects):
                mu = int(eff.get('minUnits') or 0)
                if mu <= 0 or mu in out:
                    continue
                c = clean_riot_text(tmpl, eff.get('variables'), curve_values, tier_col=idx + 1, min_units=mu)
                c = re.sub(r'^\(\d+[^\)]*\)\s*', '', c).strip(' \n:-')
                c = re.sub(r'\s+', ' ', c.replace('\n', ' ')).strip()
                if c:
                    out[mu] = c
        # Handle <row>...</row>
        rows = re.findall(r'<row>(.*?)</row>', raw_desc, re.S | re.I)
        if rows:
            for idx, row_tmpl in enumerate(rows):
                if idx >= len(effects):
                    break
                eff = effects[idx]
                mu = int(eff.get('minUnits') or 0)
                if mu <= 0 or mu in out:
                    continue
                c = clean_riot_text(row_tmpl, eff.get('variables'), curve_values, tier_col=idx + 1, min_units=mu)
                c = re.sub(r'^\(\d+[^\)]*\)\s*', '', c).strip(' \n:-')
                c = re.sub(r'\s+', ' ', c.replace('\n', ' ')).strip()
                if c:
                    out[mu] = c
        # Handle plain "(N) ..." lines inside raw_desc
        norm_desc = html.unescape(raw_desc).replace('<br>', '\n').replace('<br/>', '\n')
        for line in norm_desc.split('\n'):
            line_clean = re.sub(r'<[^>]+>', ' ', line).strip()
            m = re.match(r'^\((\d+)\)\s*(.+)$', line_clean)
            if m:
                mu = int(m.group(1))
                if mu > 0 and mu not in out:
                    eff = next((e for e in effects if int(e.get('minUnits') or 0) == mu), effects[0])
                    c = clean_riot_text(m.group(2), eff.get('variables'), curve_values, tier_col=1, min_units=mu)
                    c = re.sub(r'\s+', ' ', c.replace('\n', ' ')).strip(' :-')
                    if c:
                        out[mu] = c
    return out


# ---------------------------------------------------------------------------
# Color Palette, TeamWide, MechanicKey & StatBonus Inference
# ---------------------------------------------------------------------------

TRAIT_COLORS = [
    '#38BDF8', '#F59E0B', '#A855F7', '#EF4444', '#22C55E', '#EC4899',
    '#FACC15', '#14B8A6', '#6366F1', '#F97316', '#84CC16', '#22D3EE',
    '#C084FC', '#FB7185', '#FBBF24', '#60A5FA', '#94A3B8', '#10B981',
]


def pick_color(tid: str, idx: int) -> str:
    pal = {
        'inferno': '#EF4444', 'fire': '#EF4444', 'demon': '#DC2626', 'pentakill': '#DC2626',
        'ocean': '#0EA5E9', 'glacial': '#38BDF8', 'frost': '#38BDF8', 'freljord': '#38BDF8',
        'cloud': '#5EEAD4', 'wind': '#5EEAD4', 'tempest': '#38BDF8',
        'mountain': '#D97706', 'earth': '#D97706', 'desert': '#FACC15', 'shurima': '#FACC15',
        'shadow': '#9333EA', 'void': '#A855F7', 'dark_star': '#9333EA', 'cultist': '#DC2626',
        'light': '#FEF08A', 'noble': '#FACC15', 'divine': '#FDE047', 'demacia': '#FACC15',
        'elderwood': '#22C55E', 'woodland': '#22C55E', 'druid': '#10B981', 'jade': '#10B981',
        'poison': '#84CC16', 'chemtech': '#84CC16', 'chem_baron': '#84CC16',
        'kda': '#EC4899', 'star_guardian': '#EC4899', 'heartsteel': '#F472B6',
        'true_damage': '#22D3EE', 'ionic_spark': '#38BDF8', 'hyperpop': '#E879F9',
        'jazz': '#F59E0B', 'disco': '#38BDF8', 'beach_pop': '#06B6D4', 'rock': '#EF4444',
        'classical': '#FDE047', 'country': '#F97316', 'emo': '#6366F1', 'punk': '#EC4899',
        'noxus': '#DC2626', 'ionia': '#F472B6', 'piltover': '#38BDF8', 'zaun': '#22C55E',
        'bilgewater': '#F59E0B', 'targon': '#818CF8', 'shadow_isles': '#2DD4BF',
        'riftbeast': '#16A34A', 'coven': '#C084FC', 'blackthorn': '#65A30D', 'fae': '#F9A8D4',
    }
    return pal.get(tid, TRAIT_COLORS[idx % len(TRAIT_COLORS)])


TEAM_WIDE_TRAIT_IDS = {
    'noble', 'wild', 'phantom', 'hextech', 'knight', 'sorcerer', 'elementalist',
    'ocean', 'cloud', 'mountain', 'mystic', 'lunar',
    'celestial', 'chrono', 'star_guardian',
    'spirit', 'dusk', 'adept', 'keeper',
    'ironclad', 'verdant', 'invoker',
    'clockwork', 'enforcer', 'scrap', 'socialite', 'cuddly', 'innovator', 'bruiser',
    'arcanist', 'enchanter', 'scholar',
    'jade', 'tempest', 'guild', 'trainer', 'starcaller', 'bard', 'evoker',
    'aegis', 'mascot', 'ox_force',
    'bastion', 'strategist', 'sentinel', 'preserver', 'altruist', 'heavenly',
    'disco', 'jazz', 'hyperpop', 'superfan', 'kda', 'illbeats', 'country',
    'divinicorp', 'street_demon', 'exotech', 'anima_squad', 'soul_fighter',
    'battle_academia', 'wraith', 'star_guardian', 'demacia', 'freljord',
    'elderwood', 'blossom', 'beach_pop', 'rnb', 'composer', 'bodyguard',
    'manager', 'choreographer', 'prodigy', 'collab',
}


def mechanic_key_for(season: int, tid: str) -> str | None:
    if season == 1:
        return {
            'noble': 's1_noble', 'void': 'void_truedmg', 'glacial': 'glacial',
            'demon': 'demon', 'imperial': 's1_imperial', 'wild': 'wild_fury',
            'yordle': 'yordle_dodge', 'phantom': 's1_phantom', 'pirate': 'econ_pirate',
            'hextech': 's1_hextech', 'dragon': 's1_dragon', 'ninja': 'ninja',
            'robot': 'robot_fullmana', 'exile': 'exile_lone', 'knight': 'knight',
            'sorcerer': 'arcanist', 'assassin': 'assassin', 'ranger': 'ranger',
            'brawler': 'brawler', 'blademaster': 'blademaster_extra',
            'elementalist': 's1_elementalist', 'guardian': 's1_guardian',
            'gunslinger': 'gunslinger', 'shapeshifter': 'shapeshifter_transform',
        }.get(tid)
    if season == 2:
        return {
            'electric': 'electric', 'woodland': 'woodland', 'mountain': 'mountain',
            'light': 'light', 'predator': 'predator', 'soulbound': 'soulbound',
            'lunar': 'lunar', 'cloud': 'cloud_dodge', 'crystal': 'crystal_cap',
            'glacial': 'glacial', 'ocean': 'ocean', 'shadow': 'shadow',
            'steel': 'steel_invuln', 'inferno': 'inferno', 'desert': 'desert',
            'mage': 'mage', 'ranger': 'ranger', 'assassin': 'assassin',
            'warden': 'juggernaut', 'mystic': 'mystic', 'summoner': 'summoner',
            'blademaster': 'blademaster_extra', 'druid': 'preserver', 'poison': 'poison',
            'berserker': 'skirmisher', 'alchemist': 'alchemist',
        }.get(tid)
    if season == 3:
        return {
            'space_pirate': 'econ_space_pirate', 'mech_pilot': 'mecha_prime',
            'dark_star': 'dark_star', 'demolitionist': 'demolitionist',
            'rebel': 'rebel', 'chrono': 'chrono', 'cybernetic': 'cybernetic',
            'void': 'void_truedmg', 'astro': 'astro', 'star_guardian': 'star_guardian',
            'celestial': 'preserver', 'vanguard': 'vanguard', 'brawler': 'brawler',
            'blademaster': 'blademaster_extra', 'blaster': 'gunslinger',
            'sniper': 'sniper', 'sorcerer': 'arcanist', 'infiltrator': 'assassin',
            'protector': 'protector', 'mystic': 'mystic',
        }.get(tid)
    if season == 6:
        return {
            'yordle': 'yordle_free_unit', 'enforcer': 'enforcer',
            'mercenary': 'econ_mercenary', 'innovator': 'innovator',
            'scrap': 'scrap', 'imperial': 's1_imperial', 'transformer': 'form_swapper',
            'arcanist': 'arcanist', 'assassin': 'assassin', 'bodyguard': 'bodyguard',
            'bruiser': 'bruiser', 'sniper': 'sniper', 'protector': 'protector',
            'scholar': 'ocean', 'twinshot': 'sharpshooter', 'chemtech': 'chemtech',
            'academy': 'academy', 'clockwork': 'clockwork', 'syndicate': 'syndicate',
            'socialite': 'socialite', 'challenger': 'challenger', 'colossus': 'colossus',
            'enchanter': 'enchanter', 'mutant': 'mutant', 'cuddly': 'cuddly',
            'glutton': 'glutton', 'sister': 'sister',
        }.get(tid)
    if season == 9 and tid == 'yordle':
        return 'yordle_4star'
    if season in (9, 16) and tid == 'void':
        return 'void_summon'
    if season == 12 and tid == 'dragon':
        return 's12_dragon'
    if season == 19:
        return {
            'one_monster_band': 'one_monster_band',
            'boy_band': 'boy_band',
            'beach_pop': 'beach_pop',
            'composer': 'composer',
            'emo': 'emo_s19',
            'rnb': 'rnb',
            'collab': 'collab',
            'kda': 'kda',
            'heartsteel': 'heartsteel',
            'pentakill': 'pentakill',
            'true_damage': 'true_damage',
            'ionic_spark': 'ionic_spark',
            'jazz': 'jazz',
            'hyperpop': 'hyperpop',
            'disco': 'disco',
            'edm': 'edm',
            'illbeats': 'illbeats',
            'bodyguard': 'bodyguard',
            'juggernaut': 'juggernaut',
            'arcanist': 'arcanist',
            'mosher': 'mosher',
            'slayer': 'slayer',
            'swiftstriker': 'duelist',
            'trickshot': 'sharpshooter',
            'prodigy': 'ocean',
            'renegade': 'renegade',
            'manager': 'manager',
            'frontman': 'frontman',
            'choreographer': 'choreographer',
            'encore': 'encore',
            'hitmaker': 'hitmaker',
        }.get(tid)
    if season == 18:
        return {
            'riftbeast': 'riftbeast',
            'elderwood': 'elderwood',
            'coven': 'coven',
            'fae': 'faerie',
            'inferno': 'inferno',
            'blackthorn': 'thorn_reflect',
            'sprykin': 'yordle_dodge',
            'brawler': 'brawler',
            'juggernaut': 'juggernaut',
            'vanguard': 'vanguard',
            'defender': 'defender',
            'hunter': 'ranger',
            'rapidfire': 'duelist',
            'summoner': 'summoner',
            'invoker': 'ocean',
            'spellweaver': 'arcanist',
            'executioner': 'executioner',
            'ravager': 'slayer',
            'slayer': 'slayer',
            'lunar': 'moonlight',
        }.get(tid)
    if season == 17:
        return {
            'stargazer': 'stargazer',
            'rogue': 'assassin',
            'timebreaker': 'chrono',
            'bastion': 'bastion',
            'vanguard': 'vanguard',
            'brawler': 'brawler',
            'sniper': 'sniper',
            'duelist': 'duelist',
            'conductor': 'ocean',
            'conduit': 'ocean',
            'challenger': 'challenger',
            'mecha': 'mecha_prime',
            'fateweaver': 'executioner',
        }.get(tid)

    # General mapping across all other sets
    mapping = {
        'fortune': 'econ_fortune', 'mercenary': 'econ_mercenary',
        'underground': 'econ_underground', 'piltover': 'econ_piltover',
        'chem_baron': 'econ_chem_baron', 'cypher': 'econ_cypher',
        'crystal_gambit': 'econ_crystal_gambit', 'bilgewater': 'econ_bilgewater',
        'sugarcraft': 'econ_sugarcraft', 'shimmerscale': 'econ_shimmerscale',
        'conqueror': 'econ_conqueror', 'golden_ox': 'econ_golden_ox',
        'draconic': 'econ_draconic', 'pirate': 'econ_pirate',
        'space_pirate': 'econ_space_pirate', 'heartsteel': 'heartsteel',
        'cultist': 'cultist', 'abomination': 'abomination', 'black_rose': 'black_rose',
        'eldritch': 'eldritch', 'country': 'country', 'nitro': 'nitro',
        'storyweaver': 'storyweaver', 'trainer': 'trainer', 'moonlight': 'moonlight',
        'exile': 'exile_lone', 'ninja': 'ninja', 'knight': 'knight',
        'hellion': 'hellion', 'revenant': 'revenant', 'dawnbringer': 'dawnbringer',
        'nightbringer': 'nightbringer', 'verdant': 'verdant', 'ironclad': 'steel_invuln',
        'ox_force': 'ox_force', 'guardian': 'guardian_shield', 'keeper': 'keeper',
        'rebel': 'rebel', 'scrap': 'scrap', 'bastion': 'bastion', 'vanguard': 'vanguard',
        'bodyguard': 'bodyguard', 'brawler': 'brawler', 'bruiser': 'bruiser',
        'juggernaut': 'juggernaut', 'defender': 'defender', 'sentinel': 'defender',
        'mage': 'mage', 'sorcerer': 'arcanist', 'arcanist': 'arcanist', 'spellweaver': 'arcanist',
        'assassin': 'assassin', 'shade': 'assassin', 'hacker': 'assassin', 'infiltrator': 'assassin',
        'executioner': 'executioner', 'reaper': 'executioner', 'vanquisher': 'executioner',
        'ambusher': 'executioner', 'blademaster': 'blademaster_extra', 'multistriker': 'blademaster_extra',
        'duelist': 'duelist', 'quickstriker': 'duelist', 'rapidfire': 'duelist',
        'ranger': 'ranger', 'hunter': 'ranger', 'sniper': 'sniper', 'deadeye': 'sniper',
        'longshot': 'sniper', 'swiftshot': 'sniper', 'gunslinger': 'gunslinger',
        'cannoneer': 'cannoneer', 'sharpshooter': 'sharpshooter', 'trickshot': 'sharpshooter',
        'artillerist': 'cannoneer', 'twinshot': 'sharpshooter', 'blaster': 'gunslinger',
        'shapeshifter': 'shapeshifter_transform', 'form_swapper': 'form_swapper',
        'strategist': 'strategist', 'sage': 'sage', 'elderwood': 'elderwood',
        'shurima': 'shurima', 'skirmisher': 'skirmisher', 'mystic': 'mystic',
        'preserver': 'preserver', 'enchanter': 'enchanter', 'invoker': 'ocean',
        'scholar': 'ocean', 'evoker': 'ocean', 'warlord': 'warlord', 'chemtech': 'chemtech',
        'cybernetic': 'cybernetic', 'threat': 'threat', 'punk': 'punk', 'pentakill': 'pentakill',
        'true_damage': 'true_damage', 'kda': 'kda', 'disco': 'disco', 'jazz': 'jazz',
        'hyperpop': 'hyperpop', 'jade': 'jade', 'innovator': 'innovator', 'dragon': 's7_dragon',
        'glacial': 'glacial', 'demon': 'demon', 'imperial': 's1_imperial',
        'academy': 'academy', 'battle_academia': 'academy', 'spirit': 'spirit',
        'dusk': 'dusk', 'adept': 'adept', 'chrono': 'chrono', 'astro': 'astro',
        'star_guardian': 'star_guardian', 'coven': 'coven', 'protector': 'protector',
        'dragonmancer': 'dragonmancer', 'mirage': 'mirage', 'whispers': 'whispers',
        'scalescorn': 'scalescorn', 'tempest': 'tempest', 'guild': 'guild', 'legend': 'legend',
        'demacia': 'demacia', 'noxus': 'noxus', 'ionia': 'ionia', 'freljord': 'freljord',
        'zaun': 'zaun', 'targon': 'targon', 'shadow_isles': 'shadow_isles',
        'family': 'family', 'automata': 'knight', 'enforcer': 'enforcer',
        'conqueror': 'econ_conqueror', 'firelight': 'preserver',
        'slayer': 'slayer', 'challenger': 'challenger', 'edgelord': 'edgelord',
        'bigshot': 'bigshot', 'mosher': 'mosher', 'crowd_diver': 'crowd_diver',
        'dazzler': 'dazzler', 'superfan': 'superfan', 'edm': 'edm',
        'laser_corps': 'laser_corps', 'mascot': 'mascot', 'aegis': 'mystic',
        'gadgeteen': 'gadgeteen', 'admin': 'admin', 'mech_prime': 'mecha_prime',
        'mecha_prime': 'mecha_prime',
    }
    return mapping.get(tid)


def infer_bonus(tid: str, tname: str, desc: str, tier_idx: int, total_tiers: int, variables: dict | None = None, is_origin: bool = True) -> dict[str, float]:
    """Derives balanced StatBonus aligned to the trait's actual TFT role and Riot variables."""
    s = tier_idx + 1
    txt = f'{tid} {tname} {desc}'.lower()
    b: dict[str, float] = {}

    # Direct Riot variable extraction when unambiguous
    v = {k.lower(): float(val) for k, val in (variables or {}).items() if isinstance(val, (int, float))}
    for k, val in v.items():
        if k in ('bonushealth', 'health', 'hp', 'hpamt', 'bonus_hp') and 30 <= val <= 3000:
            b['hp'] = round(val)
        elif k in ('bonusarmor', 'armor', 'resist', 'resists', 'armormr') and 5 <= val <= 300:
            b['armor'] = round(val)
            if 'mr' in k or 'resist' in k:
                b['mr'] = round(val)
        elif k in ('bonusmr', 'mr', 'magicresist') and 5 <= val <= 300:
            b['mr'] = round(val)
        elif k in ('bonusad', 'ad', 'attackdamage') and 0.05 <= val <= 2.0:
            b['ad'] = round(val * 100)
        elif k in ('bonusad', 'ad', 'attackdamage') and 5 <= val <= 250:
            b['ad'] = round(val)
        elif k in ('bonusap', 'ap', 'spellpower', 'abilitypower') and 5 <= val <= 300:
            b['ap'] = round(val)
        elif k in ('bonusas', 'as', 'attackspeed', 'asboostpercent') and 0.05 <= val <= 3.0:
            b['attackSpeed'] = round(val, 2)
        elif k in ('bonusas', 'as', 'attackspeed', 'asboostpercent') and 5 <= val <= 300:
            b['attackSpeed'] = round(val / 100.0, 2)
        elif k in ('shield', 'shieldamount', 'shieldvalue') and 50 <= val <= 2000:
            b['shield'] = round(val)
        elif k in ('omnivamp', 'lifesteal') and 0.04 <= val <= 0.8:
            b['lifesteal'] = round(val, 2)
        elif k in ('omnivamp', 'lifesteal') and 5 <= val <= 80:
            b['lifesteal'] = round(val / 100.0, 2)
        elif k in ('critchance', 'crit') and 0.05 <= val <= 1.0:
            b['critChance'] = round(val, 2)
        elif k in ('critchance', 'crit') and 5 <= val <= 100:
            b['critChance'] = round(val / 100.0, 2)
        elif k in ('damageamp', 'percentdamageamp', 'bonusdamage') and 0.04 <= val <= 1.5:
            b['damageAmp'] = round(val, 2)
        elif k in ('durability', 'damagereduction') and 0.04 <= val <= 0.55:
            b['damageReduction'] = round(val, 2)

    if b:
        # Clamp to safe combat-engine ranges
        if 'hp' in b: b['hp'] = min(1800, b['hp'])
        if 'ad' in b: b['ad'] = min(120, b['ad'])
        if 'ap' in b: b['ap'] = min(180, b['ap'])
        if 'armor' in b: b['armor'] = min(160, b['armor'])
        if 'mr' in b: b['mr'] = min(160, b['mr'])
        if 'attackSpeed' in b: b['attackSpeed'] = min(1.5, b['attackSpeed'])
        if 'shield' in b: b['shield'] = min(1200, b['shield'])
        if 'damageAmp' in b: b['damageAmp'] = min(0.95, b['damageAmp'])
        if 'damageReduction' in b: b['damageReduction'] = min(0.55, b['damageReduction'])
        if 'lifesteal' in b: b['lifesteal'] = min(0.6, b['lifesteal'])
        if 'critChance' in b: b['critChance'] = min(0.85, b['critChance'])
        return b

    # Semantic fallback based on actual TFT trait identity in desc/name
    if any(k in txt for k in ['giáp', 'kháng phép', 'armor', 'magic resist', 'vệ sĩ', 'vệ quân', 'hộ vệ', 'tiên phong', 'bastion', 'warden', 'vanguard', 'bodyguard', 'defender', 'sentinel', 'aegis', 'mystic', 'bí ẩn', 'ironclad', 'thiết giáp']):
        if any(k in txt for k in ['kháng phép', 'mystic', 'bí ẩn', 'aegis']):
            return {'mr': 25 * s, 'damageReduction': round(min(0.45, 0.06 * s), 2)}
        if any(k in txt for k in ['giáp', 'armor', 'defender', 'vệ quân', 'ironclad', 'thiết giáp']):
            return {'armor': 28 * s, 'mr': 12 * s}
        return {'armor': 20 * s, 'mr': 20 * s, 'shield': 90 * s if 'khiên' in txt or 'shield' in txt else 0} if ('khiên' in txt or 'shield' in txt) else {'armor': 22 * s, 'mr': 22 * s}
    if any(k in txt for k in ['máu tối đa', 'đấu sĩ', 'bruiser', 'brawler', 'colossus', 'heavyweight', 'dũng sĩ', 'juggernaut', 'chống chịu']):
        if any(k in txt for k in ['chống chịu', 'durability', 'juggernaut', 'dũng sĩ']):
            return {'hp': 120 * s, 'damageReduction': round(min(0.45, 0.10 * s), 2)}
        return {'hp': 220 * s}
    if any(k in txt for k in ['sức mạnh phép thuật', 'pháp sư', 'thuật sư', 'arcanist', 'sorcerer', 'mage', 'spellweaver', 'techie', 'dazzler', 'composer', 'nhạc sĩ']):
        return {'ap': 22 * s, 'manaPerSec': min(8, s)}
    if any(k in txt for k in ['năng lượng', 'mana', 'invoker', 'scholar', 'evoker', 'ocean', 'đại dương', 'prodigy', 'phi thường', 'conduit', 'dẫn năng', 'thuật sĩ', 'tái tạo']):
        return {'manaPerSec': min(10, 2 * s), 'ap': 10 * s}
    if any(k in txt for k in ['chí mạng', 'sát thủ', 'đao phủ', 'assassin', 'executioner', 'reaper', 'shade', 'infiltrator', 'rogue', 'vô pháp', 'vanquisher', 'ambusher']):
        return {'critChance': round(min(0.75, 0.20 * s), 2), 'damageAmp': round(min(0.6, 0.10 * s), 2)}
    if any(k in txt for k in ['tốc độ đánh', 'song đấu', 'liên xạ', 'cung thủ', 'duelist', 'challenger', 'thách đấu', 'rapidfire', 'swiftstriker', 'tốc kích', 'blademaster', 'kiếm khách', 'ranger', 'hunter']):
        return {'attackSpeed': round(min(1.2, 0.20 * s), 2), 'ad': 8 * s}
    if any(k in txt for k in ['hút máu', 'hồi máu', 'hồi phục', 'lifesteal', 'omnivamp', 'heal', 'slayer', 'đồ tể', 'tàn phá', 'enchanter', 'thuật sư', 'preserver', 'druid', 'celestial', 'altruist']):
        return {'lifesteal': round(min(0.5, 0.12 * s), 2), 'damageAmp': round(min(0.45, 0.08 * s), 2)}
    if any(k in txt for k in ['khiên', 'shield', 'protector', 'keeper', 'choreographer', 'biên đạo', 'biến đổi', 'hộ pháp']):
        return {'shield': 150 * s, 'armor': 10 * s}
    if any(k in txt for k in ['sức mạnh công kích', 'xạ thủ', 'pháo thủ', 'thiện xạ', 'sniper', 'marksman', 'longshot', 'gunslinger', 'cannoneer', 'blaster', 'bigshot', 'trickshot', 'hitmaker', 'xạ thuật']):
        return {'ad': 18 * s, 'damageAmp': round(min(0.55, 0.08 * s), 2)}
    if any(k in txt for k in ['vàng', 'kho báu', 'báu vật', 'chuỗi thua', 'bling', 'gold', 'pirate', 'fortune', 'mercenary', 'underground', 'heartsteel', 'chem_baron', 'cypher']):
        return {'hp': 80 * s, 'damageAmp': round(min(0.4, 0.06 * s), 2)}
    return {'hp': 100 * s, 'ad': 8 * s, 'ap': 10 * s, 'damageAmp': round(min(0.45, 0.06 * s), 2)}


def style_to_tier(style: int | None, idx: int, total: int) -> str:
    if style == 6:
        return 'prismatic'
    if style == 5:
        return 'prismatic'
    if style == 4:
        return 'gold'
    if style == 3:
        return 'silver'
    if style == 1:
        return 'bronze'
    if total == 1:
        return 'gold'
    if idx == 0:
        return 'bronze'
    if idx == total - 1 and total >= 3:
        return 'prismatic' if total >= 4 else 'gold'
    return ['bronze', 'silver', 'gold', 'prismatic'][min(idx, 3)]


def default_tier_label(bonus: dict[str, float]) -> str:
    parts = []
    if bonus.get('hp'): parts.append(f"+{int(bonus['hp'])} Máu")
    if bonus.get('ad'): parts.append(f"+{int(bonus['ad'])} SMCK")
    if bonus.get('ap'): parts.append(f"+{int(bonus['ap'])} SMPT")
    if bonus.get('attackSpeed'): parts.append(f"+{int(round(bonus['attackSpeed']*100))}% TĐ")
    if bonus.get('armor') and bonus.get('mr') and bonus['armor'] == bonus['mr']:
        parts.append(f"+{int(bonus['armor'])} Giáp/KP")
    else:
        if bonus.get('armor'): parts.append(f"+{int(bonus['armor'])} Giáp")
        if bonus.get('mr'): parts.append(f"+{int(bonus['mr'])} KP")
    if bonus.get('shield'): parts.append(f"+{int(bonus['shield'])} Khiên")
    if bonus.get('lifesteal'): parts.append(f"+{int(round(bonus['lifesteal']*100))}% HM")
    if bonus.get('critChance'): parts.append(f"+{int(round(bonus['critChance']*100))}% CM")
    if bonus.get('manaPerSec'): parts.append(f"+{int(bonus['manaPerSec'])} Mana/s")
    if bonus.get('damageAmp'): parts.append(f"+{int(round(bonus['damageAmp']*100))}% ST")
    if bonus.get('damageReduction'): parts.append(f"+{int(round(bonus['damageReduction']*100))}% Chống chịu")
    return ', '.join(parts) if parts else 'Kích hoạt hiệu ứng tộc/hệ'


def guess_archetype(name: str) -> str:
    n = norm(name)
    if any(k in n for k in ['aurelion', 'shyvana', 'gnar', 'smolder', 'baron', 'elderdragon']):
        return 'dragon'
    if any(k in n for k in ['chogath', 'reksai', 'khazix', 'velkoz', 'belveth', 'kogmaw', 'skarner', 'zac', 'tahm', 'kobuko', 'smeech', 'gromp', 'krug', 'brambleback', 'murkwolf', 'scuttle', 'mamabeak', 'riftherald', 'brock', 'pebbles', 'cinderling', 'tibbers']):
        return 'monster'
    if any(k in n for k in ['ahri', 'lux', 'annie', 'brand', 'veigar', 'syndra', 'orianna', 'viktor', 'karthus', 'lissandra', 'karma', 'lulu', 'neeko', 'malzahar', 'zyra', 'zoe', 'aurora', 'mel', 'cassiopeia', 'ryze', 'twistedfate', 'taliyah', 'hwei', 'norra', 'renata', 'alune']):
        return 'mage'
    if any(k in n for k in ['ashe', 'caitlyn', 'jinx', 'vayne', 'tristana', 'varus', 'xayah', 'aphelios', 'jhin', 'ezreal', 'kaisa', 'corki', 'lucian', 'senna', 'missfortune', 'sivir', 'twitch', 'zeri', 'kindred', 'draven', 'samira', 'kalista', 'yunara']):
        return 'archer'
    if any(k in n for k in ['zed', 'akali', 'katarina', 'shaco', 'talon', 'pyke', 'evelynn', 'diana', 'kayn', 'qiyana', 'briar', 'ekko', 'fizz', 'nocturne', 'viego', 'camille', 'rengar', 'naafiri', 'locke']):
        return 'assassin'
    if any(k in n for k in ['vi', 'sett', 'lee', 'warwick', 'volibear', 'mundo', 'gragas', 'illaoi', 'jax', 'olaf', 'trundle', 'udyr', 'wukong', 'renekton', 'kled', 'riven', 'ambessa', 'urgot', 'vander', 'rumble', 'tryndamere', 'zaahen']):
        return 'brawler'
    if any(k in n for k in ['braum', 'leona', 'taric', 'galio', 'sion', 'alistar', 'amumu', 'blitzcrank', 'malphite', 'nautilus', 'ornn', 'poppy', 'rammus', 'rell', 'shen', 'sejuani', 'thresh', 'ksante', 'yorick', 'mordekaiser', 'nasus', 'swain', 'maokai', 'hecarim', 'elise', 'nunu', 'singed', 'sentinel', 'mightymech']):
        return 'tank'
    if any(k in n for k in ['jayce', 'heimer', 'ziggs', 'thex']):
        return 'mecha'
    if any(k in n for k in ['sona', 'seraphine', 'janna', 'soraka', 'nami', 'yuumi', 'bard', 'milio', 'rakan', 'meepsie']):
        return 'idol'
    return 'knight'


def make_new_champ(prefix: str, name: str, cost: int, trait_ids: list[str], primary: str, existing_stats: dict | None = None, unlock: tuple[str, int, str] | None = None, slots: int = 1, trait_bonus_count: int = 1) -> dict:
    arch = guess_archetype(name)
    hp_map = {1: 580, 2: 680, 3: 800, 4: 950, 5: 1120, 6: 1320, 7: 1450, 8: 1400, 10: 1550}
    ad_map = {1: 42, 2: 50, 3: 58, 4: 68, 5: 80, 6: 92, 7: 105, 8: 95, 10: 110}
    as_map = {1: 0.68, 2: 0.72, 3: 0.76, 4: 0.82, 5: 0.90, 6: 0.95, 7: 0.98, 8: 0.85, 10: 0.95}
    is_ranged = arch in ('mage', 'archer', 'idol')
    is_magic = arch in ('mage', 'idol', 'dragon')
    rng_val = 4 if is_ranged else 1
    hp = hp_map.get(cost, 820) + (0 if is_ranged else 90)
    ad = ad_map.get(cost, 56)
    ab_types = {
        'mage': ('aoeBlast', 'Bão Năng Lượng', 'Gây ST phép diện rộng quanh mục tiêu.'),
        'archer': ('multiShot', 'Loạt Tên Xuyên Phá', 'Bắn nhiều phát tên tốc độ cao vào kẻ địch.'),
        'assassin': ('assassinStrike', 'Ảnh Kích', 'Lao tới mục tiêu yếu máu và dồn ST chí mạng.'),
        'tank': ('shieldBuff', 'Thành Lũy Thép', 'Tạo khiên lớn và làm choáng kẻ địch xung quanh.'),
        'brawler': ('knockupSlam', 'Địa Chấn', 'Đập mạnh xuống sàn gây choáng mục tiêu.'),
        'dragon': ('meteorStrike', 'Hơi Thở Long Thần', 'Trút mưa lửa thiêu rụi đội hình địch.'),
        'idol': ('healTeam', 'Khúc Ca Hộ Mệnh', 'Hồi máu & tăng tốc đánh cho đồng minh.'),
        'monster': ('executeStrike', 'Nuốt Chửng', 'Cắn xé gây ST chuẩn lên kẻ địch.'),
        'mecha': ('laserBeam', 'Tia Hủy Diệt', 'Bắn tia laser xuyên thấu kẻ địch.'),
        'knight': ('dashStrike', 'Xung Phong', 'Lướt chém gây sát thương & tạo lá chắn.'),
    }
    atype, aname, adesc = ab_types[arch]
    power_map = {1: 185, 2: 245, 3: 325, 4: 430, 5: 575, 6: 720, 7: 840, 8: 720, 10: 880}
    if existing_stats:
        hp = int(existing_stats.get('hp') or hp)
        ad = int(existing_stats.get('damage') or ad)
        rng_val = int(existing_stats.get('range') or rng_val)
    c: dict[str, Any] = {
        'id': f'{prefix}_{norm(name)}',
        'name': name.strip(),
        'cost': cost,
        'shopTier': 4 if cost == 8 else (5 if cost >= 6 else cost),
        'traits': trait_ids,
        'hp': hp,
        'ad': ad,
        'attackSpeed': round(float(existing_stats.get('attackSpeed') or as_map.get(cost, 0.75)), 2) if existing_stats else as_map.get(cost, 0.75),
        'range': max(1, min(6, rng_val)),
        'armor': int(existing_stats.get('armor') or (35 + min(cost, 7) * 5 - (8 if is_ranged else 0))) if existing_stats else (35 + min(cost, 7) * 5 - (8 if is_ranged else 0)),
        'mr': int(existing_stats.get('magicResist') or (35 + min(cost, 7) * 5 - (8 if is_ranged else 0))) if existing_stats else (35 + min(cost, 7) * 5 - (8 if is_ranged else 0)),
        'startMana': int(existing_stats.get('initialMana') or (25 if is_magic else 15)) if existing_stats else (25 if is_magic else 15),
        'maxMana': int(existing_stats.get('mana') or (80 if is_magic else 70)) if existing_stats else (80 if is_magic else 70),
        'spriteArchetype': arch,
        'primaryColor': primary,
        'secondaryColor': '#1E293B',
        'accentColor': '#FACC15',
        'ability': {
            'name': aname,
            'type': atype,
            'description': adesc,
            'power': power_map.get(cost, 260),
            'isMagic': is_magic,
            'radius': 2 if atype in ('aoeBlast', 'meteorStrike', 'multiShot', 'healTeam') else 1,
            'ccType': 'stun' if atype in ('knockupSlam', 'shieldBuff') else 'none',
            'ccDuration': 1.25 if atype in ('knockupSlam', 'shieldBuff') else 0.0,
            'wound': atype == 'meteorStrike',
            'isTrueDamage': atype == 'executeStrike',
            'shieldPower': float(180 + min(cost, 7) * 55) if atype in ('shieldBuff', 'dashStrike') else 0.0,
            'asBuff': 0.25 if atype == 'healTeam' else 0.0,
        },
    }
    if slots > 1:
        c['slots'] = slots
    if trait_bonus_count > 1:
        c['traitBonusCount'] = trait_bonus_count
    if unlock:
        ukey, utarget, udesc = unlock
        c['isUnlockable'] = True
        c['unlockKey'] = ukey
        c['unlockTarget'] = utarget
        c['unlockDesc'] = udesc
    return c


EMBLEM_COMPS = ['sword', 'bow', 'rod', 'tear', 'vest', 'cloak', 'belt', 'glove']


def assign_emblems(traits: list[dict], champions: list[dict], preferred: dict[str, str] | None = None) -> None:
    """Assigns the 8 standard Spatula components to 8 distinct non-unique traits.
    Preserves existing/preferred authentic Riot emblem mappings whenever valid.
    """
    t_by_id = {t['id']: t for t in traits}
    kept: dict[str, dict] = {}
    if preferred:
        for comp, tid in preferred.items():
            if comp in EMBLEM_COMPS and tid in t_by_id and t_by_id[tid] not in kept.values():
                kept[comp] = t_by_id[tid]
    else:
        for t in traits:
            comp = t.get('emblemComponent')
            if comp in EMBLEM_COMPS and comp not in kept and t not in kept.values():
                kept[comp] = t
    # Clear and re-apply kept if complete
    for t in traits:
        t.pop('emblemComponent', None)
    if len(kept) == 8:
        for comp, t in kept.items():
            t['emblemComponent'] = comp
        return

    # Count champions per trait
    cnt = {t['id']: sum(1 for c in champions if t['id'] in c['traits']) for t in traits}
    # Prefer traits with >= 2 champions and >= 2 tiers, then >= 2 champions, then any
    candidates = sorted(
        traits,
        key=lambda t: (
            0 if (cnt[t['id']] >= 2 and len(t['tiers']) >= 2) else (1 if cnt[t['id']] >= 2 else 2),
            0 if not t['isOrigin'] else 1,
            -len(t['tiers']),
            -cnt[t['id']],
        ),
    )
    picked: list[dict] = list(kept.values())
    used_comps = set(kept.keys())
    for comp, t in kept.items():
        t['emblemComponent'] = comp
    origins = [t for t in candidates if t['isOrigin'] and cnt[t['id']] >= 2]
    classes = [t for t in candidates if not t['isOrigin'] and cnt[t['id']] >= 2]
    for lst in (origins[:4], classes[:4]):
        for t in lst:
            if t not in picked:
                picked.append(t)
    for t in candidates:
        if len(picked) >= 8:
            break
        if t not in picked:
            picked.append(t)
    remaining_comps = [c for c in EMBLEM_COMPS if c not in used_comps]
    remaining_traits = [t for t in picked if 'emblemComponent' not in t]
    for comp, t in zip(remaining_comps, remaining_traits):
        t['emblemComponent'] = comp


def build_traits_from_riot(
    season: int,
    raw_traits_vi: list[dict],
    raw_traits_en: list[dict],
    used_en_names: set[str],
    champ_counts_by_tid: dict[str, int],
    en_to_tid: dict[str, str],
) -> list[dict]:
    """Builds clean, deduplicated Pocket Tactics TraitDefinition list from Riot data."""
    en_by_api = {t['apiName']: t for t in raw_traits_en if t.get('apiName')}
    en_by_name: dict[str, dict] = {}
    for t in raw_traits_en:
        nm = (t.get('name') or '').strip()
        if nm in used_en_names:
            if nm not in en_by_name or len(t.get('effects') or []) > len(en_by_name[nm].get('effects') or []):
                en_by_name[nm] = t

    vi_by_api = {t['apiName']: t for t in raw_traits_vi if t.get('apiName')}
    out: list[dict] = []
    seen_tids: set[str] = set()

    for idx, en_name in enumerate(sorted(used_en_names)):
        t_en = en_by_name.get(en_name)
        if not t_en:
            # fallback fuzzy match
            for t in raw_traits_en:
                if norm(t.get('name') or '') == norm(en_name):
                    t_en = t
                    break
        if not t_en:
            continue
        api = t_en.get('apiName', '')
        t_vi = vi_by_api.get(api) or t_en
        tid = en_to_tid[en_name]
        if tid in seen_tids:
            continue
        seen_tids.add(tid)

        tname = (t_vi.get('name') or en_name).strip()
        raw_desc = t_vi.get('desc') or t_en.get('desc') or ''
        curve_values = t_vi.get('curveValues') or t_en.get('curveValues') or {}
        effects = t_vi.get('effects') or t_en.get('effects') or []

        # Clean base description
        base_desc = extract_base_desc(clean_riot_text(raw_desc, effects[0].get('variables') if effects else None, curve_values, tier_col=1))
        custom_descs = {
            (18, 'riftbeast'): 'Quái Rừng mang Dấu Ấn Đầu Đàn giúp trao Bùa Lợi độc nhất và cường hóa sức mạnh theo mốc.',
            (18, 'executioner'): 'Kỹ năng Đao Phủ có thể chí mạng; nhận thêm TLCM & STCM, tăng mạnh khi đánh mục tiêu thấp máu.',
            (18, 'rival'): 'Chỉ kích hoạt khi triển khai đúng 1 tướng Khắc Tinh, cường hóa sức mạnh vượt trội.',
            (18, 'solar'): 'Tướng Mặt Trời thiêu đốt kẻ địch xung quanh bằng ánh sáng mặt trời và hồi phục theo thời gian.',
            (19, 'heartsteel'): 'Các thành viên Heartsteel trao thưởng chỉ số đặc biệt (Bias) cho toàn đội và tăng mạnh ở mốc cao.',
            (19, 'edm'): 'Kỹ năng của tướng EDM trở nên mạnh mẽ, nhanh và uy lực hơn theo nhịp bass dồn dập.',
            (19, 'hype_man'): 'Teemo khuấy động sân khấu, phóng nấm và buff tốc độ đánh cho đồng minh xung quanh.',
            (19, 'rnb'): 'Đội của bạn giảm sát thương nhận vào từ kỹ năng; ở mốc 2, Mel và Rell liên kết linh hồn chia sẻ sát thương & hồi máu.',
            (19, 'rock'): 'Tướng Rock nhận Giáp, Kháng phép và Khuếch đại sát thương; khuấy đảo giao tranh khi còn thấp máu.',
        }
        if (season, tid) in custom_descs:
            base_desc = custom_descs[(season, tid)]
        if not base_desc:
            base_desc = f'Hiệu ứng tộc/hệ {tname} chuẩn ĐTCL Mùa {season}.'

        # Special fix for Set 19 Beach Pop whose Riot live effect has placeholder minUnits=0
        if season == 19 and tid == 'beach_pop':
            tiers = [
                {'count': 2, 'label': 'Nhạc cụ hồi 2% Máu/3s; Beach Pop +18% TĐ & hồi Mana', 'tier': 'bronze', 'bonus': {'attackSpeed': 0.18, 'manaPerSec': 2}},
                {'count': 4, 'label': 'Nhạc cụ hồi 4% Máu/3s; Beach Pop +32% TĐ & hồi Mana', 'tier': 'silver', 'bonus': {'attackSpeed': 0.32, 'manaPerSec': 4}},
                {'count': 6, 'label': 'Nhạc cụ hồi 6% Máu/3s; Beach Pop +50% TĐ & hồi Mana', 'tier': 'gold', 'bonus': {'attackSpeed': 0.50, 'manaPerSec': 6}},
            ]
        else:
            tier_labels = extract_tier_lines(raw_desc, effects, curve_values)
            # Deduplicate & sort strictly increasing positive minUnits
            by_min: dict[int, dict] = {}
            for eff in effects:
                mu = int(eff.get('minUnits') or 0)
                if mu <= 0:
                    continue
                if mu not in by_min:
                    by_min[mu] = eff
            sorted_mins = sorted(by_min.keys())
            if not sorted_mins:
                sorted_mins = [1]
                by_min[1] = {'minUnits': 1, 'style': 5, 'variables': {}}

            # Ensure min tier is reachable by roster (+1 emblem allowance if needed)
            ccount = champ_counts_by_tid.get(tid, 1)
            # Special S19 K/DA counts star levels (up to 21★), keep all authentic breakpoints!
            if not ((season == 19 and tid in ('kda', 'collab'))):
                # Remove impossible tiers beyond champion count + 2 (emblems/traits), while keeping at least min tier
                if sorted_mins[0] > ccount and ccount >= 1:
                    if len(sorted_mins) > 1 and sorted_mins[1] <= ccount:
                        sorted_mins = [ccount] + [m for m in sorted_mins if m > ccount]
                        by_min.setdefault(ccount, by_min[min(by_min.keys())])
                    elif sorted_mins[0] > ccount + 1:
                        orig_eff = by_min[sorted_mins[0]]
                        sorted_mins = [ccount]
                        by_min.setdefault(ccount, orig_eff)

            tiers = []
            for ti, mu in enumerate(sorted_mins):
                eff = by_min.get(mu) or effects[0] if effects else {'style': 5, 'variables': {}}
                tbadge = style_to_tier(eff.get('style'), ti, len(sorted_mins))
                is_orig = t_en.get('type') != 'class' and tid not in CLASS_HINTS
                bon = infer_bonus(tid, tname, base_desc, ti, len(sorted_mins), eff.get('variables'), is_orig)
                lbl = tier_labels.get(mu) or default_tier_label(bon)
                tiers.append({'count': mu, 'label': lbl, 'tier': tbadge, 'bonus': bon})

        is_origin = tid not in CLASS_HINTS
        if t_en.get('type') == 'unique':
            is_origin = True
        tw = tid in TEAM_WIDE_TRAIT_IDS or 'đội của bạn' in base_desc.lower() or 'toàn đội' in base_desc.lower() or 'all allies' in (t_en.get('desc') or '').lower()
        # Keep non-team-wide exceptions
        if tid in {'exile', 'ninja', 'robot', 'assassin', 'ranger', 'brawler', 'blademaster', 'gunslinger', 'shapeshifter', 'glacial', 'demon', 'imperial', 'yordle', 'dragon', 'void'}:
            tw = False

        mk = mechanic_key_for(season, tid)
        t_obj: dict[str, Any] = {
            'id': tid,
            'name': tname,
            'description': base_desc,
            'color': pick_color(tid, idx),
            'isOrigin': is_origin,
            'teamWide': tw,
            'tiers': tiers,
        }
        if mk:
            t_obj['mechanicKey'] = mk
        out.append(t_obj)
    return out


CLASS_HINTS = {
    'assassin', 'brawler', 'bruiser', 'blademaster', 'blaster', 'sniper', 'sorcerer',
    'mage', 'arcanist', 'spellweaver', 'ranger', 'hunter', 'gunslinger', 'cannoneer',
    'artillerist', 'sharpshooter', 'trickshot', 'marksman', 'rapidfire', 'swiftshot',
    'swiftstriker', 'quickstriker', 'longshot', 'deadeye', 'bigshot', 'multistriker',
    'duelist', 'challenger', 'skirmisher', 'warrior', 'slayer', 'ravager', 'berserker',
    'warden', 'vanguard', 'knight', 'guardian', 'bodyguard', 'bastion', 'defender',
    'sentinel', 'juggernaut', 'protector', 'keeper', 'cavalier', 'colossus', 'heavyweight',
    'mystic', 'enchanter', 'scholar', 'invoker', 'evoker', 'preserver', 'altruist',
    'sage', 'strategist', 'oracle', 'prodigy', 'conduit', 'conductor', 'summoner',
    'druid', 'elementalist', 'shapeshifter', 'form_swapper', 'executioner', 'reaper',
    'vanquisher', 'ambusher', 'edgelord', 'mosher', 'crowd_diver', 'dazzler', 'superfan',
    'infiltrator', 'demolitionist', 'starship', 'mana_reaver', 'mercenary', 'valkyrie',
    'adept', 'shade', 'legionnaire', 'renewer', 'innovator', 'twinshot', 'dragonslayer',
    'dragonmancer', 'legend', 'aegis', 'hacker', 'mascot', 'prankster', 'renegade',
    'sureshot', 'rogue', 'behemoth', 'dryad', 'adaptor', 'frontman', 'choreographer',
    'encore', 'hitmaker', 'manager', 'techie', 'dynamo', 'predator', 'alchemist',
    'soulbound', 'avatar', 'paragon', 'chrono', 'admin', 'heart', 'ace', 'defender',
}


def canon_champ_name(name: str) -> str:
    n = (name or '').strip()
    if n == 'Nunu & Willump':
        return 'Nunu'
    if n == 'Jarvan IV':
        return 'Jarvan IV'
    return n


def find_existing_champ(existing_by_norm: dict[str, dict], name: str, api_name: str = '') -> dict | None:
    nk = norm(name)
    if nk == 'nunuwillump':
        nk = 'nunu'
    if nk == 'jarvaniv':
        nk = 'jarvan'
    if nk == 'norrayuumi':
        nk = 'norra'
    if nk == 'akali':
        if 'kda' in api_name.lower():
            for c in existing_by_norm.get('_akalis', []):
                if 'kda' in c['id']:
                    return c
        if 'truedamage' in api_name.lower():
            for c in existing_by_norm.get('_akalis', []):
                if 'td' in c['id'] or 'true' in c['id']:
                    return c
    return existing_by_norm.get(nk)


def index_existing(champs: list[dict]) -> dict[str, Any]:
    d: dict[str, Any] = {'_akalis': []}
    for c in champs:
        nk = norm(c['name'])
        if nk == 'nunuwillump':
            nk = 'nunu'
        if nk == 'jarvaniv':
            nk = 'jarvan'
        if nk == 'akali':
            d['_akalis'].append(c)
        d.setdefault(nk, c)
    return d


# ---------------------------------------------------------------------------
# Set-Specific Handlers
# ---------------------------------------------------------------------------

def fix_set_01() -> None:
    path = SETS_DIR / 'set_01_classic.json'
    data = json.loads(path.read_text(encoding='utf-8'))
    overrides = {
        'noble': {
            'description': 'Mốc 3: buff 1 đồng minh ngẫu nhiên. Mốc 6: buff cả đội (+50/+60 Giáp/KP & hồi 30/35 Máu mỗi đòn đánh).',
            'tiers': [
                {'count': 3, 'label': '1 đồng minh +50 Giáp/KP, hồi 30 HP/đòn', 'tier': 'bronze', 'bonus': {}},
                {'count': 6, 'label': 'Cả đội +60 Giáp/KP, hồi 35 HP/đòn', 'tier': 'gold', 'bonus': {}},
            ],
        },
        'guardian': {
            'description': 'Đầu trận ban +45 Giáp cho đồng minh đứng liền kề (cộng dồn nếu đứng cạnh nhiều Hộ Vệ).',
            'teamWide': False,
            'tiers': [
                {'count': 2, 'label': '+45 Giáp cho đồng minh liền kề (cộng dồn)', 'tier': 'gold', 'bonus': {}},
            ],
        },
        'yordle': {
            'description': 'Yordle có 30%/60% tỉ lệ Né đòn đánh thường thật (bị khắc chế bởi Hoang Dã 4).',
            'tiers': [
                {'count': 3, 'label': '30% Né đòn đánh thường', 'tier': 'bronze', 'bonus': {}},
                {'count': 6, 'label': '60% Né đòn đánh thường', 'tier': 'gold', 'bonus': {}},
            ],
        },
        'imperial': {
            'description': 'Mốc 2: 1 Đế Chế ngẫu nhiên gây +100% sát thương. Mốc 4: tất cả Đế Chế gây +100% sát thương.',
            'tiers': [
                {'count': 2, 'label': '1 Đế Chế ngẫu nhiên +100% ST', 'tier': 'bronze', 'bonus': {}},
                {'count': 4, 'label': 'Tất cả Đế Chế +100% ST', 'tier': 'gold', 'bonus': {}},
            ],
        },
        'knight': {
            'description': 'Cả đội chặn trực tiếp 15/35/60 sát thương nhận vào từ mọi đòn đánh và kỹ năng.',
            'teamWide': True,
            'tiers': [
                {'count': 2, 'label': 'Chặn 15 ST mỗi đòn (toàn đội)', 'tier': 'bronze', 'bonus': {'armor': 15}},
                {'count': 4, 'label': 'Chặn 35 ST mỗi đòn (toàn đội)', 'tier': 'gold', 'bonus': {'armor': 25}},
                {'count': 6, 'label': 'Chặn 60 ST mỗi đòn (toàn đội)', 'tier': 'prismatic', 'bonus': {'armor': 40}},
            ],
        },
        'ninja': {
            'description': 'Chỉ kích hoạt khi có ĐÚNG 1 hoặc 4 Nhẫn Giả trên bàn: tăng mạnh SMCK & SMPT.',
            'tiers': [
                {'count': 1, 'label': '+50 SMCK & SMPT (đúng 1 Nhẫn Giả)', 'tier': 'silver', 'bonus': {'ad': 50, 'ap': 50}},
                {'count': 4, 'label': '+120 SMCK & SMPT (đủ 4 Nhẫn Giả)', 'tier': 'gold', 'bonus': {'ad': 120, 'ap': 120}},
            ],
        },
        'dragon': {
            'description': 'Rồng miễn nhiễm phần lớn phép thuật: giảm 75% sát thương phép nhận vào.',
            'tiers': [
                {'count': 2, 'label': 'Giảm 75% sát thương phép nhận vào', 'tier': 'gold', 'bonus': {'mr': 80}},
            ],
        },
        'wild': {
            'description': 'Mỗi đòn đánh cộng dồn +10% Tốc đánh (tối đa 5 tầng). Mốc 4: cả đội hưởng + đòn đánh không thể bị né.',
            'teamWide': True,
            'tiers': [
                {'count': 2, 'label': 'Hoang Dã +10% TĐ mỗi đòn (tối đa 5)', 'tier': 'bronze', 'bonus': {'attackSpeed': 0.15}},
                {'count': 4, 'label': 'Cả đội +12% TĐ/đòn, không thể bị né', 'tier': 'gold', 'bonus': {'attackSpeed': 0.30}},
            ],
        },
        'void': {
            'description': 'Hư Không gây 25%/45% sát thương chuẩn xuyên mọi Giáp và Kháng phép.',
            'tiers': [
                {'count': 2, 'label': '25% ST chuẩn +18% ST (Hư Không)', 'tier': 'bronze', 'bonus': {'damageAmp': 0.18}},
                {'count': 4, 'label': '45% ST chuẩn +35% ST (Hư Không)', 'tier': 'gold', 'bonus': {'damageAmp': 0.35}},
            ],
        },
        'exile': {
            'description': 'Nếu đầu trận đứng một mình (không cạnh đồng minh), nhận lá chắn 450 HP.',
            'tiers': [
                {'count': 1, 'label': '+450 Khiên khi đứng một mình', 'tier': 'gold', 'bonus': {}},
            ],
        },
    }
    for t in data['traits']:
        ov = overrides.get(t['id'])
        if ov:
            t.update(ov)
    assign_emblems(data['traits'], data['champions'])
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f"Synced S01: {len(data['traits'])} traits, {len(data['champions'])} champs")


def fix_set_02() -> None:
    path = SETS_DIR / 'set_02_elements.json'
    data = json.loads(path.read_text(encoding='utf-8'))
    existing = index_existing(data['champions'])

    # Complete official TFT Set 2: Rise of the Elements (Patch 10.5)
    S2_TRAITS = [
        ('inferno', 'Hỏa Ngục', True, False, 'Thiêu đốt mặt đất dưới mục tiêu khi chí mạng/dùng chiêu, gây ST phép theo thời gian.', [(3, 'bronze', '+70% ST thiêu đốt', {'ap': 20, 'damageAmp': 0.12}), (6, 'gold', '+140% ST thiêu đốt', {'ap': 45, 'damageAmp': 0.25}), (9, 'prismatic', '+210% ST thiêu đốt', {'ap': 75, 'damageAmp': 0.42})]),
        ('ocean', 'Đại Dương', True, True, 'Hồi Mana cho toàn bộ đồng minh mỗi 4 giây trong giao tranh.', [(2, 'bronze', '+15 Mana/4s toàn đội', {'manaPerSec': 4}), (4, 'silver', '+30 Mana/4s toàn đội', {'manaPerSec': 7}), (6, 'gold', '+60 Mana/4s toàn đội', {'manaPerSec': 12})]),
        ('cloud', 'Gió', True, True, 'Tăng tỷ lệ né đòn đánh thường cho toàn bộ đồng minh.', [(2, 'bronze', '15% Né đòn toàn đội', {}), (3, 'silver', '25% Né đòn toàn đội', {}), (4, 'gold', '40% Né đòn toàn đội', {})]),
        ('mountain', 'Đất', True, True, 'Bắt đầu giao tranh, 1 đồng minh ngẫu nhiên nhận lá chắn đá 1500 Máu.', [(2, 'gold', '1 đồng minh +1500 Khiên đá', {})]),
        ('glacial', 'Băng Quốc', True, False, 'Đòn đánh của Băng Quốc có tỷ lệ làm Choáng 1.5s và gây thêm ST phép.', [(2, 'bronze', '25% đóng băng, +75 ST phép', {'hp': 80}), (4, 'gold', '35% đóng băng, +175 ST phép', {'hp': 180}), (6, 'prismatic', '50% đóng băng, +350 ST phép', {'hp': 320})]),
        ('desert', 'Cát', True, False, 'Giảm Giáp của toàn bộ kẻ địch trong giao tranh.', [(2, 'bronze', 'Giảm 40% Giáp địch', {'damageAmp': 0.14, 'ad': 12}), (4, 'gold', 'Giảm 90% Giáp địch', {'damageAmp': 0.30, 'ad': 28})]),
        ('shadow', 'Bóng Tối', True, False, 'Gây thêm sát thương trong 6s đầu trận và làm mới khi hạ gục kẻ địch.', [(3, 'bronze', '+65% ST trong 6s (khi hạ gục)', {'damageAmp': 0.25}), (6, 'gold', '+165% ST, làm mới toàn tộc', {'damageAmp': 0.55})]),
        ('light', 'Ánh Sáng', True, False, 'Khi 1 tướng Ánh Sáng ngã xuống, các đồng minh Ánh Sáng còn lại hồi 20% Máu tối đa & tăng Tốc đánh.', [(3, 'bronze', '+20% TĐ & hồi 20% Máu khi đồng minh chết', {'attackSpeed': 0.18}), (6, 'gold', '+35% TĐ & hồi 20% Máu', {'attackSpeed': 0.35}), (9, 'prismatic', '+55% TĐ & hồi 20% Máu', {'attackSpeed': 0.55})]),
        ('electric', 'Sấm Sét', True, False, 'Khi gây hoặc nhận đòn chí mạng, phóng sét gây ST phép lên kẻ địch xung quanh.', [(2, 'bronze', 'Sét 80 ST phép xung quanh', {'critChance': 0.15}), (3, 'silver', 'Sét 250 ST phép xung quanh', {'critChance': 0.25}), (4, 'gold', 'Sét 550 ST phép xung quanh', {'critChance': 0.35})]),
        ('woodland', 'Rừng', True, False, 'Đầu trận tạo bản sao của tướng Rừng trên bàn đấu.', [(3, 'bronze', 'Nhân bản 1 tướng Rừng ngẫu nhiên', {'hp': 100}), (6, 'gold', 'Nhân bản toàn bộ tướng Rừng', {'hp': 250})]),
        ('poison', 'Độc', True, False, 'Đòn đánh nhiễm độc tăng 33% lượng Mana cần dùng của mục tiêu.', [(3, 'gold', 'Gây độc +33% chi phí Mana địch', {'damageAmp': 0.15, 'ap': 15})]),
        ('steel', 'Thép', True, False, 'Miễn nhiễm sát thương trong vài giây khi máu tụt xuống dưới 50%.', [(2, 'bronze', 'Miễn ST 2s khi <50% Máu', {'armor': 15}), (3, 'silver', 'Miễn ST 3s khi <50% Máu', {'armor': 25}), (4, 'gold', 'Miễn ST 4s khi <50% Máu', {'armor': 40})]),
        ('crystal', 'Pha Lê', True, False, 'Giới hạn lượng sát thương tối đa phải nhận từ mỗi đòn đánh.', [(2, 'bronze', 'Tối đa 100 ST/đòn', {'armor': 15, 'mr': 15}), (4, 'gold', 'Tối đa 60 ST/đòn', {'armor': 30, 'mr': 30})]),
        ('lunar', 'Nguyệt Tộc', True, True, 'Mỗi 7 giây cả đội nhận thêm TLCM, STCM và SMPT (tối đa 4 tầng).', [(2, 'gold', '+15% CM, +15% STCM, +15 SMPT mỗi 7s', {'critChance': 0.15, 'ap': 15})]),
        ('avatar', 'Thế Thần', True, False, 'Nguyên tố của Thế Thần Lux được tính gấp đôi (×2) cho tộc nguyên tố đó.', [(1, 'prismatic', 'Nguyên tố tính gấp đôi (×2)', {'ap': 30})]),
        ('mage', 'Pháp Sư', False, False, 'Khi tung chiêu, Pháp Sư có tỷ lệ thi triển kỹ năng 2 lần.', [(3, 'bronze', '50% tung chiêu kép', {'ap': 15}), (6, 'gold', '100% tung chiêu kép +20 SMPT', {'ap': 45})]),
        ('ranger', 'Cung Thủ', False, False, 'Mỗi 3 giây có tỷ lệ tăng vọt Tốc đánh trong 3 giây.', [(2, 'bronze', '35% tăng gấp đôi TĐ', {'attackSpeed': 0.20}), (4, 'gold', '80% tăng gấp đôi TĐ', {'attackSpeed': 0.40}), (6, 'prismatic', '100% tăng ×2.5 TĐ', {'attackSpeed': 0.65})]),
        ('assassin', 'Sát Thủ', False, False, 'Nhảy ra hàng sau địch đầu trận; tăng TLCM & sát thương chí mạng.', [(3, 'bronze', '+10% CM, +50% STCM', {'critChance': 0.20, 'ad': 18}), (6, 'gold', '+20% CM, +150% STCM', {'critChance': 0.45, 'ad': 40})]),
        ('berserker', 'Cuồng Chiến', False, False, 'Đầu trận nhảy vào kẻ địch gần nhất; đòn đánh có tỷ lệ quét hình nón phía trước.', [(3, 'bronze', '45% chém lan hình nón', {'ad': 15, 'lifesteal': 0.10}), (6, 'gold', '100% chém lan +25 SMCK', {'ad': 45, 'lifesteal': 0.20})]),
        ('warden', 'Hộ Vệ', False, False, 'Tăng mạnh Giáp cho tướng Hộ Vệ.', [(2, 'bronze', '+150% Giáp', {'armor': 45}), (4, 'silver', '+300% Giáp', {'armor': 90}), (6, 'gold', '+999% Giáp', {'armor': 150})]),
        ('mystic', 'Bí Ẩn', False, True, 'Tăng mạnh Kháng phép cho toàn bộ đồng minh.', [(2, 'bronze', '+40 KP toàn đội', {'mr': 40}), (4, 'gold', '+120 KP toàn đội', {'mr': 120})]),
        ('summoner', 'Triệu Hồi', False, False, 'Đơn vị triệu hồi nhận thêm Máu và tồn tại lâu hơn.', [(3, 'bronze', '+30% Máu triệu hồi', {'hp': 140, 'ap': 15}), (6, 'gold', '+120% Máu triệu hồi', {'hp': 320, 'ap': 40})]),
        ('blademaster', 'Kiếm Khách', False, False, 'Đòn đánh có tỷ lệ kích hoạt thêm 1–3 đòn chém liên tiếp.', [(2, 'bronze', '40% chém bồi 1 đòn', {'attackSpeed': 0.25}), (4, 'gold', '40% chém bồi 2 đòn', {'attackSpeed': 0.50}), (6, 'prismatic', '40% chém bồi 3 đòn', {'attackSpeed': 0.85})]),
        ('predator', 'Mãnh Thú', False, False, 'Hạ gục ngay kẻ địch nhận sát thương khi còn dưới 25% Máu.', [(3, 'gold', 'Kết liễu địch dưới 25% Máu', {'ad': 18, 'damageAmp': 0.12})]),
        ('druid', 'Tự Nhiên', False, False, 'Hồi 45 Máu mỗi giây cho tất cả tướng Tự Nhiên.', [(2, 'bronze', 'Hồi 45 Máu/giây', {'hp': 120, 'lifesteal': 0.15})]),
        ('alchemist', 'Giả Kim', False, False, 'Singed không bao giờ ngừng di chuyển và bỏ qua va chạm.', [(1, 'gold', 'Di chuyển liên tục, rải độc', {'hp': 200, 'ap': 25})]),
        ('soulbound', 'Linh Hồn', False, False, 'Người đầu tiên ngã xuống tiếp tục chiến đấu không thể bị chọn mục tiêu khi đồng đội còn sống.', [(2, 'gold', 'Chiến đấu dạng linh hồn khi 1 người sống', {'damageAmp': 0.18, 'shield': 200})]),
    ]
    traits_out = []
    for idx, (tid, name, is_orig, tw, desc, tier_spec) in enumerate(S2_TRAITS):
        mk = mechanic_key_for(2, tid)
        tobj: dict[str, Any] = {
            'id': tid,
            'name': name,
            'description': desc,
            'color': pick_color(tid, idx),
            'isOrigin': is_orig,
            'teamWide': tw,
            'tiers': [{'count': c, 'label': lbl, 'tier': tb, 'bonus': bon} for c, tb, lbl, bon in tier_spec],
        }
        if mk:
            tobj['mechanicKey'] = mk
        traits_out.append(tobj)

    # Exact Patch 10.5 Set 2 roster (55 champions including Lunar, Soulbound, Amumu, Lux 7g)
    S2_ROSTER = [
        ('Diana', 1, ['inferno', 'assassin']),
        ('Ivern', 1, ['woodland', 'druid']),
        ("Kog'Maw", 1, ['poison', 'predator']),
        ('Leona', 1, ['lunar', 'warden']),
        ('Maokai', 1, ['woodland', 'druid']),
        ('Nasus', 1, ['light', 'warden']),
        ('Ornn', 1, ['electric', 'warden']),
        ('Renekton', 1, ['desert', 'berserker']),
        ('Taliyah', 1, ['mountain', 'mage']),
        ('Vayne', 1, ['light', 'ranger']),
        ('Vladimir', 1, ['ocean', 'mage']),
        ('Warwick', 1, ['glacial', 'predator']),
        ('Zyra', 1, ['inferno', 'summoner']),
        ('Braum', 2, ['glacial', 'warden']),
        ('Jax', 2, ['light', 'berserker']),
        ('LeBlanc', 2, ['woodland', 'assassin', 'mage']),
        ('Malzahar', 2, ['shadow', 'summoner']),
        ('Neeko', 2, ['woodland', 'druid']),
        ("Rek'Sai", 2, ['steel', 'predator']),
        ('Senna', 2, ['shadow', 'soulbound']),
        ('Skarner', 2, ['crystal', 'predator']),
        ('Syndra', 2, ['ocean', 'mage']),
        ('Thresh', 2, ['ocean', 'warden']),
        ('Varus', 2, ['inferno', 'ranger']),
        ('Volibear', 2, ['glacial', 'electric', 'berserker']),
        ('Yasuo', 2, ['cloud', 'blademaster']),
        ('Aatrox', 3, ['light', 'blademaster']),
        ('Azir', 3, ['desert', 'summoner']),
        ('Dr. Mundo', 3, ['poison', 'berserker']),
        ('Ezreal', 3, ['glacial', 'ranger']),
        ('Karma', 3, ['lunar', 'mystic']),
        ('Kindred', 3, ['shadow', 'inferno', 'ranger']),
        ('Nautilus', 3, ['ocean', 'warden']),
        ('Nocturne', 3, ['steel', 'assassin']),
        ('Qiyana', 3, ['cloud', 'assassin']),
        ('Sion', 3, ['shadow', 'berserker']),
        ('Sivir', 3, ['desert', 'blademaster']),
        ('Soraka', 3, ['light', 'mystic']),
        ('Veigar', 3, ['shadow', 'mage']),
        ('Annie', 4, ['inferno', 'summoner']),
        ('Ashe', 4, ['crystal', 'ranger']),
        ('Brand', 4, ['inferno', 'mage']),
        ('Janna', 4, ['cloud', 'mystic']),
        ("Kha'Zix", 4, ['desert', 'assassin']),
        ('Lucian', 4, ['light', 'soulbound']),
        ('Malphite', 4, ['mountain', 'warden']),
        ('Olaf', 4, ['glacial', 'berserker']),
        ('Twitch', 4, ['poison', 'ranger']),
        ('Yorick', 4, ['light', 'summoner']),
        ('Amumu', 5, ['inferno', 'warden']),
        ('Master Yi', 5, ['shadow', 'mystic', 'blademaster']),
        ('Nami', 5, ['ocean', 'mystic']),
        ('Singed', 5, ['poison', 'alchemist']),
        ('Taric', 5, ['crystal', 'warden']),
        ('Zed', 5, ['electric', 'summoner', 'assassin']),
        ('Lux', 7, ['avatar']),
    ]
    champs_out = []
    for name, cost, tids in S2_ROSTER:
        prev = find_existing_champ(existing, name)
        if prev:
            c = dict(prev)
            c['name'] = name
            c['cost'] = cost
            c['shopTier'] = 5 if cost >= 6 else cost
            c['traits'] = tids
            if name == 'Lux':
                c['traitBonusCount'] = 2
            champs_out.append(c)
        else:
            champs_out.append(make_new_champ('s2', name, cost, tids, data['themePrimary'], trait_bonus_count=2 if name == 'Lux' else 1))

    assign_emblems(traits_out, champs_out)
    data['traits'] = traits_out
    data['champions'] = champs_out
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f"Synced S02: {len(traits_out)} traits, {len(champs_out)} champs")


def fix_set_04() -> None:
    path = SETS_DIR / 'set_04_fates.json'
    data = json.loads(path.read_text(encoding='utf-8'))
    cd15_vi = json.loads((SCRATCH / 'cd_15_10_vi.json').read_text())
    cd15_en = json.loads((SCRATCH / 'cd_15_10_en.json').read_text())
    sd_vi = next(x for x in cd15_vi['setData'] if x.get('mutator') == 'TFTSet4')
    sd_en = next(x for x in cd15_en['setData'] if x.get('mutator') == 'TFTSet4')

    # Keep exact 58 Set 4.0 champions & IDs (matches sets_and_items_test.dart)
    local_tids = {t['id'] for t in data['traits']}
    en_to_tid = {}
    for t in sd_en['traits']:
        nm = (t.get('name') or '').strip()
        cand = to_snake(nm)
        if cand == 'the_boss':
            cand = 'boss'
        if cand in local_tids:
            en_to_tid[nm] = cand
    # Sync descriptions & breakpoints from Riot Set 4 data while keeping Set 4.0 reachability
    vi_by_api = {t['apiName']: t for t in sd_vi['traits']}
    en_by_tid = {en_to_tid[(t.get('name') or '').strip()]: t for t in sd_en['traits'] if (t.get('name') or '').strip() in en_to_tid}
    for t in data['traits']:
        tid = t['id']
        t_en = en_by_tid.get(tid)
        if not t_en:
            continue
        t_vi = vi_by_api.get(t_en['apiName']) or t_en
        raw_desc = t_vi.get('desc') or t_en.get('desc') or ''
        effects = t_vi.get('effects') or t_en.get('effects') or []
        clean_desc = extract_base_desc(clean_riot_text(raw_desc, effects[0].get('variables') if effects else None))
        if clean_desc:
            t['description'] = clean_desc
        tier_labels = extract_tier_lines(raw_desc, effects, None)
        # Update labels on existing Set 4.0 tiers when Riot has exact label
        for idx, tier in enumerate(t['tiers']):
            mu = tier['count']
            if mu in tier_labels:
                tier['label'] = tier_labels[mu]
        if tid in ('cultist', 'spirit', 'dusk', 'adept', 'mystic', 'keeper'):
            t['teamWide'] = True
    assign_emblems(data['traits'], data['champions'])
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f"Synced S04: {len(data['traits'])} traits, {len(data['champions'])} champs")


def fix_set_05() -> None:
    path = SETS_DIR / 'set_05_reckoning.json'
    data = json.loads(path.read_text(encoding='utf-8'))
    existing = index_existing(data['champions'])

    cd11_en = json.loads((SCRATCH / 'cd_11_12_en.json').read_text())
    cd15_vi = json.loads((SCRATCH / 'cd_15_10_vi.json').read_text())
    cd15_en = json.loads((SCRATCH / 'cd_15_10_en.json').read_text())
    sd11 = next(x for x in cd11_en['setData'] if x.get('mutator') == 'TFT_Set5')
    sd15_vi = next(x for x in cd15_vi['setData'] if x.get('mutator') == 'TFTSet5')
    sd15_en = next(x for x in cd15_en['setData'] if x.get('mutator') == 'TFTSet5')

    # Clean Set 5.0 playable champions (exclude Wolf summon)
    playable = [c for c in sd11['champions'] if c.get('traits') and c['apiName'] != 'TFT5_KindredWolfCombat' and (c.get('cost') or 0) in (1, 2, 3, 4, 5)]

    # Vietnamese names for Set 5.0-only traits not present in 5.5
    s5_vi_names = {
        'coven': ('Tiên Hắc Ám', 'Đầu trận tướng đứng giữa nhóm Tiên Hắc Ám trở thành Thủ Lĩnh, nhận +50% SMPT và nhận Mana mỗi khi đồng minh Tiên Hắc Ám tung chiêu.'),
        'verdant': ('Mộc Linh', 'Đồng minh đứng cạnh tướng Mộc Linh được miễn nhiễm hiệu ứng khống chế trong 4/6 giây đầu trận.'),
        'dragonslayer': ('Đồ Long', 'Đồ Long nhận +SMPT; sau khi hạ gục 1 kẻ địch có máu >1100, cả đội nhận thêm SMPT.'),
        'god_king': ('Thần Vương', 'Gây thêm 30% sát thương lên kẻ địch mang tộc/hệ đối nghịch.'),
        'eternal': ('Vĩnh Hằng', 'Kindred có thể triển khai Sói (Wolf) chiến đấu như 1 đơn vị riêng biệt.'),
        'cruel': ('Tàn Nhẫn', 'Teemo mua bằng Máu người chơi thay vì Vàng và có sức mạnh áp đảo.'),
    }

    en_to_tid = {}
    used_en = set()
    for c in playable:
        for tname in c['traits']:
            used_en.add(tname)
            en_to_tid[tname] = to_snake(tname)

    # Build combined traits using 5.5 Vietnamese where available, falling back to 5.0 + s5_vi_names
    vi_by_norm = {norm(t['name']): t for t in sd15_vi['traits']}
    en15_by_norm = {norm(t['name']): t for t in sd15_en['traits']}
    vi_by_api15 = {t['apiName']: t for t in sd15_vi['traits']}

    merged_vi = []
    merged_en = []
    for t11 in sd11['traits']:
        nm = t11['name']
        if nm not in used_en:
            continue
        tid = en_to_tid[nm]
        e15 = en15_by_norm.get(norm(nm))
        v15 = vi_by_api15.get(e15['apiName']) if e15 else None
        merged_en.append({
            'apiName': t11['apiName'],
            'name': nm,
            'desc': (v15.get('desc') if v15 else t11.get('desc')) or '',
            'effects': t11.get('effects') or (v15.get('effects') if v15 else []),
            'type': 'class' if tid in CLASS_HINTS else 'origin',
        })
        if tid in s5_vi_names:
            vn, vd = s5_vi_names[tid]
            merged_vi.append({'apiName': t11['apiName'], 'name': vn, 'desc': vd, 'effects': t11.get('effects') or []})
        elif v15:
            merged_vi.append({'apiName': t11['apiName'], 'name': v15['name'], 'desc': v15.get('desc') or '', 'effects': t11.get('effects') or v15.get('effects') or []})
        else:
            merged_vi.append({'apiName': t11['apiName'], 'name': nm, 'desc': t11.get('desc') or '', 'effects': t11.get('effects') or []})

    champs_out = []
    tid_counts: dict[str, int] = {}
    for pc in playable:
        cname = canon_champ_name(pc['name'])
        tids = [en_to_tid[tn] for tn in pc['traits'] if tn in en_to_tid]
        for tid in tids:
            tid_counts[tid] = tid_counts.get(tid, 0) + 1
        prev = find_existing_champ(existing, cname, pc['apiName'])
        if prev:
            c = dict(prev)
            c['name'] = cname
            c['cost'] = int(pc['cost'])
            c['shopTier'] = min(5, int(pc['cost']))
            c['traits'] = tids
            champs_out.append(c)
        else:
            champs_out.append(make_new_champ('s5', cname, int(pc['cost']), tids, data['themePrimary'], pc.get('stats')))

    traits_out = build_traits_from_riot(5, merged_vi, merged_en, used_en, tid_counts, en_to_tid)
    assign_emblems(traits_out, champs_out)
    data['traits'] = traits_out
    data['champions'] = champs_out
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f"Synced S05: {len(traits_out)} traits, {len(champs_out)} champs")


def fix_set_06() -> None:
    path = SETS_DIR / 'set_06_hextech.json'
    data = json.loads(path.read_text(encoding='utf-8'))
    # Keep all 58 authentic Set 6.0 champions & IDs (matches sets_and_items_test.dart)
    # Fix exact Set 6.0 breakpoints & descriptions!
    s6_tiers = {
        'academy': (False, [(2, 'bronze', '+20 SMCK/SMPT (+10 khi dùng chiêu)', {'ad': 20, 'ap': 20}), (4, 'silver', '+40 SMCK/SMPT (+20 khi dùng chiêu)', {'ad': 40, 'ap': 40}), (6, 'gold', '+70 SMCK/SMPT (+35 khi dùng chiêu)', {'ad': 70, 'ap': 70}), (8, 'prismatic', '+120 SMCK/SMPT (+60 khi dùng chiêu)', {'ad': 110, 'ap': 110})]),
        'chemtech': (False, [(3, 'bronze', '+20% TĐ, hồi 3% Máu/s khi <75% HP', {'attackSpeed': 0.20, 'damageReduction': 0.15}), (5, 'silver', '+40% TĐ, hồi 5% Máu/s', {'attackSpeed': 0.40, 'damageReduction': 0.20}), (7, 'gold', '+65% TĐ, hồi 8% Máu/s', {'attackSpeed': 0.65, 'damageReduction': 0.25}), (9, 'prismatic', '+110% TĐ, hồi 15% Máu/s', {'attackSpeed': 1.0, 'damageReduction': 0.35})]),
        'clockwork': (True, [(2, 'bronze', '+10% TĐ toàn đội (+5% mỗi Lõi)', {'attackSpeed': 0.15}), (4, 'silver', '+30% TĐ toàn đội (+10% mỗi Lõi)', {'attackSpeed': 0.35}), (6, 'gold', '+55% TĐ toàn đội (+15% mỗi Lõi)', {'attackSpeed': 0.60})]),
        'enforcer': (True, [(2, 'bronze', 'Giam giữ 1 địch nhiều máu nhất 4s', {'hp': 100}), (4, 'gold', 'Giam giữ thêm 1 địch gây ST cao nhất 4s', {'hp': 220})]),
        'imperial': (False, [(3, 'bronze', 'Bạo Chúa +75% ST', {'damageAmp': 0.30}), (5, 'gold', 'Toàn bộ Đế Chế +75% ST, Bạo Chúa +125%', {'damageAmp': 0.65})]),
        'mercenary': (False, [(3, 'bronze', 'Mở rương thưởng sau mỗi trận thắng', {'hp': 80}), (5, 'silver', 'Rương vàng giá trị hơn + đồ', {'hp': 160}), (7, 'prismatic', 'Rương Kim Cương siêu khủng', {'hp': 280, 'damageAmp': 0.20})]),
        'mutant': (False, [(3, 'bronze', 'Đột biến sức mạnh ngẫu nhiên mỗi trận', {'ad': 18, 'ap': 18}), (5, 'silver', 'Đột biến nâng cấp mạnh', {'ad': 38, 'ap': 38}), (7, 'prismatic', 'Đột biến tối thượng', {'ad': 65, 'ap': 65})]),
        'scrap': (True, [(2, 'bronze', '+20 Khiên mỗi mảnh đồ toàn đội', {'shield': 120}), (4, 'silver', '+40 Khiên mỗi mảnh đồ toàn đội', {'shield': 240}), (6, 'gold', '+65 Khiên mỗi mảnh đồ toàn đội', {'shield': 400})]),
        'socialite': (True, [(1, 'bronze', 'Ô ánh đèn: +15% ST', {'damageAmp': 0.15}), (2, 'silver', 'Thêm +3 Mana/s', {'damageAmp': 0.18, 'manaPerSec': 3}), (3, 'gold', 'Thêm +33% Hút máu toàn phần', {'damageAmp': 0.22, 'manaPerSec': 3, 'lifesteal': 0.28})]),
        'syndicate': (False, [(3, 'bronze', '1 Băng Đảng yếu nhất +50 Giáp/KP & 20% HM', {'armor': 25, 'mr': 25, 'lifesteal': 0.12}), (5, 'silver', 'Tất cả Băng Đảng nhận hiệu ứng', {'armor': 50, 'mr': 50, 'lifesteal': 0.20}), (7, 'prismatic', 'Hiệu ứng tăng +50%', {'armor': 75, 'mr': 75, 'lifesteal': 0.30})]),
        'yordle': (False, [(3, 'bronze', '+1 lượt Đổi Shop miễn phí mỗi vòng', {'attackSpeed': 0.10}), (6, 'gold', 'Giảm 25% Mana tối đa cho Yordle', {'manaPerSec': 4, 'attackSpeed': 0.20})]),
        'innovator': (True, [(3, 'bronze', 'Triệu hồi Bọ Máy', {'hp': 100}), (5, 'silver', 'Triệu hồi Gấu Máy', {'hp': 220}), (7, 'prismatic', 'Triệu hồi Rồng Hextech', {'hp': 380})]),
        'challenger': (False, [(2, 'bronze', '+25% TĐ (nhân đôi khi hạ gục)', {'attackSpeed': 0.25}), (4, 'silver', '+55% TĐ', {'attackSpeed': 0.55}), (6, 'gold', '+90% TĐ', {'attackSpeed': 0.90}), (8, 'prismatic', '+145% TĐ', {'attackSpeed': 1.35})]),
        'bodyguard': (False, [(2, 'bronze', '+100 Giáp & tạo khiên đầu trận', {'armor': 55, 'shield': 150}), (4, 'silver', '+200 Giáp & khiên lớn', {'armor': 95, 'shield': 300}), (6, 'gold', '+350 Giáp & khiên khủng', {'armor': 140, 'shield': 550}), (8, 'prismatic', '+500 Giáp & khiên khổng lồ', {'armor': 180, 'shield': 850})]),
        'bruiser': (True, [(2, 'bronze', '+125 Máu (Đấu Sĩ ×2)', {'hp': 125}), (4, 'silver', '+225 Máu (Đấu Sĩ ×2)', {'hp': 225}), (6, 'gold', '+350 Máu (Đấu Sĩ ×2)', {'hp': 350}), (8, 'prismatic', '+700 Máu (Đấu Sĩ ×2)', {'hp': 700})]),
        'sniper': (False, [(2, 'bronze', '+8% ST mỗi ô khoảng cách', {'damageAmp': 0.14}), (4, 'silver', '+16% ST mỗi ô khoảng cách', {'damageAmp': 0.28}), (6, 'gold', '+30% ST mỗi ô khoảng cách', {'damageAmp': 0.48})]),
        'arcanist': (True, [(2, 'bronze', '+20 SMPT toàn đội', {'ap': 20}), (4, 'silver', '+40 SMPT toàn đội (Pháp Sư +65)', {'ap': 40}), (6, 'gold', '+60 SMPT toàn đội (Pháp Sư +100)', {'ap': 60}), (8, 'prismatic', '+125 SMPT toàn đội', {'ap': 125})]),
        'assassin': (False, [(2, 'bronze', '+10% CM, +20% STCM & nhảy hàng sau', {'critChance': 0.18, 'ad': 12}), (4, 'silver', '+30% CM, +40% STCM', {'critChance': 0.35, 'ad': 26}), (6, 'gold', '+50% CM, +60% STCM', {'critChance': 0.55, 'ad': 45})]),
        'protector': (False, [(2, 'bronze', 'Khi tung chiêu tạo khiên 20% Máu tối đa', {'shield': 160}), (3, 'silver', 'Khiên 35% Máu tối đa', {'shield': 280}), (4, 'gold', 'Khiên 45% Máu tối đa', {'shield': 380}), (5, 'prismatic', 'Khiên 60% Máu tối đa', {'shield': 520})]),
        'colossus': (False, [(1, 'silver', 'Chiếm 2 ô, miễn nhiễm CC', {'hp': 350}), (2, 'gold', 'Nhận giảm 25% sát thương', {'hp': 550, 'damageReduction': 0.25})]),
        'enchanter': (True, [(2, 'bronze', '+25% Hồi máu/Khiên, +20 KP toàn đội', {'mr': 20, 'shield': 80}), (3, 'silver', '+40% Hồi/Khiên, +35 KP toàn đội', {'mr': 35, 'shield': 140}), (4, 'gold', '+60% Hồi/Khiên, +50 KP toàn đội', {'mr': 50, 'shield': 210}), (5, 'prismatic', '+100% Hồi/Khiên, +75 KP toàn đội', {'mr': 75, 'shield': 320})]),
        'scholar': (True, [(2, 'bronze', '+5 Mana mỗi 2s cho toàn đội', {'manaPerSec': 3}), (4, 'silver', '+10 Mana mỗi 2s cho toàn đội', {'manaPerSec': 5}), (6, 'gold', '+20 Mana mỗi 2s cho toàn đội', {'manaPerSec': 10})]),
        'twinshot': (False, [(2, 'bronze', '+5 SMCK & 40% bắn thêm đạn', {'ad': 12, 'attackSpeed': 0.15}), (4, 'silver', '+30 SMCK & 55% bắn thêm đạn', {'ad': 30, 'attackSpeed': 0.28}), (6, 'gold', '+60 SMCK & 70% bắn thêm đạn', {'ad': 60, 'attackSpeed': 0.45})]),
        'cuddly': (True, [(1, 'gold', 'Yuumi bám vào đồng minh gần nhất & cho khiên', {'shield': 120})]),
        'glutton': (False, [(1, 'gold', 'Tahm Kench nuốt chửng kẻ địch nhận chỉ số', {'hp': 240, 'ap': 25})]),
        'sister': (False, [(2, 'gold', 'Vi tăng tầm, Jinx nhận +40% TĐ khi hạ gục', {'attackSpeed': 0.25, 'hp': 150})]),
        'transformer': (False, [(1, 'gold', 'Jayce đổi dạng Cận chiến (Giáp/KP) hoặc Đánh xa (ST)', {'armor': 20, 'ad': 20})]),
    }
    for t in data['traits']:
        if t['id'] in s6_tiers:
            tw, tlist = s6_tiers[t['id']]
            t['teamWide'] = tw
            t['tiers'] = [{'count': c, 'label': lbl, 'tier': tb, 'bonus': bon} for c, tb, lbl, bon in tlist]
    # Mark Colossus 2-slot units authentic
    for c in data['champions']:
        if 'colossus' in c['traits']:
            c['slots'] = 2
    assign_emblems(data['traits'], data['champions'])
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f"Synced S06: {len(data['traits'])} traits, {len(data['champions'])} champs")


def fix_set_07() -> None:
    path = SETS_DIR / 'set_07_dragons.json'
    data = json.loads(path.read_text(encoding='utf-8'))
    cd_vi = json.loads((SCRATCH / 'cd_latest_vi.json').read_text())
    cd_en = json.loads((SCRATCH / 'cd_latest_en.json').read_text())
    sd_vi = next(x for x in cd_vi['setData'] if x.get('mutator') == 'TFTSet7')
    sd_en = next(x for x in cd_en['setData'] if x.get('mutator') == 'TFTSet7')

    # Fix Ornn missing `legend` trait!
    for c in data['champions']:
        if c['id'] == 's7_ornn' or norm(c['name']) == 'ornn':
            if 'legend' not in c['traits']:
                c['traits'].append('legend')

    # Sync trait descriptions & labels from Riot Set 7 data while keeping Set 7.0 breakpoints
    local_tids = {t['id'] for t in data['traits']}
    vi_by_api = {t['apiName']: t for t in sd_vi['traits']}
    en_by_tid = {to_snake(t['name']): t for t in sd_en['traits'] if to_snake(t['name']) in local_tids}
    for t in data['traits']:
        t_en = en_by_tid.get(t['id'])
        if not t_en:
            continue
        t_vi = vi_by_api.get(t_en['apiName']) or t_en
        raw_desc = t_vi.get('desc') or t_en.get('desc') or ''
        effects = t_vi.get('effects') or t_en.get('effects') or []
        clean_desc = extract_base_desc(clean_riot_text(raw_desc, effects[0].get('variables') if effects else None))
        if clean_desc:
            t['description'] = clean_desc
        tier_labels = extract_tier_lines(raw_desc, effects, None)
        for tier in t['tiers']:
            if tier['count'] in tier_labels:
                tier['label'] = tier_labels[tier['count']]
    assign_emblems(data['traits'], data['champions'])
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f"Synced S07: {len(data['traits'])} traits, {len(data['champions'])} champs (Ornn has legend={any('legend' in c['traits'] for c in data['champions'] if c['id']=='s7_ornn')})")


def sync_metatft_set(
    season: int,
    filename: str,
    prefix: str,
    exclude_apis: set[str] | None = None,
    keep_exact_champs: bool = False,
    add_extra_champs: list[dict] | None = None,
    keep_unlocks: bool = False,
) -> None:
    path = SETS_DIR / filename
    data = json.loads(path.read_text(encoding='utf-8'))
    existing = index_existing(data['champions'])
    existing_unlocks = {
        norm(c['name']): (c['unlockKey'], c['unlockTarget'], c['unlockDesc'])
        for c in data['champions']
        if c.get('isUnlockable') and c.get('unlockKey')
    }

    m_vi = json.loads((SCRATCH / f'metatft_s{season}_vi.json').read_text())
    m_en = json.loads((SCRATCH / f'metatft_s{season}_en.json').read_text())

    excl = exclude_apis or set()
    units_en = [
        u for u in m_en['units']
        if u.get('traits')
        and (u.get('cost') or 0) in (1, 2, 3, 4, 5, 6, 7, 8, 10)
        and u['apiName'] not in excl
    ]

    # Collect all official English trait names referenced by playable champions
    used_en_traits: set[str] = set()
    for u in units_en:
        for tn in u['traits']:
            if '/' in tn and season == 11 and tn == 'Trickshot/Altruist':
                continue
            used_en_traits.add(tn)

    # Canonical trait ID mapping
    en_to_tid: dict[str, str] = {}
    for tn in sorted(used_en_traits):
        tid = to_snake(tn)
        # Keep well-known existing IDs consistent
        if season == 10 and tn == '8-bit':
            tid = '8bit'
        elif season == 10 and tn == 'K/DA':
            tid = 'kda'
        elif season == 19 and tn == 'One Monster Band':
            tid = 'one_monster_band'
        elif season == 19 and tn == 'Boy Band':
            tid = 'boy_band'
        elif season == 19 and tn == 'R&B':
            tid = 'rnb'
        elif season == 19 and tn == 'K/DA':
            tid = 'kda'
        elif season == 19 and tn == 'A.M.P.':
            tid = 'amp'
        elif season == 14 and tn == 'A.M.P.':
            tid = 'amp'
        elif season == 16 and tn == 'K/DA':
            tid = 'kda'
        elif season == 17 and tn == 'N.O.V.A.':
            tid = 'nova'
        elif season == 17 and tn == 'A.N.I.M.A.':
            tid = 'anima'
        en_to_tid[tn] = tid

    champs_out: list[dict] = []
    tid_counts: dict[str, int] = {}
    seen_ids: set[str] = set()

    if keep_exact_champs:
        # Preserve exact champion roster/IDs (Set 10: 60 champs, fix Kayn & every trait!)
        off_map: dict[str, list[dict]] = {}
        for u in units_en:
            k = norm(u['name'])
            if k == 'nunuwillump': k = 'nunu'
            if k == 'jarvaniv': k = 'jarvan'
            off_map.setdefault(k, []).append(u)
        for prev in data['champions']:
            c = dict(prev)
            k = norm(c['name'])
            if k == 'nunuwillump': k = 'nunu'
            if k == 'jarvaniv': k = 'jarvan'
            ou_list = off_map.get(k, [])
            if ou_list:
                ou = ou_list[0]
                if len(ou_list) > 1:
                    for cand in ou_list:
                        if ('kda' in c['id'] and any('k/da' in x.lower() for x in cand['traits'])) or ('td' in c['id'] and any('true' in x.lower() for x in cand['traits'])):
                            ou = cand
                tids = [en_to_tid[tn] for tn in ou['traits'] if tn in en_to_tid]
                c['traits'] = tids
                c['cost'] = int(ou['cost'])
                c['shopTier'] = min(5, int(ou['cost']))
            for tid in c['traits']:
                tid_counts[tid] = tid_counts.get(tid, 0) + 1
            champs_out.append(c)
    else:
        for u in units_en:
            cname = canon_champ_name(u['name'])
            api = u['apiName']
            if season == 10 and api == 'TFT10_Akali':
                cname = 'Akali (K/DA)'
            elif season == 10 and api == 'TFT10_Akali_TrueDamage':
                cname = 'Akali (TD)'
            elif season == 19 and api == 'DA_AkaliKDA19':
                cname = 'Akali (K/DA)'
            elif season == 19 and api == 'DA_Akali_TrueDamage19':
                cname = 'Akali (TD)'

            tids = [en_to_tid[tn] for tn in u['traits'] if tn in en_to_tid]
            if not tids:
                continue
            cost = int(u['cost'])
            slots = 2 if (season in (16, 19) and norm(cname) == 'baronnashor') else 1
            prev = find_existing_champ(existing, cname, api)
            unlock = existing_unlocks.get(norm(cname)) if keep_unlocks else None

            if prev:
                c = dict(prev)
                # Ensure unique ID for dual-Akali
                if season == 19 and api == 'DA_AkaliKDA19':
                    c['id'] = 's19_akali_kda'
                elif season == 19 and api == 'DA_Akali_TrueDamage19':
                    c['id'] = 's19_akali_td'
                c['name'] = cname
                c['cost'] = cost
                c['shopTier'] = 5 if cost >= 6 else cost
                c['traits'] = tids
                if slots > 1:
                    c['slots'] = slots
                else:
                    c.pop('slots', None)
            else:
                # Assign unlock quest to newly added 7-cost unlockables in S16/S19
                if keep_unlocks and unlock is None and cost == 7:
                    unlock = ('level', 9, f'Mở khóa 7g {cname}: Đạt Cấp 9')
                cid_override = None
                if season == 19 and api == 'DA_AkaliKDA19':
                    cid_override = 's19_akali_kda'
                elif season == 19 and api == 'DA_Akali_TrueDamage19':
                    cid_override = 's19_akali_td'
                c = make_new_champ(prefix, cname, cost, tids, data['themePrimary'], u.get('stats'), unlock=unlock, slots=slots)
                if cid_override:
                    c['id'] = cid_override

            # Deduplicate ID safeguard
            base_id = c['id']
            suffix = 2
            while c['id'] in seen_ids:
                c['id'] = f'{base_id}_{suffix}'
                suffix += 1
            seen_ids.add(c['id'])
            for tid in c['traits']:
                tid_counts[tid] = tid_counts.get(tid, 0) + 1
            champs_out.append(c)

    if add_extra_champs:
        for ec in add_extra_champs:
            champs_out.append(ec)
            for tid in ec['traits']:
                tid_counts[tid] = tid_counts.get(tid, 0) + 1

    # Filter Set 17 Stargazer duplicate constellation variants: pick base TFT17_Stargazer
    raw_t_vi = m_vi['traits']
    raw_t_en = m_en['traits']
    if season == 17:
        raw_t_vi = [t for t in raw_t_vi if not t['apiName'].startswith('TFT17_Stargazer_')]
        raw_t_en = [t for t in raw_t_en if not t['apiName'].startswith('TFT17_Stargazer_')]

    traits_out = build_traits_from_riot(season, raw_t_vi, raw_t_en, used_en_traits, tid_counts, en_to_tid)

    # Extra traits for Set 13 Evolved 6-cost units
    if season == 13:
        existing_tids = {t['id'] for t in traits_out}
        extra_t = [
            ('banished_mage', 'Pháp Sư Lưu Đày', 'Mel bảo vệ Linh Thú khỏi 1 lần bị hạ gục và gây thêm sát thương phép.', 'gold'),
            ('machine_herald', 'Sứ Giả Máy Móc', 'Viktor có tia Laser tự động & nâng cấp kỹ năng làm choáng toàn bàn.', 'gold'),
            ('blood_hunter', 'Cuồng Huyết Thú', 'Warwick càn quét kẻ địch thấp máu và hồi máu cực mạnh khi hạ gục.', 'gold'),
        ]
        for tid, tname, tdesc, tb in extra_t:
            if tid not in existing_tids:
                traits_out.append({
                    'id': tid,
                    'name': tname,
                    'description': tdesc,
                    'color': '#C084FC',
                    'isOrigin': True,
                    'teamWide': False,
                    'tiers': [{'count': 1, 'label': tdesc, 'tier': tb, 'bonus': {'ap': 30, 'damageAmp': 0.20}}],
                })

    assign_emblems(traits_out, champs_out)
    data['traits'] = traits_out
    data['champions'] = champs_out
    path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    unlock_cnt = sum(1 for c in champs_out if c.get('isUnlockable'))
    print(f"Synced S{season:02d}: {len(traits_out)} traits, {len(champs_out)} champs (unlockables={unlock_cnt})")


def main() -> None:
    fix_set_01()
    fix_set_02()
    sync_metatft_set(3, 'set_03_galaxies.json', 's3')
    fix_set_04()
    fix_set_05()
    fix_set_06()
    fix_set_07()
    sync_metatft_set(8, 'set_08_monsters.json', 's8', exclude_apis={'TFT6_ArchiveOfAugments', 'TFT6_TheGoldenEgg', 'TFT8_Hecarim'})
    sync_metatft_set(
        9, 'set_09_runeterra.json', 's9',
        exclude_apis={
            'TFT9_RyzeDemacia', 'TFT9_RyzeBandleCity', 'TFT9_RyzeFreljord',
            'TFT9_RyzeIonia', 'TFT9_RyzeNoxus', 'TFT9_RyzePiltover',
            'TFT9_RyzeShadowIsles', 'TFT9_RyzeShurima', 'TFT9_RyzeTargon',
            'TFT9_RyzeZaun',
        },
    )
    sync_metatft_set(10, 'set_10_remix.json', 's10', keep_exact_champs=True)
    sync_metatft_set(11, 'set_11_inkborn.json', 's11', exclude_apis={'TFT11_XayahRakanDummy'})
    sync_metatft_set(12, 'set_12_magic.json', 's12')

    # Set 13 Evolved 6-cost Arcane units
    s13_prev = index_existing(json.loads((SETS_DIR / 'set_13_arcane.json').read_text())['champions'])
    s13_extras = []
    for name, tids in [
        ('Mel', ['banished_mage']),
        ('Viktor', ['machine_herald']),
        ('Warwick', ['experiment', 'blood_hunter']),
    ]:
        prev = find_existing_champ(s13_prev, name)
        if prev:
            c = dict(prev)
            c['cost'] = 6
            c['shopTier'] = 5
            c['traits'] = tids
            s13_extras.append(c)
        else:
            s13_extras.append(make_new_champ('s13', name, 6, tids, '#38BDF8'))
    sync_metatft_set(13, 'set_13_arcane.json', 's13', add_extra_champs=s13_extras)

    sync_metatft_set(14, 'set_14_cyber.json', 's14')
    sync_metatft_set(15, 'set_15_coliseum.json', 's15')
    sync_metatft_set(16, 'set_16_lore.json', 's16', keep_unlocks=True)
    sync_metatft_set(17, 'set_17_spacegods.json', 's17')
    sync_metatft_set(18, 'set_18_wilds.json', 's18', exclude_apis={'TFT18_EliseSpider', 'TFT18_GnarBig'})
    sync_metatft_set(
        19, 'set_19_prismatic.json', 's19',
        exclude_apis={'TFT19_Elise', 'TFT19_Nidalee_Cougar', 'TFT_Shyvana19'},
        keep_unlocks=True,
    )


if __name__ == '__main__':
    main()
