import 'dart:math';
import 'package:flutter/painting.dart';
import '../data/items_data.dart';
import '../models/combat_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import 'hex_grid.dart';
import 'synergy_calculator.dart';

/// Live tracking snapshot displayed in TraitRail, TraitDetailDialog, and TopHud
/// for any stacking, economy, cashout, or reward trait across all 19 sets.
class TraitTrackerInfo {
  final String badgeText;
  final String title;
  final int currentValue;
  final int? targetValue;
  final String statusDetail;
  final String? lastReward;
  final Color accentColor;

  const TraitTrackerInfo({
    required this.badgeText,
    required this.title,
    required this.currentValue,
    this.targetValue,
    required this.statusDetail,
    this.lastReward,
    required this.accentColor,
  });
}

/// Centralized, season-aware handler for trait mechanics across all 19 TFT sets.
/// Splits same-name traits across seasons (e.g. S1 Phantom vs S6 Enforcer,
/// S1 Elementalist Golem vs S6 Innovator, S1 Yordle Dodge vs S6 Yordle Free Reroll
/// vs S9 Yordle 4-Star, S1 Void True Damage vs S9/S16 Void Summon).
class TraitMechanics {
  /// Core TFT mechanic atoms executed across the 6 lifecycle phases.
  static const Set<String> registeredAtoms = {
    'stat_bonus',
    'stat_team',
    'stat_front_back',
    'stat_spotlight',
    'stat_scaling_hp',
    'stat_scaling_gold',
    'stat_scaling_level',
    'stat_scaling_traits',
    'stat_scaling_items',
    'stat_resist_pair',
    'stat_crit_spell',
    'stat_dodge',
    'stat_damage_cap',
    'stat_mana_discount',
    'stat_heal_shield_amp',
    'stat_pair_bond',
    'stat_solo_empowered',
    'start_shield_team',
    'start_shield_front_back',
    'start_spotlight_buff',
    'start_curse_enemy',
    'start_emp_slow',
    'start_detain_enemy',
    'start_gadget_items',
    'start_corrupt_channel',
    'start_weather_aura',
    'start_position_swap',
    'summon_golem',
    'summon_turret',
    'summon_tibbers',
    'summon_sand_soldiers',
    'summon_mecha',
    'summon_pet',
    'summon_relic',
    'summon_void',
    'summon_clone',
    'summon_dragon',
    'periodic_mana_team',
    'periodic_as_team',
    'periodic_ionia_spirit',
    'periodic_portal_summon',
    'periodic_wraith_strike',
    'periodic_edm_sample',
    'periodic_riftscourge',
    'periodic_solar_burn',
    'periodic_stat_ramp',
    'periodic_rebel_delay',
    'periodic_space_groove',
    'on_attack_stack_ad',
    'on_attack_laser_drone',
    'on_attack_orb_proc',
    'on_attack_bees',
    'on_attack_boombot',
    'on_attack_ghostly',
    'on_attack_primordian',
    'on_attack_parallel',
    'on_attack_faerie_pix',
    'on_attack_extra_strike',
    'on_attack_mana_burn',
    'on_attack_freeze',
    'on_cast_encore_bolt',
    'on_cast_stack_ap',
    'on_cast_as_dr',
    'on_cast_weapon_roulette',
    'on_cast_visionary_mana',
    'on_cast_great_evolve',
    'on_cast_dragonborn_form',
    'on_cast_mariachi_form',
    'on_cast_spellthief',
    'on_cast_shield_as',
    'on_cast_altruist_heal',
    'on_cast_hype_shroom',
    'on_cast_double_cast',
    'on_cast_mana_share',
    'low_hp_rogue_dash',
    'low_hp_luchador_cleanse',
    'low_hp_mosher_berserk',
    'low_hp_rock_surge',
    'low_hp_threshold_buff',
    'execute_threshold',
    'on_kill_frost_statue',
    'on_kill_void_coral',
    'on_kill_harvester_mana',
    'on_kill_immortal_stack',
    'on_kill_flora_harvest',
    'on_death_redeemed_transfer',
    'on_death_darkin_possess',
    'on_death_crowd_diver_jump',
    'on_death_world_ender_revive',
    'on_death_emo_mana',
    'on_death_bees_transfer',
    'on_death_spawn_copy',
    'on_death_team_buff',
    'econ_cashout',
    'econ_gold_round',
    'econ_reroll_round',
    'econ_periodic_reward',
    'econ_item_grant',
    'econ_quest_kill',
    'econ_tactician_save',
    'econ_special_shop',
  };

  /// All registered trait `mechanicKey` identifiers across the 19 TFT sets.
  static const Set<String> registeredMechanicKeys = {
    // All 232 existing keys
    'abomination', 'academy', 'adept', 'admin', 'alchemist', 'arcanist',
    'assassin', 'astral', 'astro', 'bard', 'bastion', 'beach_pop', 'black_rose',
    'blademaster_extra', 'bodyguard', 'boss', 'boy_band', 'brawler', 'bruiser',
    'cannoneer', 'cavalier', 'challenger', 'chemtech', 'choreographer', 'chrono',
    'clockwork', 'cloud_dodge', 'collab', 'colossus', 'composer', 'country',
    'coven', 'crowd_diver', 'crystal_cap', 'cuddly', 'cultist', 'cybernetic',
    'dark_star', 'dawnbringer', 'dazzler', 'defender', 'demacia', 'demolitionist',
    'demon', 'desert', 'disco', 'divine', 'dragonlord', 'dragonmancer', 'duelist',
    'dusk', 'econ_anima_s17', 'econ_bilgewater', 'econ_chem_baron',
    'econ_conqueror', 'econ_crystal_gambit', 'econ_cypher', 'econ_draconic',
    'econ_fortune', 'econ_golden_ox', 'econ_mercenary', 'econ_piltover',
    'econ_pirate', 'econ_shimmerscale', 'econ_space_pirate', 'econ_sugarcraft',
    'econ_underground', 'edgelord', 'edm', 'elderwood', 'eldritch', 'electric',
    'emissary', 'emo_s19', 'emperor', 'enchanter', 'encore', 'enforcer',
    'enlightened', 'executioner', 'exile_lone', 'faerie', 'family', 'form_swapper',
    'freljord', 'frontman', 'gadgeteen', 'glacial', 'glutton', 'grant_exotech',
    'grant_inkshadow', 'grant_psionic', 'guardian_shield', 'guild', 'gunslinger',
    'heartsteel', 'hellion', 'hitmaker', 'hyperpop', 'illbeats', 'inferno',
    'innovator', 'ionia', 'ionic_spark', 'jade', 'jazz', 'juggernaut', 'kda',
    'keeper', 'knight', 'legend', 'light', 'lunar', 'mage', 'manager', 'mascot',
    'mecha_prime', 'mentor', 'mirage', 'moonlight', 'mosher', 'mountain', 'mutant',
    'mystic', 'nightbringer', 'ninja', 'nitro', 'noxus', 'ocean',
    'one_monster_band', 'ox_force', 'pentakill', 'periodic_blacksmith',
    'periodic_commander', 'periodic_god_net', 'periodic_junker_king',
    'periodic_oracle', 'periodic_record_mogul', 'poison', 'predator', 'preserver',
    'protector', 'punk', 'quest_bounty_seeker', 'ranger', 'rebel', 'renegade',
    'revenant', 'reward_bat_queen', 'reward_caretaker', 'reward_divine_duelist',
    'reward_freestyle', 'reward_indie', 'reward_soul_killer', 'reward_the_champ',
    'riftbeast', 'rnb', 'robot_fullmana', 's12_dragon', 's18_lunar', 's1_dragon',
    's1_elementalist', 's1_guardian', 's1_hextech', 's1_imperial', 's1_noble',
    's1_phantom', 's7_dragon', 'sage', 'scalescorn', 'scrap', 'shadow',
    'shadow_isles', 'shapeshifter_transform', 'sharpshooter', 'shurima', 'sister',
    'skirmisher', 'slayer', 'sniper', 'socialite', 'soulbound', 'spellthief',
    'spirit', 'stack_8bit', 'stack_anima_fame', 'stack_blossom',
    'stack_chronokeeper', 'stack_dominator', 'stack_dryad', 'stack_factory_new',
    'stack_forgotten', 'stack_glutton', 'stack_gu_feng', 'stack_gunner_ad',
    'stack_heart_ap', 'stack_marksman', 'stack_old_growth', 'stack_ravenous',
    'stack_redeemer_as', 'stack_soul_fighter', 'stack_star_forger',
    'stack_the_crew', 'star_guardian', 'starcaller', 'stargazer', 'steel_invuln',
    'storyweaver', 'strategist', 'summoner', 'superfan', 'syndicate', 'targon',
    'tempest', 'thorn_reflect', 'threat', 'tormented', 'trainer', 'true_damage',
    'vanguard', 'verdant', 'void_summon', 'void_truedmg', 'warlord', 'warrior',
    'whispers', 'wild_fury', 'woodland', 'yordle_4star', 'yordle_dodge',
    'yordle_free_unit', 'zaun',
    // Newly registered keys for the 71+ special traits previously without mechanicKey
    'ace', 'altruist', 'apex_predator', 'artist', 'ascendant', 'banished_mage',
    'best_friends', 'blood_hunter', 'boombot', 'bulwark', 'caretaker', 'classical',
    'corrupted', 'cruel', 'dark_child', 'darkin', 'dragonborn', 'dynamo',
    'emerald_aspect', 'emo', 'empress', 'flora_fatalis', 'forecaster', 'frost',
    'galaxy_hunter', 'ghostly', 'great', 'harvester', 'heavenly', 'high_roller',
    'honeymancy', 'hype_man', 'immortal', 'incantor', 'lasercorps', 'lovers',
    'luchador', 'mariachi', 'meeple', 'mighty_mech', 'monster_trainer', 'parallel',
    'porcelain', 'portal', 'primordian', 'prodigy', 'pyro', 'redeemed',
    'riftscourge', 'rival', 'rock', 'rogue', 'shepherd', 'solar', 'space_groove',
    'spellslinger', 'street_demon', 'supreme_cells', 'tango', 'technogenius',
    'umbral', 'visionary', 'voyager', 'wanderer', 'wildcard', 'world_ender',
    'wraith',
    // v7.2.0 newly implemented keys
    'dragonslayer', 'renewer', 'starship', 'prankster', 'sureshot',
    'mixmaster', 'machine_herald', 'heroic', 's17_dark_star', 'synthwave',
    // v7.3.0 Wave 1 (Sets 1–4) newly implemented keys
    'avatar', 'battlecast', 'mana_reaver', 'paragon', 'mercenary_s3',
    // v7.3.0 Waves 2–5 (Sets 5–19) newly implemented keys (total 569/569 traits covered)
    's5_eternal', 'god_king', 'ironclad_s5', 'legionnaire',
    'arsenal', 'civilian', 'quickdraw', 'supers',
    'multicaster', 'big_shot', 'breakout', 'maestro',
    'behemoth', 'fated', 'mythic', 'spirit_walker', 'warden',
    'arcana', 'druid', 'witchcraft',
    'experiment', 'pit_fighter', 'watcher',
    'amp_s14', 'anima_squad_s14', 'cyberboss', 'divinicorp', 'overlord', 'techie', 'virus',
    'heavyweight', 'rogue_captain', 'rosemother', 'stance_master',
    'assimilator', 'chainbreaker', 'disruptor', 's16_eternal', 'hexmech', 'huntress', 'ixtal', 'rune_mage',
    'arbiter', 'gun_goddess', 'dark_lady', 'doomer', 'eradicator', 'marauder', 'nova', 'party_animal', 'redeemer', 'replicator',
    'adaptor', 'attuned', 'caustic', 'greenfather', 'monolith', 'primal', 'thornmaiden',
    'beat_master', 'goth', 'melodic_heart', 'producer', 'windblessed',
    // v7.7.0 .5 mid-set upgrade keys (Sets 4.5–9.5)
    'fabled', 'dragonsoul', 'syphoner', 'daredevil',
    'sentinel_s5', 'inanimate', 'victorious',
    's6_hextech', 'debonair', 'striker', 'mastermind',
    'econ_lagoon', 'darkflight', 'monolith_s7', 'prodigy_s7',
    'infiniteam', 'riftwalker',
    'bilgewater_s9', 'vanquisher', 'reaver_king',
  };

  /// Maps each [TraitDefinition.mechanicKey] in [set] to all trait IDs that use it.
  /// Prevents renamed traits across seasons (e.g. quickstriker/rapidfire/hunter/berserker/trickshot)
  /// from silently missing their engine mechanics.
  static Map<String, Set<String>> buildMechanicTraitMap(SetDefinition set) {
    final map = <String, Set<String>>{};
    for (final t in set.traits) {
      final mk = t.mechanicKey;
      if (mk == null || mk.isEmpty) continue;
      map.putIfAbsent(mk, () => <String>{}).add(t.id);
    }
    return map;
  }

  /// Returns true if [u] possesses any trait ID bound to [mechKey] in the active set.
  static bool unitHasMechanic(
    CombatUnit u,
    String mechKey,
    Map<String, Set<String>> mechTraitIds,
  ) {
    final ids = mechTraitIds[mechKey];
    if (ids != null && ids.isNotEmpty) {
      for (final tid in u.traits) {
        if (ids.contains(tid)) return true;
      }
      return false;
    }
    return u.traits.contains(mechKey);
  }

  /// Executes data-driven [TraitMechanicSpec] static bonuses when `tierParams` are defined.
  /// Returns the set of `mechanicKey`s handled directly by spec so legacy fallbacks skip them.
  static Set<String> _applySpecSpawnStats(
    CombatUnit u,
    List<ActiveTraitMechanic> activeSpecs,
  ) {
    final handled = <String>{};
    final isFront = u.team == 0 ? u.row <= 5 : u.row >= 2;
    for (final active in activeSpecs) {
      final spec = active.spec;
      if (spec.tierParams.isEmpty || spec.trigger != 'static') continue;
      final mk = active.trait.mechanicKey;
      final matchesTrait = u.traits.contains(active.trait.id);
      final inScope = switch (spec.scope) {
        'team' => true,
        'frontline' => isFront && matchesTrait,
        'backline' => !isFront && matchesTrait,
        'spotlight' => u.onSpotlight,
        _ => matchesTrait,
      };
      if (mk != null && mk.isNotEmpty) handled.add(mk);
      if (!inScope) continue;
      final p = spec.paramsForTier(active.tierIndex);
      if (p.isEmpty) continue;
      final hpAdd = (p['hp'] ?? 0) + u.maxHp * (p['hpPct'] ?? 0);
      if (hpAdd != 0) {
        u.maxHp = max(100.0, u.maxHp + hpAdd);
        u.hp = u.maxHp;
        u.displayHp = u.maxHp;
      }
      u.ad += p['ad'] ?? 0;
      u.ap += p['ap'] ?? 0;
      final asAdd = p['attackSpeed'] ?? 0;
      if (asAdd != 0) {
        u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + asAdd)).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
      }
      u.armor += p['armor'] ?? 0;
      u.mr += p['mr'] ?? 0;
      final sh = (p['shield'] ?? 0) + u.maxHp * (p['shieldMaxHpPct'] ?? 0);
      if (sh > 0) u.shield += sh * u.healingShieldMult;
      if (p.containsKey('lifesteal')) {
        u.lifesteal = (u.lifesteal + p['lifesteal']!).clamp(0.0, 0.85);
      }
      if (p.containsKey('critChance')) {
        u.critChance = (u.critChance + p['critChance']!).clamp(0.0, 1.0);
      }
      u.critDamage += p['critDamage'] ?? 0;
      u.manaPerSec += p['manaPerSec'] ?? 0;
      u.damageAmp += p['damageAmp'] ?? 0;
      if (p.containsKey('damageReduction')) {
        u.damageReduction =
            (u.damageReduction + p['damageReduction']!).clamp(0.0, 0.72);
      }
      if (p.containsKey('dodgeChance')) {
        u.dodgeChance = max(u.dodgeChance, p['dodgeChance']!);
      }
      if (p.containsKey('flatDamageBlock')) {
        u.flatDamageBlock = max(u.flatDamageBlock, p['flatDamageBlock']!);
      }
      if (p.containsKey('maxHitDamageCap')) {
        u.maxHitDamageCap = p['maxHitDamageCap']!;
      }
      if (p.containsKey('trueDamageRatio')) {
        u.trueDamageRatio = max(u.trueDamageRatio, p['trueDamageRatio']!);
      }
      if (p.containsKey('sniperBonusPerHex')) {
        u.sniperBonusPerHex = max(u.sniperBonusPerHex, p['sniperBonusPerHex']!);
      }
      if (p.containsKey('extraStrikeChance')) {
        u.extraStrikeChance = max(u.extraStrikeChance, p['extraStrikeChance']!);
      }
      if (p.containsKey('duelistAsPerStack')) {
        u.duelistAsPerStack = p['duelistAsPerStack']!;
      }
      if (p.containsKey('rangerAsBonus')) {
        u.rangerAsBonus = p['rangerAsBonus']!;
      }
      if (p.containsKey('executeThreshold')) {
        u.executeThreshold = max(u.executeThreshold, p['executeThreshold']!);
      }
      if (p.containsKey('healingShieldMult')) {
        u.healingShieldMult = max(u.healingShieldMult, p['healingShieldMult']!);
      }
      if (p.containsKey('maxManaMult')) {
        u.maxMana = max(20.0, u.maxMana * p['maxManaMult']!);
      }
      if (p.containsKey('maxManaFlat')) {
        u.maxMana = max(20.0, u.maxMana + p['maxManaFlat']!);
      }
      if (p.containsKey('ccImmuneSec')) {
        u.ccImmuneTimer = max(u.ccImmuneTimer, p['ccImmuneSec']!);
      }
      if ((p['spellCrit'] ?? 0) > 0) u.hasSpellCrit = true;
      if ((p['fullMana'] ?? 0) > 0) u.mana = u.maxMana;
    }
    return handled;
  }

  /// Applies per-unit spawn stats driven by active team mechanics and permanent trait stacks.
  static void applySpawnStats(
    CombatUnit u,
    Map<String, int> teamMechs, {
    required bool isTeamWideWild4,
    Map<String, Set<String>> mechTraitIds = const {},
    List<ActiveTraitMechanic> activeSpecs = const [],
    Map<String, StatBonus> jsonBonusByMech = const {},
    int activeTraitCount = 0,
    bool hasTeamDragon = false,
    bool isSet19Kda = false,
    Map<String, int> traitStacks = const {},
    int warlordWins = 0,
    int playerHp = 100,
    int playerLevel = 1,
    int totalGoldSpent = 0,
    int crewDeployedCount = 0,
    String? activePortalId,
  }) {
    final specHandled = _applySpecSpawnStats(u, activeSpecs);
    bool hasMech(String mk) => unitHasMechanic(u, mk, mechTraitIds);
    int mech(String key) => specHandled.contains(key) ? 0 : (teamMechs[key] ?? 0);
    bool jsonHas(String mk, double Function(StatBonus b) sel) {
      final b = jsonBonusByMech[mk];
      return b != null && sel(b).abs() > 0.0001;
    }
    bool specHasAtom(String mk, String atom) =>
        activeSpecs.any((s) => s.trait.mechanicKey == mk && s.spec.atom == atom);

    // Robot: start combat with full Mana!
    if (mech('robot_fullmana') > 0 && hasMech('robot_fullmana')) {
      u.mana = u.maxMana;
    }

    // Yordle (S1 dodge) & Cloud (S2 dodge)
    final yDodge = mech('yordle_dodge');
    if (yDodge > 0 && hasMech('yordle_dodge')) {
      u.dodgeChance = max(u.dodgeChance, yDodge >= 2 ? 0.60 : 0.30);
    }
    final cDodge = mech('cloud_dodge');
    if (cDodge > 0) {
      u.dodgeChance = max(u.dodgeChance, (0.15 * cDodge).clamp(0.15, 0.45));
    }

    // Wild 4: whole team's basic attacks cannot be dodged!
    if (isTeamWideWild4) {
      u.wildUndodgeable = true;
    }

    // Dragon (S1): 75% magic damage reduction!
    if (mech('s1_dragon') > 0 && hasMech('s1_dragon')) {
      u.magicDamageReduction = max(u.magicDamageReduction, 0.75);
    }

    // Knight (S1/S5): flat block from all attacks for the whole team
    final kTier = mech('knight');
    if (kTier > 0) {
      u.flatDamageBlock = max(
        u.flatDamageBlock,
        kTier >= 3 ? 60.0 : (kTier == 2 ? 35.0 : 15.0),
      );
    }

    // Crystal (S2): cap maximum damage taken per hit
    final crTier = mech('crystal_cap');
    if (crTier > 0 && hasMech('crystal_cap')) {
      u.maxHitDamageCap = crTier >= 2 ? 60.0 : 100.0;
    }

    // Avatar (S2 Lux): empowered elemental incarnation (+30 AP & +2 mana/s)
    if (mech('avatar') > 0 && hasMech('avatar')) {
      if (!jsonHas('avatar', (b) => b.ap)) u.ap += 30.0;
      if (!jsonHas('avatar', (b) => b.manaPerSec)) u.manaPerSec += 2.0;
    }

    // Mercenary (S3 Gangplank/Miss Fortune): upgraded abilities (+15% damageAmp, +20 AP)
    if (mech('mercenary_s3') > 0 && hasMech('mercenary_s3')) {
      if (!jsonHas('mercenary_s3', (b) => b.damageAmp)) u.damageAmp += 0.15;
      if (!jsonHas('mercenary_s3', (b) => b.ap)) u.ap += 20.0;
    }

    // Sniper / Deadeye / Longshot / Swiftshot: bonus damage per hex distance
    final snTier = mech('sniper');
    if (snTier > 0 && hasMech('sniper')) {
      u.sniperBonusPerHex = 0.08 * snTier;
    }

    // Blademaster / Multistriker extra strike chance
    final bmTier = mech('blademaster_extra');
    if (bmTier > 0 && hasMech('blademaster_extra')) {
      u.extraStrikeChance = bmTier >= 3 ? 0.65 : (bmTier == 2 ? 0.45 : 0.30);
    }

    // Void (S1/S3) & Void Born true damage
    final vtTier = mech('void_truedmg');
    if (vtTier > 0 && hasMech('void_truedmg')) {
      u.trueDamageRatio = max(u.trueDamageRatio, vtTier >= 2 ? 0.45 : 0.25);
    }

    // Bastion (double AR/MR for first 10s)
    final basTier = mech('bastion');
    if (basTier > 0 && hasMech('bastion')) {
      u.bastionActive = true;
      u.bastionBonusArmor = 25.0 * basTier;
      u.bastionBonusMr = 25.0 * basTier;
      u.armor += u.bastionBonusArmor;
      u.mr += u.bastionBonusMr;
    }

    // Executioner / Reaper / Vanquisher / Ambusher: spell crit
    if (mech('executioner') > 0 && hasMech('executioner')) {
      u.hasSpellCrit = true;
    }

    // Duelist / Quickstriker / Rapidfire / Swiftstriker dynamic AS per stack (max 8 stacks)
    final duelTier = mech('duelist');
    if (duelTier > 0 && hasMech('duelist')) {
      u.duelistAsPerStack = switch (duelTier) {
        1 => 0.12,
        2 => 0.20,
        3 => 0.35,
        _ => 0.60,
      };
    } else if (!specHandled.contains('duelist')) {
      u.duelistAsPerStack = 0.0;
    }

    // Ranger / Hunter periodic AS surge bonus
    final rngTier = mech('ranger');
    if (rngTier > 0) {
      u.rangerAsBonus = switch (rngTier) {
        1 => 0.65,
        2 => 1.20,
        _ => 1.80,
      };
    }

    // Astro / Family: reduced maxMana (scaled by Family tier 3/4/5!)
    if (mech('astro') > 0 && hasMech('astro')) {
      u.maxMana = max(20.0, u.maxMana - 25.0);
    }
    final famTier = mech('family');
    if (famTier > 0 && hasMech('family')) {
      final mult = famTier >= 3 ? 0.60 : (famTier == 2 ? 0.70 : 0.75);
      u.maxMana = max(20.0, u.maxMana * mult);
    }

    // Targon (S9/S16): boost team healing & shields
    final tarTier = mech('targon');
    if (tarTier > 0) {
      u.healingShieldMult = max(u.healingShieldMult, 1.18 + (tarTier - 1) * 0.12);
    }

    // Cavalier (S7): damage reduction for Cavaliers
    final cavTier = mech('cavalier');
    if (cavTier > 0 && hasMech('cavalier') && !jsonHas('cavalier', (b) => b.damageReduction)) {
      u.damageReduction = (u.damageReduction + 0.10 + 0.05 * cavTier).clamp(0.0, 0.70);
    }

    // Jazz (S10/S19): bonus HP & damageAmp per active trait!
    final jazzTier = mech('jazz');
    if (jazzTier > 0 && activeTraitCount > 0) {
      final bonusPct = (0.015 + 0.008 * jazzTier) * activeTraitCount;
      u.maxHp *= (1.0 + bonusPct);
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.damageAmp += 0.01 * jazzTier * activeTraitCount;
    }

    // Scalescorn (S7): bonus damage amp when no Dragon on team
    final scTier = mech('scalescorn');
    if (scTier > 0 && hasMech('scalescorn') && !hasTeamDragon) {
      u.scalescornEligible = true;
      u.damageReduction = (u.damageReduction + 0.15).clamp(0.0, 0.65);
    }

    // Blackthorn / thorn_reflect (S18)
    final thornTier = mech('thorn_reflect');
    if (thornTier > 0 && hasMech('thorn_reflect')) {
      u.thornReflectRatio = max(u.thornReflectRatio, 0.12 + 0.08 * thornTier);
    }

    // Desert (S2): armor shred on attacks via bonus damageAmp proxy
    final desTier = mech('desert');
    if (desTier > 0 && hasMech('desert') && !jsonHas('desert', (b) => b.damageAmp)) {
      u.damageAmp += 0.08 * desTier;
    }

    // Form Swapper / Strategist / Sage positional bonuses (front vs back)
    final isFront = u.team == 0 ? u.row <= 5 : u.row >= 2;
    if (mech('form_swapper') > 0 && hasMech('form_swapper')) {
      if (isFront) {
        if (!jsonHas('form_swapper', (b) => b.armor)) u.armor += 35;
        if (!jsonHas('form_swapper', (b) => b.mr)) u.mr += 35;
        if (!jsonHas('form_swapper', (b) => b.damageReduction)) {
          u.damageReduction = (u.damageReduction + 0.15).clamp(0.0, 0.65);
        }
      } else {
        if (!jsonHas('form_swapper', (b) => b.damageAmp)) u.damageAmp += 0.24;
      }
    }
    if (mech('strategist') > 0 && hasMech('strategist')) {
      if (isFront) {
        if (!jsonHas('strategist', (b) => b.shield)) {
          u.shield += 260 * u.healingShieldMult;
        }
      } else {
        if (!jsonHas('strategist', (b) => b.ap)) u.ap += 35;
      }
    }
    if (mech('sage') > 0 && hasMech('sage')) {
      if (isFront) {
        if (!jsonHas('sage', (b) => b.lifesteal)) {
          u.lifesteal = (u.lifesteal + 0.20).clamp(0.0, 0.80);
        }
      } else {
        if (!jsonHas('sage', (b) => b.ap)) u.ap += 30;
      }
    }

    // Cybernetic (bonus HP & AD when holding an item)
    final cybTier = mech('cybernetic');
    if (cybTier > 0 && hasMech('cybernetic') && u.itemIds.isNotEmpty) {
      u.maxHp += 260.0 * cybTier;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.ad += 24.0 * cybTier;
    }

    // Threat: inherently stronger stats
    if (mech('threat') > 0 && hasMech('threat')) {
      if (!jsonHas('threat', (b) => b.hp)) {
        u.maxHp += 150;
        u.hp = u.maxHp;
        u.displayHp = u.maxHp;
      }
      if (!jsonHas('threat', (b) => b.ad)) u.ad += 15;
      if (!jsonHas('threat', (b) => b.ap)) u.ap += 15;
    }

    // Shadow (S2) opening surge
    if (mech('shadow') > 0 &&
        hasMech('shadow') &&
        !jsonHas('shadow', (b) => b.damageAmp)) {
      u.damageAmp += 0.30;
    }

    // S12 Dragon burn & wound
    if (mech('s12_dragon') > 0 && hasMech('s12_dragon')) {
      u.hasBurn = true;
    }

    // Vanguard opening shield ONLY for shield-atom Vanguard seasons (NOT Set 3/4.5 pure armor/MR!)
    final vanTier = mech('vanguard');
    if (vanTier > 0 &&
        hasMech('vanguard') &&
        !jsonHas('vanguard', (b) => b.shield) &&
        (specHasAtom('vanguard', 'start_shield_front_back') ||
            specHasAtom('vanguard', 'start_shield_team'))) {
      u.shield += u.maxHp * (0.16 + 0.08 * vanTier) * u.healingShieldMult;
    }

    // Bodyguard shield
    final bgTier = mech('bodyguard');
    if (bgTier > 0 &&
        hasMech('bodyguard') &&
        !jsonHas('bodyguard', (b) => b.shield)) {
      u.shield += 180.0 * bgTier * u.healingShieldMult;
    }

    // Set 18 Riftbeast empower
    final rbTier = mech('riftbeast');
    if (rbTier > 0 && hasMech('riftbeast')) {
      if (!jsonHas('riftbeast', (b) => b.hp)) {
        u.maxHp += 140.0 * rbTier;
        u.hp = u.maxHp;
        u.displayHp = u.maxHp;
      }
      if (!jsonHas('riftbeast', (b) => b.damageAmp)) {
        u.damageAmp += 0.08 * rbTier;
      }
    }

    // Set 19 Composer (Malzahar) team AP
    if (mech('composer') > 0 && !jsonHas('composer', (b) => b.ap)) {
      u.ap += hasMech('composer') ? 36.0 : 18.0;
    }

    // Set 19 One Monster Band (Baron Nashor) unstoppable power
    if (mech('one_monster_band') > 0 && hasMech('one_monster_band')) {
      u.ccImmuneTimer = max(u.ccImmuneTimer, 99.0);
      if (!jsonHas('one_monster_band', (b) => b.damageAmp)) {
        u.damageAmp += 0.18;
      }
    }

    // Set 19 Collab bonus
    final collabTier = mech('collab');
    if (collabTier > 0 && hasMech('collab')) {
      if (!jsonHas('collab', (b) => b.ad)) u.ad += collabTier >= 2 ? 25.0 : 12.0;
      if (!jsonHas('collab', (b) => b.ap)) u.ap += collabTier >= 2 ? 25.0 : 12.0;
    }

    // Set 19 K/DA song-based power scaling (total star levels!)
    final kdaTier = mech('kda');
    if (isSet19Kda && kdaTier > 0 && hasMech('kda')) {
      u.kdaTier = kdaTier;
      final boostMult = kdaTier >= 4 ? 1.25 : 1.0;
      if (kdaTier >= 1) {
        u.maxMana = max(20.0, u.maxMana * (1.0 - 0.08 * boostMult));
      }
      if (kdaTier >= 2) {
        u.shield += u.maxHp * 0.12 * boostMult * u.healingShieldMult;
      }
      if (kdaTier >= 3) {
        u.kdaDecayAsTimer = 8.0;
        u.kdaDecayAsAmount = 0.45 * boostMult;
      }
    }

    // --- Dynamic/special trait properties (static flat stats live ONLY in JSON tiers[].bonus!) ---
    final enchTier = mech('enchanter');
    if (enchTier > 0) {
      u.healingShieldMult = max(u.healingShieldMult, 1.15 + 0.10 * enchTier);
    }

    // S2 Alchemist / S6 Colossus / S6 Cuddly (non-stat mechanics only)
    if (mech('alchemist') > 0 && hasMech('alchemist')) {
      u.ccImmuneTimer = max(u.ccImmuneTimer, 6.0);
      u.hasBurn = true;
    }
    final colTier = mech('colossus');
    if (colTier > 0 && hasMech('colossus')) {
      u.ccImmuneTimer = max(u.ccImmuneTimer, 99.0);
      u.modelScale = max(u.modelScale, 1.24);
    }
    if (mech('cuddly') > 0 && hasMech('cuddly')) {
      u.healingShieldMult = max(u.healingShieldMult, 1.20);
    }

    // --- Permanent accumulated stacking bonuses (driven by PlayerState.traitStacks & progress) ---
    // S4 Warlord: +10% HP & AP per win (max 5 stacks)
    if (mech('warlord') > 0 && hasMech('warlord') && warlordWins > 0) {
      final st = warlordWins.clamp(0, 5);
      u.maxHp *= (1.0 + 0.10 * st);
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.ap += 10.0 * st;
    }

    // S5 Forgotten: +10% AD & AP per win stack (max 5)
    if (mech('stack_forgotten') > 0 && hasMech('stack_forgotten')) {
      final st = (traitStacks['forgotten_wins'] ?? 0).clamp(0, 5);
      if (st > 0) {
        u.ad *= (1.0 + 0.10 * st);
        u.ap += 10.0 * st;
      }
    }

    // S8 Anima Squad: +6 permanent Max HP per Fame stack
    if (mech('stack_anima_fame') > 0 && hasMech('stack_anima_fame')) {
      final fame = traitStacks['anima_fame'] ?? 0;
      if (fame > 0) {
        u.maxHp += fame * 6.0;
        u.hp = u.maxHp;
        u.displayHp = u.maxHp;
      }
    }

    // S10 / S19 8-Bit: +4% AD per High Score tier reached
    if (mech('stack_8bit') > 0 && hasMech('stack_8bit')) {
      final tierReached = traitStacks['8bit_tier'] ?? 0;
      if (tierReached > 0) {
        u.ad *= (1.0 + 0.04 * tierReached);
      }
    }

    // S11 Dryad: permanent Max HP per enemy killed stack
    final dryadTier = mech('stack_dryad');
    if (dryadTier > 0 && hasMech('stack_dryad')) {
      final souls = traitStacks['dryad_souls'] ?? 0;
      final hpPerSoul = dryadTier >= 3 ? 14.0 : (dryadTier == 2 ? 9.0 : 6.0);
      if (souls > 0) {
        u.maxHp += souls * hpPerSoul;
        u.hp = u.maxHp;
        u.displayHp = u.maxHp;
      }
    }

    // S12 Ravenous (Briar): +0.8% damageAmp per missing Tactician HP
    if (mech('stack_ravenous') > 0 && hasMech('stack_ravenous')) {
      final missingHp = (100 - playerHp).clamp(0, 99);
      u.damageAmp += missingHp * 0.008;
    }

    // S14 Golden Ox: +3% damageAmp per gold-spend tier
    if (mech('econ_golden_ox') > 0 && hasMech('econ_golden_ox')) {
      final oxTier = traitStacks['golden_ox_tier'] ?? 0;
      if (oxTier > 0) {
        u.damageAmp += oxTier * 0.03;
      }
    }

    // S15 The Crew: +10% Max HP & AS per deployed Crew unit
    if (mech('stack_the_crew') > 0 && hasMech('stack_the_crew') && crewDeployedCount > 0) {
      u.maxHp *= (1.0 + 0.10 * crewDeployedCount);
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.attackSpeed = min(4.5, u.attackSpeed * (1.0 + 0.10 * crewDeployedCount));
    }

    // S6 / S16 Glutton (Tahm Kench): permanent HP & AP per stack fed
    if (mech('stack_glutton') > 0 && hasMech('stack_glutton')) {
      final st = traitStacks['glutton_stacks'] ?? 0;
      if (st > 0) {
        u.maxHp += st * 45.0;
        u.hp = u.maxHp;
        u.displayHp = u.maxHp;
        u.ap += st * 4.0;
      }
    }

    // S16 Shadow Isles: permanent AD/AP per collected Soul
    if (mech('shadow_isles') > 0 && hasMech('shadow_isles')) {
      final souls = traitStacks['shadow_souls'] ?? 0;
      if (souls > 0) {
        u.ad += souls * 0.8;
        u.ap += souls * 0.8;
      }
    }

    // S16 Star Forger (Aurelion Sol): permanent AP & dmgAmp per Stardust
    if (mech('stack_star_forger') > 0 && hasMech('stack_star_forger')) {
      final dust = traitStacks['stardust'] ?? 0;
      if (dust > 0) {
        u.ap += dust * 1.2;
        u.damageAmp += (dust * 0.004).clamp(0.0, 0.80);
      }
    }

    // S17 Factory New (Graves): permanent AD & AS upgrades
    if (mech('stack_factory_new') > 0 && hasMech('stack_factory_new')) {
      final up = traitStacks['factory_upgrades'] ?? 0;
      if (up > 0) {
        u.ad += up * 12.0;
        u.attackSpeed = min(4.5, u.attackSpeed * (1.0 + up * 0.06));
      }
    }

    // S18 Blossom: permanent AD & AP per round empowered
    if (mech('stack_blossom') > 0 && hasMech('stack_blossom')) {
      final st = traitStacks['blossom_stacks'] ?? 0;
      if (st > 0) {
        u.ad += st * 4.0;
        u.ap += st * 4.0;
      }
    }

    // S18 Old Growth: permanent +30 Max HP per stack
    if (mech('stack_old_growth') > 0 && hasMech('stack_old_growth')) {
      final st = traitStacks['old_growth_hp'] ?? 0;
      if (st > 0) {
        u.maxHp += st * 30.0;
        u.hp = u.maxHp;
        u.displayHp = u.maxHp;
      }
    }

    // S18 Coven Essence milestones
    if (mech('coven') > 0 && hasMech('coven')) {
      final ess = traitStacks['coven_essence'] ?? 0;
      if (ess > 0) {
        u.ap += (ess / 10.0).clamp(0.0, 80.0);
      }
    }

    // S19 Gu Feng: bonus HP/AD/AP scaling directly with player level
    if (mech('stack_gu_feng') > 0 && hasMech('stack_gu_feng')) {
      final lv = playerLevel.clamp(1, 10);
      u.maxHp += lv * 45.0;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.ad += lv * 4.0;
      u.ap += lv * 4.0;
    }

    // S12 Sugarcraft: permanent AD/AP per cake layer
    if (mech('econ_sugarcraft') > 0 && hasMech('econ_sugarcraft')) {
      final layers = traitStacks['sugar_layers'] ?? 0;
      if (layers > 0) {
        u.ad += layers * 6.0;
        u.ap += layers * 6.0;
      }
    }

    // S13 Conqueror: permanent AD/AP per War Chest opened
    if (mech('econ_conqueror') > 0 && hasMech('econ_conqueror')) {
      final chests = traitStacks['conqueror_chests'] ?? 0;
      if (chests > 0) {
        u.ad += chests * 5.0;
        u.ap += chests * 5.0;
      }
    }

    // --- v7.0 Complete static/scaling trait coverage (guarded by jsonHas -> ZERO double-dipping!) ---
    void boostHp(double flat, [double pct = 0]) {
      final add = flat + u.maxHp * pct;
      if (add <= 0) return;
      u.maxHp += add;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
    }

    final isFrontRow = u.team == 0 ? u.row <= 5 : u.row >= 2;
    if (mech('arcanist') > 0) {
      final t = mech('arcanist');
      if (!jsonHas('arcanist', (b) => b.ap)) {
        u.ap += hasMech('arcanist') ? 20.0 * t : 8.0 * t;
      }
      if (!jsonHas('arcanist', (b) => b.manaPerSec)) u.manaPerSec += 1.0 * t;
    }
    if (mech('brawler') > 0 && hasMech('brawler')) {
      if (!jsonHas('brawler', (b) => b.hp)) {
        boostHp(180.0 * mech('brawler'), 0.08 * mech('brawler'));
      }
    }
    if (mech('bruiser') > 0 && !jsonHas('bruiser', (b) => b.hp)) {
      final t = mech('bruiser');
      boostHp(hasMech('bruiser') ? 0 : 80.0, hasMech('bruiser') ? 0.22 * t : 0.05 * t);
    }
    if (mech('clockwork') > 0 && !jsonHas('clockwork', (b) => b.attackSpeed)) {
      u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + 0.08 * mech('clockwork'))).clamp(0.4, 3.8);
      u.attackSpeed = u.baseAttackSpeed;
    }
    if (mech('defender') > 0 && !jsonHas('defender', (b) => b.armor)) {
      final t = mech('defender');
      final ar = hasMech('defender') ? 35.0 * t : 15.0 * t;
      u.armor += ar;
    }
    if (mech('dusk') > 0 && !jsonHas('dusk', (b) => b.ap)) {
      final t = mech('dusk');
      u.ap += hasMech('dusk') ? 25.0 * t : 12.0 * t;
    }
    if (mech('enlightened') > 0 &&
        hasMech('enlightened') &&
        !jsonHas('enlightened', (b) => b.manaPerSec)) {
      u.manaPerSec += 2.5 * mech('enlightened');
    }
    if (mech('frontman') > 0 && !jsonHas('frontman', (b) => b.hp)) {
      final t = mech('frontman');
      boostHp(hasMech('frontman') ? 160.0 * t : 100.0);
    }
    if (mech('guild') > 0) {
      final t = mech('guild');
      final mult = hasMech('guild') ? 1.8 : 1.0;
      if (!jsonHas('guild', (b) => b.hp)) boostHp(45.0 * t * mult);
      if (!jsonHas('guild', (b) => b.ad)) u.ad += 4.0 * t * mult;
      if (!jsonHas('guild', (b) => b.ap)) u.ap += 5.0 * t * mult;
    }
    if (mech('hitmaker') > 0 && hasMech('hitmaker')) {
      final t = mech('hitmaker');
      if (!jsonHas('hitmaker', (b) => b.ad)) {
        u.ad *= (1.0 + 0.12 * t + u.itemIds.length * 0.04);
      } else if (u.itemIds.isNotEmpty) {
        u.ad *= (1.0 + u.itemIds.length * 0.04);
      }
    }
    if (mech('ionia') > 0 && hasMech('ionia')) {
      final t = mech('ionia');
      if (!jsonHas('ionia', (b) => b.ad)) u.ad += 8.0 * t;
      if (!jsonHas('ionia', (b) => b.ap)) u.ap += 10.0 * t;
      if (!jsonHas('ionia', (b) => b.attackSpeed)) {
        u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + 0.08 * t)).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
      }
    }
    if (mech('manager') > 0 && u.onSpotlight) {
      final t = mech('manager');
      u.damageAmp += 0.10 * t;
      u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + 0.12 * t)).clamp(0.4, 3.8);
      u.attackSpeed = u.baseAttackSpeed;
    }
    if (mech('mirage') > 0 && hasMech('mirage')) {
      final t = mech('mirage');
      if (!jsonHas('mirage', (b) => b.ap)) u.ap += 12.0 * t;
      if (!jsonHas('mirage', (b) => b.attackSpeed)) {
        u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + 0.10 * t)).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
      }
    }
    if (mech('mosher') > 0 && hasMech('mosher')) {
      final t = mech('mosher');
      if (!jsonHas('mosher', (b) => b.lifesteal)) {
        u.lifesteal = (u.lifesteal + 0.10 + 0.05 * t).clamp(0.0, 0.65);
      }
      if (!jsonHas('mosher', (b) => b.attackSpeed)) {
        u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + 0.14 * t)).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
      }
    }
    if (mech('mutant') > 0 && hasMech('mutant')) {
      final t = mech('mutant');
      if (!jsonHas('mutant', (b) => b.damageAmp)) u.damageAmp += 0.10 * t;
      if (!jsonHas('mutant', (b) => b.lifesteal)) {
        u.lifesteal = (u.lifesteal + 0.08 * t).clamp(0.0, 0.65);
      }
      if (!jsonHas('mutant', (b) => b.damageReduction)) {
        u.damageReduction = (u.damageReduction + 0.06 * t).clamp(0.0, 0.65);
      }
    }
    if (mech('mystic') > 0 && !jsonHas('mystic', (b) => b.mr)) {
      u.mr += 32.0 * mech('mystic');
    }
    if (mech('noxus') > 0 && hasMech('noxus')) {
      final t = mech('noxus');
      final stacks = (traitStacks['noxus_wins'] ?? 0).clamp(0, 7);
      final stackMult = stacks * 0.10;
      if (stackMult > 0) {
        boostHp(120.0 * t * stackMult);
        u.ad += 12.0 * t * stackMult;
        u.ap += 14.0 * t * stackMult;
      }
      if (!jsonHas('noxus', (b) => b.hp)) boostHp(120.0 * t);
      if (!jsonHas('noxus', (b) => b.ad)) u.ad += 12.0 * t;
      if (!jsonHas('noxus', (b) => b.ap)) u.ap += 14.0 * t;
    }
    if (mech('renegade') > 0 && hasMech('renegade')) {
      final t = mech('renegade');
      if (!jsonHas('renegade', (b) => b.critChance)) {
        u.critChance = (u.critChance + 0.15 * t).clamp(0.0, 1.0);
      }
      u.critDamage += 0.15 * t;
    }
    if (mech('s7_dragon') > 0 && hasMech('s7_dragon')) {
      final t = mech('s7_dragon');
      if (!jsonHas('s7_dragon', (b) => b.hp)) {
        boostHp(t >= 6 ? 680.0 : (t >= 4 ? 630.0 : 450.0));
      }
      if (t >= 2) {
        if (!jsonHas('s7_dragon', (b) => b.armor)) u.armor += t >= 6 ? 30.0 : 25.0;
        if (!jsonHas('s7_dragon', (b) => b.mr)) u.mr += t >= 6 ? 30.0 : 25.0;
      }
      if (t >= 3 && !jsonHas('s7_dragon', (b) => b.damageAmp)) {
        u.damageAmp += t >= 6 ? 0.37 : 0.12;
      }
      if (t >= 5 && !jsonHas('s7_dragon', (b) => b.attackSpeed)) {
        u.baseAttackSpeed =
            (u.baseAttackSpeed * (t >= 6 ? 1.45 : 1.20)).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
      }
    }
    // Set 4.5 mid-set traits (static flat stats come from JSON tiers[].bonus — NO double-dipping!)
    if (mech('fabled') > 0 && hasMech('fabled')) {
      if (u.range <= 2) {
        u.damageReduction = (u.damageReduction + 0.18).clamp(0.0, 0.65);
      }
    }
    if (mech('syphoner') > 0 && hasMech('syphoner')) {
      // JSON already grants team vamp (0.10 / 0.25); add ONLY the Syphoner-specific extra vamp.
      final t = mech('syphoner');
      final extraVamp = t >= 2 ? 0.40 : 0.25;
      u.lifesteal = (u.lifesteal + extraVamp).clamp(0.0, 0.65);
    }
    // Set 5.5 mid-set traits
    if (mech('sentinel_s5') > 0 &&
        hasMech('sentinel_s5') &&
        !jsonHas('sentinel_s5', (b) => b.attackSpeed)) {
      final t = mech('sentinel_s5');
      u.baseAttackSpeed = (u.baseAttackSpeed *
              (t >= 3 ? 2.50 : (t == 2 ? 1.90 : 1.25)))
          .clamp(0.4, 3.8);
      u.attackSpeed = u.baseAttackSpeed;
    }
    if (mech('inanimate') > 0 &&
        hasMech('inanimate') &&
        !jsonHas('inanimate', (b) => b.damageReduction)) {
      u.damageReduction = (u.damageReduction + 0.30).clamp(0.0, 0.65);
    }
    if (mech('victorious') > 0 && hasMech('victorious')) {
      if (!jsonHas('victorious', (b) => b.ad)) u.ad += 20.0;
      if (!jsonHas('victorious', (b) => b.damageAmp)) u.damageAmp += 0.15;
    }
    // Set 6.5 mid-set traits
    if (mech('s6_hextech') > 0 &&
        hasMech('s6_hextech') &&
        !jsonHas('s6_hextech', (b) => b.ap)) {
      final t = mech('s6_hextech');
      u.ap += switch (t) { 1 => 15.0, 2 => 25.0, 3 => 40.0, _ => 65.0 };
    }
    if (mech('debonair') > 0 && hasMech('debonair')) {
      final t = mech('debonair');
      if (!jsonHas('debonair', (b) => b.hp)) {
        boostHp(t >= 3 ? 800.0 : (t == 2 ? 450.0 : 200.0));
      }
      if (!jsonHas('debonair', (b) => b.ap)) {
        u.ap += t >= 3 ? 80.0 : (t == 2 ? 45.0 : 20.0);
      }
    }
    if (mech('striker') > 0 &&
        hasMech('striker') &&
        !jsonHas('striker', (b) => b.ad)) {
      final t = mech('striker');
      u.ad += t >= 3 ? 110.0 : (t == 2 ? 65.0 : 30.0);
    }
    // Set 7.5 mid-set traits
    if (mech('econ_lagoon') > 0 && hasMech('econ_lagoon')) {
      final t = mech('econ_lagoon');
      if (!jsonHas('econ_lagoon', (b) => b.ap)) {
        u.ap += switch (t) { 1 => 15.0, 2 => 30.0, 3 => 55.0, _ => 120.0 };
      }
      if (!jsonHas('econ_lagoon', (b) => b.attackSpeed)) {
        final asB = switch (t) { 1 => 0.15, 2 => 0.30, 3 => 0.55, _ => 1.00 };
        u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + asB)).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
      }
    }
    if (mech('darkflight') > 0 && hasMech('darkflight')) {
      final t = mech('darkflight');
      if (!jsonHas('darkflight', (b) => b.hp)) {
        boostHp(switch (t) { 1 => 450.0, 2 => 700.0, 3 => 1050.0, _ => 1500.0 });
      }
      final stat = switch (t) { 1 => 18.0, 2 => 30.0, 3 => 48.0, _ => 75.0 };
      if (!jsonHas('darkflight', (b) => b.ad)) u.ad += stat;
      if (!jsonHas('darkflight', (b) => b.ap)) u.ap += stat;
    }
    if (mech('prodigy_s7') > 0 &&
        hasMech('prodigy_s7') &&
        !jsonHas('prodigy_s7', (b) => b.ap)) {
      u.ap += 30.0;
    }
    // Set 8.5 mid-set traits
    if (mech('infiniteam') > 0 && hasMech('infiniteam')) {
      final t = mech('infiniteam');
      if (!jsonHas('infiniteam', (b) => b.hp)) {
        boostHp(t >= 3 ? 420.0 : (t == 2 ? 240.0 : 120.0));
      }
      if (!jsonHas('infiniteam', (b) => b.ad)) {
        u.ad += t >= 3 ? 45.0 : (t == 2 ? 25.0 : 15.0);
      }
    }
    // Set 9.5 mid-set traits
    if (mech('vanquisher') > 0 && hasMech('vanquisher')) {
      final t = mech('vanquisher');
      if (!jsonHas('vanquisher', (b) => b.critChance)) {
        u.critChance =
            (u.critChance + (t >= 3 ? 0.55 : (t == 2 ? 0.35 : 0.15))).clamp(0.0, 1.0);
      }
      u.critDamage += t >= 3 ? 0.45 : (t == 2 ? 0.25 : 0.10);
      u.hasSpellCrit = true;
    }
    if (mech('reaver_king') > 0 && hasMech('reaver_king')) {
      final isFrontR = (u.team == 0 && u.row <= 4) || (u.team == 1 && u.row >= 3);
      if (isFrontR) {
        if (!jsonHas('reaver_king', (b) => b.armor)) u.armor += 45.0;
        if (!jsonHas('reaver_king', (b) => b.mr)) u.mr += 45.0;
      } else {
        u.range = (u.range + 2).clamp(1, 6);
        u.baseAttackSpeed = (u.baseAttackSpeed * 1.25).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
        u.manaPerSec += 4.0;
      }
    }
    if (mech('sister') > 0 && hasMech('sister')) {
      if (!jsonHas('sister', (b) => b.ad)) u.ad += 20.0;
      if (!jsonHas('sister', (b) => b.attackSpeed)) {
        u.baseAttackSpeed = (u.baseAttackSpeed * 1.15).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
      }
      u.range = u.range >= 3 ? u.range + 1 : u.range;
    }
    if (mech('socialite') > 0 && u.onSpotlight) {
      final t = mech('socialite');
      u.damageAmp += 0.14 * t;
      u.manaPerSec += 2.5 * t;
      if (t >= 3) u.lifesteal = (u.lifesteal + 0.20).clamp(0.0, 0.65);
    }
    if (mech('syndicate') > 0 && hasMech('syndicate')) {
      final t = mech('syndicate');
      if (!jsonHas('syndicate', (b) => b.armor)) u.armor += 28.0 * t;
      if (!jsonHas('syndicate', (b) => b.mr)) u.mr += 28.0 * t;
      if (!jsonHas('syndicate', (b) => b.lifesteal)) {
        u.lifesteal = (u.lifesteal + 0.12 * t).clamp(0.0, 0.65);
      }
    }
    if (mech('tormented') > 0 && hasMech('tormented')) {
      if (!jsonHas('tormented', (b) => b.damageAmp)) u.damageAmp += 0.16;
      if (!jsonHas('tormented', (b) => b.lifesteal)) {
        u.lifesteal = (u.lifesteal + 0.12).clamp(0.0, 0.65);
      }
    }
    if (mech('zaun') > 0 && hasMech('zaun')) {
      final t = mech('zaun');
      if (!jsonHas('zaun', (b) => b.attackSpeed)) {
        u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + 0.12 * t)).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
      }
      if (!jsonHas('zaun', (b) => b.damageAmp)) u.damageAmp += 0.08 * t;
    }
    if (mech('admin') > 0 && hasMech('admin')) {
      final t = mech('admin');
      if (!jsonHas('admin', (b) => b.hp)) boostHp(80.0 * t);
      if (!jsonHas('admin', (b) => b.ap)) u.ap += 15.0 * t;
      if (!jsonHas('admin', (b) => b.manaPerSec)) u.manaPerSec += 1.5 * t;
    }
    if (mech('heavenly') > 0) {
      final t = mech('heavenly');
      final mult = hasMech('heavenly') ? 1.5 : 1.0;
      if (!jsonHas('heavenly', (b) => b.hp)) boostHp(40.0 * t * mult);
      if (!jsonHas('heavenly', (b) => b.ad)) u.ad += 4.0 * t * mult;
      if (!jsonHas('heavenly', (b) => b.ap)) u.ap += 5.0 * t * mult;
      if (!jsonHas('heavenly', (b) => b.armor)) u.armor += 6.0 * t * mult;
      if (!jsonHas('heavenly', (b) => b.mr)) u.mr += 6.0 * t * mult;
    }
    if (mech('rival') > 0 && hasMech('rival')) {
      if (!jsonHas('rival', (b) => b.hp)) boostHp(220.0);
      if (!jsonHas('rival', (b) => b.ad)) u.ad += 24.0;
      if (!jsonHas('rival', (b) => b.ap)) u.ap += 24.0;
      if (!jsonHas('rival', (b) => b.damageAmp)) u.damageAmp += 0.18;
    }
    if (mech('faerie') > 0 && hasMech('faerie')) {
      final t = mech('faerie');
      if (!jsonHas('faerie', (b) => b.hp)) boostHp(120.0 * t);
      if (!jsonHas('faerie', (b) => b.damageAmp)) u.damageAmp += 0.10 * t;
    }
    if (mech('rock') > 0 && hasMech('rock')) {
      final t = mech('rock');
      if (!jsonHas('rock', (b) => b.armor)) u.armor += 20.0 * t;
      if (!jsonHas('rock', (b) => b.mr)) u.mr += 20.0 * t;
      if (!jsonHas('rock', (b) => b.damageAmp)) u.damageAmp += 0.10 * t;
    }
    if (mech('high_roller') > 0 &&
        hasMech('high_roller') &&
        !jsonHas('high_roller', (b) => b.damageReduction)) {
      u.damageReduction = (u.damageReduction + 0.12).clamp(0.0, 0.70);
    }
    if (mech('world_ender') > 0 && hasMech('world_ender')) {
      u.ad += u.lifesteal * 200.0;
    }
    if (mech('apex_predator') > 0 && hasMech('apex_predator')) {
      if (!jsonHas('apex_predator', (b) => b.hp)) boostHp(300.0);
      if (!jsonHas('apex_predator', (b) => b.ad)) u.ad += 20.0;
      if (!jsonHas('apex_predator', (b) => b.damageAmp)) u.damageAmp += 0.15;
    }
    if (mech('banished_mage') > 0 && hasMech('banished_mage')) {
      if (!jsonHas('banished_mage', (b) => b.ap)) u.ap += 25.0;
      if (!jsonHas('banished_mage', (b) => b.damageAmp)) u.damageAmp += 0.12;
    }
    if (mech('blood_hunter') > 0 && hasMech('blood_hunter')) {
      if (!jsonHas('blood_hunter', (b) => b.lifesteal)) {
        u.lifesteal = (u.lifesteal + 0.22).clamp(0.0, 0.65);
      }
      u.executeThreshold = max(u.executeThreshold, 0.15);
    }
    if (mech('ace') > 0 && hasMech('ace')) {
      final t = mech('ace');
      u.executeThreshold = max(u.executeThreshold, t >= 2 ? 0.30 : 0.15);
    }
    if (mech('umbral') > 0 && hasMech('umbral')) {
      final t = mech('umbral');
      u.executeThreshold = max(u.executeThreshold, 0.10 + 0.04 * t);
    }
    if (mech('pyro') > 0) {
      final t = mech('pyro');
      if (!jsonHas('pyro', (b) => b.attackSpeed)) {
        final asAdd = hasMech('pyro') ? 0.12 * t : 0.03 * t;
        u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + asAdd)).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
      }
      if (hasMech('pyro')) {
        u.executeThreshold = max(u.executeThreshold, 0.10 + 0.03 * t);
      }
    }
    if (mech('dark_star') > 0 && hasMech('dark_star')) {
      final t = mech('dark_star');
      u.executeThreshold = max(u.executeThreshold, 0.08 + 0.03 * t);
      if (!jsonHas('dark_star', (b) => b.ad)) u.ad *= (1.0 + 0.15 * t);
    }
    if (mech('supreme_cells') > 0 && hasMech('supreme_cells')) {
      final t = mech('supreme_cells');
      if (!jsonHas('supreme_cells', (b) => b.damageAmp)) u.damageAmp += 0.10 * t;
      u.executeThreshold = max(u.executeThreshold, 0.10);
    }
    if (mech('choreographer') > 0) {
      final t = mech('choreographer');
      if (isFrontRow) {
        if (!jsonHas('choreographer', (b) => b.shield)) {
          u.shield += 180.0 * t * u.healingShieldMult;
        }
      } else {
        if (!jsonHas('choreographer', (b) => b.damageAmp)) u.damageAmp += 0.10 * t;
      }
    }
    if (mech('voyager') > 0) {
      final t = mech('voyager');
      if (isFrontRow) {
        if (!jsonHas('voyager', (b) => b.shield)) {
          u.shield += 220.0 * t * u.healingShieldMult;
        }
      } else {
        if (!jsonHas('voyager', (b) => b.attackSpeed)) {
          u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + 0.10 * t)).clamp(0.4, 3.8);
          u.attackSpeed = u.baseAttackSpeed;
        }
      }
    }
    if (mech('prodigy') > 0 && !jsonHas('prodigy', (b) => b.manaPerSec)) {
      final t = mech('prodigy');
      u.manaPerSec += hasMech('prodigy') ? 3.0 * t : 1.0 * t;
    }
    if (mech('altruist') > 0) {
      final t = mech('altruist');
      if (!jsonHas('altruist', (b) => b.armor)) u.armor += 12.0 * t;
      if (!jsonHas('altruist', (b) => b.mr)) u.mr += 12.0 * t;
    }
    if (mech('incantor') > 0 && !jsonHas('incantor', (b) => b.ap)) {
      final t = mech('incantor');
      u.ap += hasMech('incantor') ? 18.0 * t : 8.0 * t;
    }
    if (mech('cruel') > 0 && hasMech('cruel')) {
      if (!jsonHas('cruel', (b) => b.damageAmp)) u.damageAmp += 0.25;
      if (!jsonHas('cruel', (b) => b.ap)) u.ap += 30.0;
    }
    if (mech('caretaker') > 0 &&
        hasMech('caretaker') &&
        !jsonHas('caretaker', (b) => b.attackSpeed)) {
      u.baseAttackSpeed = (u.baseAttackSpeed * 1.18).clamp(0.4, 3.8);
      u.attackSpeed = u.baseAttackSpeed;
    }
    if (mech('redeemed') > 0 && hasMech('redeemed')) {
      final t = mech('redeemed');
      if (!jsonHas('redeemed', (b) => b.armor)) u.armor += 20.0 * t;
      if (!jsonHas('redeemed', (b) => b.mr)) u.mr += 20.0 * t;
      if (!jsonHas('redeemed', (b) => b.ap)) u.ap += 18.0 * t;
    }
    if (mech('street_demon') > 0 && u.onSpotlight) {
      final t = mech('street_demon');
      boostHp(0, 0.08 * t);
      u.ad += 8.0 * t;
      u.ap += 10.0 * t;
    }
    if (mech('tango') > 0 &&
        hasMech('tango') &&
        !jsonHas('tango', (b) => b.attackSpeed)) {
      u.baseAttackSpeed = (u.baseAttackSpeed * 1.15).clamp(0.4, 3.8);
      u.attackSpeed = u.baseAttackSpeed;
    }
    if (mech('galaxy_hunter') > 0 &&
        hasMech('galaxy_hunter') &&
        !jsonHas('galaxy_hunter', (b) => b.ad)) {
      u.ad *= 1.25;
    }
    if (mech('meeple') > 0 && hasMech('meeple')) {
      final t = mech('meeple');
      if (!jsonHas('meeple', (b) => b.hp)) boostHp(100.0 * t);
      if (!jsonHas('meeple', (b) => b.ap)) u.ap += 18.0 * t;
    }
    if (mech('classical') > 0 &&
        hasMech('classical') &&
        !jsonHas('classical', (b) => b.damageAmp)) {
      u.damageAmp += 0.12 * mech('classical');
    }
    if (mech('portal') > 0 &&
        hasMech('portal') &&
        !jsonHas('portal', (b) => b.shield)) {
      u.shield += 180.0 * mech('portal') * u.healingShieldMult;
    }
    if (mech('honeymancy') > 0 && hasMech('honeymancy')) {
      u.beeCount = max(u.beeCount, 2 + mech('honeymancy'));
    }
    if (mech('forecaster') > 0) {
      if (!jsonHas('forecaster', (b) => b.manaPerSec)) u.manaPerSec += 1.5;
      if (!jsonHas('forecaster', (b) => b.shield)) {
        u.shield += 120.0 * u.healingShieldMult;
      }
    }
    // Starship (S3) +40 mana/s & CC immune
    if (mech('starship') > 0 && hasMech('starship')) {
      if (!jsonHas('starship', (b) => b.manaPerSec)) u.manaPerSec += 40.0;
      u.ccImmuneTimer = max(u.ccImmuneTimer, 99.0);
    }
    // Wanderer (S9 Ryze) portal-infused AP & mana regen
    if (mech('wanderer') > 0 && hasMech('wanderer')) {
      if (!jsonHas('wanderer', (b) => b.ap)) u.ap += 15.0;
      if (!jsonHas('wanderer', (b) => b.manaPerSec)) u.manaPerSec += 3.0;
      if (activePortalId == 'reg_demacia' || activePortalId == 'reg_targon') {
        u.shield += 220.0 * u.healingShieldMult;
      } else if (activePortalId == 'reg_ionia' || activePortalId == 'reg_zaun') {
        u.baseAttackSpeed = (u.baseAttackSpeed * 1.18).clamp(0.4, 3.8);
        u.attackSpeed = u.baseAttackSpeed;
      } else if (activePortalId == 'reg_noxus' || activePortalId == 'reg_void') {
        u.damageAmp += 0.14;
      }
    }
    // S17 Dark Star execute + AD/AP scaling + giant empowerment at tier >= 3
    final s17DsTier = mech('s17_dark_star');
    if (s17DsTier > 0 && hasMech('s17_dark_star')) {
      u.executeThreshold = max(u.executeThreshold, 0.08 + (s17DsTier - 1) * 0.04);
      final statScale = switch (s17DsTier) {
        1 => 0.20,
        2 => 0.45,
        3 => 0.75,
        _ => 1.20,
      };
      if (!jsonHas('s17_dark_star', (b) => b.ad)) u.ad *= (1.0 + statScale);
      if (!jsonHas('s17_dark_star', (b) => b.ap)) u.ap += statScale * 100.0;
      if (s17DsTier >= 3) {
        u.modelScale = max(u.modelScale, 1.25);
        if (!jsonHas('s17_dark_star', (b) => b.damageAmp)) u.damageAmp += 0.20;
      }
    }
    // Waves 2–5 (Sets 5–19) start-of-combat trait stats
    void addAs(double pct) {
      u.baseAttackSpeed = (u.baseAttackSpeed * (1.0 + pct)).clamp(0.4, 3.8);
      u.attackSpeed = u.baseAttackSpeed;
    }
    void addHp(double flat) {
      u.maxHp += flat;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
    }
    if (mech('s5_eternal') > 0 && hasMech('s5_eternal')) {
      if (!jsonHas('s5_eternal', (b) => b.attackSpeed)) addAs(0.25);
      if (!jsonHas('s5_eternal', (b) => b.shield)) {
        u.shield += u.maxHp * 0.15 * u.healingShieldMult;
      }
    }
    if (mech('god_king') > 0 &&
        hasMech('god_king') &&
        !jsonHas('god_king', (b) => b.damageAmp)) {
      u.damageAmp += 0.22;
    }
    if (mech('ironclad_s5') > 0 && !jsonHas('ironclad_s5', (b) => b.armor)) {
      u.armor += 30.0 * mech('ironclad_s5');
    }
    if (mech('legionnaire') > 0 && hasMech('legionnaire')) {
      final t = mech('legionnaire');
      if (!jsonHas('legionnaire', (b) => b.attackSpeed)) addAs(0.18 * t);
      if (!jsonHas('legionnaire', (b) => b.lifesteal)) {
        u.lifesteal = (u.lifesteal + 0.10 * t).clamp(0.0, 0.65);
      }
    }
    if (mech('arsenal') > 0 && hasMech('arsenal')) {
      if (!jsonHas('arsenal', (b) => b.ad)) u.ad += 25.0;
      if (!jsonHas('arsenal', (b) => b.damageAmp)) u.damageAmp += 0.12;
    }
    if (mech('breakout') > 0 && hasMech('breakout')) {
      if (!jsonHas('breakout', (b) => b.attackSpeed)) addAs(0.20);
      if (!jsonHas('breakout', (b) => b.lifesteal)) {
        u.lifesteal = (u.lifesteal + 0.15).clamp(0.0, 0.65);
      }
    }
    if (mech('maestro') > 0 &&
        hasMech('maestro') &&
        !jsonHas('maestro', (b) => b.ad)) {
      u.ad += 35.0;
    }
    if (mech('fated') > 0 && hasMech('fated')) {
      final t = mech('fated');
      if (!jsonHas('fated', (b) => b.hp)) addHp(120.0 * t);
      if (!jsonHas('fated', (b) => b.ap)) u.ap += 12.0 * t;
    }
    if (mech('mythic') > 0 && hasMech('mythic')) {
      final t = mech('mythic');
      if (!jsonHas('mythic', (b) => b.hp)) addHp(100.0 * t);
      if (!jsonHas('mythic', (b) => b.ad)) u.ad += 10.0 * t;
      if (!jsonHas('mythic', (b) => b.ap)) u.ap += 12.0 * t;
    }
    if (mech('warden') > 0 &&
        hasMech('warden') &&
        !jsonHas('warden', (b) => b.damageReduction)) {
      u.damageReduction = (u.damageReduction + 0.14 * mech('warden')).clamp(0.0, 0.72);
    }
    if (mech('arcana') > 0) {
      final t = mech('arcana');
      if (!jsonHas('arcana', (b) => b.damageAmp)) u.damageAmp += 0.08 * t;
      if (!jsonHas('arcana', (b) => b.ap)) u.ap += 10.0 * t;
    }
    if (mech('druid') > 0 && hasMech('druid')) {
      if (!jsonHas('druid', (b) => b.armor)) u.armor += 45.0;
      if (!jsonHas('druid', (b) => b.mr)) u.mr += 45.0;
      if (!jsonHas('druid', (b) => b.hp)) addHp(250.0);
    }
    if (mech('experiment') > 0 &&
        hasMech('experiment') &&
        !jsonHas('experiment', (b) => b.hp)) {
      addHp(150.0 * mech('experiment'));
    }
    if (mech('pit_fighter') > 0 && hasMech('pit_fighter')) {
      final t = mech('pit_fighter');
      if (!jsonHas('pit_fighter', (b) => b.lifesteal)) {
        u.lifesteal = (u.lifesteal + 0.12 * t).clamp(0.0, 0.65);
      }
      u.trueDamageRatio = (u.trueDamageRatio + 0.10 * t).clamp(0.0, 0.75);
    }
    if (mech('watcher') > 0 &&
        hasMech('watcher') &&
        !jsonHas('watcher', (b) => b.damageReduction)) {
      u.damageReduction = (u.damageReduction + 0.15 * mech('watcher')).clamp(0.0, 0.72);
    }
    if (mech('amp_s14') > 0 && hasMech('amp_s14')) {
      final t = mech('amp_s14');
      if (!jsonHas('amp_s14', (b) => b.hp)) addHp(100.0 * t);
      if (!jsonHas('amp_s14', (b) => b.damageAmp)) u.damageAmp += 0.10 * t;
    }
    if (mech('cyberboss') > 0 && hasMech('cyberboss')) {
      final t = mech('cyberboss');
      if (!jsonHas('cyberboss', (b) => b.hp)) addHp(u.maxHp * 0.18 * t);
      if (!jsonHas('cyberboss', (b) => b.ap)) u.ap += 22.0 * t;
    }
    if (mech('divinicorp') > 0) {
      final t = mech('divinicorp');
      if (!jsonHas('divinicorp', (b) => b.armor)) u.armor += 12.0 * t;
      if (!jsonHas('divinicorp', (b) => b.mr)) u.mr += 12.0 * t;
      if (!jsonHas('divinicorp', (b) => b.ap)) u.ap += 10.0 * t;
    }
    if (mech('overlord') > 0 && hasMech('overlord')) {
      if (!jsonHas('overlord', (b) => b.hp)) addHp(350.0);
      if (!jsonHas('overlord', (b) => b.ad)) u.ad += 35.0;
    }
    if (mech('virus') > 0 && hasMech('virus')) {
      if (!jsonHas('virus', (b) => b.hp)) addHp(300.0);
      if (!jsonHas('virus', (b) => b.ap)) u.ap += 25.0;
    }
    if (mech('heavyweight') > 0 && hasMech('heavyweight')) {
      final t = mech('heavyweight');
      if (!jsonHas('heavyweight', (b) => b.hp)) addHp(200.0 * t);
      u.ad += u.maxHp * 0.025 * t;
    }
    if (mech('rogue_captain') > 0 && hasMech('rogue_captain')) {
      u.trueDamageRatio = (u.trueDamageRatio + 0.15).clamp(0.0, 0.75);
    }
    if (mech('stance_master') > 0 && hasMech('stance_master')) {
      if (!jsonHas('stance_master', (b) => b.attackSpeed)) addAs(0.25);
      if (!jsonHas('stance_master', (b) => b.critChance)) {
        u.critChance = (u.critChance + 0.20).clamp(0.0, 1.0);
      }
      if (!jsonHas('stance_master', (b) => b.damageReduction)) {
        u.damageReduction = (u.damageReduction + 0.12).clamp(0.0, 0.72);
      }
    }
    if (mech('assimilator') > 0 && hasMech('assimilator')) {
      if (u.ad >= u.ap * 0.7) {
        if (!jsonHas('assimilator', (b) => b.ad)) u.ad += 20.0;
      } else {
        if (!jsonHas('assimilator', (b) => b.ap)) u.ap += 25.0;
      }
    }
    if (mech('chainbreaker') > 0 && hasMech('chainbreaker')) {
      if (!jsonHas('chainbreaker', (b) => b.ap)) u.ap += 25.0;
      if (!jsonHas('chainbreaker', (b) => b.damageAmp)) u.damageAmp += 0.10;
    }
    if (mech('hexmech') > 0 && hasMech('hexmech')) {
      if (!jsonHas('hexmech', (b) => b.hp)) addHp(280.0);
      if (!jsonHas('hexmech', (b) => b.ad)) u.ad += 25.0;
      if (!jsonHas('hexmech', (b) => b.shield)) {
        u.shield += u.maxHp * 0.22 * u.healingShieldMult;
      }
    }
    if (mech('huntress') > 0 && hasMech('huntress')) {
      u.dodgeChance = max(u.dodgeChance, 0.18);
      if (!jsonHas('huntress', (b) => b.damageReduction)) {
        u.damageReduction = (u.damageReduction + 0.12).clamp(0.0, 0.72);
      }
    }
    if (mech('ixtal') > 0 && hasMech('ixtal')) {
      final t = mech('ixtal');
      if (!jsonHas('ixtal', (b) => b.hp)) addHp(140.0 * t);
      if (!jsonHas('ixtal', (b) => b.damageAmp)) u.damageAmp += 0.08 * t;
    }
    if (mech('rune_mage') > 0 && hasMech('rune_mage')) {
      u.ap += 12.0 * max(1, activeTraitCount);
    }
    if (mech('arbiter') > 0 && !jsonHas('arbiter', (b) => b.damageAmp)) {
      u.damageAmp += 0.08 * mech('arbiter');
    }
    if (mech('gun_goddess') > 0 && hasMech('gun_goddess')) {
      if (!jsonHas('gun_goddess', (b) => b.ad)) u.ad += 22.0;
      if (!jsonHas('gun_goddess', (b) => b.ap)) u.ap += 22.0;
      if (!jsonHas('gun_goddess', (b) => b.attackSpeed)) addAs(0.20);
    }
    if (mech('dark_lady') > 0 && !jsonHas('dark_lady', (b) => b.damageReduction)) {
      u.damageReduction = (u.damageReduction + 0.08).clamp(0.0, 0.72);
    }
    if (mech('marauder') > 0) {
      final t = mech('marauder');
      if (!jsonHas('marauder', (b) => b.lifesteal)) {
        u.lifesteal = (u.lifesteal + 0.05).clamp(0.0, 0.65);
      }
      if (hasMech('marauder')) {
        if (!jsonHas('marauder', (b) => b.lifesteal)) {
          u.lifesteal = (u.lifesteal + 0.10 * t).clamp(0.0, 0.65);
        }
        if (!jsonHas('marauder', (b) => b.ad)) u.ad += 15.0 * t;
        if (!jsonHas('marauder', (b) => b.ap)) u.ap += 15.0 * t;
      }
    }
    if (mech('nova') > 0 &&
        hasMech('nova') &&
        !jsonHas('nova', (b) => b.shield)) {
      u.shield += u.maxHp * (0.14 + 0.06 * mech('nova')) * u.healingShieldMult;
    }
    if (mech('redeemer') > 0 && !jsonHas('redeemer', (b) => b.attackSpeed)) {
      addAs((0.02 * max(1, activeTraitCount)).clamp(0.02, 0.25));
    }
    if (mech('adaptor') > 0 && hasMech('adaptor')) {
      final t = mech('adaptor');
      if (u.ad >= u.ap * 0.7) {
        if (!jsonHas('adaptor', (b) => b.ad)) u.ad += 18.0 * t;
      } else {
        if (!jsonHas('adaptor', (b) => b.ap)) u.ap += 22.0 * t;
      }
    }
    if (mech('greenfather') > 0 && hasMech('greenfather')) {
      if (!jsonHas('greenfather', (b) => b.shield)) {
        u.shield += 260.0 * u.healingShieldMult;
      }
      if (!jsonHas('greenfather', (b) => b.ap)) u.ap += 25.0;
    }
    if (mech('monolith') > 0 && hasMech('monolith')) {
      final t = mech('monolith');
      if (!jsonHas('monolith', (b) => b.armor)) u.armor += 25.0 * t;
      if (!jsonHas('monolith', (b) => b.mr)) u.mr += 25.0 * t;
    }
    if (mech('primal') > 0 && hasMech('primal')) {
      final t = mech('primal');
      if (!jsonHas('primal', (b) => b.hp)) addHp(120.0 * t);
      if (!jsonHas('primal', (b) => b.attackSpeed)) addAs(0.12 * t);
    }
    if (mech('thornmaiden') > 0) {
      if (!jsonHas('thornmaiden', (b) => b.damageReduction)) {
        u.damageReduction = (u.damageReduction + 0.09).clamp(0.0, 0.72);
      }
      if (hasMech('thornmaiden') && !jsonHas('thornmaiden', (b) => b.ap)) {
        u.ap += 25.0;
      }
    }
    if (mech('melodic_heart') > 0 && hasMech('melodic_heart')) {
      if (!jsonHas('melodic_heart', (b) => b.armor)) u.armor += 35.0;
      if (!jsonHas('melodic_heart', (b) => b.mr)) u.mr += 35.0;
      u.untargetableTimer = max(u.untargetableTimer, 1.5);
    }
    if (mech('producer') > 0 && hasMech('producer')) {
      if (!jsonHas('producer', (b) => b.ap)) u.ap += 30.0;
      if (!jsonHas('producer', (b) => b.manaPerSec)) u.manaPerSec += 3.0;
    }
  }

  /// Applies board-positional, team-targeting, and summon trait effects at combat start.
  static void applyBoardStart({
    required List<CombatUnit> units,
    required Map<int, Map<String, int>> teamMechanics,
    Map<int, List<ActiveTraitMechanic>> teamActiveSpecs = const {},
    Map<int, Map<String, StatBonus>> teamJsonBonusByMech = const {},
    required int stage,
    int seasonNumber = 4,
    String? activePortalId,
    Map<String, Set<String>> mechTraitIds = const {},
    required Random rng,
    required void Function({
      required int team,
      required String name,
      required String spriteKey,
      required int row,
      required int col,
      required double hp,
      required double ad,
      required int range,
      required Color color,
    }) spawnSummon,
    required void Function(CombatUnit target, CcType cc, double dur) applyCc,
    required List<VisualEffect> effects,
    required List<FloatingText> floatingTexts,
  }) {
    bool hasMech(CombatUnit u, String mk) =>
        unitHasMechanic(u, mk, mechTraitIds);
    for (final team in [0, 1]) {
      final mechs = teamMechanics[team] ?? const {};
      final activeSpecs = teamActiveSpecs[team] ?? const [];
      final jsonBonusByMech = teamJsonBonusByMech[team] ?? const {};
      final allies = units.where((u) => u.alive && u.team == team && !u.isSummon).toList();
      final enemies = units.where((u) => u.alive && u.team != team && !u.isSummon).toList();
      if (allies.isEmpty) continue;

      final specHandledStart = <String>{};
      for (final active in activeSpecs) {
        final spec = active.spec;
        if (spec.tierParams.isEmpty || spec.trigger != 'combatStart') continue;
        final p = spec.paramsForTier(active.tierIndex);
        if (p.isEmpty) continue;
        final mk = active.trait.mechanicKey;
        if (mk != null && mk.isNotEmpty) specHandledStart.add(mk);
        final targets = switch (spec.scope) {
          'team' => allies,
          'enemy_team' => enemies,
          _ => allies.where((x) => x.traits.contains(active.trait.id)).toList(),
        };
        for (final t in targets) {
          final sh = (p['shield'] ?? 0) + t.maxHp * (p['shieldMaxHpPct'] ?? 0);
          if (sh > 0) t.shield += sh * t.healingShieldMult;
          if ((p['armor'] ?? 0) != 0) t.armor += p['armor']!;
          if ((p['mr'] ?? 0) != 0) t.mr += p['mr']!;
          if ((p['ad'] ?? 0) != 0) t.ad += p['ad']!;
          if ((p['ap'] ?? 0) != 0) t.ap += p['ap']!;
          if ((p['damageAmp'] ?? 0) != 0) t.damageAmp += p['damageAmp']!;
          if ((p['damageReduction'] ?? 0) != 0) {
            t.damageReduction =
                (t.damageReduction + p['damageReduction']!).clamp(0.0, 0.72);
          }
          if ((p['lifesteal'] ?? 0) != 0) {
            t.lifesteal = (t.lifesteal + p['lifesteal']!).clamp(0.0, 0.85);
          }
          if ((p['attackSpeed'] ?? 0) != 0) {
            t.baseAttackSpeed =
                (t.baseAttackSpeed * (1.0 + p['attackSpeed']!)).clamp(0.4, 3.8);
            t.attackSpeed = t.baseAttackSpeed;
          }
          if ((p['ccImmuneSec'] ?? 0) > 0) {
            t.ccImmuneTimer = max(t.ccImmuneTimer, p['ccImmuneSec']!);
          }
          if ((p['chillSec'] ?? 0) > 0) {
            applyCc(t, CcType.chill, p['chillSec']!);
          }
          if ((p['stunSec'] ?? 0) > 0) {
            applyCc(t, CcType.stun, p['stunSec']!);
          }
        }
      }

      // 1. Exile (S1/S4): shield ONLY when starting combat with NO adjacent allies!
      // Authentic TFT: S1 (5-cost Yasuo) = 100% maxHp shield; S4 = 50% maxHp shield (+50% lifesteal at Exile 2).
      if (!specHandledStart.contains('exile_lone') &&
          (mechs['exile_lone'] ?? 0) > 0) {
        final shieldPct = seasonNumber == 1 ? 1.00 : 0.50;
        for (final u in allies.where((x) => hasMech(x, 'exile_lone'))) {
          final hasAdjacentAlly = allies.any(
            (a) => a.uid != u.uid && HexGrid.hexDistance(u.row, u.col, a.row, a.col) == 1,
          );
          if (!hasAdjacentAlly) {
            final sh = u.maxHp * shieldPct * u.healingShieldMult;
            u.shield += sh;
            if ((mechs['exile_lone'] ?? 0) >= 2) {
              u.lifesteal = (u.lifesteal + 0.50).clamp(0.0, 0.65);
            }
            effects.add(VisualEffect(
              type: VfxType.hexShield,
              row: u.visualRow,
              col: u.visualCol,
              radiusHex: 0.9,
              color: const Color(0xFFFDE047),
              duration: 0.55,
            ));
            floatingTexts.add(FloatingText(
              text: 'ĐỘC HÀNH +${sh.round()}',
              row: u.visualRow,
              col: u.visualCol,
              color: const Color(0xFFFDE047),
            ));
          }
        }
      }

      // 1b. Adept (S4): slow all enemy attack speeds by 50% at combat start (2 / 3.5 / 6s)
      final adeptTier =
          specHandledStart.contains('adept') ? 0 : (mechs['adept'] ?? 0);
      if (adeptTier > 0 && enemies.isNotEmpty) {
        final dur = adeptTier >= 3 ? 6.0 : (adeptTier == 2 ? 3.5 : 2.0);
        for (final e in enemies) {
          applyCc(e, CcType.chill, dur);
        }
      }

      // 2. Guardian (S1): grant +45 Armor to ALL adjacent allies (STACKS per Guardian!)
      if (!specHandledStart.contains('s1_guardian') &&
          (mechs['s1_guardian'] ?? 0) > 0) {
        final guardians =
            allies.where((x) => hasMech(x, 's1_guardian')).toList();
        for (final g in guardians) {
          for (final a in allies) {
            if (a.uid != g.uid && HexGrid.hexDistance(g.row, g.col, a.row, a.col) == 1) {
              a.armor += 45.0;
              effects.add(VisualEffect(
                type: VfxType.shield,
                row: a.visualRow,
                col: a.visualCol,
                radiusHex: 0.65,
                color: const Color(0xFFFACC15),
                duration: 0.45,
              ));
            }
          }
        }
      }

      // 3. Keeper (S4): shield adjacent allies (skip hardcoded shield when JSON bonus already grants it)
      final keepTier =
          specHandledStart.contains('keeper') ? 0 : (mechs['keeper'] ?? 0);
      final keeperJsonShield = jsonBonusByMech['keeper']?.shield ?? 0.0;
      if (keepTier > 0 && keeperJsonShield <= 0.0) {
        for (final k in allies.where((x) => hasMech(x, 'keeper'))) {
          final sh = 140.0 * keepTier * k.healingShieldMult;
          for (final a in allies) {
            if (HexGrid.hexDistance(k.row, k.col, a.row, a.col) <= 1) {
              a.shield += sh;
            }
          }
        }
      }

      // 4. Rebel (S3/S13): shield & damage amp per adjacent Rebel
      final rebTier =
          specHandledStart.contains('rebel') ? 0 : (mechs['rebel'] ?? 0);
      if (rebTier > 0) {
        final rebels = allies.where((x) => hasMech(x, 'rebel')).toList();
        for (final r in rebels) {
          final adj = rebels
              .where((o) => o.uid != r.uid && HexGrid.hexDistance(r.row, r.col, o.row, o.col) <= 1)
              .length;
          if (adj > 0) {
            r.shield += adj * 110.0 * rebTier;
            r.damageAmp += adj * 0.08 * rebTier;
          }
        }
      }

      // 5. Noble (S1): tier 1 buffs 1 random ally (+50 AR/MR), tier 2+ buffs ALL allies (+60 AR/MR + on-hit heal!)
      final nobleTier = mechs['s1_noble'] ?? 0;
      if (nobleTier > 0) {
        final targets = nobleTier >= 2
            ? allies
            : [allies[rng.nextInt(allies.length)]];
        final bonusRes = nobleTier >= 2 ? 60.0 : 50.0;
        for (final t in targets) {
          t.armor += bonusRes;
          t.mr += bonusRes;
          t.nobleBuffed = true;
          effects.add(VisualEffect(
            type: VfxType.runeCircle,
            row: t.visualRow,
            col: t.visualCol,
            radiusHex: 0.72,
            color: const Color(0xFFFDE047),
            duration: 0.55,
          ));
        }
      }

      // 6. Imperial (S1): tier 1 empowers 1 random Imperial (+100% dmg!), tier 2+ ALL Imperials!
      final impTier = mechs['s1_imperial'] ?? 0;
      if (impTier > 0) {
        final imps = allies.where((x) => x.traits.contains('imperial')).toList();
        if (imps.isNotEmpty) {
          final chosen = impTier >= 2 ? imps : [imps[rng.nextInt(imps.length)]];
          for (final c in chosen) {
            c.imperialEmpowered = true;
            c.damageAmp += 1.00;
            floatingTexts.add(FloatingText(
              text: 'ĐẾ CHẾ +100%!',
              row: c.visualRow,
              col: c.visualCol,
              color: const Color(0xFFEF4444),
            ));
          }
        }
      }

      // 7. Phantom (S1): curse 1 random enemy down to 20% max HP!
      if ((mechs['s1_phantom'] ?? 0) > 0 && enemies.isNotEmpty) {
        final target = enemies[rng.nextInt(enemies.length)];
        target.hp = max(1.0, min(target.hp, target.maxHp * 0.20));
        effects.add(VisualEffect(
          type: VfxType.executeMark,
          row: target.visualRow,
          col: target.visualCol,
          radiusHex: 1.0,
          color: const Color(0xFFA855F7),
          secondaryColor: const Color(0xFFE9D5FF),
          duration: 0.65,
        ));
        floatingTexts.add(FloatingText(
          text: 'NGUYỀN RỦ!',
          row: target.visualRow,
          col: target.visualCol,
          color: const Color(0xFFC084FC),
          isBig: true,
        ));
      }

      // 8. Hextech (S1): opening EMP chill wave on nearest enemy
      if ((mechs['s1_hextech'] ?? 0) > 0 && enemies.isNotEmpty) {
        final target = enemies[rng.nextInt(enemies.length)];
        applyCc(target, CcType.chill, 3.0);
        effects.add(VisualEffect(
          type: VfxType.ring,
          row: target.visualRow,
          col: target.visualCol,
          radiusHex: 1.3,
          color: const Color(0xFF38BDF8),
          duration: 0.45,
        ));
      }

      // 9. Scrap (S13): shield per equipped item
      final scrapTier = mechs['scrap'] ?? 0;
      if (scrapTier > 0) {
        final totalItems = allies.fold<int>(0, (s, u) => s + u.itemIds.length);
        for (final a in allies.where((x) => x.traits.contains('scrap'))) {
          a.shield += max(120.0, totalItems * 35.0 * scrapTier);
        }
      }

      // 10. Moonlight (S4) / Yordle 4★ (S9): star up lowest unit in combat!
      if ((mechs['moonlight'] ?? 0) > 0) {
        final mUnits = allies.where((x) => x.traits.contains('moonlight') || x.traits.contains('moonlit')).toList()
          ..sort((a, b) => a.starLevel.compareTo(b.starLevel));
        if (mUnits.isNotEmpty && mUnits.first.starLevel < 4) {
          _empowerStarInCombat(mUnits.first, floatingTexts, 'NGUYỆT TỘC ★+1');
        }
      }
      final y4Tier = mechs['yordle_4star'] ?? 0;
      if (y4Tier > 0) {
        final y3 = allies.where((x) => x.traits.contains('yordle') && x.starLevel == 3).toList();
        if (y3.isNotEmpty) {
          _empowerStarInCombat(y3.first, floatingTexts, 'YORDLE 4★!');
        }
      }

      // 11. Verdant (S5): CC immunity shield
      if ((mechs['verdant'] ?? 0) > 0) {
        for (final a in allies) {
          a.ccImmuneTimer = max(a.ccImmuneTimer, 4.0);
        }
      }

      // 12. Summon traits — authentic entity per season!
      final frontRow = team == 0 ? 4 : 3;
      if ((mechs['s1_elementalist'] ?? 0) > 0) {
        spawnSummon(
          team: team,
          name: 'Golem Đá Daisy',
          spriteKey: 'golem',
          row: frontRow,
          col: 3,
          hp: 2000.0 + stage * 220,
          ad: 85.0 + stage * 12,
          range: 1,
          color: const Color(0xFF94A3B8),
        );
      }

      final voidSumTier = mechs['void_summon'] ?? 0;
      if (voidSumTier > 0) {
        final (vName, vKey, vHp, vAd) = voidSumTier >= 3
            ? ('Baron Nashor', 'elder_dragon', 3200.0 + stage * 280, 140.0 + stage * 18)
            : voidSumTier >= 2
                ? ('Sứ Giả Khe Nứt', 'krug', 1750.0 + stage * 180, 88.0 + stage * 12)
                : ('Cua Hư Không', 'minion_melee', 850.0 + stage * 110, 52.0 + stage * 8);
        spawnSummon(
          team: team,
          name: vName,
          spriteKey: vKey,
          row: frontRow,
          col: 2,
          hp: vHp,
          ad: vAd,
          range: 1,
          color: const Color(0xFFA855F7),
        );
      }

      // v7.7.0: Set 9.5 Ixtal portal team bonus
      if (activePortalId == 'reg_ixtal') {
        for (final a in allies) {
          a.maxHp += 150.0;
          a.hp += 150.0;
          a.displayHp = a.maxHp;
          a.ap += 12.0;
          a.baseAttackSpeed = (a.baseAttackSpeed * 1.12).clamp(0.4, 3.8);
          a.attackSpeed = a.baseAttackSpeed;
        }
      }
      // v7.8.0: Set 4.5 Dragonsoul Blessing starts on 1 / 3 / 6 Dragonsoul allies (transfers on death)
      final dsTier = mechs['dragonsoul'] ?? 0;
      if (dsTier > 0) {
        final dsAllies = allies
            .where((u) => unitHasMechanic(u, 'dragonsoul', mechTraitIds))
            .toList()
          ..sort((a, b) {
            final sa = a.itemIds.length * 10 + a.starLevel * 5 + a.cost;
            final sb = b.itemIds.length * 10 + b.starLevel * 5 + b.cost;
            return sb.compareTo(sa);
          });
        final count = dsTier >= 3 ? 6 : (dsTier == 2 ? 3 : 1);
        final asMult = dsTier >= 3 ? 1.45 : (dsTier == 2 ? 1.25 : 1.15);
        final apAdd = dsTier >= 3 ? 75.0 : (dsTier == 2 ? 40.0 : 22.0);
        for (final u in dsAllies.take(count)) {
          u.traitCounters['dragonsoul_blessed'] = 1;
          u.baseAttackSpeed = (u.baseAttackSpeed * asMult).clamp(0.4, 3.8);
          u.attackSpeed = u.baseAttackSpeed;
          u.ap += apAdd;
        }
      }
      // v7.7.0: Set 5.5 Sentinel shield on strongest Sentinel
      final sentTier = mechs['sentinel_s5'] ?? 0;
      if (sentTier > 0) {
        final sents = allies.where((u) => unitHasMechanic(u, 'sentinel_s5', mechTraitIds)).toList();
        if (sents.isNotEmpty) {
          sents.sort((a, b) => b.maxHp.compareTo(a.maxHp));
          final sh = sentTier >= 3 ? 2000.0 : (sentTier == 2 ? 800.0 : 200.0);
          sents.first.shield += sh * sents.first.healingShieldMult;
        }
      }
      // v7.7.0: Set 5.5 Inanimate (Gwen Hallowed Mist) team DR aura
      if ((mechs['inanimate'] ?? 0) > 0) {
        for (final a in allies) {
          a.damageReduction = (a.damageReduction + 0.12).clamp(0.0, 0.65);
        }
      }
      // v7.7.0: Set 6.5 Debonair VIP bonus
      if ((mechs['debonair'] ?? 0) > 0) {
        final debs = allies.where((u) => unitHasMechanic(u, 'debonair', mechTraitIds)).toList();
        if (debs.isNotEmpty) {
          debs.sort((a, b) => b.cost.compareTo(a.cost));
          final vip = debs.first;
          final bonusHp = vip.maxHp * 0.30;
          vip.maxHp += bonusHp;
          vip.hp += bonusHp;
          vip.damageAmp += 0.25;
        }
      }
      // v7.7.0: Set 6.5 Mastermind (Silco) +40 mana to up to 2 allies
      if ((mechs['mastermind'] ?? 0) > 0) {
        final nonSilco = allies
            .where((u) => !unitHasMechanic(u, 'mastermind', mechTraitIds) && u.maxMana > 0)
            .toList()
          ..sort((a, b) => a.row.compareTo(b.row));
        for (final a in nonSilco.take(2)) {
          a.mana = min(a.maxMana, a.mana + 40.0);
        }
      }
      // v7.7.0: Set 7.5 Monolith DR to 3 frontline allies
      if ((mechs['monolith_s7'] ?? 0) > 0) {
        final front = allies.toList()
          ..sort((a, b) => team == 0 ? a.row.compareTo(b.row) : b.row.compareTo(a.row));
        for (final a in front.take(3)) {
          a.damageReduction = (a.damageReduction + 0.18).clamp(0.0, 0.65);
        }
      }
      // v7.7.0: Set 7.5 Prodigy Trainer summon
      if ((mechs['prodigy_s7'] ?? 0) > 0) {
        final backRow = team == 0 ? 7 : 0;
        spawnSummon(
          team: team,
          name: 'Huấn Luyện Viên',
          spriteKey: 'golem',
          row: backRow,
          col: 2,
          hp: 650.0 + stage * 110,
          ad: 48.0 + stage * 7,
          range: 3,
          color: const Color(0xFF38BDF8),
        );
      }
      // v7.7.0: Set 8.5 InfiniTeam portal clone(s)
      final infTier = mechs['infiniteam'] ?? 0;
      if (infTier > 0) {
        final infs = allies.where((u) => unitHasMechanic(u, 'infiniteam', mechTraitIds)).toList()
          ..sort((a, b) => b.cost.compareTo(a.cost));
        if (infs.isNotEmpty) {
          final cloneCount = infTier >= 2 ? 2 : 1;
          final mult = infTier >= 3 ? 0.90 : (infTier == 2 ? 0.60 : 0.50);
          for (int i = 0; i < cloneCount; i++) {
            final src = infs[i % infs.length];
            spawnSummon(
              team: team,
              name: '${src.name} (Vô Cực)',
              spriteKey: src.spriteArchetype,
              row: src.row,
              col: (src.col + i + 1) % 7,
              hp: src.maxHp * mult,
              ad: src.ad * mult,
              range: src.range,
              color: const Color(0xFFFACC15),
            );
          }
        }
      }
      // v7.7.0: Set 8.5 Riftwalker Zac summon
      if ((mechs['riftwalker'] ?? 0) > 0) {
        final rStarSum = allies
            .where((u) => unitHasMechanic(u, 'riftwalker', mechTraitIds))
            .fold<int>(0, (sum, u) => sum + u.starLevel);
        spawnSummon(
          team: team,
          name: 'Zac (Hư Không)',
          spriteKey: 'krug',
          row: frontRow,
          col: 4,
          hp: 1100.0 + rStarSum * 240 + stage * 130,
          ad: 70.0 + rStarSum * 12 + stage * 10,
          range: 1,
          color: const Color(0xFF7C3AED),
        );
      }

      final cultTier = mechs['cultist'] ?? 0;
      if (cultTier > 0) {
        spawnSummon(
          team: team,
          name: cultTier >= 3 ? 'Galio Chúa Quỷ' : 'Galio',
          spriteKey: 'golem',
          row: frontRow,
          col: 4,
          hp: 1000.0 * cultTier + stage * 150,
          ad: 65.0 * cultTier + stage * 10,
          range: 1,
          color: const Color(0xFFEF4444),
        );
      }

      final abomTier = mechs['abomination'] ?? 0;
      if (abomTier > 0) {
        spawnSummon(
          team: team,
          name: 'Thây Ma',
          spriteKey: 'krug',
          row: frontRow,
          col: 4,
          hp: 1050.0 * abomTier + stage * 140,
          ad: 70.0 * abomTier + stage * 10,
          range: 1,
          color: const Color(0xFF10B981),
        );
      }

      final roseTier = mechs['black_rose'] ?? 0;
      if (roseTier > 0) {
        spawnSummon(
          team: team,
          name: 'Sion Xiềng Xích',
          spriteKey: 'golem',
          row: frontRow,
          col: 3,
          hp: 1200.0 * roseTier + stage * 160,
          ad: 72.0 * roseTier + stage * 10,
          range: 1,
          color: const Color(0xFF9333EA),
        );
      }

      final mechTier = mechs['mecha_prime'] ?? 0;
      if (mechTier > 0) {
        spawnSummon(
          team: team,
          name: 'Đại Chiến Giáp',
          spriteKey: 'mech_bear',
          row: frontRow,
          col: 3,
          hp: 1400.0 * mechTier + stage * 180,
          ad: 78.0 * mechTier + stage * 12,
          range: 1,
          color: const Color(0xFFF59E0B),
        );
      }

      final eldTier = mechs['eldritch'] ?? 0;
      if (eldTier > 0) {
        spawnSummon(
          team: team,
          name: 'Thần Cổ Đại',
          spriteKey: 'mech_dragon',
          row: frontRow,
          col: 3,
          hp: 1150.0 * eldTier + stage * 160,
          ad: 68.0 * eldTier + stage * 10,
          range: 1,
          color: const Color(0xFF6366F1),
        );
      }

      final countryTier = mechs['country'] ?? 0;
      if (countryTier > 0) {
        spawnSummon(
          team: team,
          name: 'Chiến Mã Ác Quỷ',
          spriteKey: 'wolf',
          row: frontRow,
          col: 4,
          hp: 950.0 * countryTier + stage * 130,
          ad: 64.0 * countryTier + stage * 10,
          range: 1,
          color: const Color(0xFFF97316),
        );
      }

      final nitroTier = mechs['nitro'] ?? 0;
      if (nitroTier > 0) {
        spawnSummon(
          team: team,
          name: 'Robot T-Hex',
          spriteKey: 'mech_dragon',
          row: frontRow,
          col: 2,
          hp: 1000.0 * nitroTier + stage * 140,
          ad: 62.0 * nitroTier + stage * 10,
          range: 2,
          color: const Color(0xFF06B6D4),
        );
      }

      final storyTier = mechs['storyweaver'] ?? 0;
      if (storyTier > 0) {
        spawnSummon(
          team: team,
          name: 'Anh Hùng Kayle',
          spriteKey: 'turret',
          row: team == 0 ? 6 : 1,
          col: 3,
          hp: 750.0 * storyTier + stage * 110,
          ad: 58.0 * storyTier + stage * 9,
          range: 3,
          color: const Color(0xFFFACC15),
        );
      }

      final trTier = mechs['trainer'] ?? 0;
      if (trTier > 0) {
        spawnSummon(
          team: team,
          name: 'Nomsy',
          spriteKey: 'mech_dragon',
          row: team == 0 ? 5 : 2,
          col: 3,
          hp: 780.0 * trTier + stage * 110,
          ad: 55.0 * trTier + stage * 9,
          range: 3,
          color: const Color(0xFFFB923C),
        );
      }

      // Set 2 Mountain: random ally gains 1500 Stoneshield at combat start
      if ((mechs['mountain'] ?? 0) > 0 && allies.isNotEmpty) {
        final target = allies[rng.nextInt(allies.length)];
        target.shield += 1500.0;
        floatingTexts.add(FloatingText(
          text: 'KHIÊN ĐÁ +1500',
          row: target.visualRow,
          col: target.visualCol,
          color: const Color(0xFFD97706),
        ));
      }

      // Set 2 Woodland: clone 1 (tier 1) or all (tier 2) Woodland units
      final woodTier = mechs['woodland'] ?? 0;
      if (woodTier > 0) {
        final woods = allies.where((x) => x.traits.contains('woodland')).toList();
        if (woods.isNotEmpty) {
          final targets = woodTier >= 2 ? woods : [woods[rng.nextInt(woods.length)]];
          for (final w in targets) {
            spawnSummon(
              team: team,
              name: '${w.name} (Sao)',
              spriteKey: 'jade_statue',
              row: frontRow,
              col: w.col,
              hp: w.maxHp * 0.85,
              ad: w.ad * 0.85,
              range: w.range,
              color: const Color(0xFF22C55E),
            );
          }
        }
      }

      // Set 19 Emo (Amumu): bonus AR/MR if isolated at combat start
      if ((mechs['emo_s19'] ?? 0) > 0) {
        for (final u in allies.where((x) => x.traits.contains('emo'))) {
          final hasAdj = allies.any(
            (a) => a.uid != u.uid && HexGrid.hexDistance(u.row, u.col, a.row, a.col) == 1,
          );
          if (!hasAdj) {
            final res = u.starLevel >= 3 ? 55.0 : (u.starLevel == 2 ? 40.0 : 25.0);
            u.armor += res;
            u.mr += res;
            floatingTexts.add(FloatingText(
              text: 'EMO +${res.toInt()} GIẤP/KP',
              row: u.visualRow,
              col: u.visualCol,
              color: const Color(0xFF6366F1),
            ));
          }
        }
      }

      // Set 19 Boy Band (Rakan): accompanied by 2 clones (50% HP, 30% dmg)
      if ((mechs['boy_band'] ?? 0) > 0) {
        final rakans = allies.where((x) => x.traits.contains('boy_band')).toList();
        if (rakans.isNotEmpty) {
          final r = rakans.first;
          for (int i = 0; i < 2; i++) {
            spawnSummon(
              team: team,
              name: 'Phân thân Rakan',
              spriteKey: 'minion_melee',
              row: frontRow,
              col: (r.col + (i == 0 ? -1 : 1)).clamp(0, HexGrid.cols - 1),
              hp: r.maxHp * 0.50,
              ad: r.ad * 0.30,
              range: max(1, r.range),
              color: const Color(0xFFEC4899),
            );
          }
        }
      }

      // Set 19 Beach Pop: adjacent instrument empower shield
      final bpTier = mechs['beach_pop'] ?? 0;
      if (bpTier > 0) {
        for (final a in allies.where((x) => x.traits.contains('beach_pop'))) {
          a.shield += 140.0 * bpTier;
        }
      }

      // Set 19 R&B (Mel & Rell): damage reduction / link shield
      final rnbTier = mechs['rnb'] ?? 0;
      if (rnbTier > 0) {
        for (final a in allies) {
          a.damageReduction = (a.damageReduction + 0.08 * rnbTier).clamp(0.0, 0.65);
        }
      }

      // Set 18 Lunar: Lunar units & adjacent allies gain AS + AP (Lunar units gain 2x!)
      final s18LunarTier = mechs['s18_lunar'] ?? 0;
      if (s18LunarTier > 0) {
        final lunars = allies.where((x) => x.traits.contains('lunar')).toList();
        final apBonus = 7.0 + (s18LunarTier - 1) * 4.5;
        final asBonus = 0.08 + (s18LunarTier - 1) * 0.04;
        final buffed = <String>{};
        for (final l in lunars) {
          if (buffed.add(l.uid)) {
            l.ap += apBonus * 2.0;
            l.baseAttackSpeed = min(4.5, l.baseAttackSpeed * (1.0 + asBonus * 2.0));
          }
          for (final a in allies) {
            if (a.uid != l.uid &&
                HexGrid.hexDistance(l.row, l.col, a.row, a.col) == 1 &&
                buffed.add(a.uid)) {
              a.ap += apBonus;
              a.baseAttackSpeed = min(4.5, a.baseAttackSpeed * (1.0 + asBonus));
            }
          }
        }
      }

      // Coven (S5/S18): designate Coven Leader closest to center of Coven units
      if ((mechs['coven'] ?? 0) > 0) {
        final covens = allies.where((x) => x.traits.contains('coven')).toList();
        if (covens.isNotEmpty) {
          final leader = covens.reduce((a, b) =>
              (a.itemIds.length > b.itemIds.length || (a.itemIds.length == b.itemIds.length && a.cost >= b.cost))
                  ? a
                  : b);
          leader.covenLeader = true;
          leader.ap += 35.0;
          floatingTexts.add(FloatingText(
            text: 'THỦ LĨNH TIÊN',
            row: leader.visualRow,
            col: leader.visualCol,
            color: const Color(0xFFC084FC),
          ));
        }
      }

      // Set 19 K/DA tier 7 (21 stars): GIRLS! empower all K/DA units to 4-star strength!
      if ((mechs['kda'] ?? 0) >= 7) {
        for (final k in allies.where((x) => x.kdaTier >= 7)) {
          _empowerStarInCombat(k, floatingTexts, 'K/DA 4★!');
        }
      }

      // S4 Emperor (Azir): summons 2 Sand Soldiers!
      if ((mechs['emperor'] ?? 0) > 0) {
        for (int i = 0; i < 2; i++) {
          spawnSummon(
            team: team,
            name: 'Lính Cát',
            spriteKey: 'minion_melee',
            row: frontRow,
            col: (i == 0 ? 1 : 5),
            hp: 420.0 + stage * 90,
            ad: 30.0 + stage * 6,
            range: 1,
            color: const Color(0xFFFACC15),
          );
        }
      }

      // S19 Illbeats (Illaoi): summons 2 Spirit Tentacles!
      if ((mechs['illbeats'] ?? 0) > 0) {
        for (int i = 0; i < 2; i++) {
          spawnSummon(
            team: team,
            name: 'Xúc Tu Illbeats',
            spriteKey: 'krug',
            row: frontRow,
            col: (i == 0 ? 2 : 4),
            hp: 650.0 + stage * 130,
            ad: 48.0 + stage * 8,
            range: 1,
            color: const Color(0xFF14B8A6),
          );
        }
      }

      // S6 Cuddly (Yuumi): shields nearest ally at combat start
      if ((mechs['cuddly'] ?? 0) > 0 && allies.length >= 2) {
        final target = allies.firstWhere(
          (a) => !a.traits.contains('cuddly'),
          orElse: () => allies.first,
        );
        target.shield += 260.0 * target.healingShieldMult;
      }

      // S7 Legend: absorbs essence from adjacent ally (+HP/AR/MR/AP)
      if ((mechs['legend'] ?? 0) > 0) {
        for (final leg in allies.where((x) => x.traits.contains('legend'))) {
          leg.maxHp += 320.0;
          leg.hp = leg.maxHp;
          leg.displayHp = leg.maxHp;
          leg.armor += 25.0;
          leg.mr += 25.0;
          leg.ap += 35.0;
        }
      }

      // S7 Dragonmancer: empowers highest-cost Dragonmancer carry
      final dmHeroTier = mechs['dragonmancer'] ?? 0;
      if (dmHeroTier > 0) {
        final dmUnits = allies.where((x) => x.traits.contains('dragonmancer')).toList()
          ..sort((a, b) => b.cost.compareTo(a.cost));
        if (dmUnits.isNotEmpty) {
          final hero = dmUnits.first;
          hero.maxHp += 260.0 * dmHeroTier;
          hero.hp = hero.maxHp;
          hero.displayHp = hero.maxHp;
          hero.ap += 28.0 * dmHeroTier;
        }
      }

      // S10 Superfan: empowers strongest carry (Chosen or highest cost)
      final sfStartTier = mechs['superfan'] ?? 0;
      if (sfStartTier > 0 && allies.isNotEmpty) {
        final carry = allies.reduce((a, b) =>
            (a.isChosen && !b.isChosen) || (!b.isChosen && a.cost >= b.cost) ? a : b);
        carry.maxHp += 180.0 * sfStartTier;
        carry.hp = carry.maxHp;
        carry.displayHp = carry.maxHp;
        carry.damageAmp += 0.10 * sfStartTier;
      }

      // S9/S16 Demacia: grants radiant armor/MR aura to top Demacian(s)
      final demStartTier = mechs['demacia'] ?? 0;
      if (demStartTier > 0) {
        final dems = allies.where((x) => x.traits.contains('demacia')).toList()
          ..sort((a, b) => b.starLevel.compareTo(a.starLevel));
        for (final d in dems.take(demStartTier >= 2 ? 2 : 1)) {
          d.armor += 35.0;
          d.mr += 35.0;
          d.shield += 180.0 * d.healingShieldMult;
        }
      }

      // S2/S18 Summoner: spawns a spirit companion & buffs team summons
      final sumStartTier = mechs['summoner'] ?? 0;
      if (sumStartTier > 0) {
        spawnSummon(
          team: team,
          name: 'Tinh Linh Triệu Hồi',
          spriteKey: 'jade_statue',
          row: team == 0 ? 5 : 2,
          col: 3,
          hp: 580.0 * sumStartTier + stage * 100,
          ad: 44.0 * sumStartTier + stage * 7,
          range: 2,
          color: const Color(0xFF34D399),
        );
      }

      // --- v7.0 Start-of-combat summons & special positioning/bond traits ---
      if ((mechs['technogenius'] ?? 0) > 0) {
        spawnSummon(
          team: team,
          name: 'Ụ Súng Tối Tân',
          spriteKey: 'turret',
          row: team == 0 ? 6 : 1,
          col: 2,
          hp: 650.0 + stage * 140,
          ad: 58.0 + stage * 12,
          range: 4,
          color: const Color(0xFFFACC15),
        );
      }
      if ((mechs['dark_child'] ?? 0) > 0) {
        spawnSummon(
          team: team,
          name: 'Tibbers',
          spriteKey: 'mech_bear',
          row: team == 0 ? 4 : 3,
          col: 3,
          hp: 1050.0 + stage * 210,
          ad: 70.0 + stage * 14,
          range: 1,
          color: const Color(0xFFEF4444),
        );
      }
      if ((mechs['emperor'] ?? 0) > 0) {
        for (int i = 0; i < 2; i++) {
          spawnSummon(
            team: team,
            name: 'Lính Cát',
            spriteKey: 'jade_statue',
            row: team == 0 ? 4 : 3,
            col: (2 + i * 2).clamp(0, HexGrid.cols - 1),
            hp: 520.0 + stage * 110,
            ad: 0,
            range: 0,
            color: const Color(0xFFF59E0B),
          );
        }
      }
      final mightyMechTier = mechs['mighty_mech'] ?? 0;
      if (mightyMechTier > 0) {
        spawnSummon(
          team: team,
          name: 'Robot Đại Cơ Giáp',
          spriteKey: mightyMechTier >= 2 ? 'mech_dragon' : 'mech_bear',
          row: team == 0 ? 4 : 3,
          col: 3,
          hp: 850.0 * mightyMechTier + stage * 190,
          ad: 62.0 * mightyMechTier + stage * 14,
          range: 1,
          color: const Color(0xFF38BDF8),
        );
      }
      if ((mechs['monster_trainer'] ?? 0) > 0) {
        spawnSummon(
          team: team,
          name: 'Quái Vật Đồng Hành',
          spriteKey: 'mech_bear',
          row: team == 0 ? 4 : 3,
          col: 4,
          hp: 760.0 + stage * 150,
          ad: 58.0 + stage * 11,
          range: 2,
          color: const Color(0xFF22C55E),
        );
      }
      if ((mechs['best_friends'] ?? 0) > 0) {
        spawnSummon(
          team: team,
          name: 'Yuumi',
          spriteKey: 'jade_statue',
          row: team == 0 ? 6 : 1,
          col: 4,
          hp: 450.0 + stage * 80,
          ad: 34.0 + stage * 7,
          range: 3,
          color: const Color(0xFFF472B6),
        );
      }
      if ((mechs['bulwark'] ?? 0) > 0 || (mechs['shepherd'] ?? 0) > 0) {
        spawnSummon(
          team: team,
          name: (mechs['bulwark'] ?? 0) > 0 ? 'Di Vật Chiến Lũy' : 'Liên Kết Tinh Tú',
          spriteKey: 'jade_statue',
          row: team == 0 ? 4 : 3,
          col: 2,
          hp: 620.0 + stage * 120,
          ad: 32.0 + stage * 5,
          range: 2,
          color: const Color(0xFF60A5FA),
        );
        for (final a in allies) {
          a.shield += 160.0 * a.healingShieldMult;
        }
      }
      if ((mechs['corrupted'] ?? 0) > 0) {
        for (final a in allies.where((x) => x.traits.contains('corrupted'))) {
          a.ap += 35.0;
          a.shield += 180.0 * a.healingShieldMult;
        }
      }
      if ((mechs['gadgeteen'] ?? 0) > 0) {
        final gt = mechs['gadgeteen']!;
        for (final a in allies.where((x) => x.traits.contains('gadgeteen'))) {
          a.damageAmp += 0.08 * gt;
          a.damageReduction = (a.damageReduction + 0.06 * gt).clamp(0.0, 0.65);
        }
      }
      if ((mechs['emerald_aspect'] ?? 0) > 0 && allies.length >= 2) {
        final sorted = List<CombatUnit>.from(allies)
          ..sort((a, b) => b.maxHp.compareTo(a.maxHp));
        sorted[0].armor += 35;
        sorted[0].mr += 35;
        sorted[1].shield += 260.0 * sorted[1].healingShieldMult;
        sorted[1].lifesteal = (sorted[1].lifesteal + 0.15).clamp(0.0, 0.65);
      }
      if ((mechs['lovers'] ?? 0) > 0) {
        for (final a in allies.where((x) => x.traits.contains('lovers'))) {
          final isFront = team == 0 ? a.row <= 5 : a.row >= 2;
          if (isFront) {
            a.shield += 260.0 * a.healingShieldMult;
          } else {
            a.ap += 28.0;
          }
        }
      }
      if ((mechs['stargazer'] ?? 0) > 0) {
        for (final a in allies) {
          a.ap += 14.0;
          a.baseAttackSpeed = (a.baseAttackSpeed * 1.10).clamp(0.4, 3.8);
          a.attackSpeed = a.baseAttackSpeed;
        }
      }
      if ((mechs['tango'] ?? 0) > 0 && allies.length >= 2) {
        final sorted = List<CombatUnit>.from(allies)
          ..sort((a, b) => b.ad.compareTo(a.ad));
        sorted[0].asBuffAmount = max(sorted[0].asBuffAmount, 0.25);
        sorted[0].asBuffTimer = max(sorted[0].asBuffTimer, 8.0);
        sorted[1].asBuffAmount = max(sorted[1].asBuffAmount, 0.25);
        sorted[1].asBuffTimer = max(sorted[1].asBuffTimer, 8.0);
      }
      // v7.3.0: Doomer & Eradicator (S17) shred & sunder all enemies at combat start
      if ((mechs['doomer'] ?? 0) > 0 || (mechs['eradicator'] ?? 0) > 0) {
        for (final e in enemies) {
          e.sunderTimer = max(e.sunderTimer, 6.0);
          e.shredTimer = max(e.shredTimer, 6.0);
        }
      }
      // v7.3.0: Windblessed (S19 Janna) knocks up 1 random enemy for 1.5s at start
      if ((mechs['windblessed'] ?? 0) > 0 && enemies.isNotEmpty) {
        final target = enemies[rng.nextInt(enemies.length)];
        applyCc(target, CcType.knockup, 1.5);
      }
      // v7.3.0: Supers (S8) teamwide damage amp scaling with number of 3★ units
      if ((mechs['supers'] ?? 0) > 0) {
        final threeStarCnt = allies.where((a) => a.starLevel >= 3).length;
        final ampGain = (0.08 + 0.03 * threeStarCnt).clamp(0.08, 0.35);
        for (final a in allies) {
          a.damageAmp += ampGain;
        }
      }
      // v7.3.0: Rosemother (S15) / Thornmaiden (S18) / Greenfather (S18) helper summons
      if ((mechs['rosemother'] ?? 0) > 0 || (mechs['thornmaiden'] ?? 0) > 0) {
        final anchor = allies.first;
        spawnSummon(
          team: team,
          name: 'Cây Gai',
          spriteKey: 'jade_statue',
          row: anchor.row,
          col: anchor.col,
          hp: 340.0,
          ad: 42.0,
          range: 3,
          color: const Color(0xFF4ADE80),
        );
      }
      if ((mechs['greenfather'] ?? 0) > 0) {
        final anchor = allies.first;
        spawnSummon(
          team: team,
          name: 'Daisy',
          spriteKey: 'mech_bear',
          row: anchor.row,
          col: anchor.col,
          hp: 850.0,
          ad: 65.0,
          range: 1,
          color: const Color(0xFF22C55E),
        );
      }
    }
  }

  /// Periodic trait tick executed during combat simulation (every frame for alive units).
  static void applyPeriodicTick({
    required double dt,
    required List<CombatUnit> units,
    required Map<int, Map<String, int>> teamMechanics,
    required Map<String, Set<String>> mechTraitIds,
    required void Function(CombatUnit attacker, CombatUnit target, double dmg,
            {required bool isMagic, bool canCrit, bool isTrue})
        applyDamage,
    required void Function(CombatUnit caster, CombatUnit target, double amount) healUnit,
    required List<VisualEffect> effects,
    required List<FloatingText> floatingTexts,
  }) {
    for (final u in units) {
      if (!u.alive || u.isPvE) continue;
      final tm = teamMechanics[u.team] ?? const {};
      bool hasMech(String mk) => unitHasMechanic(u, mk, mechTraitIds);

      // Dynamo (S14): team mana every 3s, Dynamo units get double
      final dynTier = tm['dynamo'] ?? 0;
      if (dynTier > 0) {
        final rem = (u.traitTimers['dynamo'] ?? 3.0) - dt;
        if (rem <= 0) {
          u.traitTimers['dynamo'] = 3.0;
          final gain = (4.0 * dynTier) * (hasMech('dynamo') ? 2.0 : 1.0);
          u.mana = min(u.maxMana, u.mana + gain);
        } else {
          u.traitTimers['dynamo'] = rem;
        }
      }

      // Ionia (S9/S16): spirit surge every 4s
      final ioTier = tm['ionia'] ?? 0;
      if (ioTier > 0 && hasMech('ionia')) {
        final rem = (u.traitTimers['ionia'] ?? 4.0) - dt;
        if (rem <= 0) {
          u.traitTimers['ionia'] = 4.0;
          u.mana = min(u.maxMana, u.mana + 12.0 * ioTier);
          u.asBuffAmount = max(u.asBuffAmount, 0.20 * ioTier);
          u.asBuffTimer = max(u.asBuffTimer, 2.5);
        } else {
          u.traitTimers['ionia'] = rem;
        }
      }

      // Portal (S12): periodic dimensional bolt every 3.5s
      final portTier = tm['portal'] ?? 0;
      if (portTier > 0 && hasMech('portal')) {
        final rem = (u.traitTimers['portal'] ?? 3.5) - dt;
        if (rem <= 0) {
          u.traitTimers['portal'] = 3.5;
          final enemy = units.where((e) => e.alive && e.team != u.team).firstOrNull;
          if (enemy != null) {
            applyDamage(u, enemy, 85.0 * portTier, isMagic: true);
            effects.add(VisualEffect(
              type: VfxType.orbPop,
              row: enemy.visualRow,
              col: enemy.visualCol,
              radiusHex: 0.75,
              color: const Color(0xFF60A5FA),
              duration: 0.30,
            ));
          }
        } else {
          u.traitTimers['portal'] = rem;
        }
      }

      // Wraith (S15): every 4s strike 3 nearest enemies
      final wrTier = tm['wraith'] ?? 0;
      if (wrTier > 0 && hasMech('wraith')) {
        final rem = (u.traitTimers['wraith'] ?? 4.0) - dt;
        if (rem <= 0) {
          u.traitTimers['wraith'] = 4.0;
          final enemies = units.where((e) => e.alive && e.team != u.team).toList()
            ..sort((a, b) => HexGrid.hexDistance(u.row, u.col, a.row, a.col)
                .compareTo(HexGrid.hexDistance(u.row, u.col, b.row, b.col)));
          for (final e in enemies.take(3)) {
            applyDamage(u, e, 70.0 * wrTier, isMagic: true);
          }
        } else {
          u.traitTimers['wraith'] = rem;
        }
      }

      // Solar (S18): burn nearby enemies & regen every 2.5s
      final solTier = tm['solar'] ?? 0;
      if (solTier > 0 && hasMech('solar')) {
        final rem = (u.traitTimers['solar'] ?? 2.5) - dt;
        if (rem <= 0) {
          u.traitTimers['solar'] = 2.5;
          healUnit(u, u, u.maxHp * 0.04 * solTier);
          for (final e in units.where((x) =>
              x.alive &&
              x.team != u.team &&
              HexGrid.hexDistance(u.row, u.col, x.row, x.col) <= 2)) {
            e.burnTimer = max(e.burnTimer, 3.0);
            applyDamage(u, e, 45.0 * solTier, isMagic: true);
          }
        } else {
          u.traitTimers['solar'] = rem;
        }
      }

      // Marksman (S14): after 8s double bonus AD once
      final mkTier = tm['stack_marksman'] ?? 0;
      if (mkTier > 0 &&
          hasMech('stack_marksman') &&
          (u.traitCounters['marksman_8s'] ?? 0) == 0) {
        final rem = (u.traitTimers['marksman_8s'] ?? 8.0) - dt;
        if (rem <= 0) {
          u.traitCounters['marksman_8s'] = 1;
          u.ad *= (1.0 + 0.16 * mkTier);
        } else {
          u.traitTimers['marksman_8s'] = rem;
        }
      }

      // Rebel (S3/S13): after 8s shield & damage amp burst
      final rebTier = tm['rebel'] ?? 0;
      if (rebTier > 0 &&
          hasMech('rebel') &&
          (u.traitCounters['rebel_8s'] ?? 0) == 0) {
        final rem = (u.traitTimers['rebel_8s'] ?? 8.0) - dt;
        if (rem <= 0) {
          u.traitCounters['rebel_8s'] = 1;
          u.shield += u.maxHp * 0.18 * rebTier * u.healingShieldMult;
          u.damageAmp += 0.12 * rebTier;
        } else {
          u.traitTimers['rebel_8s'] = rem;
        }
      }

      // Space Groove (S17): periodic heal & AS while dancing
      final sgvTier = tm['space_groove'] ?? 0;
      if (sgvTier > 0 && hasMech('space_groove')) {
        final rem = (u.traitTimers['space_groove'] ?? 3.0) - dt;
        if (rem <= 0) {
          u.traitTimers['space_groove'] = 3.0;
          healUnit(u, u, u.maxHp * 0.05 * sgvTier);
          u.asBuffAmount = max(u.asBuffAmount, 0.15 * sgvTier);
          u.asBuffTimer = max(u.asBuffTimer, 2.5);
        } else {
          u.traitTimers['space_groove'] = rem;
        }
      }

      // Soul Fighter (S15): ramp AD/AP every 2s up to 8 stacks
      final sfTier = tm['stack_soul_fighter'] ?? 0;
      if (sfTier > 0 && hasMech('stack_soul_fighter')) {
        final stks = u.traitCounters['sf_stacks'] ?? 0;
        if (stks < 8) {
          final rem = (u.traitTimers['sf'] ?? 2.0) - dt;
          if (rem <= 0) {
            u.traitTimers['sf'] = 2.0;
            u.traitCounters['sf_stacks'] = stks + 1;
            u.ad += 4.0 * sfTier;
            u.ap += 5.0 * sfTier;
          } else {
            u.traitTimers['sf'] = rem;
          }
        }
      }

      // Classical (S19): +1% damage amp every 1.5s
      if ((tm['classical'] ?? 0) > 0 && hasMech('classical')) {
        final rem = (u.traitTimers['classical'] ?? 1.5) - dt;
        if (rem <= 0) {
          u.traitTimers['classical'] = 1.5;
          u.damageAmp += 0.02;
        } else {
          u.traitTimers['classical'] = rem;
        }
      }

      // Riftscourge (S16): Baron empowers after 8s
      if ((tm['riftscourge'] ?? 0) > 0 &&
          hasMech('riftscourge') &&
          (u.traitCounters['rift_8s'] ?? 0) == 0) {
        final rem = (u.traitTimers['rift_8s'] ?? 8.0) - dt;
        if (rem <= 0) {
          u.traitCounters['rift_8s'] = 1;
          u.damageAmp += 0.30;
          u.modelScale = max(u.modelScale, 1.25);
          floatingTexts.add(FloatingText(
            text: 'VÙNG HƯ KHÔNG!',
            row: u.visualRow - 0.15,
            col: u.visualCol,
            color: const Color(0xFFC084FC),
            isBig: true,
          ));
        } else {
          u.traitTimers['rift_8s'] = rem;
        }
      }

      // EDM (S10/S19): periodic mini-cast pulse every 4s
      final edmTier = tm['edm'] ?? 0;
      if (edmTier > 0 && hasMech('edm')) {
        final rem = (u.traitTimers['edm'] ?? 4.0) - dt;
        if (rem <= 0) {
          u.traitTimers['edm'] = 4.0;
          final enemy = units.where((e) => e.alive && e.team != u.team).firstOrNull;
          if (enemy != null) {
            applyDamage(u, enemy, 65.0 * edmTier, isMagic: true);
          }
        } else {
          u.traitTimers['edm'] = rem;
        }
      }

      // v7.2.0: Renewer (S5) heal % maxHp every 1s (if full HP -> restore % maxMana!)
      final renTier = tm['renewer'] ?? 0;
      if (renTier > 0 && hasMech('renewer')) {
        final rem = (u.traitTimers['renewer'] ?? 1.0) - dt;
        if (rem <= 0) {
          u.traitTimers['renewer'] = 1.0;
          final pct = switch (renTier) {
            1 => 0.03,
            2 => 0.06,
            _ => 0.10,
          };
          if (u.hp >= u.maxHp - 1.0 && u.maxMana > 0) {
            u.mana = min(u.maxMana, u.mana + u.maxMana * pct);
          } else {
            healUnit(u, u, u.maxHp * pct);
          }
        } else {
          u.traitTimers['renewer'] = rem;
        }
      }

      // v7.2.0: Sureshot (S8) gain stacking % base AD every 1s
      final sureTier = tm['sureshot'] ?? 0;
      if (sureTier > 0 && hasMech('sureshot')) {
        final rem = (u.traitTimers['sureshot'] ?? 1.0) - dt;
        if (rem <= 0) {
          u.traitTimers['sureshot'] = 1.0;
          final pct = switch (sureTier) {
            1 => 0.06,
            2 => 0.11,
            3 => 0.16,
            _ => 0.24,
          };
          u.ad += u.baseAd * pct;
        } else {
          u.traitTimers['sureshot'] = rem;
        }
      }

      // v7.3.0: Civilian (S8) while alive grants +5*tier mana to all alive allies every 2.5s
      final civTier = tm['civilian'] ?? 0;
      if (civTier > 0 && hasMech('civilian')) {
        final rem = (u.traitTimers['civilian'] ?? 2.5) - dt;
        if (rem <= 0) {
          u.traitTimers['civilian'] = 2.5;
          final manaGain = 5.0 * civTier;
          for (final a in units.where((x) => x.alive && x.team == u.team && x.maxMana > 0)) {
            a.mana = min(a.maxMana, a.mana + manaGain);
          }
        } else {
          u.traitTimers['civilian'] = rem;
        }
      }

      // v7.3.0: Anima Squad (S14) fires weapon volley every 4s
      final animaTier = tm['anima_squad_s14'] ?? 0;
      if (animaTier > 0 && hasMech('anima_squad_s14')) {
        final rem = (u.traitTimers['anima_squad_s14'] ?? 4.0) - dt;
        if (rem <= 0) {
          u.traitTimers['anima_squad_s14'] = 4.0;
          final enemies = units.where((e) => e.alive && e.team != u.team).toList();
          if (enemies.isNotEmpty) {
            final target = enemies[u.attackCount % enemies.length];
            applyDamage(u, target, 75.0 * animaTier, isMagic: true);
            effects.add(VisualEffect(
              type: VfxType.burst,
              row: target.visualRow,
              col: target.visualCol,
              radiusHex: 0.85,
              color: const Color(0xFF38BDF8),
              duration: 0.28,
            ));
          }
        } else {
          u.traitTimers['anima_squad_s14'] = rem;
        }
      }

      // v7.7.0: Set 9.5 Bilgewater periodic cannonball barrage
      final bwTier = tm['bilgewater_s9'] ?? 0;
      if (bwTier > 0 && hasMech('bilgewater_s9')) {
        final rem = (u.traitTimers['bilgewater_s9'] ?? 2.0) - dt;
        if (rem <= 0) {
          u.traitTimers['bilgewater_s9'] = 2.0;
          final enemies = units.where((e) => e.alive && e.team != u.team).toList();
          if (enemies.isNotEmpty) {
            final target = enemies[u.attackCount % enemies.length];
            final dmg = switch (bwTier) {
              1 => 140.0,
              2 => 300.0,
              3 => 525.0,
              _ => 1000.0,
            };
            applyDamage(u, target, dmg, isMagic: false);
            effects.add(VisualEffect(
              type: VfxType.burst,
              row: target.visualRow,
              col: target.visualCol,
              radiusHex: 0.9,
              color: const Color(0xFFF97316),
              duration: 0.30,
            ));
          }
        } else {
          u.traitTimers['bilgewater_s9'] = rem;
        }
      }
    }
  }

  /// On-attack trait effects (gunner AD stacks, lasercorps drones, boombot missiles, bees, ghostly).
  static void applyOnAttack({
    required CombatUnit attacker,
    required CombatUnit target,
    required List<CombatUnit> units,
    required Map<String, int> teamMechs,
    required Map<String, Set<String>> mechTraitIds,
    List<ActiveTraitMechanic> activeSpecs = const [],
    required void Function(CombatUnit attacker, CombatUnit target, double dmg,
            {required bool isMagic, bool canCrit, bool isTrue})
        applyDamage,
    required void Function(CombatUnit caster, CombatUnit target, double amount) healUnit,
    required List<VisualEffect> effects,
  }) {
    bool hasMech(String mk) => unitHasMechanic(attacker, mk, mechTraitIds);

    final gunTier = teamMechs['stack_gunner_ad'] ?? 0;
    if (gunTier > 0 && hasMech('stack_gunner_ad')) {
      final stks = attacker.traitCounters['gun_ad'] ?? 0;
      if (stks < 8) {
        attacker.traitCounters['gun_ad'] = stks + 1;
        attacker.ad += 5.0 * gunTier;
      }
    }
    final lcTier = teamMechs['lasercorps'] ?? 0;
    if (lcTier > 0 && hasMech('lasercorps') && target.alive) {
      applyDamage(attacker, target, 32.0 * lcTier, isMagic: true);
    }
    final ssTier = teamMechs['spellslinger'] ?? 0;
    if (ssTier > 0 && hasMech('spellslinger') && attacker.attackCount % 3 == 0 && target.alive) {
      applyDamage(attacker, target, 70.0 * ssTier * (attacker.ap / 100.0), isMagic: true);
    }
    final honeyTier = teamMechs['honeymancy'] ?? 0;
    if (honeyTier > 0 && hasMech('honeymancy') && target.alive) {
      final bees = max(1, attacker.beeCount);
      applyDamage(attacker, target, 14.0 * bees * honeyTier, isMagic: true);
    }
    final boomTier = teamMechs['boombot'] ?? 0;
    if (boomTier > 0 && hasMech('boombot') && attacker.attackCount % 4 == 0 && target.alive) {
      applyDamage(attacker, target, 110.0 * boomTier, isMagic: true);
      effects.add(VisualEffect(
        type: VfxType.burst,
        row: target.visualRow,
        col: target.visualCol,
        radiusHex: 0.75,
        color: const Color(0xFFF97316),
        duration: 0.25,
      ));
    }
    final ghTier = teamMechs['ghostly'] ?? 0;
    if (ghTier > 0 && hasMech('ghostly')) {
      final cnt = (attacker.traitCounters['ghostly_hits'] ?? 0) + 1;
      if (cnt >= 5) {
        attacker.traitCounters['ghostly_hits'] = 0;
        healUnit(attacker, attacker, attacker.maxHp * 0.04);
        if (target.alive) {
          applyDamage(attacker, target, 55.0 * ghTier, isMagic: true);
        }
      } else {
        attacker.traitCounters['ghostly_hits'] = cnt;
      }
    }
    final primTier = teamMechs['primordian'] ?? 0;
    if (primTier > 0 && hasMech('primordian') && attacker.attackCount % 4 == 0 && target.alive) {
      applyDamage(attacker, target, 45.0 * primTier, isMagic: true);
    }
    if ((teamMechs['parallel'] ?? 0) > 0 && hasMech('parallel') && target.alive) {
      applyDamage(attacker, target, attacker.ad * 0.22, isMagic: false);
    }
    final faeTier = teamMechs['faerie'] ?? 0;
    if (faeTier > 0 && hasMech('faerie') && attacker.attackCount % 3 == 0 && target.alive) {
      applyDamage(attacker, target, 36.0 * faeTier, isMagic: true);
    }
    // v7.2.0: Machine Herald (S13 Viktor) piercing true-damage laser every 2 attacks
    if ((teamMechs['machine_herald'] ?? 0) > 0 &&
        hasMech('machine_herald') &&
        attacker.attackCount % 2 == 0) {
      final targets = units.where((e) => e.alive && e.team != attacker.team).take(2);
      for (final e in targets) {
        applyDamage(attacker, e, 65.0 * (attacker.ap / 100.0),
            isMagic: false, isTrue: true);
      }
    }
    // v7.3.0: Mana-Reaver (S3) drains target mana on attack (simulating +30% mana cost)
    if ((teamMechs['mana_reaver'] ?? 0) > 0 &&
        hasMech('mana_reaver') &&
        target.alive &&
        target.maxMana > 0) {
      target.mana = max(0.0, target.mana - 12.0);
    }
    // v7.3.0: Battlecast (S3) every 3 attacks heals if <50% HP, else deals magic damage
    final bcTier = teamMechs['battlecast'] ?? 0;
    if (bcTier > 0 && hasMech('battlecast') && target.alive) {
      final hits = (attacker.traitCounters['bc_hits'] ?? 0) + 1;
      if (hits >= 3) {
        attacker.traitCounters['bc_hits'] = 0;
        final val = switch (bcTier) {
          1 => 70.0,
          2 => 160.0,
          3 => 320.0,
          _ => 600.0,
        };
        if (attacker.hp < attacker.maxHp * 0.5) {
          healUnit(attacker, attacker, val);
        } else {
          applyDamage(attacker, target, val, isMagic: true);
        }
      } else {
        attacker.traitCounters['bc_hits'] = hits;
      }
    }
    // v7.3.0: Quickdraw (S8) every 3 attacks fires bonus magic bolt
    final qdTier = teamMechs['quickdraw'] ?? 0;
    if (qdTier > 0 && hasMech('quickdraw') && attacker.attackCount % 3 == 0 && target.alive) {
      applyDamage(attacker, target, 55.0 * qdTier, isMagic: true);
    }
    // v7.3.0: Experiment (S13) every 3 attacks deals bonus magic dmg
    final expTier = teamMechs['experiment'] ?? 0;
    if (expTier > 0 && hasMech('experiment') && attacker.attackCount % 3 == 0 && target.alive) {
      applyDamage(attacker, target, 50.0 * expTier, isMagic: true);
    }
    // v7.3.0: Eternal (S16 Kindred) every 3rd attack Wolf bites for 90% AD
    if ((teamMechs['s16_eternal'] ?? 0) > 0 &&
        hasMech('s16_eternal') &&
        attacker.attackCount % 3 == 0 &&
        target.alive) {
      applyDamage(attacker, target, attacker.ad * 0.90, isMagic: false, canCrit: true);
    }
    // v7.3.0: Caustic (S18) sunder & shred on attack
    if ((teamMechs['caustic'] ?? 0) > 0 && hasMech('caustic') && target.alive) {
      target.sunderTimer = max(target.sunderTimer, 4.0);
      target.shredTimer = max(target.shredTimer, 4.0);
    }
    // v7.3.0: Goth (S19 Zeri) every 2 attacks bat heal + magic dmg
    if ((teamMechs['goth'] ?? 0) > 0 &&
        hasMech('goth') &&
        attacker.attackCount % 2 == 0 &&
        target.alive) {
      healUnit(attacker, attacker, 35.0);
      applyDamage(attacker, target, 45.0, isMagic: true);
    }
    // v7.8.0: Set 4.5 Dragonsoul every 5th attack fires Dragon Breath (% max HP magic damage) only for blessed allies
    final dsoulTier = teamMechs['dragonsoul'] ?? 0;
    if (dsoulTier > 0 &&
        hasMech('dragonsoul') &&
        (attacker.traitCounters['dragonsoul_blessed'] ?? 0) > 0 &&
        attacker.attackCount % 5 == 0 &&
        target.alive) {
      final pct = dsoulTier >= 3 ? 0.30 : (dsoulTier == 2 ? 0.20 : 0.14);
      final cap = dsoulTier >= 3 ? 700.0 : (dsoulTier == 2 ? 380.0 : 240.0);
      final breathDmg = min(cap, target.maxHp * pct);
      applyDamage(attacker, target, breathDmg, isMagic: true);
      effects.add(VisualEffect(
        type: VfxType.burst,
        row: target.visualRow,
        col: target.visualCol,
        radiusHex: 0.9,
        color: const Color(0xFFEF4444),
        duration: 0.30,
      ));
    }
    // v8.0.0: Set 4.5 Daredevil (Samira) reads exact % maxHP shield & extra shot AD ratio from SSOT tierParams
    if ((teamMechs['daredevil'] ?? 0) > 0 &&
        hasMech('daredevil') &&
        attacker.attackCount % 2 == 0 &&
        target.alive) {
      double shieldPct = 0.10;
      double shotAdRatio = 0.65;
      for (final active in activeSpecs) {
        if (active.trait.mechanicKey == 'daredevil' &&
            active.spec.tierParams.isNotEmpty) {
          final p = active.spec.paramsForTier(active.tierIndex);
          shieldPct = p['shieldMaxHpPct'] ?? shieldPct;
          shotAdRatio = p['extraShotAdRatio'] ?? shotAdRatio;
        }
      }
      attacker.traitCounters['daredevil_style'] =
          min(6, (attacker.traitCounters['daredevil_style'] ?? 0) + 1);
      attacker.shield += attacker.maxHp * shieldPct * attacker.healingShieldMult;
      applyDamage(attacker, target, attacker.ad * shotAdRatio,
          isMagic: false, canCrit: true);
    }
  }

  /// On-cast trait effects (encore bonus bolt, incantor AP stack, porcelain AS/DR, visionary mana, etc.).
  static void applyOnCast({
    required CombatUnit caster,
    required CombatUnit primaryTarget,
    required List<CombatUnit> units,
    required Map<String, int> teamMechs,
    required Map<String, Set<String>> mechTraitIds,
    required void Function(CombatUnit attacker, CombatUnit target, double dmg,
            {required bool isMagic, bool canCrit, bool isTrue})
        applyDamage,
    required void Function(CombatUnit caster, CombatUnit target, double amount) healUnit,
    void Function(CombatUnit target, CcType cc, double dur)? applyCc,
    String? activePortalId,
  }) {
    bool hasMech(String mk) => unitHasMechanic(caster, mk, mechTraitIds);

    final incTier = teamMechs['incantor'] ?? 0;
    if (incTier > 0 && hasMech('incantor')) {
      caster.ap += 8.0 * incTier;
    }
    final porTier = teamMechs['porcelain'] ?? 0;
    if (porTier > 0 && hasMech('porcelain')) {
      caster.asBuffAmount = max(caster.asBuffAmount, 0.25 * porTier);
      caster.asBuffTimer = max(caster.asBuffTimer, 4.0);
      caster.damageReduction = (caster.damageReduction + 0.08).clamp(0.0, 0.65);
    }
    final visTier = teamMechs['visionary'] ?? 0;
    if (visTier > 0 && hasMech('visionary')) {
      caster.mana = min(caster.maxMana, caster.mana + 10.0 * visTier);
      final ally = units
          .where((a) => a.alive && a.team == caster.team)
          .toList()
        ..sort((a, b) => (a.hp / a.maxHp).compareTo(b.hp / b.maxHp));
      if (ally.isNotEmpty) {
        healUnit(caster, ally.first, 60.0 * visTier);
      }
    }
    final encTier = teamMechs['encore'] ?? 0;
    if (encTier > 0 && hasMech('encore') && primaryTarget.alive) {
      applyDamage(caster, primaryTarget, caster.ability.power * (0.30 + 0.12 * encTier),
          isMagic: caster.ability.isMagic);
    }
    if ((teamMechs['high_roller'] ?? 0) > 0 && hasMech('high_roller')) {
      caster.damageReduction = (caster.damageReduction + 0.25).clamp(0.0, 0.72);
      caster.shield += 140.0 * caster.healingShieldMult;
    }
    if ((teamMechs['great'] ?? 0) > 0 && hasMech('great') && caster.castCount % 3 == 0) {
      caster.modelScale = max(caster.modelScale, 1.28);
      caster.ad *= 1.15;
    }
    if ((teamMechs['dragonborn'] ?? 0) > 0 && hasMech('dragonborn') && !caster.formTransformed) {
      caster.formTransformed = true;
      caster.maxHp += 320.0;
      caster.hp += 320.0;
      caster.displayHp = caster.hp;
      caster.modelScale = max(caster.modelScale, 1.26);
    }
    if ((teamMechs['mariachi'] ?? 0) > 0 && hasMech('mariachi') && caster.hp > caster.maxHp * 0.75) {
      caster.damageAmp += 0.12;
    }
    if ((teamMechs['spellthief'] ?? 0) > 0 && hasMech('spellthief')) {
      caster.ap += 15.0;
    }
    // v7.2.0: Wanderer (S9 Ryze) extra portal-themed orb on cast
    if ((teamMechs['wanderer'] ?? 0) > 0 && hasMech('wanderer')) {
      if (primaryTarget.alive) {
        applyDamage(caster, primaryTarget, 45.0 * (caster.ap / 100.0), isMagic: true);
        if (activePortalId == 'reg_freljord' || activePortalId == 'reg_shadow') {
          applyCc?.call(primaryTarget, CcType.stun, 1.0);
        }
      }
      if (activePortalId == 'reg_targon' || activePortalId == 'reg_demacia') {
        final allies = units.where((a) => a.alive && a.team == caster.team).toList()
          ..sort((a, b) => (a.hp / max(1.0, a.maxHp)).compareTo(b.hp / max(1.0, b.maxHp)));
        if (allies.isNotEmpty) healUnit(caster, allies.first, 140.0 * (caster.ap / 100.0));
      }
    }
    // v7.2.0: Mixmaster (S10 Sona) buffs allies AS + shields/heals lowest-HP ally
    if ((teamMechs['mixmaster'] ?? 0) > 0 && hasMech('mixmaster')) {
      final allies = units.where((a) => a.alive && a.team == caster.team).toList()
        ..sort((a, b) => (a.hp / max(1.0, a.maxHp)).compareTo(b.hp / max(1.0, b.maxHp)));
      for (final a in allies.take(3)) {
        a.asBuffAmount = max(a.asBuffAmount, 0.20);
        a.asBuffTimer = max(a.asBuffTimer, 4.0);
      }
      if (allies.isNotEmpty) {
        final amt = 160.0 + caster.ap * 1.2;
        allies.first.shield += amt * allies.first.healingShieldMult;
        healUnit(caster, allies.first, amt * 0.4);
      }
    }
    // v7.2.0: Machine Herald (S13 Viktor) board-wide stun + shred/sunder on cast
    if ((teamMechs['machine_herald'] ?? 0) > 0 && hasMech('machine_herald')) {
      for (final e in units.where((x) => x.alive && x.team != caster.team)) {
        applyCc?.call(e, CcType.stun, 1.2);
        e.shredTimer = max(e.shredTimer, 4.0);
        e.sunderTimer = max(e.sunderTimer, 4.0);
      }
    }
    final altTier = teamMechs['altruist'] ?? 0;
    if (altTier > 0 && hasMech('altruist')) {
      final ally = units
          .where((a) => a.alive && a.team == caster.team)
          .toList()
        ..sort((a, b) => (a.hp / a.maxHp).compareTo(b.hp / b.maxHp));
      if (ally.isNotEmpty) {
        healUnit(caster, ally.first, 85.0 * altTier);
      }
    }
    if ((teamMechs['hype_man'] ?? 0) > 0 && hasMech('hype_man')) {
      for (final a in units.where((x) =>
          x.alive &&
          x.team == caster.team &&
          HexGrid.hexDistance(caster.row, caster.col, x.row, x.col) <= 2)) {
        a.asBuffAmount = max(a.asBuffAmount, 0.22);
        a.asBuffTimer = max(a.asBuffTimer, 3.0);
      }
    }
    final redTier = teamMechs['stack_redeemer_as'] ?? 0;
    if (redTier > 0) {
      for (final a in units.where((x) => x.alive && x.team == caster.team && x.shield > 1)) {
        a.asBuffAmount = max(a.asBuffAmount, 0.08 * redTier);
        a.asBuffTimer = max(a.asBuffTimer, 5.0);
      }
    }
    // v7.3.0: Big Shot (S10) gain AD on cast (capped at 4 procs)
    final bsTier = teamMechs['big_shot'] ?? 0;
    if (bsTier > 0 && hasMech('big_shot')) {
      final procs = caster.traitCounters['big_shot'] ?? 0;
      if (procs < 4) {
        caster.traitCounters['big_shot'] = procs + 1;
        caster.ad += 18.0 * bsTier;
      }
    }
    // v7.3.0: Witchcraft (S12) curse target with shred/sunder + magic dmg
    final wcTier = teamMechs['witchcraft'] ?? 0;
    if (wcTier > 0 && hasMech('witchcraft') && primaryTarget.alive) {
      primaryTarget.shredTimer = max(primaryTarget.shredTimer, 4.0);
      primaryTarget.sunderTimer = max(primaryTarget.sunderTimer, 4.0);
      applyDamage(caster, primaryTarget, 50.0 * wcTier, isMagic: true);
    }
    // v7.3.0: Techie (S14) & Disruptor (S16) dazzle target on cast
    if (((teamMechs['techie'] ?? 0) > 0 && hasMech('techie')) ||
        ((teamMechs['disruptor'] ?? 0) > 0 && hasMech('disruptor'))) {
      if (primaryTarget.alive) {
        primaryTarget.dazzledTimer = max(primaryTarget.dazzledTimer, 4.0);
      }
    }
    // v7.3.0: Chainbreaker (S16 Sylas) shield on cast
    if ((teamMechs['chainbreaker'] ?? 0) > 0 && hasMech('chainbreaker')) {
      caster.shield += 180.0 * caster.healingShieldMult;
    }
    // v7.3.0: Attuned (S18 Alune) cycles moon phase on cast (odd: +18 AP, even: heal 14% maxHp)
    if ((teamMechs['attuned'] ?? 0) > 0 && hasMech('attuned')) {
      if (caster.castCount.isOdd) {
        caster.ap += 18.0;
      } else {
        healUnit(caster, caster, caster.maxHp * 0.14);
      }
    }
  }

  /// Low-HP trait reactions (Rogue dash, Luchador cleanse/heal, Mosher berserk, Rock surge, Prankster, Heroic, Synthwave).
  static void applyOnLowHp({
    required CombatUnit target,
    required Map<String, int> teamMechs,
    required Map<String, Set<String>> mechTraitIds,
    required void Function(CombatUnit caster, CombatUnit target, double amount) healUnit,
    List<CombatUnit> units = const [],
    void Function(CombatUnit target, CcType cc, double dur)? applyCc,
    void Function({
      required int team,
      required String name,
      required String spriteKey,
      required int row,
      required int col,
      required double hp,
      required double ad,
      required int range,
      required Color color,
    })? spawnSummon,
  }) {
    if (!target.alive) return;
    final hpPct = target.hp / max(1.0, target.maxHp);
    bool hasMech(String mk) => unitHasMechanic(target, mk, mechTraitIds);

    if (hpPct <= 0.50 && !target.rogueDashed && (teamMechs['rogue'] ?? 0) > 0 && hasMech('rogue')) {
      target.rogueDashed = true;
      target.untargetableTimer = max(target.untargetableTimer, 1.2);
    }
    if (hpPct <= 0.50 && !target.luchadorTriggered && (teamMechs['luchador'] ?? 0) > 0 && hasMech('luchador')) {
      target.luchadorTriggered = true;
      target.stunTimer = 0;
      target.freezeTimer = 0;
      target.woundTimer = 0;
      healUnit(target, target, target.maxHp * 0.28);
      target.ad *= 1.15;
    }
    if (hpPct <= 0.50 && (teamMechs['mosher'] ?? 0) > 0 && hasMech('mosher')) {
      target.asBuffAmount = max(target.asBuffAmount, 0.35);
      target.asBuffTimer = max(target.asBuffTimer, 4.0);
    }
    if (hpPct <= 0.45 && (teamMechs['rock'] ?? 0) > 0 && hasMech('rock')) {
      target.damageReduction = (target.damageReduction + 0.15).clamp(0.0, 0.70);
    }
    // v7.2.0: Prankster (S8) <=50% HP spawns decoy dummy, briefly untargetable, heals & stuns attacker
    final prankTier = teamMechs['prankster'] ?? 0;
    if (hpPct <= 0.50 &&
        prankTier > 0 &&
        hasMech('prankster') &&
        target.triggeredLowHpTraits.add('prankster')) {
      target.untargetableTimer = max(target.untargetableTimer, 1.1);
      healUnit(target, target, target.maxHp * 0.15);
      spawnSummon?.call(
        team: target.team,
        name: 'Hình Nhân',
        spriteKey: 'jade_statue',
        row: target.row,
        col: target.col,
        hp: 250.0 * prankTier,
        ad: 0.0,
        range: 1,
        color: const Color(0xFFF59E0B),
      );
      final nearestEnemy = units
          .where((e) => e.alive && e.team != target.team)
          .toList()
        ..sort((a, b) => HexGrid.hexDistance(target.row, target.col, a.row, a.col)
            .compareTo(HexGrid.hexDistance(target.row, target.col, b.row, b.col)));
      if (nearestEnemy.isNotEmpty) {
        applyCc?.call(nearestEnemy.first, CcType.stun, 1.5);
      }
    }
    // v7.2.0: Heroic (S16 Galio) <=70% HP slams AoE knockup + shields all allies
    if (hpPct <= 0.70 &&
        (teamMechs['heroic'] ?? 0) > 0 &&
        hasMech('heroic') &&
        target.triggeredLowHpTraits.add('heroic')) {
      final shieldAmt = target.maxHp * 0.18;
      for (final a in units.where((x) => x.alive && x.team == target.team)) {
        a.shield += shieldAmt * a.healingShieldMult;
      }
      for (final e in units.where((x) =>
          x.alive &&
          x.team != target.team &&
          HexGrid.hexDistance(target.row, target.col, x.row, x.col) <= 2)) {
        applyCc?.call(e, CcType.knockup, 1.5);
      }
    }
    // v7.2.0: Synthwave (S19) <=35% HP grants shield equal to 40% of heal/shield received
    if (hpPct <= 0.35 &&
        (teamMechs['synthwave'] ?? 0) > 0 &&
        hasMech('synthwave') &&
        target.triggeredLowHpTraits.add('synthwave')) {
      final amt = max(220.0, target.combatHealAndShieldReceived * 0.40);
      target.shield += amt * target.healingShieldMult;
    }
    // v7.3.0: Spirit Walker (S11) <=50% HP cleanse CC, heal 35% maxHp, +40% AS
    if (hpPct <= 0.50 &&
        (teamMechs['spirit_walker'] ?? 0) > 0 &&
        hasMech('spirit_walker') &&
        target.triggeredLowHpTraits.add('spirit_walker')) {
      target.stunTimer = 0;
      target.freezeTimer = 0;
      target.knockupTimer = 0;
      healUnit(target, target, target.maxHp * 0.35);
      target.asBuffAmount = max(target.asBuffAmount, 0.40);
      target.asBuffTimer = max(target.asBuffTimer, 6.0);
    }
    // v7.3.0: Party Animal (S17) <=45% HP untargetable + heal 25% maxHp
    if (hpPct <= 0.45 &&
        (teamMechs['party_animal'] ?? 0) > 0 &&
        hasMech('party_animal') &&
        target.triggeredLowHpTraits.add('party_animal')) {
      target.untargetableTimer = max(target.untargetableTimer, 1.0);
      healUnit(target, target, target.maxHp * 0.25);
    }
    // v7.3.0: Beat Master (S19 Rell) <=50% HP heal 40% maxHp and -25 maxMana
    if (hpPct <= 0.50 &&
        (teamMechs['beat_master'] ?? 0) > 0 &&
        hasMech('beat_master') &&
        target.triggeredLowHpTraits.add('beat_master')) {
      healUnit(target, target, target.maxHp * 0.40);
      if (target.maxMana > 0) {
        target.maxMana = max(20.0, target.maxMana - 25.0);
        target.mana = min(target.mana, target.maxMana);
      }
    }
    // v7.3.0: Virus (S14 Zac) <=50% HP heal 30% maxHp and gain +150 maxHp
    if (hpPct <= 0.50 &&
        (teamMechs['virus'] ?? 0) > 0 &&
        hasMech('virus') &&
        target.triggeredLowHpTraits.add('virus')) {
      target.maxHp += 150.0;
      healUnit(target, target, target.maxHp * 0.30);
    }
  }

  /// On-kill trait reactions (Frost statue, Empress coral, Harvester mana, Immortal stack, Flora harvest, Dragonslayer).
  static void applyOnKill({
    required CombatUnit attacker,
    required CombatUnit victim,
    required List<CombatUnit> units,
    required Map<String, int> teamMechs,
    required Map<String, Set<String>> mechTraitIds,
    required void Function(CombatUnit attacker, CombatUnit target, double dmg,
            {required bool isMagic, bool canCrit, bool isTrue})
        applyDamage,
    required void Function(CombatUnit caster, CombatUnit target, double amount) healUnit,
    required List<VisualEffect> effects,
  }) {
    bool hasMech(String mk) => unitHasMechanic(attacker, mk, mechTraitIds);

    final frostTier = teamMechs['frost'] ?? 0;
    if (frostTier > 0 && hasMech('frost')) {
      effects.add(VisualEffect(
        type: VfxType.iceNova,
        row: victim.visualRow,
        col: victim.visualCol,
        radiusHex: 1.4,
        color: const Color(0xFF38BDF8),
        duration: 0.45,
      ));
      for (final e in units.where((x) =>
          x.alive &&
          x.team != attacker.team &&
          HexGrid.hexDistance(victim.row, victim.col, x.row, x.col) <= 1)) {
        applyDamage(attacker, e, 95.0 * frostTier, isMagic: true);
      }
    }
    if ((teamMechs['empress'] ?? 0) > 0 && hasMech('empress')) {
      attacker.maxHp += 120.0;
      healUnit(attacker, attacker, attacker.maxHp * 0.18);
    }
    if ((teamMechs['harvester'] ?? 0) > 0 && hasMech('harvester')) {
      attacker.mana = min(attacker.maxMana, attacker.mana + 18.0);
    }
    if ((teamMechs['immortal'] ?? 0) > 0 && hasMech('immortal')) {
      attacker.ad += 8.0;
      attacker.ap += 10.0;
    }
    if ((teamMechs['flora_fatalis'] ?? 0) > 0 && hasMech('flora_fatalis')) {
      healUnit(attacker, attacker, attacker.maxHp * 0.12);
      attacker.ap += 10.0;
    }
    // v7.2.0: Dragonslayer (S5) takedown shares AP to entire team!
    final dsTier = teamMechs['dragonslayer'] ?? 0;
    if (dsTier > 0 && hasMech('dragonslayer')) {
      final teamAp = switch (dsTier) {
        1 => 15.0,
        2 => 30.0,
        _ => 50.0,
      };
      for (final a in units.where((x) => x.alive && x.team == attacker.team)) {
        a.ap += teamAp;
      }
    }
    // v7.7.0: Set 5.5 Victorious (Garen) takedown empowers AD & heals
    if ((teamMechs['victorious'] ?? 0) > 0 && hasMech('victorious')) {
      attacker.ad += 15.0;
      healUnit(attacker, attacker, attacker.maxHp * 0.14);
    }
  }

  /// On-death trait reactions (Redeemed transfer, Darkin possess, Crowd Diver jump, Emo mana, Bees transfer).
  static void applyOnDeath({
    required CombatUnit deadUnit,
    required List<CombatUnit> units,
    required Map<String, int> teamMechs,
    required Map<String, Set<String>> mechTraitIds,
    required void Function(CombatUnit attacker, CombatUnit target, double dmg,
            {required bool isMagic, bool canCrit, bool isTrue})
        applyDamage,
    required List<VisualEffect> effects,
  }) {
    bool hasMech(String mk) => unitHasMechanic(deadUnit, mk, mechTraitIds);
    final allies = units.where((x) => x.alive && x.team == deadUnit.team).toList();

    if ((teamMechs['redeemed'] ?? 0) > 0 && hasMech('redeemed') && allies.isNotEmpty) {
      final share = 1.0 / allies.length;
      for (final a in allies) {
        a.armor += 20.0 * share;
        a.mr += 20.0 * share;
        a.ap += 18.0 * share;
      }
    }
    if ((teamMechs['darkin'] ?? 0) > 0 && hasMech('darkin') && allies.isNotEmpty) {
      allies.sort((a, b) => HexGrid.hexDistance(deadUnit.row, deadUnit.col, a.row, a.col)
          .compareTo(HexGrid.hexDistance(deadUnit.row, deadUnit.col, b.row, b.col)));
      final host = allies.first;
      host.darkinPossessed = true;
      host.maxHp += 260.0;
      host.hp = min(host.maxHp, host.hp + 260.0);
      host.lifesteal = (host.lifesteal + 0.18).clamp(0.0, 0.65);
    }
    if ((teamMechs['crowd_diver'] ?? 0) > 0 && hasMech('crowd_diver')) {
      final enemies = units.where((e) => e.alive && e.team != deadUnit.team).toList()
        ..sort((a, b) => HexGrid.hexDistance(deadUnit.row, deadUnit.col, b.row, b.col)
            .compareTo(HexGrid.hexDistance(deadUnit.row, deadUnit.col, a.row, a.col)));
      if (enemies.isNotEmpty) {
        applyDamage(deadUnit, enemies.first, 240.0, isMagic: true);
        effects.add(VisualEffect(
          type: VfxType.burst,
          row: enemies.first.visualRow,
          col: enemies.first.visualCol,
          radiusHex: 1.2,
          color: const Color(0xFFF43F5E),
          duration: 0.35,
        ));
      }
    }
    if ((teamMechs['emo'] ?? 0) > 0 && allies.isNotEmpty) {
      final eTier = teamMechs['emo']!;
      for (final a in allies.where((x) => unitHasMechanic(x, 'emo', mechTraitIds))) {
        a.mana = min(a.maxMana, a.mana + 12.0 * eTier);
      }
    }
    if ((teamMechs['honeymancy'] ?? 0) > 0 && deadUnit.beeCount > 0 && allies.isNotEmpty) {
      final target = allies.first;
      target.beeCount += deadUnit.beeCount;
    }
    // v7.8.0: Set 4.5 Dragonsoul passes Blessing to nearest unblessed Dragonsoul ally on death
    if ((teamMechs['dragonsoul'] ?? 0) > 0 &&
        (deadUnit.traitCounters['dragonsoul_blessed'] ?? 0) > 0) {
      deadUnit.traitCounters['dragonsoul_blessed'] = 0;
      final candidates = allies
          .where((a) =>
              unitHasMechanic(a, 'dragonsoul', mechTraitIds) &&
              (a.traitCounters['dragonsoul_blessed'] ?? 0) == 0)
          .toList()
        ..sort((a, b) => HexGrid.hexDistance(deadUnit.row, deadUnit.col, a.row, a.col)
            .compareTo(HexGrid.hexDistance(deadUnit.row, deadUnit.col, b.row, b.col)));
      if (candidates.isNotEmpty) {
        final target = candidates.first;
        target.traitCounters['dragonsoul_blessed'] = 1;
        final dsTier = teamMechs['dragonsoul'] ?? 0;
        final asMult = dsTier >= 3 ? 1.45 : (dsTier == 2 ? 1.25 : 1.15);
        final apAdd = dsTier >= 3 ? 75.0 : (dsTier == 2 ? 40.0 : 22.0);
        target.baseAttackSpeed = (target.baseAttackSpeed * asMult).clamp(0.4, 3.8);
        target.attackSpeed = target.baseAttackSpeed;
        target.ap += apAdd;
      }
    }
    // v7.3.0: Behemoth (S11) on death transfers +30*tier Armor & MR to nearest alive Behemoth ally
    final behTier = teamMechs['behemoth'] ?? 0;
    if (behTier > 0 && hasMech('behemoth')) {
      final behAllies = allies
          .where((a) => unitHasMechanic(a, 'behemoth', mechTraitIds))
          .toList()
        ..sort((a, b) => HexGrid.hexDistance(deadUnit.row, deadUnit.col, a.row, a.col)
            .compareTo(HexGrid.hexDistance(deadUnit.row, deadUnit.col, b.row, b.col)));
      if (behAllies.isNotEmpty) {
        behAllies.first.armor += 30.0 * behTier;
        behAllies.first.mr += 30.0 * behTier;
      }
    }
  }

  static void _empowerStarInCombat(
    CombatUnit u,
    List<FloatingText> floatingTexts,
    String label,
  ) {
    u.maxHp *= 1.45;
    u.hp = u.maxHp;
    u.displayHp = u.maxHp;
    u.ad *= 1.40;
    u.ap += 35;
    u.modelScale = max(u.modelScale, 1.24);
    floatingTexts.add(FloatingText(
      text: label,
      row: u.visualRow,
      col: u.visualCol,
      color: const Color(0xFF38BDF8),
      isBig: true,
    ));
  }

  /// Grants unique seasonal items (Inkshadow Tattoos, Exotech gear, Shimmerscale gear,
  /// Psionic items) cleanly once per activated tier threshold.
  static void grantThresholdItemsIfNeeded({
    required PlayerState player,
    required SetDefinition set,
    required SynergyResult syn,
    required void Function(String msg) onToast,
  }) {
    final m = syn.activeMechanics;
    const grants = <String, (String, List<String>, String)>{
      'grant_inkshadow': (
        'inkshadow',
        ['ink_bombardment', 'ink_fury', 'ink_protection', 'ink_vitality', 'ink_toxin', 'ink_force'],
        'HÌNH XĂM MỰC',
      ),
      'grant_exotech': (
        'exotech',
        ['exo_pulse_stabilizer', 'exo_cybercoil', 'exo_flux_capacitor', 'exo_holobow', 'exo_chassis', 'exo_hyper_fangs'],
        'TRANG BỊ EXOTECH',
      ),
      'econ_shimmerscale': (
        'shimmerscale',
        ['shim_dravens_axe', 'shim_gamblers_blade', 'shim_needlessly_big_gem', 'shim_moguls_mail', 'shim_determined_investor', 'shim_crown_champions'],
        'TRANG BỊ KIM LONG',
      ),
      'grant_psionic': (
        'psionic',
        ['art_ludens', 'art_manazane', 'art_zhonyas', 'art_horizon_focus'],
        'TRANG BỊ SIÊU LINH',
      ),
    };

    for (final entry in grants.entries) {
      final mk = entry.key;
      final tier = m[mk] ?? 0;
      if (tier <= 0) continue;
      final (traitId, pool, label) = entry.value;
      final grantedKey = 'granted_${traitId}_tier';
      final prev = player.traitStacks[grantedKey] ?? 0;
      if (tier > prev && player.itemBag.length < PlayerState.maxItemBagSize + 4) {
        final itemId = pool[(tier - 1).clamp(0, pool.length - 1)];
        player.itemBag.add(itemId);
        player.traitStacks[grantedKey] = tier;
        final itemName = ItemsData.byId(itemId)?.shortName ?? itemId;
        player.traitLastReward[traitId] = '+$itemName';
        if (player.isHuman) {
          onToast('$label! Nhận $itemName!');
        }
      }
    }
  }

  /// Processes authentic economic, stacking, cashout, and periodic reward traits
  /// after each PvP round for a player across ALL 19 TFT sets.
  static void applyPostPvPRoundEcon({
    required PlayerState player,
    required SynergyResult syn,
    required bool wonRound,
    required int stage,
    required Random rng,
    required void Function(String msg) onToast,
    int kills = 0,
    double damageDealt = 0,
    int casts = 0,
    int totalDeaths = 0,
    int damageToOpponent = 0,
  }) {
    final m = syn.activeMechanics;
    final st = player.traitStacks;
    final rc = player.traitRoundCounters;
    final lr = player.traitLastReward;

    String pickComp() => ItemsData.standardComponentIds[
        rng.nextInt(ItemsData.standardComponentIds.length)];

    void toast(String msg) {
      if (player.isHuman) onToast(msg);
    }

    // 1. Pirate (S1): +1 to +4 bonus gold chest after every PvP round
    if ((m['econ_pirate'] ?? 0) > 0) {
      final gold = 1 + rng.nextInt(4);
      player.gold += gold;
      st['pirate_gold'] = (st['pirate_gold'] ?? 0) + gold;
      lr['pirate'] = '+${gold}g';
      toast('HẢI TẶC! +${gold}g rương vàng!');
    }

    // 2. Space Pirate (S3): gold + chance of component on win
    final spTier = m['econ_space_pirate'] ?? 0;
    if (spTier > 0) {
      final gold = (wonRound ? 2 : 1) + rng.nextInt(3);
      player.gold += gold;
      st['space_pirate_gold'] = (st['space_pirate_gold'] ?? 0) + gold;
      if (wonRound && spTier >= 2 && rng.nextDouble() < 0.35) {
        final cid = pickComp();
        player.itemBag.add(cid);
        final name = ItemsData.byId(cid)?.shortName ?? cid;
        lr['space_pirate'] = '+${gold}g & $name';
        toast('KHÔNG TẶC! +${gold}g & $name!');
      } else {
        lr['space_pirate'] = '+${gold}g';
        toast('KHÔNG TẶC! +${gold}g');
      }
    }

    // 3. Yordle (S6/S16) & Punk (S10): free shop reroll every round
    if ((m['yordle_free_unit'] ?? 0) > 0) {
      player.freeRerolls += 1;
      st['yordle_rerolls'] = (st['yordle_rerolls'] ?? 0) + 1;
      lr['yordle'] = '+1 lượt đổi';
      toast('YORDLE! +1 lượt Đổi Shop miễn phí!');
    }
    if ((m['punk'] ?? 0) > 0) {
      player.freeRerolls += 1;
      st['punk_rerolls'] = (st['punk_rerolls'] ?? 0) + 1;
      lr['punk'] = '+1 lượt đổi';
    }

    // 4. Fortune (S4 / S11): loss streak bank -> BIG cashout on win!
    final fTier = m['econ_fortune'] ?? 0;
    if (fTier > 0) {
      if (!wonRound) {
        st['fortune_losses'] = (st['fortune_losses'] ?? 0) + 1;
        final losses = st['fortune_losses']!;
        toast('THẦN TÀI tích lũy chuỗi thua: $losses trận!');
      } else {
        final losses = st['fortune_losses'] ?? 0;
        final cashGold = 2 + losses * (losses >= 5 ? 4 : 3) + (fTier - 1) * 3;
        player.gold += cashGold;
        final parts = <String>['+${cashGold}g'];
        if (losses >= 3) {
          final cid = pickComp();
          player.itemBag.add(cid);
          parts.add(ItemsData.byId(cid)?.shortName ?? cid);
        }
        if (losses >= 5) {
          player.itemBag.add('duplicator');
          parts.add('Máy Nhân Bản');
        }
        st['fortune_losses'] = 0;
        lr['fortune'] = parts.join(' & ');
        toast('NỔ HŨ THẦN TÀI! ${parts.join(' & ')}!');
      }
    }

    // 5. Mercenary (S6): chest accumulates on loss, opens on win!
    final mercTier = m['econ_mercenary'] ?? 0;
    if (mercTier > 0) {
      if (!wonRound) {
        st['merc_losses'] = (st['merc_losses'] ?? 0) + 1;
        toast('RƯƠNG NGOẠI BINH tích ${st['merc_losses']} trận thua!');
      } else {
        final l = st['merc_losses'] ?? 0;
        final g = 3 + l * 3 + (mercTier - 1) * 2;
        player.gold += g;
        final parts = <String>['+${g}g'];
        if (l >= 2) {
          final cid = pickComp();
          player.itemBag.add(cid);
          parts.add(ItemsData.byId(cid)?.shortName ?? cid);
        }
        if (l >= 4 && ItemsData.artifactItems.isNotEmpty) {
          final aid = ItemsData.artifactItems[rng.nextInt(ItemsData.artifactItems.length)].id;
          player.itemBag.add(aid);
          parts.add(ItemsData.byId(aid)?.shortName ?? aid);
        }
        st['merc_losses'] = 0;
        lr['mercenary'] = parts.join(' & ');
        toast('MỞ RƯƠNG NGOẠI BINH! ${parts.join(' & ')}!');
      }
    }

    // 6. Underground (S8): accumulate Intel/Heist progress -> cashout every 10!
    final ugTier = m['econ_underground'] ?? 0;
    if (ugTier > 0) {
      final gain = (wonRound ? 2 : 4) * ugTier;
      final total = (st['underground_progress'] ?? 0) + gain;
      if (total >= 10) {
        st['underground_progress'] = total - 10;
        st['underground_vault'] = (st['underground_vault'] ?? 0) + 1;
        final vault = st['underground_vault']!;
        final g = 5 + vault * 3;
        player.gold += g;
        final parts = <String>['+${g}g'];
        if (vault >= 2) {
          final cid = pickComp();
          player.itemBag.add(cid);
          parts.add(ItemsData.byId(cid)?.shortName ?? cid);
        }
        lr['underground'] = 'Kho $vault: ${parts.join(' & ')}';
        toast('KHO ĐẠO CHÍCH #$vault! ${parts.join(' & ')}!');
      } else {
        st['underground_progress'] = total;
        toast('ĐẠO CHÍCH +$gain tiến độ ($total/10)');
      }
    }

    // 7. Chem-Baron (S13): Shimmer stacks (higher on loss streak) -> black market cashout at 100!
    final cbTier = m['econ_chem_baron'] ?? 0;
    if (cbTier > 0) {
      final gain = wonRound ? (12 * cbTier) : ((25 + min(4, player.lossStreak) * 10) * cbTier);
      final total = (st['chem_shimmer'] ?? 0) + gain;
      if (total >= 100) {
        st['chem_shimmer'] = total - 100;
        final g = 6 + cbTier * 3;
        player.gold += g;
        final pool = const [
          'chem_executioners_chainblade',
          'chem_flesh_ripper',
          'chem_shimmer_bloom',
          'chem_pill_armor',
          'chem_volatile_flask',
          'chem_dimensional_heirloom',
        ];
        final chemItem = pool[rng.nextInt(pool.length)];
        player.itemBag.add(chemItem);
        final iname = ItemsData.byId(chemItem)?.shortName ?? chemItem;
        lr['chem_baron'] = '+${g}g & $iname';
        toast('CHỢ ĐEN HÓA CHỦ! +${g}g & $iname!');
      } else {
        st['chem_shimmer'] = total;
        toast('HÓA CHỦ +$gain Shimmer ($total/100)');
      }
    }

    // 8. Cypher (S14): Intel on loss/win -> cashout at 100
    final cypTier = m['econ_cypher'] ?? 0;
    if (cypTier > 0) {
      final gain = wonRound ? (10 * cypTier) : (26 + min(4, player.lossStreak) * 8);
      final total = (st['cypher_intel'] ?? 0) + gain;
      if (total >= 100) {
        st['cypher_intel'] = total - 100;
        final g = 8 + cypTier * 3;
        player.gold += g;
        final cid = pickComp();
        player.itemBag.add(cid);
        final cname = ItemsData.byId(cid)?.shortName ?? cid;
        lr['cypher'] = '+${g}g & $cname';
        toast('MÃ HÓA NỔ HŨ! +${g}g & $cname!');
      } else {
        st['cypher_intel'] = total;
      }
    }

    // 9. Piltover (S9/S16): charges power on loss, converts into gold/item on win
    final piltTier = m['econ_piltover'] ?? 0;
    if (piltTier > 0) {
      if (!wonRound) {
        st['piltover_power'] = (st['piltover_power'] ?? 0) + 12 * piltTier;
      } else {
        final pwr = st['piltover_power'] ?? 0;
        final g = 2 + (pwr ~/ 12) * 2 + piltTier;
        player.gold += g;
        if (pwr >= 24) {
          player.itemBag.add(pickComp());
        }
        lr['piltover'] = '+${g}g ($pwr năng lượng)';
        st['piltover_power'] = (pwr * 0.25).round();
        toast('PILTOVER XẢ NĂNG LƯỢNG! +${g}g!');
      }
    }

    // 10. Crystal Gambit (S15): cashout every 3 PvP rounds
    final cgTier = m['econ_crystal_gambit'] ?? 0;
    if (cgTier > 0) {
      st['crystal_power'] = (st['crystal_power'] ?? 0) + (wonRound ? 18 : 30) + kills * 4;
      final r = (rc['crystal_gambit'] ?? 0) + 1;
      if (r >= 3) {
        rc['crystal_gambit'] = 0;
        final pwr = st['crystal_power']!;
        final g = 4 + (pwr ~/ 20) * 2 + cgTier;
        player.gold += g;
        if (pwr >= 60) player.itemBag.add(pickComp());
        lr['crystal_gambit'] = '+${g}g';
        st['crystal_power'] = 0;
        toast('PHA LÊ THƯỞNG LỚN! +${g}g!');
      } else {
        rc['crystal_gambit'] = r;
      }
    }

    // 11. Bilgewater (S16): Silver Serpents per round + kills
    final bwTier = m['econ_bilgewater'] ?? 0;
    if (bwTier > 0) {
      final gain = 12 * bwTier + kills * 3;
      final total = (st['bilge_serpents'] ?? 0) + gain;
      if (total >= 60) {
        st['bilge_serpents'] = total - 60;
        final g = 6 + bwTier * 2;
        player.gold += g;
        lr['bilgewater'] = '+${g}g (Đổi 60 Ngân Xà)';
        toast('BILGEWATER! Đổi Ngân Xà lấy +${g}g!');
      } else {
        st['bilge_serpents'] = total;
      }
    }

    // 12. Sugarcraft (S12): Sugar Cake layers -> gold + permanent AD/AP!
    final scTier = m['econ_sugarcraft'] ?? 0;
    if (scTier > 0) {
      final gain = 20 * scTier + kills * 3;
      final sugar = (st['sugar_total'] ?? 0) + gain;
      final newLayers = sugar ~/ 100;
      final oldLayers = st['sugar_layers'] ?? 0;
      st['sugar_total'] = sugar;
      if (newLayers > oldLayers) {
        st['sugar_layers'] = newLayers;
        player.gold += 3;
        lr['sugarcraft'] = 'Tầng $newLayers (+3g)';
        toast('BÁNH NGỌT TẦNG $newLayers! +3g & AD/AP vĩnh viễn!');
      }
    }

    // 13. Conqueror (S13): War Chest stacks from kills
    final conqTier = m['econ_conqueror'] ?? 0;
    if (conqTier > 0) {
      final stacks = (st['conqueror_stacks'] ?? 0) + max(1, kills) * conqTier;
      final chests = stacks ~/ 10;
      final oldChests = st['conqueror_chests'] ?? 0;
      st['conqueror_stacks'] = stacks;
      if (chests > oldChests) {
        st['conqueror_chests'] = chests;
        final g = 4 + chests;
        player.gold += g;
        lr['conqueror'] = 'Rương #$chests (+${g}g)';
        toast('RƯƠNG CHINH PHỤC #$chests! +${g}g!');
      }
    }

    // 14. Golden Ox (S14): gold drop on kills + damageAmp tier from totalGoldSpent
    final oxTier = m['econ_golden_ox'] ?? 0;
    if (oxTier > 0) {
      final drop = wonRound ? oxTier * 2 : max(0, kills ~/ 2);
      if (drop > 0) {
        player.gold += drop;
        lr['golden_ox'] = '+${drop}g';
      }
      st['golden_ox_tier'] = (player.totalGoldSpent ~/ 25).clamp(0, 12);
    }

    // 15. Draconic (S5): dragon eggs hatch every 3 rounds
    final drTier = m['econ_draconic'] ?? 0;
    if (drTier > 0) {
      final r = (rc['draconic'] ?? 0) + 1;
      if (r >= 3) {
        rc['draconic'] = 0;
        final g = 4 + drTier * 2;
        player.gold += g;
        if (stage >= 3) player.itemBag.add(pickComp());
        lr['draconic'] = 'Trứng nở +${g}g';
        toast('TRỨNG LONG TỘC NỞ! +${g}g!');
      } else {
        rc['draconic'] = r;
      }
    }

    // 16. Shimmerscale (S7): passive gold per round
    final shTier = m['econ_shimmerscale'] ?? 0;
    if (shTier > 0) {
      final g = 1 + shTier;
      player.gold += g;
      lr['shimmerscale'] = '+${g}g Kim Long';
    }

    // 17. S17 Anima: loss streak gives weapon parts + gold
    final a17Tier = m['econ_anima_s17'] ?? 0;
    if (a17Tier > 0 && !wonRound) {
      final pts = (st['anima_s17_parts'] ?? 0) + 1 + min<int>(3, player.lossStreak ~/ 2);
      st['anima_s17_parts'] = pts;
      final g = 2 + a17Tier;
      player.gold += g;
      lr['anima'] = '+$pts linh kiện & +${g}g';
      toast('SIÊU THÚ (M17)! +${g}g & $pts linh kiện!');
    }

    // 18. Permanent stacking traits
    if ((m['stack_forgotten'] ?? 0) > 0 && wonRound) {
      st['forgotten_wins'] = ((st['forgotten_wins'] ?? 0) + 1).clamp(0, 5);
      lr['forgotten'] = '${st['forgotten_wins']}/5 trận thắng';
    }
    if ((m['stack_anima_fame'] ?? 0) > 0 && kills > 0) {
      st['anima_fame'] = (st['anima_fame'] ?? 0) + kills;
      lr['anima_squad'] = '+${kills * 6} HP vĩnh viễn';
    }
    if ((m['stack_8bit'] ?? 0) > 0 && damageDealt > 0) {
      final score = (st['8bit_score'] ?? 0) + damageDealt.round();
      st['8bit_score'] = score;
      final newTier = (score ~/ 4000).clamp(0, 10);
      final oldTier = st['8bit_tier'] ?? 0;
      if (newTier > oldTier) {
        st['8bit_tier'] = newTier;
        player.gold += 3;
        lr['8bit'] = 'Kỷ lục #$newTier (+3g)';
        lr['8_bit'] = 'Kỷ lục #$newTier (+3g)';
        toast('PHÁ KỶ LỤC 8-BIT #$newTier! +3g & AD vĩnh viễn!');
      }
    }
    if ((m['stack_dryad'] ?? 0) > 0 && kills > 0) {
      st['dryad_souls'] = (st['dryad_souls'] ?? 0) + kills;
      final per = (m['stack_dryad'] ?? 1) >= 3 ? 14 : ((m['stack_dryad'] ?? 1) == 2 ? 9 : 6);
      lr['dryad'] = '+${st['dryad_souls']! * per} HP';
      toast('THẦN RỪNG! +$kills linh hồn (+${kills * per} HP)');
    }
    if ((m['stack_old_growth'] ?? 0) > 0 && kills > 0) {
      st['old_growth_hp'] = (st['old_growth_hp'] ?? 0) + kills;
      lr['old_growth'] = '+${st['old_growth_hp']! * 30} HP';
    }
    if ((m['shadow_isles'] ?? 0) > 0 && totalDeaths > 0) {
      st['shadow_souls'] = (st['shadow_souls'] ?? 0) + totalDeaths;
      lr['shadow_isles'] = '${st['shadow_souls']} Linh Hồn';
    }
    if ((m['stack_star_forger'] ?? 0) > 0) {
      final dust = (m['stack_star_forger'] ?? 1) * 4 + kills * 2;
      st['stardust'] = (st['stardust'] ?? 0) + dust;
      lr['star_forger'] = '${st['stardust']} Bụi Sao';
    }
    if ((m['stack_blossom'] ?? 0) > 0) {
      st['blossom_stacks'] = (st['blossom_stacks'] ?? 0) + 1;
      lr['blossom'] = 'Cộng dồn ${st['blossom_stacks']}';
    }
    if ((m['stack_glutton'] ?? 0) > 0) {
      st['glutton_stacks'] = (st['glutton_stacks'] ?? 0) + 1;
      lr['glutton'] = '+${st['glutton_stacks']! * 45} HP';
    }
    if ((m['stack_chronokeeper'] ?? 0) > 0 && casts > 0) {
      final xpGain = (casts ~/ 2) * 2;
      if (xpGain > 0) {
        st['chrono_xp'] = (st['chrono_xp'] ?? 0) + xpGain;
        player.xp += xpGain;
        lr['chronokeeper'] = '+$xpGain XP';
      }
    }
    if ((m['stack_factory_new'] ?? 0) > 0) {
      st['factory_upgrades'] = (st['factory_upgrades'] ?? 0) + 1;
      lr['factory_new'] = 'Nâng cấp #${st['factory_upgrades']}';
    }
    if ((m['coven'] ?? 0) > 0) {
      final gain = kills * 4 + (wonRound ? 0 : 12);
      if (gain > 0) {
        final ess = (st['coven_essence'] ?? 0) + gain;
        st['coven_essence'] = ess;
        if (ess >= 40 && (st['coven_cashouts'] ?? 0) < ess ~/ 40) {
          st['coven_cashouts'] = ess ~/ 40;
          player.gold += 4;
          lr['coven'] = '+4g ($ess Tinh Hoa)';
          toast('TIÊN HẮC ÁM! Đạt $ess Tinh Hoa (+4g)!');
        }
      }
    }
    if ((m['hyperpop'] ?? 0) > 0) {
      final hpTier = m['hyperpop'] ?? 1;
      final gain = switch (hpTier) {
        1 => 3,
        2 => 6,
        3 => 12,
        _ => 40,
      };
      st['hyperpop_hype'] = (st['hyperpop_hype'] ?? 0) + gain;
      player.freeRerolls += hpTier >= 2 ? 1 : 0;
      lr['hyperpop'] = '+$gain Phấn Khí';
    }
    if ((m['true_damage'] ?? 0) > 0) {
      final gain = wonRound ? 2 : 1;
      st['true_damage_bling'] = (st['true_damage_bling'] ?? 0) + gain;
      player.gold += gain;
      lr['true_damage'] = '+${gain}g Hào Nhoáng';
    }
    if ((m['nitro'] ?? 0) > 0) {
      final gain = 4 * (m['nitro'] ?? 1);
      st['nitro_chrome'] = (st['nitro_chrome'] ?? 0) + gain;
      lr['nitro'] = '${st['nitro_chrome']} Hợp Kim';
    }

    // 19. Periodic & round-based reward traits
    if ((m['periodic_blacksmith'] ?? 0) > 0) {
      final r = (rc['blacksmith'] ?? 0) + 1;
      if (r >= 3 && ItemsData.artifactItems.isNotEmpty) {
        rc['blacksmith'] = 0;
        final aid = ItemsData.artifactItems[rng.nextInt(ItemsData.artifactItems.length)].id;
        player.itemBag.add(aid);
        final aname = ItemsData.byId(aid)?.shortName ?? aid;
        lr['blacksmith'] = '+$aname';
        toast('THẦN RÈN ORNN! Đúc xong $aname!');
      } else {
        rc['blacksmith'] = r;
      }
    }
    // v7.7.0: Set 7.5 Lagoon Seastone cast stack rewards
    final lagTier = m['econ_lagoon'] ?? 0;
    if (lagTier > 0) {
      final gain = switch (lagTier) { 1 => 6, 2 => 10, 3 => 16, _ => 24 };
      final prev = st['lagoon_casts'] ?? 0;
      final next = prev + gain;
      st['lagoon_casts'] = next;
      const milestones = [20, 40, 70, 100, 140, 190];
      for (final ms in milestones) {
        if (prev < ms && next >= ms) {
          if (ms <= 40) {
            player.gold += 6;
            lr['lagoon'] = '+6g (Đá Biển $ms)';
            toast('ĐÁ BIỂN THỦY LONG ($ms)! Thưởng +6g!');
          } else if (ms <= 100) {
            final cid = ItemsData.standardComponentIds[
                rng.nextInt(ItemsData.standardComponentIds.length)];
            player.itemBag.add(cid);
            player.gold += 4;
            lr['lagoon'] = '+1 Mảnh & +4g';
            toast('ĐÁ BIỂN THỦY LONG ($ms)! Thưởng Mảnh đồ & +4g!');
          } else {
            final aid = ItemsData.radiantItems[
                rng.nextInt(ItemsData.radiantItems.length)].id;
            player.itemBag.add(aid);
            player.gold += 10;
            lr['lagoon'] = '+1 Ánh Sáng & +10g';
            toast('KHO BÁU ĐÁ BIỂN ($ms)! Thưởng Ánh Sáng & +10g!');
          }
          break;
        }
      }
    }
    if ((m['periodic_oracle'] ?? 0) > 0) {
      final r = (rc['oracle'] ?? 0) + 1;
      if (r >= 3) {
        rc['oracle'] = 0;
        player.gold += 5;
        lr['oracle'] = '+5g';
        toast('TIÊN TRI TAHM KENCH! Thưởng +5g!');
      } else {
        rc['oracle'] = r;
      }
    }
    if ((m['periodic_junker_king'] ?? 0) > 0) {
      final r = (rc['junker_king'] ?? 0) + 1;
      if (r >= 3) {
        rc['junker_king'] = 0;
        player.gold += 4;
        lr['junker_king'] = '+4g';
        toast('VUA PHẾ LIỆU! +4g nâng cấp!');
      } else {
        rc['junker_king'] = r;
      }
    }
    if ((m['periodic_god_net'] ?? 0) > 0) {
      final r = (rc['god_of_the_net'] ?? 0) + 1;
      if (r >= 2) {
        rc['god_of_the_net'] = 0;
        player.gold += 3;
        lr['god_of_the_net'] = '+3g';
      } else {
        rc['god_of_the_net'] = r;
      }
    }
    if ((m['periodic_commander'] ?? 0) > 0) {
      final r = (rc['commander'] ?? 0) + 1;
      if (r >= 2) {
        rc['commander'] = 0;
        player.freeRerolls += 1;
        lr['commander'] = '+1 đổi shop';
      } else {
        rc['commander'] = r;
      }
    }
    if ((m['periodic_record_mogul'] ?? 0) > 0) {
      final r = (rc['record_mogul'] ?? 0) + 1;
      if (r >= 4) {
        rc['record_mogul'] = 0;
        player.gold += 6;
        lr['record_mogul'] = '+6g';
        toast('HÃNG ĐĨA! Ký hợp đồng +6g!');
      } else {
        rc['record_mogul'] = r;
      }
    }
    if ((m['reward_caretaker'] ?? 0) > 0) {
      player.gold += wonRound ? 2 : 1;
      lr['caretaker'] = wonRound ? '+2g (thắng)' : '+1g';
    }
    if ((m['reward_divine_duelist'] ?? 0) > 0 && wonRound && damageToOpponent > 0) {
      final heal = max(1, (damageToOpponent * 0.15).round());
      player.hp = min(100, player.hp + heal);
      lr['divine_duelist'] = '+$heal HP Linh Thú';
      toast('SONG ĐẤU (M17)! Hồi +$heal HP Linh Thú!');
    }
    if ((m['reward_the_champ'] ?? 0) > 0 && wonRound) {
      st['champ_fans'] = (st['champ_fans'] ?? 0) + 2;
      player.gold += 2;
      lr['the_champ'] = '+2g & fan Poro';
    }
    if ((m['reward_freestyle'] ?? 0) > 0) {
      player.gold += 2;
      lr['freestyle'] = '+2g';
    }
    if ((m['reward_indie'] ?? 0) > 0) {
      player.gold += 2;
      st['indie_fans'] = (st['indie_fans'] ?? 0) + 1;
      lr['indie'] = '+2g & +1 fan';
    }
    if ((m['reward_bat_queen'] ?? 0) > 0 && kills > 0) {
      final g = min(3, kills);
      player.gold += g;
      lr['bat_queen'] = '+${g}g';
    }
    if ((m['reward_soul_killer'] ?? 0) > 0 && kills > 0) {
      player.gold += 2;
      lr['soul_killer'] = '+2g';
    }
    if ((m['quest_bounty_seeker'] ?? 0) > 0) {
      final prog = (st['bounty_progress'] ?? 0) + kills;
      if (prog >= 6) {
        st['bounty_progress'] = prog - 6;
        player.gold += 5;
        lr['bounty_seeker'] = '+5g';
        toast('SĂN THƯỞNG HOÀN TẤT! +5g!');
      } else {
        st['bounty_progress'] = prog;
      }
    }
    if ((m['bard'] ?? 0) > 0) {
      st['bard_doot'] = (st['bard_doot'] ?? 0) + 1;
      if (rng.nextDouble() < 0.45) {
        player.gold += 1;
        lr['bard'] = '+1g Nốt Nhạc';
      }
    }
    if ((m['artist'] ?? 0) > 0) {
      final prog = (rc['artist'] ?? 0) + 1;
      if (prog >= 3) {
        rc['artist'] = 0;
        player.gold += 3;
        lr['artist'] = '+3g tranh vẽ';
      } else {
        rc['artist'] = prog;
      }
    }
    if ((m['ascendant'] ?? 0) > 0) {
      player.freeRerolls += 1;
      lr['ascendant'] = '+1 lượt đổi Bùa';
    }
    if ((m['wildcard'] ?? 0) > 0) {
      player.gold += wonRound ? 2 : 1;
      lr['wildcard'] = wonRound ? '+2g (Sát Thủ)' : '+1g (Rhaast)';
    }
    if ((m['noxus'] ?? 0) > 0 && wonRound) {
      st['noxus_wins'] = min(7, (st['noxus_wins'] ?? 0) + 1);
      lr['noxus'] = 'Chinh phạt ${st['noxus_wins']}/7';
    }
    if ((m['tormented'] ?? 0) > 0) {
      rc['tormented'] = (rc['tormented'] ?? 0) + 1;
      if (rc['tormented'] == 3) {
        lr['tormented'] = 'Đã tiến hóa!';
        toast('QUÁI NHÂN ĐÃ TIẾN HÓA!');
      }
    }
  }

  /// Returns live stacking/reward tracking info for UI display in TraitRail,
  /// TraitDetailDialog, and TopHud. Returns null for standard stat-only traits.
  static TraitTrackerInfo? getTraitTrackerInfo(
    PlayerState player,
    SetDefinition set,
    TraitDefinition trait, {
    ActiveTrait? activeTrait,
  }) {
    final mk = trait.mechanicKey ?? '';
    final st = player.traitStacks;
    final rc = player.traitRoundCounters;
    final last = player.traitLastReward[trait.id];
    final isActive = activeTrait?.isActive ?? false;

    switch (mk) {
      case 'heartsteel':
        if (!isActive && player.heartsteelHearts == 0) return null;
        return TraitTrackerInfo(
          badgeText: '♥${player.heartsteelHearts}',
          title: 'Trái Tim Heartsteel',
          currentValue: player.heartsteelRounds,
          targetValue: 4,
          statusDetail:
              'Đang tích ${player.heartsteelHearts} Trái Tim (${player.heartsteelRounds}/4 vòng). Đủ 4 vòng sẽ nổ hũ hoặc Nâng Cược x2!',
          lastReward: last,
          accentColor: const Color(0xFFF472B6),
        );
      case 'warlord':
        final w = player.warlordWins.clamp(0, 5);
        return TraitTrackerInfo(
          badgeText: '$w/5 thắng',
          title: 'Chiến Tướng Cộng Dồn',
          currentValue: w,
          targetValue: 5,
          statusDetail: 'Thắng $w/5 trận: +${w * 10}% Máu & SMPT vĩnh viễn cho tướng Chiến Tướng.',
          lastReward: last,
          accentColor: const Color(0xFFEF4444),
        );
      case 'astral':
        final r = player.astralRolls % 5;
        return TraitTrackerInfo(
          badgeText: '$r/5 đổi',
          title: 'Quả Cầu Thượng Long',
          currentValue: r,
          targetValue: 5,
          statusDetail: 'Mỗi 5 lượt đổi cửa hàng nhận 1 phần thưởng Thượng Long.',
          lastReward: last,
          accentColor: const Color(0xFF60A5FA),
        );
      case 'econ_pirate':
        return TraitTrackerInfo(
          badgeText: '🪙${st['pirate_gold'] ?? 0}g',
          title: 'Rương Vàng Hải Tặc',
          currentValue: st['pirate_gold'] ?? 0,
          statusDetail: 'Nhận +1 đến +4 vàng sau mỗi giao tranh PvP. Tổng đã thu: ${st['pirate_gold'] ?? 0}g.',
          lastReward: last,
          accentColor: const Color(0xFFFACC15),
        );
      case 'econ_space_pirate':
        return TraitTrackerInfo(
          badgeText: '🪙${st['space_pirate_gold'] ?? 0}g',
          title: 'Kho Báu Không Tặc',
          currentValue: st['space_pirate_gold'] ?? 0,
          statusDetail: 'Nhận vàng mỗi vòng PvP; mốc cao có 35% rơi Mảnh Trang Bị khi thắng.',
          lastReward: last,
          accentColor: const Color(0xFFF59E0B),
        );
      case 'econ_fortune':
        final l = st['fortune_losses'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$l thua',
          title: 'Chuỗi Thần Tài',
          currentValue: l,
          targetValue: 5,
          statusDetail: 'Đang giữ $l trận thua. Thắng trận tiếp theo sẽ nổ hũ vàng (+Mảnh từ 3 thua, +Máy Nhân Bản từ 5 thua)!',
          lastReward: last,
          accentColor: const Color(0xFFEF4444),
        );
      case 'econ_mercenary':
        final l = st['merc_losses'] ?? 0;
        return TraitTrackerInfo(
          badgeText: 'Rương $l',
          title: 'Rương Ngoại Binh',
          currentValue: l,
          targetValue: 4,
          statusDetail: 'Đang tích $l trận thua trong rương. Thắng để mở rương nhận vàng, Mảnh & Tạo Tác!',
          lastReward: last,
          accentColor: const Color(0xFFFB923C),
        );
      case 'econ_underground':
        final p = st['underground_progress'] ?? 0;
        final v = st['underground_vault'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$p/10',
          title: 'Vụ Trộm Đạo Chích (Kho $v)',
          currentValue: p,
          targetValue: 10,
          statusDetail: 'Tiến độ $p/10 (đã mở $v kho báu). Đủ 10 nhận vàng lớn & Mảnh Trang Bị!',
          lastReward: last,
          accentColor: const Color(0xFF38BDF8),
        );
      case 'econ_chem_baron':
        final sh = st['chem_shimmer'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$sh/100',
          title: 'Shimmer Hóa Chủ',
          currentValue: sh,
          targetValue: 100,
          statusDetail: 'Đã tích $sh/100 Shimmer. Đủ 100 mở Chợ Đen nhận vàng + Trang Bị Hóa Chủ độc nhất!',
          lastReward: last,
          accentColor: const Color(0xFF84CC16),
        );
      case 'econ_cypher':
        final intel = st['cypher_intel'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$intel/100',
          title: 'Thông Tin Mã Hóa',
          currentValue: intel,
          targetValue: 100,
          statusDetail: 'Đã tích $intel/100 Thông Tin (nhiều hơn khi chuỗi thua). Đủ 100 nhận vàng lớn & Mảnh!',
          lastReward: last,
          accentColor: const Color(0xFF06B6D4),
        );
      case 'econ_piltover':
        final pwr = st['piltover_power'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '⚡$pwr',
          title: 'Năng Lượng Piltover',
          currentValue: pwr,
          targetValue: 24,
          statusDetail: 'Tích năng lượng khi thua ($pwr), xả năng lượng lấy vàng & Mảnh khi thắng!',
          lastReward: last,
          accentColor: const Color(0xFF38BDF8),
        );
      case 'econ_crystal_gambit':
        final r = rc['crystal_gambit'] ?? 0;
        final pwr = st['crystal_power'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$r/3v',
          title: 'Pha Lê Đánh Cược ($pwr đ)',
          currentValue: r,
          targetValue: 3,
          statusDetail: 'Cứ 3 giao tranh PvP nhận thưởng theo Sức Mạnh Pha Lê ($pwr điểm).',
          lastReward: last,
          accentColor: const Color(0xFFE879F9),
        );
      case 'econ_bilgewater':
        final serp = st['bilge_serpents'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$serp/60',
          title: 'Đồng Ngân Xà Bilgewater',
          currentValue: serp,
          targetValue: 60,
          statusDetail: 'Đã tích $serp/60 Đồng Ngân Xà. Đủ 60 tự đổi thành vàng thưởng!',
          lastReward: last,
          accentColor: const Color(0xFF2DD4BF),
        );
      case 'econ_sugarcraft':
        final layers = st['sugar_layers'] ?? 0;
        final sugar = st['sugar_total'] ?? 0;
        return TraitTrackerInfo(
          badgeText: 'Tầng $layers',
          title: 'Bánh Ngọt (${sugar % 100}/100)',
          currentValue: sugar % 100,
          targetValue: 100,
          statusDetail: 'Đã đạt $layers tầng bánh (+${layers * 6} AD/AP vĩnh viễn & thưởng vàng mỗi tầng mới).',
          lastReward: last,
          accentColor: const Color(0xFFF472B6),
        );
      case 'econ_conqueror':
        final stacks = st['conqueror_stacks'] ?? 0;
        final chests = st['conqueror_chests'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '${stacks % 10}/10',
          title: 'Chinh Phạt (Rương $chests)',
          currentValue: stacks % 10,
          targetValue: 10,
          statusDetail: 'Đã mở $chests Rương (+${chests * 5} AD/AP vĩnh viễn). Tiến độ rương kế: ${stacks % 10}/10 hạ gục.',
          lastReward: last,
          accentColor: const Color(0xFFEF4444),
        );
      case 'econ_golden_ox':
        final tier = st['golden_ox_tier'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '+${tier * 3}%ST',
          title: 'Kim Ngưu Tích Vàng',
          currentValue: player.totalGoldSpent % 25,
          targetValue: 25,
          statusDetail: 'Đã tiêu ${player.totalGoldSpent}g: +${tier * 3}% Khuếch Đại ST & rơi vàng khi hạ gục.',
          lastReward: last,
          accentColor: const Color(0xFFFACC15),
        );
      case 'econ_draconic':
        final r = rc['draconic'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '🥚$r/3v',
          title: 'Trứng Long Tộc',
          currentValue: r,
          targetValue: 3,
          statusDetail: 'Trứng nở sau $r/3 vòng PvP: nhận vàng lớn & Mảnh Trang Bị.',
          lastReward: last,
          accentColor: const Color(0xFF4ADE80),
        );
      case 'econ_shimmerscale':
        return TraitTrackerInfo(
          badgeText: 'Mốc ${st['granted_shimmerscale_tier'] ?? 0}',
          title: 'Trang Bị Kim Long',
          currentValue: st['granted_shimmerscale_tier'] ?? 0,
          statusDetail: 'Nhận trang bị Kim Long độc nhất theo mốc & vàng mỗi vòng PvP.',
          lastReward: last,
          accentColor: const Color(0xFFFACC15),
        );
      case 'grant_inkshadow':
        return TraitTrackerInfo(
          badgeText: 'Xăm ${st['granted_inkshadow_tier'] ?? 0}',
          title: 'Hình Xăm Mặc Ảnh',
          currentValue: st['granted_inkshadow_tier'] ?? 0,
          statusDetail: 'Nhận Hình Xăm độc nhất tự động khi kích hoạt mốc mới!',
          lastReward: last,
          accentColor: const Color(0xFF10B981),
        );
      case 'grant_exotech':
        return TraitTrackerInfo(
          badgeText: 'Exo ${st['granted_exotech_tier'] ?? 0}',
          title: 'Trang Bị Công Nghệ Cao',
          currentValue: st['granted_exotech_tier'] ?? 0,
          statusDetail: 'Nhận trang bị Exotech độc nhất tự động khi đạt mốc mới!',
          lastReward: last,
          accentColor: const Color(0xFF06B6D4),
        );
      case 'grant_psionic':
        return TraitTrackerInfo(
          badgeText: 'T.Bị ${st['granted_psionic_tier'] ?? 0}',
          title: 'Trang Bị Siêu Linh',
          currentValue: st['granted_psionic_tier'] ?? 0,
          statusDetail: 'Nhận trang bị Siêu Linh cường hóa khi kích hoạt mốc mới.',
          lastReward: last,
          accentColor: const Color(0xFFC084FC),
        );
      case 'stack_forgotten':
        final w = st['forgotten_wins'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$w/5 thắng',
          title: 'Suy Vong Cộng Dồn',
          currentValue: w,
          targetValue: 5,
          statusDetail: '+${w * 10}% SMCK & SMPT vĩnh viễn cho tướng Suy Vong (tối đa 5 trận thắng).',
          lastReward: last,
          accentColor: const Color(0xFF34D399),
        );
      case 'stack_anima_fame':
        final fame = st['anima_fame'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '+${fame * 6}HP',
          title: 'Danh Tiếng Siêu Thú',
          currentValue: fame,
          statusDetail: 'Đã tích $fame Danh Tiếng: +${fame * 6} Máu tối đa vĩnh viễn!',
          lastReward: last,
          accentColor: const Color(0xFFF472B6),
        );
      case 'stack_8bit':
        final score = st['8bit_score'] ?? 0;
        final t = st['8bit_tier'] ?? 0;
        return TraitTrackerInfo(
          badgeText: 'Lv$t',
          title: 'Kỷ Lục 8-Bit ($score)',
          currentValue: score % 4000,
          targetValue: 4000,
          statusDetail: 'Vượt $t kỷ lục (+${t * 4}% AD vĩnh viễn). Tiến độ kỷ lục kế: ${score % 4000}/4000 ST.',
          lastReward: last,
          accentColor: const Color(0xFF22D3EE),
        );
      case 'stack_dryad':
        final souls = st['dryad_souls'] ?? 0;
        final per = (activeTrait?.activeTier != null && activeTrait!.count >= 6)
            ? 14
            : ((activeTrait?.count ?? 0) >= 4 ? 9 : 6);
        return TraitTrackerInfo(
          badgeText: '+${souls * per}HP',
          title: 'Linh Hồn Thần Rừng',
          currentValue: souls,
          statusDetail: 'Đã thu $souls linh hồn: +${souls * per} Máu tối đa vĩnh viễn cho Thần Rừng.',
          lastReward: last,
          accentColor: const Color(0xFF4ADE80),
        );
      case 'stack_old_growth':
        final s = st['old_growth_hp'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '+${s * 30}HP',
          title: 'Cổ Thụ Vĩnh Viễn',
          currentValue: s,
          statusDetail: '+${s * 30} Máu tối đa vĩnh viễn (+30 Máu mỗi mạng hạ gục).',
          lastReward: last,
          accentColor: const Color(0xFF22C55E),
        );
      case 'stack_ravenous':
        final miss = (100 - player.hp).clamp(0, 99);
        return TraitTrackerInfo(
          badgeText: '+${(miss * 0.8).round()}%ST',
          title: 'Phàm Ăn Briar',
          currentValue: miss,
          targetValue: 99,
          statusDetail: 'Đã mất $miss HP Linh Thú → +${(miss * 0.8).toStringAsFixed(1)}% Khuếch Đại Sát Thương!',
          lastReward: last,
          accentColor: const Color(0xFFEF4444),
        );
      case 'shadow_isles':
        final souls = st['shadow_souls'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$souls hồn',
          title: 'Linh Hồn Đảo Bóng Đêm',
          currentValue: souls,
          statusDetail: 'Đã thu $souls Linh Hồn (+${(souls * 0.8).toStringAsFixed(1)} AD/AP vĩnh viễn).',
          lastReward: last,
          accentColor: const Color(0xFF2DD4BF),
        );
      case 'stack_star_forger':
        final dust = st['stardust'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '✨$dust',
          title: 'Bụi Sao Ác Long',
          currentValue: dust,
          statusDetail: 'Đã tích $dust Bụi Sao (+${(dust * 1.2).toStringAsFixed(1)} SMPT & Khuếch Đại ST).',
          lastReward: last,
          accentColor: const Color(0xFFA855F7),
        );
      case 'stack_glutton':
        final g = st['glutton_stacks'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '+${g * 45}HP',
          title: 'Phàm Ăn Tahm Kench',
          currentValue: g,
          statusDetail: 'Đã tích $g tầng: +${g * 45} HP & +${g * 4} SMPT vĩnh viễn.',
          lastReward: last,
          accentColor: const Color(0xFFFB923C),
        );
      case 'stack_blossom':
        final b = st['blossom_stacks'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '+${b * 4}',
          title: 'Hoa Linh Cường Hóa',
          currentValue: b,
          statusDetail: 'Đã cường hóa $b vòng: +${b * 4} AD/AP vĩnh viễn.',
          lastReward: last,
          accentColor: const Color(0xFFF9A8D4),
        );
      case 'stack_factory_new':
        final u = st['factory_upgrades'] ?? 0;
        return TraitTrackerInfo(
          badgeText: 'Nâng $u',
          title: 'Kho Vũ Khí Tối Tân',
          currentValue: u,
          statusDetail: 'Đã nâng cấp $u lần (+${u * 12} AD & +${u * 6}% Tốc đánh).',
          lastReward: last,
          accentColor: const Color(0xFFF59E0B),
        );
      case 'stack_gu_feng':
        return TraitTrackerInfo(
          badgeText: 'Lv${player.level}',
          title: 'Cổ Phong Theo Cấp',
          currentValue: player.level,
          targetValue: 10,
          statusDetail: 'Cấp ${player.level}: +${player.level * 45} HP, +${player.level * 4} AD/AP.',
          lastReward: last,
          accentColor: const Color(0xFF38BDF8),
        );
      case 'coven':
        final ess = st['coven_essence'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$ess TH',
          title: 'Tinh Hoa Tiên Hắc Ám',
          currentValue: ess % 40,
          targetValue: 40,
          statusDetail: 'Tổng $ess Tinh Hoa. Cứ mỗi 40 Tinh Hoa nhận thưởng vàng!',
          lastReward: last,
          accentColor: const Color(0xFFC084FC),
        );
      case 'hyperpop':
        return TraitTrackerInfo(
          badgeText: '${st['hyperpop_hype'] ?? 0} PK',
          title: 'Phấn Khí Hyperpop',
          currentValue: st['hyperpop_hype'] ?? 0,
          statusDetail: 'Tạo Phấn Khí & lượt đổi miễn phí sau giao tranh PvP.',
          lastReward: last,
          accentColor: const Color(0xFFEC4899),
        );
      case 'true_damage':
        return TraitTrackerInfo(
          badgeText: '${st['true_damage_bling'] ?? 0} HN',
          title: 'Hào Nhoáng True Damage',
          currentValue: st['true_damage_bling'] ?? 0,
          statusDetail: 'Tích Hào Nhoáng & vàng thưởng sau mỗi trận PvP.',
          lastReward: last,
          accentColor: const Color(0xFFF472B6),
        );
      case 'nitro':
        return TraitTrackerInfo(
          badgeText: '${st['nitro_chrome'] ?? 0} HK',
          title: 'Hợp Kim Chiến Đội',
          currentValue: st['nitro_chrome'] ?? 0,
          statusDetail: 'Tích Hợp Kim cường hóa Robot T-Hex sau mỗi vòng.',
          lastReward: last,
          accentColor: const Color(0xFF06B6D4),
        );
      case 'periodic_blacksmith':
        final r = rc['blacksmith'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$r/3v',
          title: 'Lò Rèn Ornn',
          currentValue: r,
          targetValue: 3,
          statusDetail: 'Đúc 1 Tạo Tác Ornn miễn phí sau mỗi 3 vòng PvP ($r/3).',
          lastReward: last,
          accentColor: const Color(0xFFF97316),
        );
      case 'econ_lagoon':
        final casts = st['lagoon_casts'] ?? 0;
        const milestones = [20, 40, 70, 100, 140, 190];
        final nextMs = milestones.firstWhere((m) => m > casts, orElse: () => casts + 50);
        return TraitTrackerInfo(
          badgeText: '$casts/$nextMs',
          title: 'Đá Biển Thủy Long',
          currentValue: casts,
          targetValue: nextMs,
          statusDetail: 'Tích $casts tầng Đá Biển. Mốc kế: $nextMs (Vàng / Mảnh đồ / Ánh Sáng).',
          lastReward: last,
          accentColor: const Color(0xFF0EA5E9),
        );
      case 'periodic_oracle':
        final r = rc['oracle'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$r/3v',
          title: 'Thưởng Tiên Tri',
          currentValue: r,
          targetValue: 3,
          statusDetail: 'Tahm Kench trao +5g mỗi 3 vòng PvP ($r/3).',
          lastReward: last,
          accentColor: const Color(0xFFFACC15),
        );
      case 'periodic_junker_king':
        final r = rc['junker_king'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$r/3v',
          title: 'Kho Vua Phế Liệu',
          currentValue: r,
          targetValue: 3,
          statusDetail: 'Nhận +4g nâng cấp sau mỗi 3 vòng PvP ($r/3).',
          lastReward: last,
          accentColor: const Color(0xFFFB923C),
        );
      case 'periodic_god_net':
        final r = rc['god_of_the_net'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$r/2v',
          title: 'Mod Bá Chủ Mạng',
          currentValue: r,
          targetValue: 2,
          statusDetail: 'Nhận thưởng mỗi 2 vòng PvP ($r/2).',
          lastReward: last,
          accentColor: const Color(0xFF38BDF8),
        );
      case 'periodic_commander':
        final r = rc['commander'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$r/2v',
          title: 'Lệnh Chỉ Huy',
          currentValue: r,
          targetValue: 2,
          statusDetail: 'Nhận lượt đổi miễn phí mỗi 2 vòng PvP ($r/2).',
          lastReward: last,
          accentColor: const Color(0xFF60A5FA),
        );
      case 'periodic_record_mogul':
        final r = rc['record_mogul'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$r/4v',
          title: 'Hợp Đồng Hãng Đĩa',
          currentValue: r,
          targetValue: 4,
          statusDetail: 'Nhận +6g mỗi 4 vòng PvP ($r/4).',
          lastReward: last,
          accentColor: const Color(0xFFFACC15),
        );
      case 'econ_anima_s17':
        return TraitTrackerInfo(
          badgeText: '${st['anima_s17_parts'] ?? 0} LK',
          title: 'Linh Kiện Siêu Thú (M17)',
          currentValue: st['anima_s17_parts'] ?? 0,
          statusDetail: 'Thua giao tranh PvP nhận vàng & Linh Kiện nâng cấp vũ khí.',
          lastReward: last,
          accentColor: const Color(0xFFF472B6),
        );
      case 'yordle_free_unit':
        return TraitTrackerInfo(
          badgeText: '+${st['yordle_rerolls'] ?? 0} đổi',
          title: 'Lượt Đổi Yordle',
          currentValue: st['yordle_rerolls'] ?? 0,
          statusDetail: 'Nhận +1 lượt Đổi Shop miễn phí sau mỗi giao tranh PvP.',
          lastReward: last,
          accentColor: const Color(0xFF4ADE80),
        );
      case 'punk':
        return TraitTrackerInfo(
          badgeText: '+${st['punk_rerolls'] ?? 0} đổi',
          title: 'Punk Đổi Shop',
          currentValue: st['punk_rerolls'] ?? 0,
          statusDetail: 'Nhận +1 lượt Đổi Shop miễn phí sau mỗi vòng PvP.',
          lastReward: last,
          accentColor: const Color(0xFFEC4899),
        );
      case 'quest_bounty_seeker':
        final p = st['bounty_progress'] ?? 0;
        return TraitTrackerInfo(
          badgeText: '$p/6',
          title: 'Nhiệm Vụ Săn Thưởng',
          currentValue: p,
          targetValue: 6,
          statusDetail: 'Hạ gục 6 tướng địch nhận +5g thưởng nóng ($p/6).',
          lastReward: last,
          accentColor: const Color(0xFFF59E0B),
        );
      case 'stack_chronokeeper':
        return TraitTrackerInfo(
          badgeText: '+${st['chrono_xp'] ?? 0}XP',
          title: 'XP Giám Hộ',
          currentValue: st['chrono_xp'] ?? 0,
          statusDetail: 'Tích lũy XP tự động theo số lần tung chiêu trong giao tranh.',
          lastReward: last,
          accentColor: const Color(0xFF38BDF8),
        );
      case 'reward_the_champ':
        return TraitTrackerInfo(
          badgeText: '${st['champ_fans'] ?? 0} fan',
          title: 'Fan Poro Nhà Vô Địch',
          currentValue: st['champ_fans'] ?? 0,
          statusDetail: 'Thắng PvP nhận +2g và fan hâm mộ Poro.',
          lastReward: last,
          accentColor: const Color(0xFFFACC15),
        );
      case 'reward_indie':
        return TraitTrackerInfo(
          badgeText: '${st['indie_fans'] ?? 0} fan',
          title: 'Người Theo Dõi Indie',
          currentValue: st['indie_fans'] ?? 0,
          statusDetail: 'Nhận +2g và người theo dõi mới sau mỗi trận PvP.',
          lastReward: last,
          accentColor: const Color(0xFFC084FC),
        );
      default:
        return null;
    }
  }
}
