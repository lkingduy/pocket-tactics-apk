#!/usr/bin/env python3
"""Standardize and verify all 569 traits and 1,209 champion abilities across 19 TFT sets for v7.0.0."""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets' / 'sets'

TRAIT_MECHANICS_FILE = ROOT / 'lib' / 'engine' / 'trait_mechanics.dart'
ABILITY_PIPELINE_FILE = ROOT / 'lib' / 'engine' / 'ability_pipeline.dart'

# Assign mechanicKey ONLY to traits that currently have no mechanicKey.
KEYLESS_SPECIAL_MAP = {
    'ace': 'ace',
    'altruist': 'altruist',
    'apex_predator': 'apex_predator',
    'artist': 'artist',
    'ascendant': 'ascendant',
    'banished_mage': 'banished_mage',
    'best_friends': 'best_friends',
    'blood_hunter': 'blood_hunter',
    'boombot': 'boombot',
    'bulwark': 'bulwark',
    'caretaker': 'caretaker',
    'classical': 'classical',
    'corrupted': 'corrupted',
    'cruel': 'cruel',
    'dark_child': 'dark_child',
    'darkin': 'darkin',
    'dragonborn': 'dragonborn',
    'dynamo': 'dynamo',
    'emerald_aspect': 'emerald_aspect',
    'emo': 'emo',
    'empress': 'empress',
    'faerie': 'faerie',
    'flora_fatalis': 'flora_fatalis',
    'forecaster': 'forecaster',
    'frost': 'frost',
    'galaxy_hunter': 'galaxy_hunter',
    'ghostly': 'ghostly',
    'great': 'great',
    'harvester': 'harvester',
    'heavenly': 'heavenly',
    'high_roller': 'high_roller',
    'honeymancy': 'honeymancy',
    'hype_man': 'hype_man',
    'immortal': 'immortal',
    'incantor': 'incantor',
    'lasercorps': 'lasercorps',
    'lovers': 'lovers',
    'luchador': 'luchador',
    'mariachi': 'mariachi',
    'meeple': 'meeple',
    'mighty_mech': 'mighty_mech',
    'monster_trainer': 'monster_trainer',
    'parallel': 'parallel',
    'porcelain': 'porcelain',
    'portal': 'portal',
    'primordian': 'primordian',
    'prodigy': 'prodigy',
    'pyro': 'pyro',
    'redeemed': 'redeemed',
    'riftscourge': 'riftscourge',
    'rival': 'rival',
    'rock': 'rock',
    'rogue': 'rogue',
    'shepherd': 'shepherd',
    'solar': 'solar',
    'space_groove': 'space_groove',
    'spellslinger': 'spellslinger',
    'street_demon': 'street_demon',
    'supreme_cells': 'supreme_cells',
    'tango': 'tango',
    'technogenius': 'technogenius',
    'umbral': 'umbral',
    'visionary': 'visionary',
    'voyager': 'voyager',
    'wanderer': 'wanderer',
    'wildcard': 'wildcard',
    'world_ender': 'world_ender',
    'wraith': 'wraith',
}

# Map mechanicKey -> (atom, scope, trigger, exactCounts)
SPEC_BY_KEY = {
    # Summons
    's1_elementalist': ('summon_golem', 'team', 'combatStart', []),
    'innovator': ('summon_mecha', 'team', 'combatStart', []),
    'void_summon': ('summon_void', 'team', 'combatStart', []),
    'jade': ('summon_relic', 'team', 'combatStart', []),
    'summoner': ('summon_pet', 'team', 'combatStart', []),
    'technogenius': ('summon_turret', 'team', 'combatStart', []),
    'dark_child': ('summon_tibbers', 'team', 'combatStart', []),
    'emperor': ('summon_sand_soldiers', 'team', 'combatStart', []),
    'mighty_mech': ('summon_mecha', 'team', 'combatStart', []),
    'monster_trainer': ('summon_pet', 'team', 'combatStart', []),
    'best_friends': ('summon_pet', 'team', 'combatStart', []),
    'bulwark': ('summon_relic', 'team', 'combatStart', []),
    'shepherd': ('summon_relic', 'team', 'combatStart', []),
    'woodland': ('summon_clone', 'team', 'combatStart', []),
    'trainer': ('summon_dragon', 'team', 'combatStart', []),
    'storyweaver': ('summon_pet', 'team', 'combatStart', []),
    'cultist': ('summon_golem', 'team', 'combatStart', []),
    'abomination': ('summon_golem', 'team', 'combatStart', []),
    'country': ('summon_golem', 'team', 'combatStart', []),
    'eldritch': ('summon_golem', 'team', 'combatStart', []),
    'black_rose': ('summon_golem', 'team', 'combatStart', []),
    'riftbeast': ('summon_golem', 'team', 'combatStart', []),
    # Exact counts
    'ninja': ('stat_solo_empowered', 'trait', 'static', [1, 4]),
    'emissary': ('stat_solo_empowered', 'team', 'static', [1, 4]),
    'mentor': ('stat_solo_empowered', 'team', 'static', [1, 4]),
    'ace': ('execute_threshold', 'trait', 'onKill', [1, 4]),
    'rival': ('stat_solo_empowered', 'trait', 'static', [1]),
    'exile_lone': ('start_shield_team', 'trait', 'combatStart', []),
    # Start of combat
    's1_phantom': ('start_curse_enemy', 'team', 'combatStart', []),
    's1_hextech': ('start_emp_slow', 'team', 'combatStart', []),
    's1_guardian': ('start_shield_front_back', 'adjacent', 'combatStart', []),
    'enforcer': ('start_detain_enemy', 'team', 'combatStart', []),
    'adept': ('start_emp_slow', 'team', 'combatStart', []),
    'choreographer': ('start_shield_front_back', 'team', 'combatStart', []),
    'voyager': ('start_shield_front_back', 'team', 'combatStart', []),
    'socialite': ('start_spotlight_buff', 'spotlight', 'combatStart', []),
    'manager': ('start_spotlight_buff', 'spotlight', 'combatStart', []),
    'street_demon': ('start_spotlight_buff', 'spotlight', 'combatStart', []),
    'stargazer': ('start_spotlight_buff', 'spotlight', 'combatStart', []),
    's18_lunar': ('start_spotlight_buff', 'adjacent', 'combatStart', []),
    'gadgeteen': ('start_gadget_items', 'trait', 'combatStart', []),
    'zaun': ('start_gadget_items', 'trait', 'combatStart', []),
    'corrupted': ('start_corrupt_channel', 'trait', 'combatStart', []),
    'forecaster': ('start_weather_aura', 'adjacent', 'combatStart', []),
    'lovers': ('start_position_swap', 'trait', 'combatStart', []),
    'emerald_aspect': ('stat_pair_bond', 'trait', 'combatStart', []),
    'tango': ('stat_pair_bond', 'trait', 'combatStart', []),
    'rnb': ('stat_pair_bond', 'team', 'combatStart', []),
    'soulbound': ('stat_pair_bond', 'trait', 'onDeath', []),
    'keeper': ('start_shield_front_back', 'adjacent', 'combatStart', []),
    'scrap': ('start_shield_team', 'team', 'combatStart', []),
    'superfan': ('stat_scaling_items', 'strongest', 'combatStart', []),
    'demacia': ('start_gadget_items', 'strongest', 'combatStart', []),
    'verdant': ('start_shield_front_back', 'adjacent', 'combatStart', []),
    # Periodic
    'dynamo': ('periodic_mana_team', 'team', 'periodic', []),
    'ocean': ('periodic_mana_team', 'team', 'periodic', []),
    'chrono': ('periodic_as_team', 'team', 'periodic', []),
    'disco': ('periodic_as_team', 'adjacent', 'periodic', []),
    'ionia': ('periodic_ionia_spirit', 'trait', 'periodic', []),
    'portal': ('periodic_portal_summon', 'trait', 'periodic', []),
    'wraith': ('periodic_wraith_strike', 'trait', 'periodic', []),
    'edm': ('periodic_edm_sample', 'trait', 'periodic', []),
    'riftscourge': ('periodic_riftscourge', 'trait', 'periodic', []),
    'solar': ('periodic_solar_burn', 'trait', 'periodic', []),
    'stack_marksman': ('periodic_stat_ramp', 'trait', 'periodic', []),
    'stack_soul_fighter': ('periodic_stat_ramp', 'trait', 'periodic', []),
    'classical': ('periodic_stat_ramp', 'trait', 'periodic', []),
    'rebel': ('periodic_rebel_delay', 'trait', 'periodic', []),
    'space_groove': ('periodic_space_groove', 'trait', 'periodic', []),
    'elderwood': ('periodic_stat_ramp', 'trait', 'periodic', []),
    'mascot': ('periodic_stat_ramp', 'team', 'periodic', []),
    'tempest': ('periodic_wraith_strike', 'team', 'periodic', []),
    'freljord': ('periodic_wraith_strike', 'team', 'periodic', []),
    'shurima': ('periodic_stat_ramp', 'trait', 'periodic', []),
    'dragonlord': ('periodic_as_team', 'team', 'periodic', []),
    'ranger': ('periodic_as_team', 'trait', 'periodic', []),
    # On Attack
    'stack_gunner_ad': ('on_attack_stack_ad', 'trait', 'onAttack', []),
    'lasercorps': ('on_attack_laser_drone', 'trait', 'onAttack', []),
    'spellslinger': ('on_attack_orb_proc', 'trait', 'onAttack', []),
    'honeymancy': ('on_attack_bees', 'trait', 'onAttack', []),
    'boombot': ('on_attack_boombot', 'trait', 'onAttack', []),
    'ghostly': ('on_attack_ghostly', 'trait', 'onAttack', []),
    'primordian': ('on_attack_primordian', 'trait', 'onAttack', []),
    'parallel': ('on_attack_parallel', 'trait', 'onAttack', []),
    'faerie': ('on_attack_faerie_pix', 'trait', 'onAttack', []),
    'blademaster_extra': ('on_attack_extra_strike', 'trait', 'onAttack', []),
    'demon': ('on_attack_mana_burn', 'trait', 'onAttack', []),
    'poison': ('on_attack_mana_burn', 'trait', 'onAttack', []),
    'glacial': ('on_attack_freeze', 'trait', 'onAttack', []),
    'whispers': ('on_attack_stack_ad', 'trait', 'onAttack', []),
    'warrior': ('on_attack_extra_strike', 'trait', 'onAttack', []),
    'cannoneer': ('on_attack_orb_proc', 'trait', 'onAttack', []),
    'sharpshooter': ('on_attack_orb_proc', 'trait', 'onAttack', []),
    'gunslinger': ('on_attack_extra_strike', 'trait', 'onAttack', []),
    'wild_fury': ('on_attack_stack_ad', 'trait', 'onAttack', []),
    'duelist': ('on_attack_stack_ad', 'trait', 'onAttack', []),
    # On Cast
    'encore': ('on_cast_encore_bolt', 'trait', 'onCast', []),
    'incantor': ('on_cast_stack_ap', 'team', 'onCast', []),
    'stack_heart_ap': ('on_cast_stack_ap', 'team', 'onCast', []),
    'stack_dominator': ('on_cast_stack_ap', 'trait', 'onCast', []),
    'academy': ('on_cast_stack_ap', 'team', 'onCast', []),
    'porcelain': ('on_cast_as_dr', 'trait', 'onCast', []),
    'high_roller': ('on_cast_weapon_roulette', 'trait', 'onCast', []),
    'visionary': ('on_cast_visionary_mana', 'trait', 'onCast', []),
    'great': ('on_cast_great_evolve', 'trait', 'onCast', []),
    'dragonborn': ('on_cast_dragonborn_form', 'trait', 'onCast', []),
    'mariachi': ('on_cast_mariachi_form', 'trait', 'onCast', []),
    'spellthief': ('on_cast_spellthief', 'trait', 'onCast', []),
    'stack_redeemer_as': ('on_cast_shield_as', 'team', 'onCast', []),
    'altruist': ('on_cast_altruist_heal', 'team', 'onCast', []),
    'hype_man': ('on_cast_hype_shroom', 'adjacent', 'onCast', []),
    'mage': ('on_cast_double_cast', 'trait', 'onCast', []),
    'star_guardian': ('on_cast_mana_share', 'trait', 'onCast', []),
    'spirit': ('on_cast_mana_share', 'team', 'onCast', []),
    'coven': ('on_cast_mana_share', 'strongest', 'onCast', []),
    'protector': ('on_cast_as_dr', 'trait', 'onCast', []),
    'shapeshifter_transform': ('on_cast_dragonborn_form', 'trait', 'onCast', []),
    'starcaller': ('econ_tactician_save', 'trait', 'onCast', []),
    # Low HP & Execute & Kill
    'rogue': ('low_hp_rogue_dash', 'trait', 'onLowHp', []),
    'luchador': ('low_hp_luchador_cleanse', 'trait', 'onLowHp', []),
    'mosher': ('low_hp_mosher_berserk', 'trait', 'onLowHp', []),
    'rock': ('low_hp_rock_surge', 'trait', 'onLowHp', []),
    'chemtech': ('low_hp_threshold_buff', 'trait', 'onLowHp', []),
    'boss': ('low_hp_threshold_buff', 'trait', 'onLowHp', []),
    'dawnbringer': ('low_hp_threshold_buff', 'trait', 'onLowHp', []),
    'nightbringer': ('low_hp_threshold_buff', 'trait', 'onLowHp', []),
    'guardian_shield': ('low_hp_threshold_buff', 'trait', 'onLowHp', []),
    'steel_invuln': ('low_hp_threshold_buff', 'trait', 'onLowHp', []),
    'divine': ('low_hp_threshold_buff', 'trait', 'onLowHp', []),
    'predator': ('execute_threshold', 'trait', 'onKill', []),
    'umbral': ('execute_threshold', 'trait', 'onKill', []),
    'pyro': ('execute_threshold', 'team', 'onKill', []),
    'dark_star': ('execute_threshold', 'trait', 'onKill', []),
    'supreme_cells': ('execute_threshold', 'trait', 'onKill', []),
    'blood_hunter': ('execute_threshold', 'trait', 'onKill', []),
    'frost': ('on_kill_frost_statue', 'trait', 'onKill', []),
    'empress': ('on_kill_void_coral', 'trait', 'onKill', []),
    'harvester': ('on_kill_harvester_mana', 'trait', 'onKill', []),
    'immortal': ('on_kill_immortal_stack', 'trait', 'onKill', []),
    'flora_fatalis': ('on_kill_flora_harvest', 'trait', 'onKill', []),
    'pentakill': ('on_kill_immortal_stack', 'trait', 'onKill', []),
    'challenger': ('on_kill_immortal_stack', 'trait', 'onKill', []),
    'edgelord': ('on_kill_immortal_stack', 'trait', 'onKill', []),
    # On Death
    'redeemed': ('on_death_redeemed_transfer', 'trait', 'onDeath', []),
    'darkin': ('on_death_darkin_possess', 'adjacent', 'onDeath', []),
    'crowd_diver': ('on_death_crowd_diver_jump', 'trait', 'onDeath', []),
    'world_ender': ('on_death_world_ender_revive', 'trait', 'onDeath', []),
    'emo': ('on_death_emo_mana', 'trait', 'onDeath', []),
    'hellion': ('on_death_spawn_copy', 'trait', 'onDeath', []),
    'light': ('on_death_team_buff', 'trait', 'onDeath', []),
    'revenant': ('on_death_world_ender_revive', 'trait', 'onDeath', []),
    # Econ / Post-round
    'bard': ('econ_gold_round', 'team', 'postRound', []),
    'artist': ('econ_periodic_reward', 'team', 'postRound', []),
    'ascendant': ('econ_special_shop', 'team', 'postRound', []),
    'wildcard': ('econ_gold_round', 'trait', 'postRound', []),
    'tormented': ('econ_periodic_reward', 'trait', 'postRound', []),
    'banished_mage': ('econ_tactician_save', 'team', 'postRound', []),
    'cruel': ('econ_special_shop', 'trait', 'postRound', []),
    'caretaker': ('econ_gold_round', 'trait', 'postRound', []),
    'yordle_free_unit': ('econ_reroll_round', 'team', 'postRound', []),
    'punk': ('econ_reroll_round', 'trait', 'postRound', []),
    'quest_bounty_seeker': ('econ_quest_kill', 'trait', 'postRound', []),
    'grant_exotech': ('econ_item_grant', 'trait', 'postRound', []),
    'grant_inkshadow': ('econ_item_grant', 'trait', 'postRound', []),
    'grant_psionic': ('econ_item_grant', 'trait', 'postRound', []),
    'heartsteel': ('econ_cashout', 'team', 'postRound', []),
    'astral': ('econ_reroll_round', 'team', 'postRound', []),
    'nitro': ('econ_periodic_reward', 'team', 'postRound', []),
    'stack_chronokeeper': ('econ_periodic_reward', 'team', 'postRound', []),
    'yordle_4star': ('stat_scaling_level', 'trait', 'static', []),
    'wanderer': ('on_cast_spellthief', 'trait', 'onCast', []),
}

CUSTOM_HANDLER_BY_NAME = {
    'blitzcrank': 'blitzcrank_hook',
    'lee sin': 'leesin_kick',
    "k'sante": 'ksante_knockout',
    'mordekaiser': 'mordekaiser_realm',
    'azir': 'azir_soldiers',
    'zed': 'zed_clone',
    'veigar': 'veigar_perm_ap',
    "cho'gath": 'chogath_feast_hp',
    'heimerdinger': 'heimer_turret_upgrade',
    'sevika': 'sevika_roulette',
    'briar': 'briar_frenzy_leap',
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
    'mel': 'mel_shield_reflect',
}

SPECIAL_TRAIT_RX = re.compile(
    r'triệu hồi|vàng|kết liễu|ụ súng|đổi dạng|cổng|hũ|chuỗi thua|bóng|phân thân|'
    r'đồng minh|hy sinh|hồi sinh|mỗi \d+ giây|khi đánh|tung chiêu|hạ gục|'
    r'ô đặc biệt|sét|golem|rồng|tượng|nhảy|lướt|tích|cộng dồn|vĩnh viễn|đốt|'
    r'chảy máu|xuyên|tăng dần|mất máu|thấp máu|bản sao|robot|mecha|chiến giáp|'
    r'kho báu|trang bị|ấn|linh thú',
    re.I,
)

# True displacement verbs (avoid false positives like "ném quả cầu" / "ném lá bài")
PULL_RX = re.compile(r'kéo\s+(?:kẻ địch|mục tiêu|1 kẻ địch|đối thủ|tất cả|chúng)', re.I)
PUSH_RX = re.compile(r'(?:đẩy lùi|hất văng|đá văng|quật ngã|hất ngược|đập bay)', re.I)
THROW_RX = re.compile(r'ném\s+(?:kẻ địch|mục tiêu|đối thủ)', re.I)
MANA_DRAIN_RX = re.compile(r'(?:đánh cắp|hút|giảm|đốt|tước)\s+.*?(?:năng lượng|mana)', re.I)
MANA_GRANT_RX = re.compile(r'(?:hồi|nhận|tăng|ban|cấp)\s+(?:\d+\s*)?(?:năng lượng|mana)', re.I)
MANA_REFUND_RX = re.compile(r'hoàn\s+(?:lại\s*)?(?:\d+%\s*)?(?:năng lượng|mana)', re.I)
SELF_HEAL_RX = re.compile(r'(?:hồi\s+(?:lại\s*)?máu|hút máu|hồi phục\s+máu|tự hồi)', re.I)
ALLY_HEAL_RX = re.compile(r'hồi\s+(?:máu|phục)\s+(?:cho\s+)?đồng minh', re.I)
PERM_STACK_RX = re.compile(r'(?:vĩnh viễn|cộng dồn.*?mỗi\s+lần\s+hạ\s+gục|tích lũy.*?vĩnh viễn)', re.I)
TRANSFORM_RX = re.compile(r'(?:biến hình|hóa hình|hóa dạng)', re.I)
UNTARGETABLE_RX = re.compile(r'(?:không thể bị chỉ định|không thể chỉ định|tàng hình|độn thổ)', re.I)
CLONE_RX = re.compile(r'(?:phân thân|tạo\s+(?:ra\s+)?(?:1|một)\s+bản sao)', re.I)
REVIVE_RX = re.compile(r'hồi sinh', re.I)
SUMMON_RX = re.compile(r'(?:triệu hồi|ụ súng|lính cát|golem|tibbers|nhện con|bóng ma)', re.I)
EXECUTE_RX = re.compile(r'(?:kết liễu|hạ gục ngay|dưới\s+\d+%\s*máu)', re.I)
SHIELD_RX = re.compile(r'(?:lá chắn|tạo khiên|nhận khiên)', re.I)
BURNW_RX = re.compile(r'(?:thiêu đốt|vết thương sâu|giảm hồi máu)', re.I)
RESIST_RX = re.compile(r'(?:giảm giáp|phá giáp|cào xé|giảm kháng phép|phá kháng)', re.I)
TRIPLE_NUM_RX = re.compile(r'(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)')


def load_registered_dart_sets():
    tm = TRAIT_MECHANICS_FILE.read_text(encoding='utf-8')
    ap = ABILITY_PIPELINE_FILE.read_text(encoding='utf-8')
    atoms_block = re.search(r'registeredAtoms\s*=\s*\{([^}]+)\}', tm, re.S).group(1)
    keys_block = re.search(r'registeredMechanicKeys\s*=\s*\{([^}]+)\}', tm, re.S).group(1)
    custom_block = re.search(r'registeredCustomHandlers\s*=\s*\{([^}]+)\}', ap, re.S).group(1)
    atoms = set(re.findall(r"'([^']+)'", atoms_block))
    keys = set(re.findall(r"'([^']+)'", keys_block))
    customs = set(re.findall(r"'([^']+)'", custom_block))
    return atoms, keys, customs


def default_spec_for_trait(t: dict) -> dict:
    mk = t.get('mechanicKey') or ''
    tid = t['id']
    if mk in SPEC_BY_KEY:
        atom, scope, trigger, exact = SPEC_BY_KEY[mk]
    elif mk.startswith('econ_'):
        atom, scope, trigger, exact = ('econ_cashout', 'team', 'postRound', [])
    elif mk.startswith('periodic_'):
        atom, scope, trigger, exact = ('econ_periodic_reward', 'team', 'postRound', [])
    elif mk.startswith('reward_'):
        atom, scope, trigger, exact = ('econ_gold_round', 'team', 'postRound', [])
    elif mk.startswith('grant_'):
        atom, scope, trigger, exact = ('econ_item_grant', 'trait', 'postRound', [])
    elif mk.startswith('quest_'):
        atom, scope, trigger, exact = ('econ_quest_kill', 'trait', 'postRound', [])
    elif mk.startswith('stack_'):
        atom, scope, trigger, exact = ('stat_scaling_hp', 'trait', 'static', [])
    elif t.get('teamWide'):
        atom, scope, trigger, exact = ('stat_team', 'team', 'static', [])
    else:
        atom, scope, trigger, exact = ('stat_bonus', 'trait', 'static', [])

    if tid == 'ace':
        exact = [1, 4]
    elif tid == 'rival':
        exact = [1]
    elif tid in ('ninja', 'emissary', 'mentor'):
        exact = [1, 4]

    spec = {'atom': atom}
    if scope != 'trait':
        spec['scope'] = scope
    if trigger != 'static':
        spec['trigger'] = trigger
    if exact:
        spec['exactCounts'] = exact
    return spec


def detect_targeting(desc: str, ab_type: str):
    dl = desc.lower()
    if 'kẻ địch xa nhất' in dl or 'mục tiêu xa nhất' in dl:
        return 'farthest'
    if 'kẻ địch thấp máu nhất' in dl or 'thấp máu nhất' in dl:
        return 'lowestHp' if 'đồng minh' not in dl.split('thấp máu')[0][-18:] else 'lowestHpAlly'
    if 'nhiều máu nhất' in dl or 'máu cao nhất' in dl:
        return 'highestHp'
    if 'đông kẻ địch nhất' in dl or 'nhiều kẻ địch nhất' in dl or 'cụm' in dl:
        return 'densestCluster'
    if 'đồng minh' in dl and ab_type == 'healTeam':
        return 'lowestHpAlly'
    if ab_type == 'shieldBuff' and 'kẻ địch' not in dl[:40]:
        return 'self'
    return None


def extract_star_scaling(desc: str, power: float):
    """Extract plausible [1★, 2★, 3★] scaling values matching the ability's primary power."""
    if power <= 0:
        return None
    best = None
    best_dist = float('inf')
    for m in TRIPLE_NUM_RX.finditer(desc):
        vals = [float(m.group(1)), float(m.group(2)), float(m.group(3))]
        # Ignore durations/small counts (e.g. 1/2/3s or 2/3/4 targets) when power is damage-scale.
        if power >= 60 and vals[0] < 20:
            continue
        if vals[2] < vals[0]:
            continue
        dist = abs(vals[0] - power) / max(1.0, power)
        if dist < 0.85 and dist < best_dist:
            best_dist = dist
            best = [round(v, 1) for v in vals]
    return best


def derive_effects(champ: dict, ab: dict) -> list:
    desc = ab.get('description', '')
    ab_type = ab.get('type', '')
    effects = []

    if PULL_RX.search(desc):
        effects.append({
            'type': 'pull',
            'duration': 1.2,
            'targetMode': 'farthest' if 'xa nhất' in desc.lower() else 'current',
        })
    if PUSH_RX.search(desc) or THROW_RX.search(desc):
        effects.append({'type': 'push', 'radius': 1, 'duration': 0.8})
    if MANA_DRAIN_RX.search(desc):
        effects.append({'type': 'manaDrain', 'value': 20, 'ratio': 0.5})
    elif MANA_REFUND_RX.search(desc):
        effects.append({'type': 'manaRefundOnKill', 'ratio': 0.45})
    elif MANA_GRANT_RX.search(desc):
        is_ally = 'đồng minh' in desc.lower()
        effects.append({
            'type': 'manaGrant',
            'value': 15,
            'targetMode': 'ally' if is_ally else 'self',
            'count': 2 if is_ally else 1,
        })
    if ALLY_HEAL_RX.search(desc) and ab_type != 'healTeam':
        effects.append({'type': 'allyHeal', 'count': 2})
    elif SELF_HEAL_RX.search(desc) and ab_type != 'healTeam':
        effects.append({'type': 'selfHeal', 'ratio': 0.14})
    if PERM_STACK_RX.search(desc):
        m = re.search(r'vĩnh viễn', desc, re.I)
        win = desc[max(0, m.start() - 35): m.end() + 55].lower() if m else desc.lower()
        if 'phép thuật' in win or 'smpt' in win:
            stat = 'ap'
        elif 'công kích' in win or 'smck' in win or 'tốc độ đánh' in win:
            stat = 'ad'
        elif 'máu' in win:
            stat = 'hp'
        else:
            stat = 'ap' if ab.get('isMagic', True) else 'ad'
        val = 30 if stat == 'hp' else 3
        effects.append({'type': 'permanentStack', 'statKey': stat, 'value': val})
    if TRANSFORM_RX.search(desc):
        effects.append({'type': 'transform'})
    if UNTARGETABLE_RX.search(desc):
        effects.append({'type': 'untargetable', 'duration': 0.9})
    if CLONE_RX.search(desc):
        effects.append({'type': 'clone', 'ratio': 0.65})
    if REVIVE_RX.search(desc):
        effects.append({'type': 'revive'})
    if (
        ab_type != 'summonUnit'
        and (
            ab.get('summonId')
            or re.search(
                r'triệu hồi\s+(?:[0-9/]+\s+|một\s+|các\s+|những\s+|bầy\s+|đàn\s+|con\s+)*(?:nhện|sói|gấu|bọ|lính|quái|phân thân|xác sống|khủng long|cóc|golem|rồng con|bù nhìn|búp bê|robot con)',
                desc.lower(),
            )
        )
    ):
        effects.append({'type': 'summon', 'summonKey': ab.get('summonId') or 'minion_melee'})
    if EXECUTE_RX.search(desc) and ab_type != 'executeStrike':
        effects.append({'type': 'execute', 'ratio': 0.15})
    if SHIELD_RX.search(desc) and ab_type != 'shieldBuff' and (ab.get('shieldPower') or 0) <= 0:
        effects.append({'type': 'shield', 'ratio': 0.18})
    if BURNW_RX.search(desc) and not ab.get('wound'):
        effects.append({'type': 'burnWound'})
    if RESIST_RX.search(desc) and not (ab.get('sunder') or ab.get('shred')):
        effects.append({'type': 'debuffResists'})

    return effects


def standardize_all(verify_only: bool = False):
    atoms, reg_keys, reg_customs = load_registered_dart_sets()
    files = sorted(SETS_DIR.glob('set_*.json'))
    assert len(files) == 19, f'Expected 19 set files, found {len(files)}'

    total_traits = 0
    total_champs = 0
    traits_patched = 0
    champs_patched = 0
    errors = []

    for f in files:
        data = json.loads(f.read_text(encoding='utf-8'))
        sid = data['id']
        changed = False

        # --- Traits ---
        for t in data['traits']:
            total_traits += 1
            tid = t['id']
            if not verify_only:
                if not t.get('mechanicKey') and tid in KEYLESS_SPECIAL_MAP:
                    t['mechanicKey'] = KEYLESS_SPECIAL_MAP[tid]
                    changed = True
                new_spec = default_spec_for_trait(t)
                if t.get('mechanicSpec') != new_spec:
                    t['mechanicSpec'] = new_spec
                    traits_patched += 1
                    changed = True

            # Verify
            mk = t.get('mechanicKey')
            if mk and mk not in reg_keys:
                errors.append(f'TRAIT ORPHAN mechanicKey: {sid}:{tid} -> {mk}')
            spec = t.get('mechanicSpec')
            if not spec:
                errors.append(f'TRAIT MISSING mechanicSpec: {sid}:{tid}')
            elif spec.get('atom') not in atoms:
                errors.append(f'TRAIT UNKNOWN ATOM: {sid}:{tid} -> {spec.get("atom")}')
            if SPECIAL_TRAIT_RX.search(t.get('description', '')) and not spec:
                errors.append(f'SPECIAL TRAIT NO SPEC: {sid}:{tid}')

        # --- Champions ---
        for c in data['champions']:
            total_champs += 1
            cid = c['id']
            ab = c['ability']
            desc = ab.get('description', '')
            base_name = re.sub(r'\s*\(.*?\)', '', c['name']).strip().lower()

            if not verify_only:
                targ = detect_targeting(desc, ab.get('type', ''))
                if targ and ab.get('targeting') != targ:
                    ab['targeting'] = targ
                    changed = True
                scaling = extract_star_scaling(desc, float(ab.get('power') or 0))
                if scaling and ab.get('starScaling') != scaling:
                    ab['starScaling'] = scaling
                    changed = True
                effs = derive_effects(c, ab)
                if effs:
                    if ab.get('effects') != effs:
                        ab['effects'] = effs
                        champs_patched += 1
                        changed = True
                elif 'effects' in ab:
                    del ab['effects']
                    changed = True
                ch_key = CUSTOM_HANDLER_BY_NAME.get(base_name)
                if ch_key and ab.get('customHandlerKey') != ch_key:
                    ab['customHandlerKey'] = ch_key
                    changed = True

            # Verify
            ck = ab.get('customHandlerKey')
            if ck and ck not in reg_customs:
                errors.append(f'CHAMP UNKNOWN customHandlerKey: {sid}:{cid} -> {ck}')
            eff_types = {e['type'] for e in ab.get('effects', [])}
            if PULL_RX.search(desc) and 'pull' not in eff_types:
                errors.append(f'CHAMP MISSING PULL: {sid}:{cid} ({c["name"]})')
            if MANA_DRAIN_RX.search(desc) and 'manaDrain' not in eff_types:
                errors.append(f'CHAMP MISSING MANA_DRAIN: {sid}:{cid} ({c["name"]})')
            if PERM_STACK_RX.search(desc) and 'permanentStack' not in eff_types:
                errors.append(f'CHAMP MISSING PERM_STACK: {sid}:{cid} ({c["name"]})')
            if REVIVE_RX.search(desc) and 'revive' not in eff_types:
                errors.append(f'CHAMP MISSING REVIVE: {sid}:{cid} ({c["name"]})')
            if CLONE_RX.search(desc) and 'clone' not in eff_types:
                errors.append(f'CHAMP MISSING CLONE: {sid}:{cid} ({c["name"]})')
            if TRANSFORM_RX.search(desc) and 'transform' not in eff_types:
                errors.append(f'CHAMP MISSING TRANSFORM: {sid}:{cid} ({c["name"]})')

        if changed and not verify_only:
            f.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')

    print(f'Sets checked: {len(files)} | Traits: {total_traits} (patched {traits_patched}) | Champions: {total_champs} (effects enriched {champs_patched})')
    if errors:
        print(f'ERRORS ({len(errors)}):')
        for e in errors[:40]:
            print(' ', e)
        sys.exit(1)
    print('VERIFY PASSED: 0 orphan mechanicKeys, 0 unregistered atoms, 0 missing champion effects!')


if __name__ == '__main__':
    standardize_all(verify_only='--verify' in sys.argv)
