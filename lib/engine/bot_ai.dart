import 'dart:math';
import '../data/anomalies_powerups_data.dart';
import '../data/augments_data.dart';
import '../data/charms_wisps_data.dart';
import '../data/items_data.dart';
import '../models/augment.dart';
import '../models/item.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/rank_models.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';
import 'hex_grid.dart';
import 'shop_manager.dart';
import 'synergy_calculator.dart';

enum _UnitRole { rangedAd, hybridAs, meleeAd, meleeAp, apCarry, tank }

class BotAI {
  // Pure AD items: must NOT be equipped on AP carries when avoidable.
  static const _pureAdItems = {
    'deathblade',
    'infinity_edge',
    'last_whisper',
    'runaans',
    'steraks_gage',
    'art_gold_collector',
    'art_silvermere_dawn',
    'art_prowlers_claw',
    'art_snipers_focus',
    'art_rapid_firecannon',
    'art_fishbones',
    'shim_dravens_axe',
    'zaun_robotic_arm',
    'exo_holobow',
    'exo_flux_capacitor',
    'chem_executioners_chainblade',
    'ink_bombardment',
  };

  // Pure AP/caster items: must NOT be equipped on pure AD carries when avoidable.
  static const _pureApItems = {
    'rabadons',
    'archangels',
    'blue_buff',
    'jeweled_gauntlet',
    'morellonomicon',
    'statikk_shiv',
    'art_manazane',
    'art_ludens',
    'art_zhonyas',
    'art_horizon_focus',
    'art_lich_bane',
    'art_blighting_jewel',
    'shim_goldmancers_staff',
    'shim_philosophers_stone',
    'zaun_virulent_bioware',
    'chem_shimmer_bloom',
    'ink_toxin',
  };

  // Pure Tank items: belong on frontline tanks.
  static const _pureTankItems = {
    'warmogs',
    'gargoyle',
    'bramble_vest',
    'dragons_claw',
    'sunfire',
    'redemption',
    'protectors_vow',
    'evenshroud',
    'steadfast_heart',
    'art_hullcrusher',
    'art_moguls_mail',
    'art_eternal_winter',
    'art_unending_despair',
    'art_innervating_locket',
    'shim_moguls_mail',
    'shim_determined_investor',
    'shim_diamond_hands',
    'art_talisman_ascension',
    'zaun_hextech_exoskeleton',
    'zaun_unstable_chemtech',
    'exo_chassis',
    'exo_cybercoil',
    'exo_repulsor_lantern',
    'chem_pill_armor',
    'ink_protection',
    'ink_vitality',
  };

  static const _adBis = {
    'infinity_edge',
    'last_whisper',
    'giantslayer',
    'guinsoo',
    'bloodthirster',
    'runaans',
    'deathblade',
    'steraks_gage',
    'edge_of_night',
    'red_buff',
    'hand_of_justice',
    'guardbreaker',
    'quicksilver',
    'spear_shojin',
  };
  static const _meleeAdBis = {
    'bloodthirster',
    'titans_resolve',
    'steraks_gage',
    'hand_of_justice',
    'edge_of_night',
    'infinity_edge',
    'quicksilver',
    'last_whisper',
    'guardbreaker',
    'giantslayer',
    'art_deaths_defiance',
    'art_prowlers_claw',
    'art_silvermere_dawn',
  };
  static const _meleeApBis = {
    'bloodthirster',
    'hand_of_justice',
    'jeweled_gauntlet',
    'ionic_spark',
    'crownguard',
    'titans_resolve',
    'rabadons',
    'nashors',
    'edge_of_night',
    'hextech_gunblade',
    'guardbreaker',
    'quicksilver',
    'art_zhonyas',
  };
  static const _apBis = {
    'spear_shojin',
    'blue_buff',
    'jeweled_gauntlet',
    'rabadons',
    'morellonomicon',
    'nashors',
    'archangels',
    'statikk_shiv',
    'hextech_gunblade',
    'adaptive_helm',
    'hand_of_justice',
    'guardbreaker',
    'giantslayer',
    'red_buff',
    'guinsoo',
  };
  static const _hybridAsBis = {
    'guinsoo',
    'giantslayer',
    'red_buff',
    'nashors',
    'statikk_shiv',
    'hextech_gunblade',
    'hand_of_justice',
    'guardbreaker',
    'spear_shojin',
    'quicksilver',
    'jeweled_gauntlet',
    'titans_resolve',
  };
  static const _pureApCasterOnly = {
    'blue_buff',
    'rabadons',
    'archangels',
  };
  static const _tankBis = {
    'warmogs',
    'gargoyle',
    'bramble_vest',
    'dragons_claw',
    'sunfire',
    'redemption',
    'protectors_vow',
    'evenshroud',
    'steadfast_heart',
    'crownguard',
    'ionic_spark',
    'adaptive_helm',
  };

  static const _adComponents = {'sword', 'bow', 'glove'};
  static const _apComponents = {'rod', 'tear'};
  static const _tankComponents = {'vest', 'cloak', 'belt'};

  static const _carryMeleeTraits = {
    'duelist',
    'assassin',
    'shade',
    'slayer',
    'challenger',
    'blademaster',
    'executioner',
    'reaper',
    'warrior',
    'edgelord',
    'quickstriker',
    'crowd_diver',
    'hitmaker',
    'renegade',
    'infiltrator',
    'rogue',
    'ambusher',
    'pit_fighter',
    'exile',
    'luchador',
    'mosher',
    'striker',
    'skirmisher',
    'berserker',
    'legionnaire',
    'vanquisher',
    'swiftstriker',
    'ravager',
    'marauder',
    'divine_duelist',
    'daredevil',
    'dragonsoul',
    'victorious',
    'inanimate',
    'reaver_king',
  };

  static const _tankTraits = {
    'vanguard',
    'bastion',
    'warden',
    'guardian',
    'bodyguard',
    'protector',
    'brawler',
    'bruiser',
    'juggernaut',
    'defender',
    'behemoth',
    'knight',
    'colossus',
    'heavyweight',
    'sentinel',
    'cavalier',
    'watcher',
    'aegis',
    'ironclad',
    'mascot',
    'frontman',
    'bulwark',
    'adept',
    'mecha_prime',
    'shapeshifter',
    'monolith',
    'steel',
    'darkflight',
    'riftwalker',
  };

  static const _casterTraits = {
    'mage',
    'sorcerer',
    'arcanist',
    'invoker',
    'spellweaver',
    'scholar',
    'prodigy',
    'techie',
    'incantor',
    'spellslinger',
    'dazzler',
    'strategist',
    'elementalist',
    'mystic',
    'sage',
    'visionary',
    'dynamo',
    'evoker',
    'multicaster',
    'disruptor',
    'conduit',
    'preserver',
    'enchanter',
    'replicator',
    'dominator',
    'heart',
    'oracle',
    'starcaller',
    'fabled',
    'debonair',
    'lagoon',
    'syphoner',
    'mastermind',
  };

  static const _rangedAdTraits = {
    'ranger',
    'gunslinger',
    'sniper',
    'marksman',
    'sharpshooter',
    'hunter',
    'deadeye',
    'rapidfire',
    'big_shot',
    'gunner',
    'swiftshot',
    'artillerist',
    'quickdraw',
    'cannonneer',
    'cannoneer',
    'longshot',
    'sureshot',
    'multistriker',
    'trickshot',
    'twinshot',
    'blaster',
    'hitmaker',
    'ace',
    'infiniteam',
    'bilgewater',
  };

  static String _canonicalItemKey(String id) {
    if (id.startsWith('rad_')) {
      final sub = id.substring(4);
      return switch (sub) {
        'bramble' => 'bramble_vest',
        'gunblade' => 'hextech_gunblade',
        'titans' => 'titans_resolve',
        _ => sub,
      };
    }
    if (id.startsWith('shd_')) {
      final sub = id.substring(4);
      return switch (sub) {
        'shojin' => 'spear_shojin',
        _ => sub,
      };
    }
    return id;
  }

  static bool _isApRole(_UnitRole r) =>
      r == _UnitRole.apCarry || r == _UnitRole.meleeAp;

  static bool _isAdRole(_UnitRole r) =>
      r == _UnitRole.rangedAd || r == _UnitRole.meleeAd;

  static bool _isHybridAsRole(_UnitRole r) => r == _UnitRole.hybridAs;

  static bool _isCarryRole(_UnitRole r) => r != _UnitRole.tank;

  static _UnitRole _classifyUnitRole(ChampionDefinition c) {
    final traits = c.traits.toSet();
    final isTankTrait = traits.any(_tankTraits.contains);
    final isMeleeCarryTrait = traits.any(_carryMeleeTraits.contains);
    final isCasterTrait = traits.any(_casterTraits.contains);
    final isRangedAdTrait = traits.any(_rangedAdTraits.contains);
    final isTankAbility = c.ability.type == AbilityType.shieldBuff ||
        c.ability.type == AbilityType.knockupSlam ||
        c.ability.shieldPower >= 250 ||
        c.ability.customHandlerKey == 'blitzcrank_hook' ||
        c.ability.customHandlerKey == 'thresh_lantern_pull';

    if (c.range <= 1) {
      if ((isTankTrait && !isMeleeCarryTrait) ||
          (isTankAbility && !isMeleeCarryTrait && c.ad < 70) ||
          c.armor >= 42 ||
          c.hp >= 780) {
        return _UnitRole.tank;
      }
      if (isMeleeCarryTrait) {
        return ((c.ability.isMagic &&
                    !traits.contains('blademaster') &&
                    !traits.contains('duelist') &&
                    c.ad < 70) ||
                isCasterTrait)
            ? _UnitRole.meleeAp
            : _UnitRole.meleeAd;
      }
      if (isCasterTrait) return _UnitRole.meleeAp;
      if (c.armor >= 35 || c.hp >= 650 || isTankAbility) return _UnitRole.tank;
      if (c.ability.isMagic && c.ad < 60) return _UnitRole.meleeAp;
      return _UnitRole.meleeAd;
    }

    if (c.range == 2) {
      if (isTankTrait && !isRangedAdTrait && !isCasterTrait) {
        if (c.hp >= 750 && c.ability.isMagic) return _UnitRole.meleeAp;
        if (c.hp >= 650 || isTankAbility || traits.contains('shapeshifter')) {
          return _UnitRole.tank;
        }
      }
      if (isRangedAdTrait) {
        return c.ability.isMagic ? _UnitRole.hybridAs : _UnitRole.rangedAd;
      }
      if (isCasterTrait) return _UnitRole.apCarry;
      if (c.ability.isMagic) return _UnitRole.apCarry;
      return _UnitRole.rangedAd;
    }

    // c.range >= 3
    if (isRangedAdTrait && !isCasterTrait) {
      return c.ability.isMagic ? _UnitRole.hybridAs : _UnitRole.rangedAd;
    }
    if (isCasterTrait && !isRangedAdTrait) return _UnitRole.apCarry;
    if (c.ability.isMagic) {
      if (c.ability.asBuff > 0) return _UnitRole.hybridAs;
      return _UnitRole.apCarry;
    }
    return _UnitRole.rangedAd;
  }

  static bool _isHighTier(RankTier t) =>
      t == RankTier.diamond ||
      t == RankTier.master ||
      t == RankTier.grandmaster ||
      t == RankTier.challenger;

  static bool _isSmartTier(RankTier t) =>
      t == RankTier.platinum || _isHighTier(t);

  static bool _isCasualTier(RankTier t) =>
      t == RankTier.bronze || t == RankTier.silver;

  static bool _isGoldPlus(RankTier t) => t.index >= RankTier.gold.index;

  static int _countContestedCopies(
    MatchState match,
    PlayerState self,
    String championId,
  ) {
    int total = 0;
    for (final p in match.players) {
      if (!p.alive || p.id == self.id) continue;
      for (final u in p.units) {
        if (u.championId != championId) continue;
        total += switch (u.starLevel) {
          2 => 3,
          3 => 9,
          4 => 27,
          _ => 1,
        };
      }
    }
    return total;
  }

  static BotStyle _effectiveStrategy(
    PlayerState bot,
    RankTier rankTier,
    RankBotProfile profile,
  ) {
    if (rankTier == RankTier.bronze) return BotStyle.flex;
    if (rankTier == RankTier.silver) {
      return switch (bot.botStyle) {
        BotStyle.econ || BotStyle.lossStreak => BotStyle.econ,
        BotStyle.reroll || BotStyle.hyperRoll => BotStyle.reroll,
        _ => BotStyle.flex,
      };
    }
    if (rankTier == RankTier.gold) {
      return switch (bot.botStyle) {
        BotStyle.hyperRoll => BotStyle.reroll,
        BotStyle.lossStreak => BotStyle.econ,
        BotStyle.vertical => BotStyle.aggro,
        _ => bot.botStyle,
      };
    }
    // Platinum+ uses all 7 authentic TFT archetypes!
    return bot.botStyle;
  }

  static int _effectiveInterestCapGold(
    PlayerState bot,
    RankBotProfile profile,
    RankTier rankTier,
  ) {
    final capFromState = bot.interestCap * 10;
    if (bot.bonusInterestCap > 0 && _isGoldPlus(rankTier)) {
      return capFromState;
    }
    return min(capFromState, profile.interestTarget);
  }

  /// Computes a bot's currently needed traits & champion IDs (3★ targets + active
  /// 2★ pairs) so [ShopManager.rollShop] can apply the hard-capped <=10% boost.
  static ({Set<String> preferredTraits, Set<String> preferredChampionIds})
      computeNeededShopTargets(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
  ) {
    final rankTier = match.rankTier;
    final profile = RankBotProfile.forRank(rankTier, match.rankDivision);
    final strategy = _effectiveStrategy(bot, rankTier, profile);
    final coreTraits = _pickCoreTraits(
      match,
      bot,
      set,
      strategy: strategy,
      profile: profile,
    );
    final threeStarTargets = profile.chasesThreeStars
        ? _pickThreeStarTargets(match, bot, set, coreTraits, rankTier, profile)
        : <String>{};
    final preferredChamps = <String>{...threeStarTargets};
    final onBoardIds = bot.boardUnits.map((u) => u.championId).toSet();
    final seen = <String>{};
    for (final u in bot.units) {
      if (!seen.add(u.championId)) continue;
      final raw = _totalRawCopies(bot, u.championId);
      if (raw >= 9) continue;
      if (raw == 2) {
        final champ = set.getChampion(u.championId);
        if (champ == null) continue;
        final inCore = SynergyCalculator.effectiveTraitsOf(u, set)
            .any(coreTraits.contains);
        if (onBoardIds.contains(u.championId) || inCore) {
          preferredChamps.add(u.championId);
        }
      }
    }
    return (
      preferredTraits: coreTraits,
      preferredChampionIds: preferredChamps,
    );
  }

  static ({int targetLevel, int goldReserve, int maxRolls, bool isRollDownRound})
      _computeStrategyPlan({
    required MatchState match,
    required PlayerState bot,
    required SetDefinition set,
    required RankTier rankTier,
    required RankBotProfile profile,
    required BotStyle strategy,
    required Set<String> threeStarTargets,
    required Set<String> highCostTargets,
  }) {
    final primaryChaseCost = threeStarTargets.isEmpty
        ? 0
        : (set.getChampion(threeStarTargets.first)?.cost ?? 0);
    final maxChaseCopies = threeStarTargets.isEmpty
        ? 0
        : _totalRawCopies(bot, threeStarTargets.first);
    final panicHp = profile.panicHp;
    final effectiveCap = _effectiveInterestCapGold(bot, profile, rankTier);

    final isStandardRollDown = _isSmartTier(rankTier) &&
        ((match.stage == 3 &&
                match.round == 2 &&
                (bot.hp <= 78 || _avgStar(bot) < 1.5)) ||
            (match.stage == 4 && (match.round == 1 || match.round == 2)) ||
            (match.stage == 5 && match.round == 1));

    if (_isCasualTier(rankTier)) {
      final lvl = (strategy == BotStyle.reroll && match.stage <= 4)
          ? (match.stage + 1).clamp(3, 6)
          : (match.stage + 2).clamp(3, 8);
      final reserve = (match.stage >= 3 && bot.hp > 35)
          ? (strategy == BotStyle.econ
              ? effectiveCap
              : max(10, effectiveCap - 10))
          : 0;
      final rolls = bot.hp <= 35
          ? profile.maxRollsBase + 1
          : (strategy == BotStyle.reroll
              ? profile.maxRollsBase + 1
              : profile.maxRollsBase);
      return (
        targetLevel: lvl,
        goldReserve: reserve,
        maxRolls: rolls,
        isRollDownRound: false,
      );
    }

    int targetLevel = _optimalTempoLevel(match.stage, match.round, strategy);
    int goldReserve;
    int maxRolls;
    bool isRollDownRound = isStandardRollDown;

    switch (strategy) {
      case BotStyle.aggro:
        // Tempo Win-Streak: aggressive early leveling to preserve streak!
        goldReserve = bot.hp <= panicHp
            ? 0
            : (isRollDownRound
                ? (rankTier == RankTier.challenger ? 0 : 10)
                : (bot.winStreak >= 2
                    ? max(10, effectiveCap - 20)
                    : max(20, effectiveCap - 10)));
        maxRolls = bot.hp <= panicHp
            ? profile.maxRollsBase + 5
            : (isRollDownRound
                ? profile.maxRollsBase + 3
                : (bot.winStreak >= 2
                    ? profile.maxRollsBase + 2
                    : profile.maxRollsBase));
      case BotStyle.econ:
        // Fast 8 / Fast 9: protect strict interest through Stages 2-3, roll deep at 4-2 / 5-1.
        final isFastRollWindow = (match.stage == 4 && match.round == 2) ||
            (match.stage == 5 && match.round == 1) ||
            match.stage >= 6;
        isRollDownRound = isFastRollWindow;
        if (bot.hp <= panicHp) {
          goldReserve = 0;
          maxRolls = profile.maxRollsBase + 6;
        } else if (isFastRollWindow) {
          goldReserve = rankTier == RankTier.challenger ? 0 : 10;
          maxRolls = profile.maxRollsBase + 6;
        } else if (match.stage <= 3) {
          goldReserve = effectiveCap;
          maxRolls = match.stage <= 2 ? 1 : 2;
        } else {
          goldReserve = effectiveCap;
          maxRolls = profile.maxRollsBase;
        }
      case BotStyle.reroll:
        // Slow-Roll 3★: pause at optimal odds level, roll only excess gold above interest target.
        final shouldSlowRoll = profile.chasesThreeStars &&
            threeStarTargets.isNotEmpty &&
            primaryChaseCost <= 3 &&
            match.stage <= 5;
        if (shouldSlowRoll && match.stage < 5) {
          final capLvl =
              primaryChaseCost == 1 ? 5 : (primaryChaseCost == 2 ? 6 : 7);
          targetLevel = min(targetLevel, capLvl);
        }
        if (bot.hp <= panicHp) {
          goldReserve = 0;
          maxRolls = profile.maxRollsBase + 6;
        } else if (maxChaseCopies >= 7 && match.stage >= 3) {
          goldReserve = maxChaseCopies >= 8 ? 0 : 10;
          maxRolls = max(profile.maxRollsBase + 8, 18);
          isRollDownRound = true;
        } else if (shouldSlowRoll) {
          goldReserve = effectiveCap;
          maxRolls = profile.maxRollsBase + 8;
        } else {
          goldReserve = match.stage >= 6 ? 0 : effectiveCap;
          maxRolls = profile.maxRollsBase;
        }
      case BotStyle.hyperRoll:
        // Hyper-Roll 3-1: save XP in Stage 2, big roll-down at 3-1 (and 3-2 if close).
        final isHyperWindow = (match.stage == 3 && match.round == 1) ||
            (match.stage == 3 &&
                match.round == 2 &&
                primaryChaseCost <= 2 &&
                maxChaseCopies >= 5);
        if (isHyperWindow) isRollDownRound = true;
        if (match.stage <= 2) {
          targetLevel = min(targetLevel, 4);
          goldReserve = bot.hp <= panicHp ? 0 : min(30, effectiveCap);
          maxRolls = 1;
        } else if (isHyperWindow) {
          goldReserve = 10;
          maxRolls = profile.maxRollsBase + 9;
        } else if (bot.hp <= panicHp) {
          goldReserve = 0;
          maxRolls = profile.maxRollsBase + 6;
        } else {
          goldReserve = match.stage >= 6 ? 0 : effectiveCap;
          maxRolls = (primaryChaseCost <= 2 && maxChaseCopies >= 5 && match.stage <= 4)
              ? profile.maxRollsBase + 6
              : profile.maxRollsBase;
        }
      case BotStyle.lossStreak:
        // Open-Fort / Loss-Streak Comeback: protect 50g+ through Stage 2 & 3-1 while healthy,
        // then flip into a big stabilization roll-down at 3-2 / 4-1 or HP <= 48!
        final isOpenPhase = match.stage <= 2 || (match.stage == 3 && match.round == 1);
        final isStabilizeWindow = (match.stage == 3 && match.round == 2) ||
            (match.stage == 4 && match.round == 1) ||
            bot.hp <= 48;
        if (isStabilizeWindow) isRollDownRound = true;
        if (bot.hp <= panicHp) {
          goldReserve = 0;
          maxRolls = profile.maxRollsBase + 7;
        } else if (isOpenPhase && bot.lossStreak >= 2 && bot.hp > 48) {
          goldReserve = effectiveCap;
          maxRolls = 0;
        } else if (isStabilizeWindow) {
          goldReserve = 10;
          maxRolls = profile.maxRollsBase + 6;
        } else {
          goldReserve = match.stage >= 6 ? 0 : effectiveCap;
          maxRolls = profile.maxRollsBase;
        }
      case BotStyle.vertical:
        // Vertical Trait Chase: level smoothly to fit 6/8+ breakpoints and roll down at spikes.
        if (bot.hp <= panicHp) {
          goldReserve = 0;
          maxRolls = profile.maxRollsBase + 5;
        } else if (isRollDownRound) {
          goldReserve = rankTier == RankTier.challenger ? 0 : 10;
          maxRolls = profile.maxRollsBase + 3;
        } else {
          goldReserve = match.stage >= 6
              ? 0
              : (match.stage >= 3 ? effectiveCap : 20);
          maxRolls = profile.maxRollsBase;
        }
      case BotStyle.flex:
        // Meta Flex Pivot: balanced econ, roll down cleanly on 3-2 / 4-1 / 4-2 / 5-1.
        final shouldSlowRollFlex = profile.chasesThreeStars &&
            maxChaseCopies >= 5 &&
            match.stage >= 3;
        if (bot.hp <= panicHp) {
          goldReserve = 0;
          maxRolls = profile.maxRollsBase + 5;
        } else if (isRollDownRound) {
          goldReserve = rankTier == RankTier.challenger ? 0 : 10;
          maxRolls = profile.maxRollsBase + 3;
        } else if (shouldSlowRollFlex) {
          goldReserve = effectiveCap;
          maxRolls = profile.maxRollsBase + 6;
        } else {
          goldReserve = match.stage >= 6
              ? 0
              : (match.stage >= 3 ? effectiveCap : 20);
          maxRolls = profile.maxRollsBase;
        }
    }

    // Smart pivot: if a reroll/hyper-roll bot reaches Stage 4-2 without a real 3★ chase
    // (>= 5 copies of a 1-3 cost target), pivot back to Tempo/Fast 8 leveling instead of bleeding out!
    final missedRerollPivot = (strategy == BotStyle.reroll || strategy == BotStyle.hyperRoll) &&
        ((match.stage == 4 && match.round >= 2) || match.stage >= 5) &&
        (threeStarTargets.isEmpty || (primaryChaseCost <= 2 && maxChaseCopies < 5));
    if (missedRerollPivot) {
      targetLevel = max(targetLevel, _optimalTempoLevel(match.stage, match.round, BotStyle.flex));
      if (match.stage == 4 && match.round == 2) {
        isRollDownRound = true;
        goldReserve = min(goldReserve, 10);
        maxRolls = max(maxRolls, profile.maxRollsBase + 5);
      }
    }

    // Optimal shop-odds level pause & slow-roll across ALL strategies when at 5+ copies of a 3★ target!
    if (!missedRerollPivot &&
        profile.chasesThreeStars &&
        threeStarTargets.isNotEmpty &&
        maxChaseCopies >= 5 &&
        bot.hp > panicHp) {
      if (primaryChaseCost == 1 && match.stage <= 4) {
        targetLevel = min(targetLevel, 5);
      } else if (primaryChaseCost == 2 && match.stage <= 4) {
        targetLevel = min(targetLevel, 6);
      } else if (primaryChaseCost == 3 && match.stage <= 5) {
        targetLevel = min(targetLevel, 7);
      } else if (primaryChaseCost == 4 && match.stage <= 5) {
        targetLevel = min(targetLevel, max(8, min(9, bot.level)));
      } else if (primaryChaseCost >= 5 && match.stage >= 5) {
        targetLevel = max(targetLevel, 9);
      }
      goldReserve = max(goldReserve, effectiveCap);
      maxRolls = max(maxRolls, profile.maxRollsBase + 6);
    } else if (!missedRerollPivot &&
        profile.chasesHighCostThreeStars &&
        highCostTargets.isNotEmpty &&
        maxChaseCopies >= 4 &&
        bot.hp > panicHp) {
      final chaseCost = set.getChampion(highCostTargets.first)?.cost ?? 3;
      if (chaseCost == 3 && match.stage <= 4) {
        targetLevel = min(targetLevel, 7);
      } else if (chaseCost == 4 && match.stage <= 5) {
        targetLevel = min(targetLevel, max(8, min(9, bot.level)));
      } else if (chaseCost >= 5 && match.stage >= 5) {
        targetLevel = max(targetLevel, 9);
      }
    }

    // Sharp all-in roll-down decision to finish a 3★ carry power spike!
    final shouldAllInChase = profile.chasesThreeStars &&
        threeStarTargets.isNotEmpty &&
        match.stage >= 3 &&
        (maxChaseCopies >= 7 ||
            (maxChaseCopies >= 6 &&
                (match.stage >= 4 ||
                    bot.hp <= panicHp + 10 ||
                    bot.duplicatorCount > 0)) ||
            (profile.chasesHighCostThreeStars &&
                primaryChaseCost >= 3 &&
                maxChaseCopies >= 5 &&
                match.stage >= 4));
    if (shouldAllInChase) {
      isRollDownRound = true;
      goldReserve = (maxChaseCopies >= 8 || bot.hp <= panicHp)
          ? 0
          : min(goldReserve, 10);
      maxRolls = max(maxRolls, 18);
    }

    if (rankTier == RankTier.gold && !shouldAllInChase) {
      goldReserve = min(goldReserve, bot.hp <= panicHp ? 0 : effectiveCap);
    }

    return (
      targetLevel: targetLevel,
      goldReserve: goldReserve,
      maxRolls: maxRolls,
      isRollDownRound: isRollDownRound,
    );
  }

  static void runPlanningTurn(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Random rng,
  ) {
    if (!bot.alive) return;
    final rankTier = match.rankTier;
    final profile = RankBotProfile.forRank(rankTier, match.rankDivision);
    final strategy = _effectiveStrategy(bot, rankTier, profile);
    final effectiveInterestCap =
        _effectiveInterestCapGold(bot, profile, rankTier);

    // 1. Halved economy bonus (+2g/round in v7.5.0) & preserved +1 team slot.
    //    ZERO bonus combat/PvE stat buffs and ZERO difficulty free rerolls!
    if (match.stage >= 2) {
      bot.gold += profile.goldStipendPerRound;
    }
    if (profile.bonusSlotStage > 0 &&
        match.stage >= profile.bonusSlotStage &&
        (bot.traitStacks['bot_diff_slot'] ?? 0) == 0) {
      bot.traitStacks['bot_diff_slot'] = 1;
      bot.bonusMaxUnits += 1;
    }

    if (match.stage >= 2 && match.round == 1) {
      bot.gold += profile.stageBonusGold;
      if (profile.stageBonusXp > 0) {
        ShopManager.addXp(bot, profile.stageBonusXp);
      }
    }

    // 2. Pick committed core traits & active 3★ chase targets FIRST (with scouting on Diamond+!).
    final coreTraits = _pickCoreTraits(
      match,
      bot,
      set,
      strategy: strategy,
      profile: profile,
    );
    final threeStarTargets = profile.chasesThreeStars
        ? _pickThreeStarTargets(match, bot, set, coreTraits, rankTier, profile)
        : <String>{};
    final highCostTargets = profile.chasesHighCostThreeStars
        ? threeStarTargets
            .where((id) => (set.getChampion(id)?.cost ?? 0) >= 3)
            .toSet()
        : <String>{};

    // 3. Determine strategy-driven leveling curve, gold reserve & roll-down budgets.
    final plan = _computeStrategyPlan(
      match: match,
      bot: bot,
      set: set,
      rankTier: rankTier,
      profile: profile,
      strategy: strategy,
      threeStarTargets: threeStarTargets,
      highCostTargets: highCostTargets,
    );
    final targetLevel = plan.targetLevel;
    final goldReserve = plan.goldReserve;
    final maxRolls = plan.maxRolls;
    final isRollDownRound = plan.isRollDownRound;
    final panicHp = profile.panicHp;

    final maxChaseCopies = threeStarTargets.isEmpty
        ? 0
        : _totalRawCopies(bot, threeStarTargets.first);
    final primaryChaseCost = threeStarTargets.isEmpty
        ? 0
        : (set.getChampion(threeStarTargets.first)?.cost ?? 0);
    final shouldAllInChase = profile.chasesThreeStars &&
        match.stage >= 3 &&
        (maxChaseCopies >= 6 ||
            (profile.chasesHighCostThreeStars &&
                primaryChaseCost >= 3 &&
                maxChaseCopies >= 5));

    // Clean dead/obsolete bench units before spending so bots don't bench-lock.
    _pruneObsoleteUnits(
      match,
      bot,
      set,
      coreTraits,
      threeStarTargets,
      strategy: strategy,
      aggressive: !_isCasualTier(rankTier) &&
          (isRollDownRound || bot.hp <= panicHp || shouldAllInChase),
      isCasual: _isCasualTier(rankTier),
    );
    if (!_isCasualTier(rankTier)) {
      _trimBenchForInterest(
        match,
        bot,
        set,
        coreTraits,
        threeStarTargets,
        interestTarget: effectiveInterestCap,
        strategy: strategy,
        isDiamondPlus: profile.scoutsContested,
        rankTier: rankTier,
      );
    }

    // Level up smoothly along strategy tempo curve (hyper-roll & slow-roll pause appropriately).
    while (bot.level < targetLevel &&
        bot.gold >= goldReserve + 4 &&
        bot.hp > 0) {
      bot.gold -= 4;
      ShopManager.addXp(bot, 4);
    }

    // 4. Roll & buy units — ShopManager.rollShop respects level odds & pool with <=10% bot boost!
    int rollsLeft =
        maxRolls + (!_isCasualTier(rankTier) && bot.hp <= panicHp ? 3 : 0);
    while (rollsLeft >= 0) {
      _buyUsefulUnits(
        match,
        bot,
        set,
        rankTier,
        coreTraits,
        threeStarTargets,
        highCostTargets,
        rng,
        strategy: strategy,
        profile: profile,
        goldReserve: goldReserve,
        effectiveInterestCap: effectiveInterestCap,
        isRollDownRound: isRollDownRound,
        panicHp: panicHp,
      );
      if (rollsLeft == 0) break;
      final rollCost = bot.freeRerolls > 0 ? 0 : 2;
      if (!_isCasualTier(rankTier) &&
          bot.gold < goldReserve + rollCost &&
          bot.hp > panicHp) {
        break;
      }
      if (bot.gold < rollCost) break;
      if (bot.freeRerolls > 0) {
        bot.freeRerolls--;
      } else {
        bot.gold -= 2;
        bot.totalRerolls++;
      }

      final preferredChamps = <String>{...threeStarTargets};
      final onBoardIds = bot.boardUnits.map((u) => u.championId).toSet();
      for (final u in bot.units) {
        final raw = _totalRawCopies(bot, u.championId);
        if (raw == 2 &&
            (onBoardIds.contains(u.championId) ||
                SynergyCalculator.effectiveTraitsOf(u, set)
                    .any(coreTraits.contains))) {
          preferredChamps.add(u.championId);
        }
      }

      bot.shop = ShopManager.rollShop(
        bot,
        set,
        match.poolCounts,
        rng,
        hackTwoStarEnabled: match.activeHackIds.contains('hack_2star_shop'),
        hackLuckyShop: match.activeHackIds.contains('hack_lucky_shop') &&
            rng.nextDouble() < 0.28,
        currentStage: match.stage,
        botTraitBiasChance: profile.luckyChance,
        botTargetBiasChance: profile.focusedChaseChance,
        preferredTraits: coreTraits,
        preferredChampionIds: preferredChamps,
      );
      rollsLeft--;
      if (bot.benchUnits.length >= PlayerState.maxBenchSize - 2) {
        _pruneObsoleteUnits(
          match,
          bot,
          set,
          coreTraits,
          threeStarTargets,
          strategy: strategy,
          aggressive: !_isCasualTier(rankTier),
          isCasual: _isCasualTier(rankTier),
        );
      }
    }

    // 4b. Smart post-roll XP purchase — respect interest brackets unless hitting tempo/streak/panic!
    if (bot.level < PlayerState.maxLevel && bot.hp > 0) {
      final xpToNext = ShopManager.xpNeededFor(bot.level) - bot.xp;
      final skipHyperXp = strategy == BotStyle.hyperRoll && match.stage <= 2;
      final sameBracket = bot.gold >= 4 &&
          ((bot.gold - 4) ~/ 10 == bot.gold ~/ 10 ||
              bot.gold - 4 >= effectiveInterestCap);
      final canFinishLevel = !skipHyperXp &&
          xpToNext > 0 &&
          xpToNext <= 4 &&
          bot.gold >= 4 &&
          (sameBracket ||
              (bot.level < targetLevel && bot.gold >= goldReserve + 4) ||
              bot.winStreak >= 3 ||
              bot.hp <= panicHp);
      if (canFinishLevel && (!_isCasualTier(rankTier) || bot.gold >= 14)) {
        bot.gold -= 4;
        ShopManager.addXp(bot, 4);
      }
      while (bot.level < targetLevel &&
          bot.gold >= goldReserve + 4 &&
          !_isCasualTier(rankTier)) {
        bot.gold -= 4;
        ShopManager.addXp(bot, 4);
      }
    }

    // 5. Optimize board composition (rank-scaled multi-pass local search) & tactical positioning.
    final effSynWeight = strategy == BotStyle.vertical
        ? profile.synergyScoreWeight * 1.28
        : profile.synergyScoreWeight;
    _deployBestBoard(
      match,
      bot,
      set,
      rankTier,
      profile,
      rng,
      synergyWeight: effSynWeight,
      coreTraits: coreTraits,
      ignoreTransferableItems: true,
    );

    // 6. Post-deploy dead-bench cleanup (before make-econ & item rebalancing so sold items return to bag!).
    _cleanupBenchAfterDeploy(
      match,
      bot,
      set,
      coreTraits,
      threeStarTargets,
      rankTier: rankTier,
      strategy: strategy,
      isRollDownRound: isRollDownRound,
    );

    // 6b. Post-turn make-econ: sell dead/low-value bench units to lock the next 10g interest bracket!
    _trimBenchForInterest(
      match,
      bot,
      set,
      coreTraits,
      threeStarTargets,
      interestTarget: effectiveInterestCap,
      strategy: strategy,
      isDiamondPlus: profile.scoutsContested,
      rankTier: rankTier,
      postTurn: true,
    );

    // 7. Rebalance & globally optimal BIS crafting across ALL ranks (Bronze -> Challenger!).
    _rebalanceAndEquipItems(
      bot,
      set,
      rankTier,
      rng,
      match: match,
      stage: match.stage,
      coreTraits: coreTraits,
      strategy: strategy,
    );

    // 8. Use Duplicators smartly (pair / 3-star / high-cost carry).
    if (profile.usesConsumablesSmartly &&
        bot.duplicatorCount > 0 &&
        bot.units.isNotEmpty) {
      _useBotDuplicator(match, bot, set, rankTier, threeStarTargets);
    }

    // 9. S12 Charms & S18 Wisps purchase for Gold+.
    if ((set.features.hasCharms || set.features.hasWisps) &&
        !bot.charmBoughtThisRound &&
        bot.offeredShopCharmId != null &&
        _isGoldPlus(rankTier) &&
        profile.usesConsumablesSmartly) {
      final charm = CharmsWispsData.byId(bot.offeredShopCharmId);
      if (charm != null && bot.gold >= charm.cost) {
        final worthBuying = charm.effectType == 'gold' ||
            (bot.gold >= goldReserve + charm.cost) ||
            (bot.hp <= 42 && charm.category == 'combat') ||
            (_isHighTier(rankTier) && charm.cost <= 4 && match.stage >= 3);
        if (worthBuying) {
          bot.gold -= charm.cost;
          bot.charmBoughtThisRound = true;
          bot.offeredShopCharmId = null;
          if (charm.effectType == 'buff') {
            if (charm.isWisp) {
              bot.activeWispId = charm.id;
            } else {
              bot.activeCharmId = charm.id;
            }
          } else if (charm.effectType == 'gold') {
            bot.gold += charm.value;
          } else if (charm.effectType == 'xp') {
            ShopManager.addXp(bot, charm.value);
          } else if (charm.effectType == 'rerolls') {
            bot.freeRerolls += charm.value;
          } else if (charm.effectType == 'heal') {
            bot.hp = (bot.hp + charm.value).clamp(1, 125);
          } else if (charm.effectType == 'item') {
            bot.itemBag.add(ItemsData.standardComponentIds[
                rng.nextInt(ItemsData.standardComponentIds.length)]);
          } else if (charm.effectType == 'dupe') {
            bot.duplicators += 1;
          } else if (charm.effectType == 'pan') {
            bot.itemBag.add('frying_pan');
          } else if (charm.effectType == 'artifact') {
            bot.itemBag.add(ItemsData.artifactItems[
                rng.nextInt(ItemsData.artifactItems.length)].id);
          }
        }
      }
    }

    // 10. S15 Power Snax auto-assign on strongest carry.
    if (set.features.hasPowerUps &&
        bot.powerSnaxCount > 0 &&
        bot.boardUnits.isNotEmpty) {
      final target = _primaryCarry(bot, set);
      if (target != null && target.powerUpId == null) {
        final pu = _pickBestEnhancement(target, set, AnomaliesPowerUpsData.powerUps);
        target.powerUpId = pu.id;
        bot.powerSnaxCount--;
      }
    }
  }

  /// Lightweight board + item refresh invoked right after a bot selects an
  /// Augment or Armory item so newly granted items, Emblems, Duplicators, and
  /// +1 team slot effects take effect immediately without waiting a full round.
  static void refreshBoardAndItems(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Random rng,
  ) {
    if (!bot.alive || bot.units.isEmpty) return;
    final rankTier = match.rankTier;
    final profile = RankBotProfile.forRank(rankTier, match.rankDivision);
    final strategy = _effectiveStrategy(bot, rankTier, profile);
    final coreTraits = _pickCoreTraits(
      match,
      bot,
      set,
      strategy: strategy,
      profile: profile,
    );
    final effSynWeight = strategy == BotStyle.vertical
        ? profile.synergyScoreWeight * 1.28
        : profile.synergyScoreWeight;
    _deployBestBoard(
      match,
      bot,
      set,
      rankTier,
      profile,
      rng,
      synergyWeight: effSynWeight,
      coreTraits: coreTraits,
      ignoreTransferableItems: true,
    );
    _rebalanceAndEquipItems(
      bot,
      set,
      rankTier,
      rng,
      match: match,
      stage: match.stage,
      coreTraits: coreTraits,
      strategy: strategy,
    );
    if (profile.usesConsumablesSmartly &&
        bot.duplicatorCount > 0 &&
        bot.units.isNotEmpty) {
      final threeStarTargets = profile.chasesThreeStars
          ? _pickThreeStarTargets(match, bot, set, coreTraits, rankTier, profile)
          : <String>{};
      _useBotDuplicator(match, bot, set, rankTier, threeStarTargets);
    }
  }

  static double _avgStar(PlayerState bot) {
    final b = bot.boardUnits;
    if (b.isEmpty) return 1.0;
    return b.fold<int>(0, (s, u) => s + u.starLevel) / b.length;
  }

  static int _optimalTempoLevel(int stage, int round, BotStyle style) {
    return switch (style) {
      BotStyle.aggro => switch (stage) {
          1 => 2,
          2 => round >= 5 ? 5 : 4,
          3 => round >= 5 ? 7 : (round >= 2 ? 6 : 5),
          4 => round >= 2 ? 8 : 7,
          5 => round >= 2 ? 9 : 8,
          _ => 10,
        },
      BotStyle.econ => switch (stage) {
          1 => 2,
          2 => round >= 5 ? 5 : 4,
          3 => round >= 5 ? 7 : (round >= 2 ? 6 : 5),
          4 => round >= 2 ? 8 : 7,
          5 => 9,
          _ => 10,
        },
      BotStyle.reroll => switch (stage) {
          1 => 2,
          2 => round >= 5 ? 5 : 4,
          3 => round >= 5 ? 6 : 5,
          4 => 7,
          5 => 8,
          _ => 9,
        },
      BotStyle.hyperRoll => switch (stage) {
          1 => 2,
          2 => 4,
          3 => round >= 5 ? 6 : 5,
          4 => round >= 2 ? 7 : 6,
          5 => 8,
          _ => 9,
        },
      BotStyle.lossStreak => switch (stage) {
          1 => 2,
          2 => 4,
          3 => round >= 2 ? 6 : 5,
          4 => round >= 1 ? 8 : 7,
          5 => 9,
          _ => 10,
        },
      BotStyle.vertical => switch (stage) {
          1 => 2,
          2 => round >= 5 ? 5 : 4,
          3 => round >= 5 ? 7 : (round >= 2 ? 6 : 5),
          4 => round >= 1 ? 8 : 7,
          5 => 9,
          _ => 10,
        },
      BotStyle.flex => switch (stage) {
          1 => 2,
          2 => round >= 5 ? 5 : 4,
          3 => round >= 5 ? 7 : (round >= 2 ? 6 : 5),
          4 => round >= 1 ? 8 : 7,
          5 => 9,
          _ => 10,
        },
    };
  }

  /// Identifies top 2 committed vertical traits for this bot based on owned units,
  /// Chosen/Headliner bonuses, equipped & bagged emblems, trait augments, item direction,
  /// frontline+carry balance, strategy affinity, and scouting!
  static Set<String> _pickCoreTraits(
    MatchState match,
    PlayerState bot,
    SetDefinition set, {
    required BotStyle strategy,
    required RankBotProfile profile,
  }) {
    final dir = _itemDirection(bot);
    final traitAugIds = <String>{};
    for (final aid in bot.augmentIds) {
      final a = AugmentsData.byId(aid);
      if (a?.traitId != null) traitAugIds.add(a!.traitId!);
    }

    // Set-roster reachability + Trait Cohesion / Bridge Matrix across current set.
    final traitRosterCount = <String, int>{};
    final traitHasHighCarry = <String, bool>{};
    final traitHasFrontline = <String, bool>{};
    final pairOverlap = <String, Map<String, int>>{};
    for (final c in set.champions) {
      final role = _classifyUnitRole(c);
      final isHighCarry = c.cost >= 4 && _isCarryRole(role);
      final isFront = c.range <= 1 || role == _UnitRole.tank;
      for (int i = 0; i < c.traits.length; i++) {
        final t1 = c.traits[i];
        traitRosterCount[t1] = (traitRosterCount[t1] ?? 0) + 1;
        if (isHighCarry) traitHasHighCarry[t1] = true;
        if (isFront) traitHasFrontline[t1] = true;
        for (int j = i + 1; j < c.traits.length; j++) {
          final t2 = c.traits[j];
          final m1 = pairOverlap.putIfAbsent(t1, () => <String, int>{});
          m1[t2] = (m1[t2] ?? 0) + 1;
          final m2 = pairOverlap.putIfAbsent(t2, () => <String, int>{});
          m2[t1] = (m2[t1] ?? 0) + 1;
        }
      }
    }
    int bridgeCount(String a, String b) => pairOverlap[a]?[b] ?? 0;

    final scores = <String, double>{};
    final seenChamps = <String>{};
    for (final u in bot.units) {
      final champ = set.getChampion(u.championId);
      if (champ == null) continue;
      final isFirstCopy = seenChamps.add(champ.id);
      final role = _classifyUnitRole(champ);
      double weight = (u.isChosen ? 5.2 : (isFirstCopy ? 1.2 : 0.45)) +
          (u.starLevel - 1) * 1.55 +
          (champ.cost >= 4 ? 2.1 : (champ.cost == 3 ? 0.85 : 0.0)) +
          u.itemIds.length * 0.9;
      // Stabilize direction: weight board units strongly, unplayed 1★ bench fillers weakly.
      if (u.isOnBoard) {
        weight *= 1.15;
      } else if (u.starLevel == 1 && !u.isChosen && u.itemIds.isEmpty) {
        weight *= 0.35;
      } else if (!u.isChosen) {
        weight *= 0.65;
      }
      // Align core traits with AD/AP item direction across all ranks!
      if (match.stage >= 2) {
        if (dir.apLean > dir.adLean + 1 && _isApRole(role)) weight += 1.25;
        if (dir.adLean > dir.apLean + 1 &&
            (_isAdRole(role) || _isHybridAsRole(role))) {
          weight += 1.25;
        }
      }
      // Flex pivots dynamically around late-game 4/5-cost carries or 2★ 3-cost hits!
      if (strategy == BotStyle.flex && match.stage >= 3) {
        if (champ.cost >= 4) weight += 2.6;
        if (champ.cost == 3 && u.starLevel >= 2) weight += 1.7;
      }
      // Diamond+ scouts contested copies and shifts away from heavily contested lines
      if (profile.scoutsContested && !u.isChosen && u.starLevel == 1) {
        final contested = _countContestedCopies(match, bot, champ.id);
        if (contested >= 4) {
          weight *= 0.58;
        } else if (contested == 0) {
          weight *= 1.14;
        }
      }
      for (final tid in SynergyCalculator.effectiveTraitsOf(u, set)) {
        final tDef = set.getTrait(tid);
        if (tDef == null) continue;
        final maxBp = tDef.tiers.isNotEmpty ? tDef.tiers.last.count : 0;
        double verticalBonus = maxBp >= 4 ? 1.32 : 1.0;
        if (strategy == BotStyle.vertical) {
          verticalBonus = maxBp >= 6 ? 1.9 : (maxBp >= 5 ? 1.6 : 0.92);
        }
        // Favor traits with healthy roster depth (avoid committing early to tiny traits).
        final roster = traitRosterCount[tid] ?? 0;
        if (roster >= 6) {
          verticalBonus *= 1.12;
        } else if (roster <= 2 && maxBp > 1 && match.stage <= 3) {
          verticalBonus *= 0.72;
        }
        // Avoid committing to exactCount solo traits as "core vertical" unless vertical
        if ((tDef.mechanicSpec?.exactCounts.isNotEmpty ?? false) && maxBp <= 1) {
          verticalBonus *= 0.4;
        }
        scores[tid] = (scores[tid] ?? 0) + weight * verticalBonus;
      }
      // Equipped emblems on units count strongly toward commitment!
      for (final iid in u.itemIds) {
        final t = set.emblemTraitFor(iid);
        if (t != null) {
          scores[t.id] = (scores[t.id] ?? 0) +
              (strategy == BotStyle.vertical ? 10.5 : 7.0);
        }
      }
    }
    // Emblems in bag strongly steer commitment
    for (final iid in bot.itemBag) {
      final t = set.emblemTraitFor(iid);
      if (t != null) {
        scores[t.id] =
            (scores[t.id] ?? 0) + (strategy == BotStyle.vertical ? 10.0 : 6.8);
      }
    }
    // Trait augments strongly steer commitment so bots actually play around their augments!
    for (final tid in traitAugIds) {
      scores[tid] = (scores[tid] ?? 0) + 11.0;
    }

    // Stabilize direction from Stage 3+ when already hitting Silver/Gold/Prismatic breakpoints!
    SynergyResult? boardSyn;
    if (bot.boardUnits.isNotEmpty) {
      boardSyn = SynergyCalculator.calculate(bot.boardUnits, set);
      if (match.stage >= 3) {
        for (final t in boardSyn.traits) {
          if (!t.isActive) continue;
          final stab = switch (t.activeTier?.tier) {
            'prismatic' || 'gold' => 10.0,
            'silver' => 5.5,
            _ => 0.0,
          };
          if (stab > 0) {
            scores[t.trait.id] = (scores[t.trait.id] ?? 0) + stab;
          }
        }
      }
    }

    final ranked = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (ranked.length <= 2) {
      return ranked.map((e) => e.key).toSet();
    }

    final first = ranked.first.key;
    final firstIsTank = _tankTraits.contains(first) ||
        ((traitHasFrontline[first] ?? false) && !_rangedAdTraits.contains(first) && !_casterTraits.contains(first));
    final firstHasHighCarry = traitHasHighCarry[first] ?? false;

    String second = ranked[1].key;
    double bestSecondScore = -1e9;
    for (final e in ranked.skip(1).take(6)) {
      final t = e.key;
      final tIsTank = _tankTraits.contains(t);
      final tHasHighCarry = traitHasHighCarry[t] ?? false;
      final complementary =
          (firstIsTank && !tIsTank && tHasHighCarry) || (!firstIsTank && tIsTank);
      final pairScore = e.value +
          bridgeCount(first, t) * 4.5 +
          (complementary ? 5.0 : 0.0) +
          (tHasHighCarry && !firstHasHighCarry && match.stage >= 3 ? 2.5 : 0.0);
      if (pairScore > bestSecondScore) {
        bestSecondScore = pairScore;
        second = t;
      }
    }
    final chosen = <String>{first, second};

    // Optional 3rd splash trait ONLY when active or 1 away on board AND bridges
    // into {first, second} or is a clean 2-piece frontline/support trait.
    if (match.stage >= 3 && boardSyn != null) {
      final nearOrActive = <String>{
        for (final t in boardSyn.traits)
          if (t.isActive ||
              (t.trait.tiers.isNotEmpty &&
                  t.trait.tiers.first.count - t.count == 1))
            t.trait.id,
      };
      final thirdPick = ranked
          .where((e) => !chosen.contains(e.key))
          .where((e) {
            if (!nearOrActive.contains(e.key)) return false;
            if (e.value < ranked[1].value * 0.62) return false;
            final tDef = set.getTrait(e.key);
            final firstBp =
                (tDef != null && tDef.tiers.isNotEmpty) ? tDef.tiers.first.count : 99;
            final sharesBridge =
                bridgeCount(first, e.key) > 0 || bridgeCount(second, e.key) > 0;
            final isSmallSupport = firstBp <= 2 &&
                (_tankTraits.contains(e.key) ||
                    e.key == 'mystic' ||
                    e.key == 'scholar' ||
                    e.key == 'enchanter');
            return sharesBridge || isSmallSupport;
          })
          .firstOrNull;
      if (thirdPick != null) {
        chosen.add(thirdPick.key);
      }
    }
    return chosen;
  }

  static int _totalRawCopies(PlayerState bot, String championId) {
    int total = 0;
    for (final u in bot.units) {
      if (u.championId != championId) continue;
      total += switch (u.starLevel) {
        2 => 3,
        3 => 9,
        4 => 27,
        _ => 1,
      };
    }
    return total;
  }

  /// Picks disciplined 3★ chase targets: unlocks primary carry/main tank from 2★
  /// (`raw >= 3`) inside the right level/stage odds window, checks pool feasibility,
  /// item direction, held items, and scouting, and refuses to chase bare 1-cost
  /// fillers outside reroll comps.
  static Set<String> _pickThreeStarTargets(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Set<String> coreTraits,
    RankTier rankTier,
    RankBotProfile profile,
  ) {
    final counts = <String, int>{};
    for (final u in bot.units) {
      counts[u.championId] = _totalRawCopies(bot, u.championId);
    }
    final isReroll =
        bot.botStyle == BotStyle.reroll || bot.botStyle == BotStyle.hyperRoll;
    final isHigh = _isHighTier(rankTier);
    final isGoldPlus = _isGoldPlus(rankTier);
    final stage = match.stage;
    final dir = _itemDirection(bot);
    final candidates = <({String id, double score, int raw})>[];

    for (final entry in counts.entries) {
      final raw = entry.value;
      if (raw >= 9) continue; // Already 3★
      final champ = set.getChampion(entry.key);
      if (champ == null) continue;
      final role = _classifyUnitRole(champ);

      // Pool feasibility check on Gold+ (never chase a mathematically dead 3★!)
      if (isGoldPlus) {
        final possible =
            raw + (match.poolCounts[entry.key] ?? 0) + bot.duplicatorCount;
        if (possible < 9) continue;
      }

      // Contested check on Diamond+
      final contested = profile.scoutsContested
          ? _countContestedCopies(match, bot, entry.key)
          : 0;
      if (profile.scoutsContested && contested >= 4 && raw < 6) {
        continue; // Pivot away from heavily contested carry!
      }

      // Stage / level shop-odds sanity check: don't chase dead 1-cost at Lv7+ Stage 4+!
      if (champ.cost == 1 && bot.level >= 7 && stage >= 4 && raw < 6) continue;
      if (champ.cost == 2 && bot.level >= 8 && stage >= 5 && raw < 6) continue;

      final ownedCopies = bot.units.where((u) => u.championId == entry.key);
      final onBoard = ownedCopies.any((u) => u.isOnBoard);
      final heldItems = ownedCopies.fold<int>(0, (s, u) => s + u.itemIds.length);
      final inCore = ownedCopies.any(
        (u) => SynergyCalculator.effectiveTraitsOf(u, set)
            .any(coreTraits.contains),
      );
      if (!onBoard && !inCore && raw < 4) continue;

      // Unlock disciplined 3★ targets starting at 2★ (raw >= 3) inside the right odds window!
      bool eligible;
      if (champ.cost == 1) {
        eligible = (isReroll && bot.level <= 6 && stage <= 4 && raw >= (stage <= 3 ? 2 : 3)) ||
            (heldItems >= 2 && raw >= 4 && stage <= 4) ||
            raw >= 6;
      } else if (champ.cost == 2) {
        eligible = (isReroll && raw >= (stage <= 3 ? 2 : 3) && bot.level <= 7 && stage <= 4) ||
            (inCore && (heldItems > 0 || onBoard) && bot.level <= 7 && stage <= 4 && raw >= 3) ||
            raw >= 5;
      } else if (champ.cost == 3) {
        eligible = ((inCore || heldItems > 0 || onBoard) &&
                bot.level <= 8 &&
                stage <= 5 &&
                raw >= ((profile.chasesHighCostThreeStars || isReroll) ? 3 : 4)) ||
            raw >= 4;
      } else {
        // 4/5-cost carry
        eligible = profile.chasesHighCostThreeStars &&
            stage >= 4 &&
            (raw >= 3 || (isHigh && heldItems > 0 && contested == 0 && raw >= 2));
      }
      if (!eligible) continue;

      double score = raw * 18.0 + champ.cost * 9.0;
      // Strongly prefer TRUE carries & itemized units over random trait-bot fillers!
      if (heldItems > 0) score += 26.0 + heldItems * 12.0;
      if (_isCarryRole(role)) score += 18.0;
      if (role == _UnitRole.tank && champ.cost >= 2) score += 10.0;
      if (dir.apLean > dir.adLean + 1 && _isApRole(role)) score += 14.0;
      if (dir.adLean > dir.apLean + 1 && _isAdRole(role)) score += 14.0;
      if (onBoard) score += 20.0;
      if (inCore) score += 22.0;
      if (isReroll && champ.cost <= 3) score += 24.0;
      if (!isReroll && champ.cost >= 3) score += 20.0;
      if (profile.scoutsContested) {
        if (contested >= 3) {
          score -= 36.0;
        } else if (contested == 0) {
          score += 18.0;
        }
      }
      if (isHigh) {
        if (champ.cost == 3) score += 42.0;
        if (champ.cost == 4 && stage >= 4) score += 68.0;
        if (champ.cost >= 5 && stage >= 5) score += 92.0;
      }
      // Penalize trying to 3★ a bare 1-cost non-itemized unit outside reroll comps
      if (!isReroll && champ.cost == 1 && heldItems == 0 && raw < 6) {
        score -= 45.0;
      }
      candidates.add((id: entry.key, score: score, raw: raw));
    }

    candidates.sort((a, b) => b.score.compareTo(a.score));
    if (candidates.isEmpty) return const {};
    // Disciplined focus: 1 primary target by default; allow 2nd target ONLY on reroll comps
    // or when the 2nd candidate is already naturally at 5+ copies!
    final result = <String>{candidates.first.id};
    if (candidates.length >= 2 && (isReroll || candidates[1].raw >= 5)) {
      result.add(candidates[1].id);
    }
    return result;
  }

  /// Evaluates how valuable it is to keep a bench unit.
  /// Returns >= 1000 for protected units (never sell), < 0 for dead bench units (sell immediately).
  static int _benchKeepPriority(
    MatchState match,
    PlayerState bot,
    UnitInstance u,
    SetDefinition set,
    Set<String> coreTraits,
    Set<String> threeStarTargets, {
    required BotStyle strategy,
  }) {
    if (u.isChosen || u.starLevel >= 3) return 1000;
    if (threeStarTargets.contains(u.championId)) return 1000;
    final raw = _totalRawCopies(bot, u.championId);
    if (raw >= 6) return 1000;

    final champ = set.getChampion(u.championId);
    if (champ == null) return -100;

    final inCore = SynergyCalculator.effectiveTraitsOf(u, set)
        .any(coreTraits.contains);
    final onBoard = bot.boardUnits.any((b) => b.championId == u.championId);
    final activeBoardTraits = <String>{
      for (final b in bot.boardUnits)
        ...SynergyCalculator.effectiveTraitsOf(b, set),
    };
    final matchesActive = SynergyCalculator.effectiveTraitsOf(u, set)
        .any(activeBoardTraits.contains);
    final role = _classifyUnitRole(champ);
    final dir = _itemDirection(bot);
    final matchesDir =
        (dir.apLean > dir.adLean + 1 && _isApRole(role)) ||
            (dir.adLean > dir.apLean + 1 && _isAdRole(role));
    final isVertical = strategy == BotStyle.vertical;

    // 1. Dead extra copy of an already 2★ unit NOT in 3★ targets (fixes permanent raw==4 bench-lock!).
    if (u.starLevel == 1 && raw >= 4) {
      return -50 + champ.cost;
    }

    // 2. Dead 2★ unit bumped off the board onto bench (not a 3★ target).
    if (u.starLevel == 2) {
      if (match.stage <= 2 && inCore && bot.benchUnits.length <= 3) {
        return 35 + champ.cost * 4;
      }
      if (isVertical && inCore && champ.cost >= 3 && bot.benchUnits.length <= 3) {
        return 30 + champ.cost * 4;
      }
      return -40 + champ.cost;
    }

    // 3. Single copy (raw == 1) off-trait filler after deploy
    if (u.starLevel == 1 && raw == 1) {
      if (!inCore && !matchesActive) {
        final keepHighCarry = (champ.cost >= 4 || champ.isDragon) &&
            matchesDir &&
            match.stage >= 4 &&
            bot.benchUnits.length <= 4;
        if (!keepHighCarry) {
          return -35 + champ.cost * 2;
        }
        return 25 + champ.cost * 5;
      }
      if (!inCore && champ.cost <= 2 && match.stage >= 3) {
        return -30 + champ.cost * 2;
      }
      if (!inCore && match.stage >= 5 && champ.cost <= 3) {
        return -25 + champ.cost * 2;
      }
      if (inCore && !onBoard) {
        return (isVertical ? 55 : 32) + champ.cost * 6;
      }
      return 12 + champ.cost * 4 + (matchesActive ? 8 : 0);
    }

    // 4. Pairs (raw == 2)
    if (raw == 2) {
      if (!onBoard && !inCore && champ.cost <= 2 && match.stage >= 3) {
        return -20 + champ.cost * 2;
      }
      if (!onBoard && !inCore && champ.cost <= 3 && match.stage >= 4) {
        return -15 + champ.cost * 2;
      }
      final boardCopyItemized = bot.boardUnits
          .any((b) => b.championId == u.championId && b.itemIds.isNotEmpty);
      return (onBoard ? 65 : 35) +
          champ.cost * 7 +
          (inCore ? 18 : 0) +
          (boardCopyItemized ? 25 : 0);
    }

    // 5. Fallback for rare extra copies of 2★ (raw == 3 handled via u.starLevel == 2 above,
    //    or three 1★ wait-merged copies).
    if (raw >= 3 && !inCore) return -28 + champ.cost;
    return 18 + champ.cost * 3;
  }

  static void _pruneObsoleteUnits(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Set<String> coreTraits,
    Set<String> threeStarTargets, {
    required BotStyle strategy,
    required bool aggressive,
    bool isCasual = false,
  }) {
    if (isCasual && match.stage <= 2 && bot.benchUnits.length < 6) return;
    if (!isCasual && match.stage <= 1 && bot.benchUnits.length < 5) return;

    final scored = [
      for (final u in bot.benchUnits)
        (
          unit: u,
          prio: _benchKeepPriority(
            match,
            bot,
            u,
            set,
            coreTraits,
            threeStarTargets,
            strategy: strategy,
          ),
        ),
    ]
        .where((e) => e.prio < 1000 && (e.prio < 0 || aggressive))
        .toList()
      ..sort((a, b) => a.prio.compareTo(b.prio));

    int sold = 0;
    final maxSell = aggressive ? 6 : (isCasual ? 2 : 4);
    for (final e in scored) {
      if (e.prio >= 0) {
        if (!aggressive || bot.benchUnits.length < 5) break;
        if (e.prio >= 40) break;
      }
      if (sold >= maxSell) break;
      if (bot.units.length - 1 < bot.maxTeamSlots) break;
      ShopManager.sellUnit(match, bot, set, e.unit);
      sold++;
    }
  }

  static void _cleanupBenchAfterDeploy(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Set<String> coreTraits,
    Set<String> threeStarTargets, {
    required RankTier rankTier,
    required BotStyle strategy,
    required bool isRollDownRound,
  }) {
    if (bot.benchUnits.isEmpty) return;

    // 1. Always sell dead units (raw>=4 non-target, benched 2★, off-trait 1★ fillers, dead pairs).
    final deadList = [
      for (final u in bot.benchUnits)
        (
          unit: u,
          prio: _benchKeepPriority(
            match,
            bot,
            u,
            set,
            coreTraits,
            threeStarTargets,
            strategy: strategy,
          ),
        ),
    ]
        .where((e) => e.prio < 0)
        .toList()
      ..sort((a, b) => a.prio.compareTo(b.prio));

    for (final e in deadList) {
      if (bot.units.length - 1 < bot.maxTeamSlots) break;
      ShopManager.sellUnit(match, bot, set, e.unit);
    }

    // 2. Enforce clean bench budget outside protected 3★ targets so bot never locks 9/9!
    final maxNonTargetBench = _isCasualTier(rankTier)
        ? 4
        : (_isHighTier(rankTier)
            ? ((match.stage >= 5 || isRollDownRound)
                ? 1
                : (match.stage >= 3 ? 2 : 3))
            : (match.stage >= 5 ? 2 : 3));

    final remainingNonProtected = [
      for (final u in bot.benchUnits)
        (
          unit: u,
          prio: _benchKeepPriority(
            match,
            bot,
            u,
            set,
            coreTraits,
            threeStarTargets,
            strategy: strategy,
          ),
        ),
    ]
        .where((e) => e.prio < 1000)
        .toList()
      ..sort((a, b) => a.prio.compareTo(b.prio));

    int excess = remainingNonProtected.length - maxNonTargetBench;
    for (int i = 0; i < remainingNonProtected.length && excess > 0; i++) {
      if (bot.units.length - 1 < bot.maxTeamSlots) break;
      ShopManager.sellUnit(match, bot, set, remainingNonProtected[i].unit);
      excess--;
    }
  }

  static bool _sellOneLowestPriorityBenchUnit(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Set<String> coreTraits,
    Set<String> threeStarTargets, {
    required BotStyle strategy,
  }) {
    if (bot.units.length - 1 < bot.maxTeamSlots) return false;
    final candidates = [
      for (final u in bot.benchUnits)
        (
          unit: u,
          prio: _benchKeepPriority(
            match,
            bot,
            u,
            set,
            coreTraits,
            threeStarTargets,
            strategy: strategy,
          ),
        ),
    ]
        .where((e) => e.prio < 1000)
        .toList()
      ..sort((a, b) => a.prio.compareTo(b.prio));
    if (candidates.isEmpty) return false;
    ShopManager.sellUnit(match, bot, set, candidates.first.unit);
    return true;
  }

  static void _trimBenchForInterest(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Set<String> coreTraits,
    Set<String> threeStarTargets, {
    required int interestTarget,
    required BotStyle strategy,
    required bool isDiamondPlus,
    required RankTier rankTier,
    bool postTurn = false,
  }) {
    final capGold = _isGoldPlus(rankTier) && bot.bonusInterestCap > 0
        ? bot.interestCap * 10
        : min(bot.interestCap * 10, interestTarget);
    if (bot.gold >= capGold) return;
    final rem = bot.gold % 10;
    final strictEcon = strategy == BotStyle.econ || strategy == BotStyle.lossStreak;
    final minRem = rankTier == RankTier.bronze
        ? 8
        : (postTurn ? 5 : ((strictEcon || isDiamondPlus) ? 6 : 7));
    if (rem < minRem) return;

    final need = 10 - rem;
    final maxKeepPrio = rankTier == RankTier.bronze
        ? 0
        : ((strictEcon || isDiamondPlus) ? 60 : 45);
    final candidates = [
      for (final u in bot.benchUnits)
        (
          unit: u,
          prio: _benchKeepPriority(
            match,
            bot,
            u,
            set,
            coreTraits,
            threeStarTargets,
            strategy: strategy,
          ),
        ),
    ]
        .where((e) => e.prio < maxKeepPrio)
        .toList()
      ..sort((a, b) => a.prio.compareTo(b.prio));

    int val = 0;
    final toSell = <UnitInstance>[];
    for (final e in candidates) {
      toSell.add(e.unit);
      val += ShopManager.sellValue(e.unit, set);
      if (val >= need) break;
    }
    if (val >= need && bot.units.length - toSell.length >= bot.maxTeamSlots) {
      for (final u in toSell) {
        ShopManager.sellUnit(match, bot, set, u);
      }
    }
  }

  static void _useBotDuplicator(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    RankTier rankTier,
    Set<String> threeStarTargets,
  ) {
    final allUnits = List<UnitInstance>.from(bot.units);
    if (allUnits.isEmpty) return;
    final board = List<UnitInstance>.from(bot.boardUnits);
    final dupes = bot.duplicatorCount;
    final isHigh = _isHighTier(rankTier);

    // Priority 0: Finish a 3★ immediately on ANY board OR bench 3★ target at 8 copies (or 7 with 2+ dupes)!
    final finishCandidates = allUnits.where((u) {
      final raw = _totalRawCopies(bot, u.championId);
      final isFinish = raw == 8 || (raw == 7 && dupes >= 2);
      return isFinish && (u.isOnBoard || threeStarTargets.contains(u.championId));
    }).toList()
      ..sort((a, b) {
        final ta = threeStarTargets.contains(a.championId) ? 1 : 0;
        final tb = threeStarTargets.contains(b.championId) ? 1 : 0;
        if (ta != tb) return tb.compareTo(ta);
        return (set.getChampion(b.championId)?.cost ?? 1)
            .compareTo(set.getChampion(a.championId)?.cost ?? 1);
      });
    if (finishCandidates.isNotEmpty) {
      ShopManager.useDuplicator(match, bot, finishCandidates.first);
      return;
    }

    if (board.isEmpty) return;

    // Priority 1b (Diamond+/Master+): push high-cost 3★ chases instead of spending early on 2★!
    if (isHigh) {
      final pushCandidates = board.where((u) {
        final cost = set.getChampion(u.championId)?.cost ?? 1;
        final raw = _totalRawCopies(bot, u.championId);
        return cost >= 3 &&
            raw < 9 &&
            (raw >= 7 ||
                (raw >= 6 && dupes >= 2) ||
                (match.stage >= 5 && raw >= 5));
      }).toList()
        ..sort((a, b) {
          final rawA = _totalRawCopies(bot, a.championId);
          final rawB = _totalRawCopies(bot, b.championId);
          final ca = set.getChampion(a.championId)?.cost ?? 1;
          final cb = set.getChampion(b.championId)?.cost ?? 1;
          return (cb * 20 + rawB * 18).compareTo(ca * 20 + rawA * 18);
        });
      if (pushCandidates.isNotEmpty) {
        ShopManager.useDuplicator(match, bot, pushCandidates.first);
        return;
      }
      // Hold duplicator for 3★ push in Stages 1-5 unless Stage 6+ or already holding 2+ duplicators
      if (match.stage < 6 && dupes < 2) {
        final hasActiveHighChase = board.any((u) =>
            (set.getChampion(u.championId)?.cost ?? 1) >= 3 &&
            _totalRawCopies(bot, u.championId) >= 3 &&
            _totalRawCopies(bot, u.championId) < 9);
        if (hasActiveHighChase) return;
      }
    }

    // Priority 2: Complete a 2★ 4/5-cost carry in Stage 4+ (or close 3★ in late game)
    board.sort((a, b) {
      final ca = set.getChampion(a.championId);
      final cb = set.getChampion(b.championId);
      final rawA = _totalRawCopies(bot, a.championId);
      final rawB = _totalRawCopies(bot, b.championId);
      final scoreA = (rawA >= 7 ? 200 : 0) +
          (rawA == 2 && (ca?.cost ?? 1) >= 4 ? 140 : 0) +
          (ca?.cost ?? 1) * 15 +
          a.starLevel * 12;
      final scoreB = (rawB >= 7 ? 200 : 0) +
          (rawB == 2 && (cb?.cost ?? 1) >= 4 ? 140 : 0) +
          (cb?.cost ?? 1) * 15 +
          b.starLevel * 12;
      return scoreB.compareTo(scoreA);
    });
    final top = board.first;
    final topCost = set.getChampion(top.championId)?.cost ?? 1;
    final rawTop = _totalRawCopies(bot, top.championId);
    if (rawTop >= 7 ||
        (rawTop == 2 && topCost >= 4 && match.stage >= 4) ||
        (match.stage >= 6 && topCost >= 4)) {
      ShopManager.useDuplicator(match, bot, top);
    }
  }

  static void _buyUsefulUnits(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    RankTier rankTier,
    Set<String> coreTraits,
    Set<String> threeStarTargets,
    Set<String> highCostTargets,
    Random rng, {
    required BotStyle strategy,
    required RankBotProfile profile,
    required int goldReserve,
    required int effectiveInterestCap,
    required bool isRollDownRound,
    required int panicHp,
  }) {
    final synResult = SynergyCalculator.calculate(bot.boardUnits, set);
    final activeTraitIds = synResult.traits
        .where((t) => t.isActive)
        .map((t) => t.trait.id)
        .toSet();
    final nearActiveTraitIds = synResult.traits
        .where((t) =>
            !t.isActive &&
            t.trait.tiers.isNotEmpty &&
            t.trait.tiers.first.count - t.count == 1)
        .map((t) => t.trait.id)
        .toSet();
    final traitCounts = {
      for (final t in synResult.traits) t.trait.id: t.count,
    };
    final ownedBoardIds = bot.boardUnits.map((u) => u.championId).toSet();
    final rawCounts = <String, int>{};
    for (final u in bot.units) {
      rawCounts[u.championId] = _totalRawCopies(bot, u.championId);
    }
    // Combined board + 1 core bench unit trait counts for breakpoint lookahead.
    final benchCoreTraitBonus = <String, int>{};
    final seenBenchIds = <String>{};
    for (final u in bot.benchUnits) {
      if (!seenBenchIds.add(u.championId)) continue;
      if (ownedBoardIds.contains(u.championId)) continue;
      final eff = SynergyCalculator.effectiveTraitsOf(u, set);
      if (eff.any(coreTraits.contains)) {
        for (final tid in eff) {
          benchCoreTraitBonus[tid] = (benchCoreTraitBonus[tid] ?? 0) + 1;
        }
      }
    }

    final dir = _itemDirection(bot);
    final frontlineCount = bot.boardUnits
        .where((u) => (set.getChampion(u.championId)?.range ?? 1) <= 1)
        .length;
    final needFrontline =
        bot.boardUnits.length >= 3 && frontlineCount * 2 < bot.boardUnits.length;

    final primaryHighRaw = highCostTargets.isEmpty
        ? 0
        : highCostTargets
            .map((id) => rawCounts[id] ?? 0)
            .fold<int>(0, (a, b) => max(a, b));
    final focusHighChase = _isHighTier(rankTier) &&
        highCostTargets.isNotEmpty &&
        primaryHighRaw >= 4;

    bool activatesOrUpgradesTrait(ChampionDefinition champ) {
      if (ownedBoardIds.contains(champ.id)) return false;
      for (final tid in champ.traits) {
        final tDef = set.getTrait(tid);
        if (tDef == null || tDef.tiers.isEmpty) continue;
        final cur = traitCounts[tid] ?? 0;
        final add = (champ.traitBonusCount > 1 && tid == champ.traits.first)
            ? champ.traitBonusCount
            : 1;
        final next = cur + add;
        final exact = tDef.mechanicSpec?.exactCounts;
        if (exact != null && exact.isNotEmpty && !exact.contains(next)) {
          continue;
        }
        if (tDef.tiers.any((bp) => bp.count > cur && bp.count <= next)) {
          return true;
        }
        // Lookahead with 1 core bench unit already waiting!
        final lookahead = next + ((benchCoreTraitBonus[tid] ?? 0) > 0 ? 1 : 0);
        if (coreTraits.contains(tid) &&
            (exact == null || exact.isEmpty) &&
            tDef.tiers.any((bp) => bp.count > cur && bp.count <= lookahead)) {
          return true;
        }
      }
      return false;
    }

    bool breaksSoloExactTrait(ChampionDefinition champ) {
      if (ownedBoardIds.contains(champ.id)) return false;
      for (final tid in champ.traits) {
        final tDef = set.getTrait(tid);
        final exact = tDef?.mechanicSpec?.exactCounts;
        if (exact != null && exact.isNotEmpty && (traitCounts[tid] ?? 0) == 1) {
          if (!exact.contains(2)) return true;
        }
      }
      return false;
    }

    for (int i = 0; i < bot.shop.length; i++) {
      final slot = bot.shop[i];
      if (slot.isEmpty || bot.gold < slot.cost) continue;
      final champ = set.getChampion(slot.championId!);
      if (champ == null) continue;

      final needBody = ShopManager.usedTeamSlots(bot, set) < bot.maxTeamSlots;
      final raw = rawCounts[champ.id] ?? 0;

      // Hard discipline: NEVER buy copies of an already 3★ unit!
      if (raw >= 9) continue;

      final willMerge = ShopManager.predictedMergeStar(bot, slot) > 0;
      final isChaseTarget = threeStarTargets.contains(champ.id) && raw < 9;
      final isHighChaseTarget = highCostTargets.contains(champ.id) && raw < 9;
      final chaseThreeStar = isChaseTarget || (raw >= 6 && raw < 9);

      // Critical bench fix: NEVER buy a 4th/5th copy of an already 2★ unit unless it's a 3★ target!
      if (raw >= 3 && !chaseThreeStar && !willMerge) continue;

      final role = _classifyUnitRole(champ);
      final matchesActive = champ.traits.any(activeTraitIds.contains);
      final matchesCore = champ.traits.any(coreTraits.contains);
      final isChosenUpgrade =
          slot.isChosen && (matchesCore || champ.cost >= match.stage.clamp(1, 4));
      final unlocksBp = activatesOrUpgradesTrait(champ);
      final breaksSolo = breaksSoloExactTrait(champ);
      final matchesNearActive = champ.traits.any(nearActiveTraitIds.contains);
      final matchesItemDir =
          (dir.apLean > dir.adLean + 1 && _isApRole(role)) ||
              (dir.adLean > dir.apLean + 1 &&
                  (_isAdRole(role) || _isHybridAsRole(role)));
      final isCarryTier = champ.cost >= 4 || champ.isDragon;

      final canAutoMergeImmediately = slot.isChosen
          ? ShopManager.countCopies(bot, champ.id, 2) >= 2
          : ShopManager.countCopies(bot, champ.id, 1) >= 2;

      void tryBuy({bool highPriority = false}) {
        if (highPriority &&
            bot.firstEmptyBenchSlot() == null &&
            !canAutoMergeImmediately) {
          _sellOneLowestPriorityBenchUnit(
            match,
            bot,
            set,
            coreTraits,
            threeStarTargets,
            strategy: strategy,
          );
        }
        if (ShopManager.buySlot(match, bot, set, i)) {
          rawCounts[champ.id] = _totalRawCopies(bot, champ.id);
        }
      }

      if (rankTier == RankTier.bronze) {
        final bronzeBuy = needBody ||
            willMerge ||
            (unlocksBp && (matchesCore || bot.benchUnits.length < 5)) ||
            (raw == 1 && (matchesCore || matchesActive)) ||
            (matchesCore &&
                !ownedBoardIds.contains(champ.id) &&
                bot.benchUnits.length < 5);
        if (bronzeBuy) {
          tryBuy(highPriority: needBody || willMerge);
        }
        continue;
      }

      // Still allow buying a 2nd copy to make 2★ (raw == 1 -> pair, raw == 2 -> merge!)
      final makingTwoStar = raw == 1 &&
          (matchesCore ||
              matchesActive ||
              (matchesNearActive && unlocksBp) ||
              (champ.cost >= 4 && matchesItemDir) ||
              match.stage <= 2 ||
              (needFrontline &&
                  role == _UnitRole.tank &&
                  (matchesCore || matchesActive)));

      // Avoid breaking active solo exactCount traits (e.g. Ninja(1)) on smart ranks!
      if (_isSmartTier(rankTier) &&
          breaksSolo &&
          !willMerge &&
          !isChaseTarget &&
          !needBody &&
          !matchesCore) {
        continue;
      }

      // Diamond+ scouting: avoid cluttering bench with heavily contested 1-copy off-trait units
      if (profile.scoutsContested &&
          !willMerge &&
          !needBody &&
          !isChosenUpgrade &&
          raw == 0 &&
          _countContestedCopies(match, bot, champ.id) >= 5 &&
          !matchesCore &&
          !unlocksBp) {
        continue;
      }

      // Vertical strategy strongly prioritizes collecting any core trait unit to reach 6/8+ breakpoints
      final verticalCorePick = strategy == BotStyle.vertical &&
          matchesCore &&
          !ownedBoardIds.contains(champ.id) &&
          bot.benchUnits.length < PlayerState.maxBenchSize;

      // While actively chasing a high-cost 3★ on high ranks, avoid filling bench with off-trait clutter
      if (focusHighChase &&
          !isHighChaseTarget &&
          !willMerge &&
          !needBody &&
          !matchesCore &&
          !unlocksBp &&
          !isChosenUpgrade &&
          raw == 0 &&
          (bot.benchUnits.length >= 5 || !matchesActive)) {
        continue;
      }

      final pivotCarryPick = match.stage >= 3 &&
          isCarryTier &&
          (matchesItemDir || matchesCore || unlocksBp) &&
          bot.benchUnits.length < 5;

      final frontlinePick = needFrontline &&
          role == _UnitRole.tank &&
          !ownedBoardIds.contains(champ.id) &&
          (matchesCore || matchesActive || unlocksBp) &&
          champ.cost >= (match.stage - 1).clamp(1, 4) &&
          bot.benchUnits.length < 6;

      final benchOk = bot.benchUnits.length < 6;
      final smartCarryPick = isCarryTier &&
          !focusHighChase &&
          (matchesItemDir ||
              matchesCore ||
              unlocksBp ||
              (champ.cost == 5 && match.stage >= 5)) &&
          bot.benchUnits.length < 5;

      final shouldBuy = _isSmartTier(rankTier)
          ? (willMerge ||
              chaseThreeStar ||
              verticalCorePick ||
              needBody ||
              isChosenUpgrade ||
              (unlocksBp &&
                  (matchesCore ||
                      champ.cost >= (match.stage - 1).clamp(1, 4) ||
                      bot.benchUnits.length < 6)) ||
              frontlinePick ||
              pivotCarryPick ||
              makingTwoStar ||
              (matchesCore &&
                  !ownedBoardIds.contains(champ.id) &&
                  benchOk &&
                  (champ.cost >= (match.stage - 1).clamp(1, 4) ||
                      bot.gold >= 24)) ||
              (matchesActive &&
                  champ.cost >= match.stage.clamp(1, 4) &&
                  !ownedBoardIds.contains(champ.id) &&
                  bot.benchUnits.length < 5) ||
              smartCarryPick)
          : (willMerge ||
              chaseThreeStar ||
              verticalCorePick ||
              needBody ||
              isChosenUpgrade ||
              makingTwoStar ||
              (unlocksBp && (matchesCore || bot.benchUnits.length < 5)) ||
              frontlinePick ||
              pivotCarryPick ||
              (matchesCore &&
                  !ownedBoardIds.contains(champ.id) &&
                  bot.benchUnits.length < 5));

      if (!shouldBuy) continue;

      // Interest-bracket protection (Silver+): don't break 10/20/30/40/50g+ interest for low-priority buys!
      if (!isRollDownRound &&
          bot.hp > panicHp &&
          bot.gold < effectiveInterestCap + 10) {
        final oldBracket = min(bot.gold, effectiveInterestCap) ~/ 10;
        final newBracket = min(bot.gold - slot.cost, effectiveInterestCap) ~/ 10;
        final breaksInterest = newBracket < oldBracket;
        if (breaksInterest) {
          final keepForHighPriority = willMerge ||
              chaseThreeStar ||
              needBody ||
              isChosenUpgrade ||
              (isCarryTier && matchesCore && matchesItemDir && match.stage >= 4) ||
              (unlocksBp && matchesCore && match.stage >= 3);
          if (!keepForHighPriority) continue;
        }
      }

      tryBuy(
        highPriority:
            willMerge || chaseThreeStar || isChosenUpgrade || needBody,
      );
    }
  }

  /// Evaluates total board combat + vertical synergy + breakpoint lookahead + role balance strength.
  static double _scoreBoard(
    List<UnitInstance> board,
    SetDefinition set, {
    double synergyWeight = 1.0,
    Set<String> coreTraits = const {},
    Set<String> traitAugmentIds = const {},
    bool ignoreTransferableItems = false,
    int stage = 3,
  }) {
    final syn = SynergyCalculator.calculate(board, set);
    final activeTraitIds = <String>{};
    int inactiveCount = 0;
    double score = 0;
    for (final t in syn.traits) {
      if (t.isActive) {
        activeTraitIds.add(t.trait.id);
        final baseTierScore = switch (t.activeTier?.tier) {
          'prismatic' => 340.0,
          'gold' => 225.0,
          'silver' => 115.0,
          _ => 40.0,
        };
        final depthBonus = (t.activeTierIndex - 1).clamp(0, 4) * 20.0;
        final coreBonus = coreTraits.contains(t.trait.id) ? 20.0 : 0.0;
        final augBonus = traitAugmentIds.contains(t.trait.id) ? 28.0 : 0.0;
        score += (baseTierScore + depthBonus + coreBonus + augBonus) * synergyWeight;
        // Penalize wasted over-count units sitting above the active breakpoint without reaching the next.
        if (t.nextTier != null && t.count > t.activeTier!.count) {
          score -= (t.count - t.activeTier!.count) * 4.0 * synergyWeight;
        }
        // Reward being 1 unit away from the NEXT breakpoint of an active trait (especially early/mid game).
        if (stage <= 4 && t.nextTier != null && t.nextTier!.count - t.count == 1) {
          score += 14.0 * synergyWeight;
        }
      } else {
        if (t.count >= 1) inactiveCount++;
        if (t.trait.tiers.isNotEmpty) {
          final nextNeed = t.trait.tiers.first.count;
          if (nextNeed - t.count == 1) {
            score += (coreTraits.contains(t.trait.id) ? 15.0 : 9.0) * synergyWeight;
          }
        }
      }
    }
    if (board.length >= 6 && inactiveCount > 3) {
      score -= (inactiveCount - 3) * 4.0 * synergyWeight;
    }

    int frontline = 0;
    int backline = 0;
    int carries = 0;
    final seenChamps = <String>{};
    for (final u in board) {
      final c = set.getChampion(u.championId);
      final isDup = !seenChamps.add(u.championId);
      final range = c?.range ?? 1;
      if (range <= 1) {
        frontline++;
      } else {
        backline++;
      }
      if (c != null && _isCarryRole(_classifyUnitRole(c))) carries++;
      final starPower = switch (u.starLevel) {
        4 => 8.5,
        3 => 5.4,
        2 => 2.35,
        _ => 1.0,
      };
      score += (c?.cost ?? 1) * 11.5 * starPower;
      if (u.isChosen) score += 38;
      if (c?.isDragon ?? false) score += 30;
      // Reduce item-holder bias when items are freely transferable right after deploy!
      score += u.itemIds.length * (ignoreTransferableItems ? 3.0 : 19.0);
      if (u.anomalyId != null) score += 28;
      if (u.powerUpId != null) score += 26;
      // Penalize orphan units contributing 0 active traits (except strong 5-cost 2★+ legendaries).
      if (board.length >= 4 && c != null) {
        final isLegendaryUpgrade = c.cost >= 5 && u.starLevel >= 2;
        if (!isLegendaryUpgrade) {
          final effTraits = SynergyCalculator.effectiveTraitsOf(u, set);
          final activeContrib = effTraits.where(activeTraitIds.contains).length;
          if (activeContrib == 0) {
            score -= 26.0 * synergyWeight;
          }
        }
      }
      // Penalize redundant duplicate low-cost/1★ copies that waste a synergy slot
      if (isDup && u.starLevel <= 1 && (c?.cost ?? 1) <= 3) {
        score -= 22.0;
      }
    }
    // Encourage healthy frontline/backline/carry ratio on boards of 4+ units
    if (board.length >= 4) {
      if (frontline == 0) score -= 50;
      if (backline == 0) score -= 35;
      if (carries == 0) score -= 45;
      if (frontline >= 2 && backline >= 2) score += 22;
    }
    return score;
  }

  static void _deployBestBoard(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    RankTier rankTier,
    RankBotProfile profile,
    Random rng, {
    double synergyWeight = 1.0,
    Set<String> coreTraits = const {},
    bool ignoreTransferableItems = false,
  }) {
    final traitAugIds = <String>{
      for (final aid in bot.augmentIds)
        if (AugmentsData.byId(aid)?.traitId != null)
          AugmentsData.byId(aid)!.traitId!,
    };
    final itemWeight = ignoreTransferableItems ? 3 : 14;
    final all = List<UnitInstance>.from(bot.units);
    all.sort((a, b) {
      final ca = set.getChampion(a.championId);
      final cb = set.getChampion(b.championId);
      final mult = 1.0 + profile.aiIntelligence * 0.72;
      final lateScale = 18.0 + profile.aiIntelligence * 26.0;
      final lateCarryA = (match.stage >= 4 && (ca?.cost ?? 1) >= 4 && a.starLevel >= 2) ? lateScale : 0.0;
      final lateCarryB = (match.stage >= 4 && (cb?.cost ?? 1) >= 4 && b.starLevel >= 2) ? lateScale : 0.0;
      final coreA = (ca?.traits.any(coreTraits.contains) ?? false) ? 14.0 : 0.0;
      final coreB = (cb?.traits.any(coreTraits.contains) ?? false) ? 14.0 : 0.0;
      // Gently demote 1-cost non-3★ filler in late game on smart ranks to cap out!
      final fillerPenaltyA = (match.stage >= 5 && (ca?.cost ?? 1) == 1 && a.starLevel < 3 && !a.isChosen)
          ? profile.aiIntelligence * 16.0
          : 0.0;
      final fillerPenaltyB = (match.stage >= 5 && (cb?.cost ?? 1) == 1 && b.starLevel < 3 && !b.isChosen)
          ? profile.aiIntelligence * 16.0
          : 0.0;
      final sa = (ca?.cost ?? 1) * 13 * mult +
          a.starLevel * 26 +
          lateCarryA +
          coreA -
          fillerPenaltyA +
          (a.isChosen ? 36 : 0) +
          ((ca?.isDragon ?? false) ? 38 : 0) +
          a.itemIds.length * itemWeight;
      final sb = (cb?.cost ?? 1) * 13 * mult +
          b.starLevel * 26 +
          lateCarryB +
          coreB -
          fillerPenaltyB +
          (b.isChosen ? 36 : 0) +
          ((cb?.isDragon ?? false) ? 38 : 0) +
          b.itemIds.length * itemWeight;
      return sb.compareTo(sa);
    });

    final chosenBoard = <UnitInstance>[];
    final chosenBench = <UnitInstance>[];
    int usedSlots = 0;

    for (final u in all) {
      final slots = set.getChampion(u.championId)?.slots ?? 1;
      if (usedSlots + slots <= bot.maxTeamSlots) {
        chosenBoard.add(u);
        usedSlots += slots;
      } else {
        chosenBench.add(u);
      }
    }

    // Multi-pass 1-swap local search (1..4 passes scaled by RankBotProfile.boardSearchPasses)!
    if (chosenBoard.isNotEmpty && chosenBench.isNotEmpty) {
      double evalBoard(List<UnitInstance> b) => _scoreBoard(
            b,
            set,
            synergyWeight: synergyWeight,
            coreTraits: coreTraits,
            traitAugmentIds: traitAugIds,
            ignoreTransferableItems: ignoreTransferableItems,
            stage: match.stage,
          );
      double bestScore = evalBoard(chosenBoard);
      void runOneSwapPasses(int passes) {
        for (int pass = 0; pass < passes; pass++) {
          bool improved = false;
          for (int bi = 0; bi < chosenBench.length; bi++) {
            final benchU = chosenBench[bi];
            final bSlots = set.getChampion(benchU.championId)?.slots ?? 1;
            for (int i = 0; i < chosenBoard.length; i++) {
              final boardU = chosenBoard[i];
              final uSlots = set.getChampion(boardU.championId)?.slots ?? 1;
              if (usedSlots - uSlots + bSlots > bot.maxTeamSlots) continue;
              chosenBoard[i] = benchU;
              final candScore = evalBoard(chosenBoard);
              if (candScore > bestScore + 0.5) {
                bestScore = candScore;
                chosenBench[bi] = boardU;
                usedSlots = usedSlots - uSlots + bSlots;
                improved = true;
                break;
              } else {
                chosenBoard[i] = boardU;
              }
            }
          }
          if (!improved) break;
        }
      }

      runOneSwapPasses(profile.boardSearchPasses.clamp(1, 4));

      // 2-swap local search across ALL ranks (1 pass Bronze..Gold, 2 passes Platinum+)!
      if (chosenBoard.length >= 2 && chosenBench.length >= 2) {
        final twoSwapIters = _isSmartTier(rankTier) ? 2 : 1;
        for (int iter2 = 0; iter2 < twoSwapIters; iter2++) {
          chosenBench.sort((a, b) {
            final ca = set.getChampion(a.championId);
            final cb = set.getChampion(b.championId);
            final sa = ((ca?.traits.any(coreTraits.contains) ?? false) ? 20 : 0) +
                (ca?.cost ?? 1) * 4 +
                a.starLevel * 8;
            final sb = ((cb?.traits.any(coreTraits.contains) ?? false) ? 20 : 0) +
                (cb?.cost ?? 1) * 4 +
                b.starLevel * 8;
            return sb.compareTo(sa);
          });
          final bLen = min(chosenBench.length, _isHighTier(rankTier) ? 7 : 5);
          final bdLen = min(chosenBoard.length, 11);
          bool improved2 = false;
          outer2:
          for (int bi1 = 0; bi1 < bLen; bi1++) {
            for (int bi2 = bi1 + 1; bi2 < bLen; bi2++) {
              final u1 = chosenBench[bi1];
              final u2 = chosenBench[bi2];
              final inSlots = (set.getChampion(u1.championId)?.slots ?? 1) +
                  (set.getChampion(u2.championId)?.slots ?? 1);
              for (int i1 = 0; i1 < bdLen; i1++) {
                for (int i2 = i1 + 1; i2 < bdLen; i2++) {
                  final o1 = chosenBoard[i1];
                  final o2 = chosenBoard[i2];
                  final outSlots = (set.getChampion(o1.championId)?.slots ?? 1) +
                      (set.getChampion(o2.championId)?.slots ?? 1);
                  if (usedSlots - outSlots + inSlots > bot.maxTeamSlots) continue;
                  chosenBoard[i1] = u1;
                  chosenBoard[i2] = u2;
                  final candScore = evalBoard(chosenBoard);
                  if (candScore > bestScore + 1.0) {
                    bestScore = candScore;
                    chosenBench[bi1] = o1;
                    chosenBench[bi2] = o2;
                    usedSlots = usedSlots - outSlots + inSlots;
                    improved2 = true;
                    break outer2;
                  } else {
                    chosenBoard[i1] = o1;
                    chosenBoard[i2] = o2;
                  }
                }
              }
            }
          }
          if (!improved2) break;
        }
        runOneSwapPasses(1);
      }
    }

    for (final u in bot.units) {
      u.boardRow = null;
      u.boardCol = null;
      u.benchIndex = null;
    }

    // Utilize S2 Elemental Hexes, S10 Spotlight Hexes & S17 God Hexes!
    final useSpotlights = set.mechanic == SetMechanic.headliner ||
        set.features.hasElementalHexes ||
        set.features.hasGodsRealm;
    final availableSpots = useSpotlights
        ? List<List<int>>.from(match.spotlightHexes)
        : <List<int>>[];
    final placed = <HexCoord>{};

    // Counter-positioning for Platinum+ ranks: scout human carry, assassins & hooks!
    bool flipCorner = false;
    int? enemyCarryCol;
    if (profile.counterPositions) {
      final h = match.human;
      final rightThreats = h.boardUnits.where((u) {
        final c = set.getChampion(u.championId);
        final isThreat = (c?.traits.contains('assassin') ?? false) ||
            (c?.traits.contains('shade') ?? false) ||
            (c?.traits.contains('infiltrator') ?? false) ||
            (u.itemIds.length >= 2) ||
            (c?.cost ?? 1) >= 4;
        return isThreat && (u.boardCol ?? 3) >= 4;
      }).length;
      final leftThreats = h.boardUnits.where((u) {
        final c = set.getChampion(u.championId);
        final isThreat = (c?.traits.contains('assassin') ?? false) ||
            (c?.traits.contains('shade') ?? false) ||
            (c?.traits.contains('infiltrator') ?? false) ||
            (u.itemIds.length >= 2) ||
            (c?.cost ?? 1) >= 4;
        return isThreat && (u.boardCol ?? 3) <= 2;
      }).length;
      flipCorner = rightThreats > leftThreats;

      // Diamond+: align main tank in front of opponent's main carry (mirrored column!)
      if (profile.scoutsContested && h.boardUnits.isNotEmpty) {
        final enemyCarry = _primaryCarry(h, set);
        if (enemyCarry?.boardCol != null) {
          enemyCarryCol = (HexGrid.cols - 1 - enemyCarry!.boardCol!).clamp(0, HexGrid.cols - 1);
        }
      }
    }

    final isApexSpread = rankTier == RankTier.grandmaster || rankTier == RankTier.challenger;
    final frontOrder = enemyCarryCol != null
        ? [
            enemyCarryCol,
            ...[3, 2, 4, 1, 5, 0, 6].where((c) => c != enemyCarryCol),
          ]
        : [3, 2, 4, 1, 5, 0, 6];
    final flankOrder = [0, 6, 1, 5, 2, 4, 3];
    // Put main carry in safe corner; GM/Challenger spread ranged backliners to dodge AoE!
    final backOrder = profile.counterPositions
        ? (isApexSpread
            ? (flipCorner ? [6, 3, 1, 5, 2, 4, 0] : [0, 3, 5, 1, 4, 2, 6])
            : (flipCorner ? [6, 0, 5, 1, 4, 2, 3] : [0, 6, 1, 5, 2, 4, 3]))
        : [3, 2, 4, 1, 5, 0, 6];
    int frontIdx = 0;
    int flankIdx = 0;
    int backIdx = 0;

    // Sort tanks so Gargoyle Stoneplate tank takes primary frontline first; carries get safe corner/flank first.
    final sortedBoard = List<UnitInstance>.from(chosenBoard)
      ..sort((a, b) {
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        final ga = a.itemIds.any((id) => id.contains('gargoyle')) ? 1 : 0;
        final gb = b.itemIds.any((id) => id.contains('gargoyle')) ? 1 : 0;
        if (ga != gb) return gb.compareTo(ga);
        final sa = (ca?.cost ?? 1) * 10 + a.starLevel * 12 + a.itemIds.length * 8;
        final sb = (cb?.cost ?? 1) * 10 + b.starLevel * 12 + b.itemIds.length * 8;
        return sb.compareTo(sa);
      });

    // Identify lowest-value ranged unit as Blitz/assassin bait on the opposite corner.
    final rangedUnits = sortedBoard
        .where((u) => (set.getChampion(u.championId)?.range ?? 1) > 1)
        .toList();
    final UnitInstance? baitUnit =
        (profile.counterPositions && rangedUnits.length >= 2) ? rangedUnits.last : null;

    for (final u in sortedBoard) {
      final champ = set.getChampion(u.championId);
      final role = champ != null ? _classifyUnitRole(champ) : _UnitRole.tank;
      final isCarry = (u.isChosen || (champ?.cost ?? 1) >= 4 || u.itemIds.isNotEmpty);

      if (availableSpots.isNotEmpty && isCarry && u != baitUnit) {
        final wantsFront = (champ?.range ?? 1) <= 1;
        final spotIdx = availableSpots.indexWhere((sp) {
          final isFrontSpot = sp[0] <= HexGrid.playerMinRow + 1;
          return wantsFront ? isFrontSpot : !isFrontSpot;
        });
        if (spotIdx >= 0) {
          final spot = availableSpots.removeAt(spotIdx);
          final coord = HexCoord(spot[0], spot[1]);
          if (!placed.contains(coord)) {
            u.boardRow = coord.row;
            u.boardCol = coord.col;
            placed.add(coord);
            continue;
          }
        }
      }

      HexCoord coord;
      if (u == baitUnit) {
        coord = HexCoord(HexGrid.playerMaxRow, flipCorner ? 0 : 6);
      } else if ((champ?.range ?? 1) <= 1) {
        if ((role == _UnitRole.meleeAd || role == _UnitRole.meleeAp) &&
            rankTier != RankTier.bronze) {
          coord = HexCoord(
            flankIdx < 7 ? HexGrid.playerMinRow : HexGrid.playerMinRow + 1,
            flankOrder[flankIdx % flankOrder.length],
          );
          flankIdx++;
        } else {
          coord = HexCoord(
            frontIdx < 7 ? HexGrid.playerMinRow : HexGrid.playerMinRow + 1,
            frontOrder[frontIdx % frontOrder.length],
          );
          frontIdx++;
        }
      } else {
        coord = HexCoord(
          backIdx < 7 ? HexGrid.playerMaxRow : HexGrid.playerMaxRow - 1,
          backOrder[backIdx % backOrder.length],
        );
        backIdx++;
      }

      if (placed.contains(coord)) {
        outer:
        for (int r = HexGrid.playerMinRow; r <= HexGrid.playerMaxRow; r++) {
          for (int c = 0; c < HexGrid.cols; c++) {
            final cand = HexCoord(r, c);
            if (!placed.contains(cand)) {
              coord = cand;
              break outer;
            }
          }
        }
      }

      u.boardRow = coord.row;
      u.boardCol = coord.col;
      placed.add(coord);
    }

    for (int i = 0; i < chosenBench.length && i < PlayerState.maxBenchSize; i++) {
      chosenBench[i].benchIndex = i;
    }
  }

  /// Dynamically repositions [bot]'s deployed board units right before combat
  /// to counter or avoid [opponent]'s primary carry, Assassins, Hooks, and AoE.
  ///
  /// Remember mirroring: enemy `(r, c)` spawns at `(7 - r, 6 - c)` in combat, so
  /// bot column `mirroredCol = 6 - oppCol` directly faces opponent column `oppCol`.
  static void repositionAgainstOpponent(
    MatchState match,
    PlayerState bot,
    PlayerState? opponent,
    SetDefinition set,
  ) {
    final board = bot.boardUnits;
    if (board.isEmpty || opponent == null || opponent.boardUnits.isEmpty) return;

    final tier = match.rankTier;
    if (tier == RankTier.bronze || tier == RankTier.silver) return;

    final isPlatPlus = tier.index >= RankTier.platinum.index;
    final isDiamondPlus = tier.index >= RankTier.diamond.index;

    // 1. Analyze opponent threats
    final oppBoard = opponent.boardUnits;
    final oppCarry = _primaryCarry(opponent, set);
    final oppCarryCol = oppCarry?.boardCol ?? 3;
    final oppCarryMirroredCol =
        (HexGrid.cols - 1 - oppCarryCol).clamp(0, HexGrid.cols - 1);

    bool isAssassinUnit(UnitInstance u) {
      final c = set.getChampion(u.championId);
      if (c == null) return false;
      final traits = SynergyCalculator.effectiveTraitsOf(u, set);
      return traits.contains('assassin') ||
          traits.contains('shade') ||
          traits.contains('infiltrator') ||
          traits.contains('crowd_diver') ||
          (c.ability.type == AbilityType.assassinStrike && c.range <= 2);
    }

    bool isHookUnit(UnitInstance u) {
      final c = set.getChampion(u.championId);
      if (c == null) return false;
      final k = c.ability.customHandlerKey;
      return k == 'blitzcrank_hook' ||
          k == 'thresh_lantern_pull' ||
          c.ability.effects.any((e) => e.type == AbilityEffectType.pull);
    }

    bool isAoeThreat(UnitInstance u) {
      final c = set.getChampion(u.championId);
      if (c == null) return false;
      return c.ability.radius >= 2 ||
          c.ability.type == AbilityType.aoeBlast ||
          c.ability.type == AbilityType.lineShot ||
          c.ability.type == AbilityType.laserBeam ||
          c.ability.type == AbilityType.chainLightning;
    }

    final oppHasAssassins = oppBoard.any(isAssassinUnit);
    final oppHasHooks = oppBoard.any(isHookUnit);
    final oppAoeCount = oppBoard.where(isAoeThreat).length;

    // Diagonal safe back corner away from opponent's primary carry
    final safeCornerCol = oppCarryMirroredCol <= 3 ? HexGrid.cols - 1 : 0;
    final dangerCornerCol = safeCornerCol == 0 ? HexGrid.cols - 1 : 0;

    // 2. Partition bot board units
    final placed = <HexCoord>{};
    final assigned = <UnitInstance>{};

    bool placeAt(UnitInstance u, int row, int col) {
      final coord = HexCoord(row, col);
      if (!HexGrid.isPlayerSide(row) ||
          !HexGrid.inBounds(row, col) ||
          placed.contains(coord)) {
        return false;
      }
      u.boardRow = row;
      u.boardCol = col;
      placed.add(coord);
      assigned.add(u);
      return true;
    }

    bool placeNearest(UnitInstance u, int prefRow, int prefCol) {
      if (placeAt(u, prefRow, prefCol)) return true;
      for (int dist = 1; dist < 8; dist++) {
        for (int r = HexGrid.playerMinRow; r <= HexGrid.playerMaxRow; r++) {
          for (int c = 0; c < HexGrid.cols; c++) {
            if (HexGrid.hexDistance(prefRow, prefCol, r, c) == dist &&
                placeAt(u, r, c)) {
              return true;
            }
          }
        }
      }
      return false;
    }

    // Helper: Exile units want zero adjacent allies
    final exiles = board.where((u) {
      final t = SynergyCalculator.effectiveTraitsOf(u, set);
      return t.contains('exile');
    }).toList();

    final assassins = board.where((u) => isAssassinUnit(u)).toList();
    final tanks = board.where((u) {
      if (assigned.contains(u) || isAssassinUnit(u)) return false;
      final c = set.getChampion(u.championId);
      return (c?.range ?? 1) <= 1;
    }).toList()
      ..sort((a, b) {
        final ga = a.itemIds.any((id) =>
                id.contains('gargoyle') ||
                id.contains('bramble') ||
                id.contains('dragons_claw'))
            ? 1
            : 0;
        final gb = b.itemIds.any((id) =>
                id.contains('gargoyle') ||
                id.contains('bramble') ||
                id.contains('dragons_claw'))
            ? 1
            : 0;
        if (ga != gb) return gb.compareTo(ga);
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        final sa = (ca?.hp ?? 500) + a.starLevel * 220 + a.itemIds.length * 140;
        final sb = (cb?.hp ?? 500) + b.starLevel * 220 + b.itemIds.length * 140;
        return sb.compareTo(sa);
      });

    final ranged = board.where((u) {
      if (isAssassinUnit(u)) return false;
      return (set.getChampion(u.championId)?.range ?? 1) > 1;
    }).toList()
      ..sort((a, b) => _carryPriorityScore(b, set).compareTo(_carryPriorityScore(a, set)));

    // 3. Respect Exiles first: isolate on far frontline flank
    for (final ex in exiles) {
      if (assigned.contains(ex)) continue;
      final exCol = safeCornerCol == 0 ? HexGrid.cols - 1 : 0;
      if (!placeAt(ex, HexGrid.playerMinRow, exCol)) {
        placeNearest(ex, HexGrid.playerMinRow, exCol);
      }
    }

    // 4. Diamond+: active counters! Place Shroud/Zephyr/Hook holders & Assassins directly on oppCarryMirroredCol
    if (isDiamondPlus) {
      for (final a in assassins) {
        if (assigned.contains(a)) continue;
        if (!placeAt(a, HexGrid.playerMinRow + 2, oppCarryMirroredCol)) {
          placeNearest(a, HexGrid.playerMinRow + 2, oppCarryMirroredCol);
        }
      }
      for (final u in board) {
        if (assigned.contains(u)) continue;
        final hasControlItem = u.itemIds.any((id) =>
            id == 'sup_shroud' || id == 'sup_zephyr');
        if (hasControlItem || isHookUnit(u)) {
          final prefRow = (set.getChampion(u.championId)?.range ?? 1) <= 1
              ? HexGrid.playerMinRow
              : HexGrid.playerMaxRow;
          placeNearest(u, prefRow, oppCarryMirroredCol);
        }
      }
    }

    // 5. Gold+: place bot's primary ranged carry in diagonal safe corner away from enemy carry
    if (ranged.isNotEmpty) {
      final mainCarry = ranged.first;
      if (!assigned.contains(mainCarry)) {
        // Keep carry tucked in the safe corner behind an adjacent bodyguard when flanked.
        placeNearest(mainCarry, HexGrid.playerMaxRow, safeCornerCol);
      }

      // Anti-Assassin bodyguard (Gold+): tuck weakest frontline tank next to carry!
      if (oppHasAssassins && tanks.length >= 2 && !assigned.contains(tanks.last)) {
        final guard = tanks.last;
        final adjCol = safeCornerCol == 0 ? 1 : HexGrid.cols - 2;
        placeNearest(guard, HexGrid.playerMaxRow, adjCol);
      }

      // Anti-Hook bait (Platinum+): sacrifice lowest-value ranged unit in the opposite corner
      if (isPlatPlus && oppHasHooks && ranged.length >= 2) {
        final bait = ranged.last;
        if (!assigned.contains(bait)) {
          placeNearest(bait, HexGrid.playerMaxRow, dangerCornerCol);
        }
      }
    }

    // 6. Place main tank directly facing opponent's primary carry (Diamond+) or center
    final mainTankCol = isDiamondPlus ? oppCarryMirroredCol : 3;
    final frontCols = [
      mainTankCol,
      ...[3, 2, 4, 1, 5, 0, 6].where((c) => c != mainTankCol),
    ];
    int fIdx = 0;
    for (final t in tanks) {
      if (assigned.contains(t)) continue;
      // Avoid placing next to an Exile if possible
      bool done = false;
      for (int attempt = 0; attempt < frontCols.length && !done; attempt++) {
        final c = frontCols[(fIdx + attempt) % frontCols.length];
        final r = HexGrid.playerMinRow;
        final adjExile = exiles.any((ex) =>
            ex.boardRow != null &&
            ex.boardCol != null &&
            HexGrid.hexDistance(r, c, ex.boardRow!, ex.boardCol!) == 1);
        if (!adjExile && placeAt(t, r, c)) {
          fIdx = (fIdx + attempt + 1) % frontCols.length;
          done = true;
        }
      }
      if (!done) {
        placeNearest(t, HexGrid.playerMinRow, frontCols[fIdx % frontCols.length]);
        fIdx++;
      }
    }

    // 7. Place remaining assassins (if Plat/Gold) & remaining ranged backliners
    final spreadBackCols = oppAoeCount >= 2 && isPlatPlus
        ? (safeCornerCol == 0
            ? const [0, 3, 6, 2, 4, 1, 5]
            : const [6, 3, 0, 4, 2, 5, 1])
        : (safeCornerCol == 0
            ? const [0, 1, 2, 3, 4, 5, 6]
            : const [6, 5, 4, 3, 2, 1, 0]);
    int bIdx = 0;
    for (final u in board) {
      if (assigned.contains(u)) continue;
      if (isAssassinUnit(u)) {
        placeNearest(u, HexGrid.playerMaxRow - 1, oppCarryMirroredCol);
      } else {
        final col = spreadBackCols[bIdx % spreadBackCols.length];
        bIdx++;
        placeNearest(u, HexGrid.playerMaxRow, col);
      }
    }
  }

  static double _carryPriorityScore(
    UnitInstance u,
    SetDefinition set, {
    Set<String> coreTraits = const {},
    Set<String> activeTraits = const {},
    BotStyle strategy = BotStyle.flex,
  }) {
    final c = set.getChampion(u.championId);
    if (c == null) return 0;
    final role = _classifyUnitRole(c);
    final isReroll = strategy == BotStyle.reroll || strategy == BotStyle.hyperRoll;
    final starClamped = u.starLevel.clamp(1, 3);
    final costTierScore = switch (c.cost.clamp(1, 5)) {
      5 => const [0.0, 68.0, 136.0, 240.0][starClamped],
      4 => const [0.0, 54.0, 122.0, 215.0][starClamped],
      3 => const [0.0, 40.0, 86.0, 144.0][starClamped],
      2 => const [0.0, 26.0, 60.0, 112.0][starClamped],
      _ => const [0.0, 14.0, 42.0, 88.0][starClamped] +
          (isReroll && u.starLevel >= 3 ? 26.0 : 0.0),
    };
    final fourStarBonus = u.starLevel >= 4 ? 90.0 : 0.0;
    final roleBonus = switch (role) {
      _UnitRole.rangedAd || _UnitRole.hybridAs || _UnitRole.apCarry => 18.0,
      _UnitRole.meleeAd || _UnitRole.meleeAp => 14.0,
      _UnitRole.tank => -22.0,
    };
    final effTraits = SynergyCalculator.effectiveTraitsOf(u, set);
    final inCore = coreTraits.isNotEmpty && effTraits.any(coreTraits.contains);
    final inActive =
        activeTraits.isNotEmpty && effTraits.any(activeTraits.contains);
    double traitBonus = 0.0;
    if (inCore) traitBonus += 14.0;
    if (inActive) {
      traitBonus += 8.0;
    } else if (activeTraits.isNotEmpty && c.cost <= 3) {
      traitBonus -= 14.0;
    }
    return costTierScore +
        fourStarBonus +
        roleBonus +
        traitBonus +
        (u.isChosen ? 24.0 : 0.0) +
        (c.isDragon ? 28.0 : 0.0) +
        (u.anomalyId != null ? 16.0 : 0.0) +
        (u.powerUpId != null ? 16.0 : 0.0);
  }

  static double _tankPriorityScore(
    UnitInstance u,
    SetDefinition set, {
    Set<String> coreTraits = const {},
  }) {
    final c = set.getChampion(u.championId);
    if (c == null) return 0;
    final starClamped = u.starLevel.clamp(1, 3);
    final costTierScore = switch (c.cost.clamp(1, 5)) {
      5 => const [0.0, 56.0, 128.0, 220.0][starClamped],
      4 => const [0.0, 48.0, 118.0, 200.0][starClamped],
      3 => const [0.0, 34.0, 78.0, 140.0][starClamped],
      2 => const [0.0, 22.0, 54.0, 108.0][starClamped],
      _ => const [0.0, 12.0, 36.0, 82.0][starClamped],
    };
    final fourStarBonus = u.starLevel >= 4 ? 80.0 : 0.0;
    final coreBonus = coreTraits.isNotEmpty &&
            SynergyCalculator.effectiveTraitsOf(u, set).any(coreTraits.contains)
        ? 14.0
        : 0.0;
    return costTierScore +
        fourStarBonus +
        c.hp * 0.05 +
        c.armor * 0.8 +
        coreBonus +
        (u.isChosen ? 20.0 : 0.0);
  }

  static UnitInstance? _primaryCarry(PlayerState bot, SetDefinition set) {
    final carries = bot.boardUnits.where((u) {
      final c = set.getChampion(u.championId);
      return c != null && _isCarryRole(_classifyUnitRole(c));
    }).toList()
      ..sort((a, b) =>
          _carryPriorityScore(b, set).compareTo(_carryPriorityScore(a, set)));
    if (carries.isNotEmpty) return carries.first;
    if (bot.boardUnits.isEmpty) return null;
    final all = bot.boardUnits.toList()
      ..sort((a, b) =>
          _carryPriorityScore(b, set).compareTo(_carryPriorityScore(a, set)));
    return all.first;
  }

  static UnitInstance? _primaryTank(
    PlayerState bot,
    SetDefinition set, {
    Set<String> coreTraits = const {},
  }) {
    final tanks = bot.boardUnits.where((u) {
      final c = set.getChampion(u.championId);
      return c != null && _classifyUnitRole(c) == _UnitRole.tank;
    }).toList()
      ..sort((a, b) => _tankPriorityScore(b, set, coreTraits: coreTraits)
          .compareTo(_tankPriorityScore(a, set, coreTraits: coreTraits)));
    if (tanks.isNotEmpty) return tanks.first;
    final melees = bot.boardUnits
        .where((u) => (set.getChampion(u.championId)?.range ?? 1) <= 1)
        .toList()
      ..sort((a, b) => _tankPriorityScore(b, set, coreTraits: coreTraits)
          .compareTo(_tankPriorityScore(a, set, coreTraits: coreTraits)));
    return melees.isEmpty ? null : melees.first;
  }

  /// Detects the bot's current AD vs AP item lean across bag & equipped items.
  static ({int adLean, int apLean}) _itemDirection(PlayerState bot) {
    int adLean = 0;
    int apLean = 0;
    final allItems = <String>[
      ...bot.itemBag,
      for (final u in bot.units) ...u.itemIds,
    ];
    for (final iid in allItems) {
      final key = _canonicalItemKey(iid);
      if (key == 'rod' || key == 'tear' || _pureApItems.contains(key)) {
        apLean += key == 'rod' || key == 'tear' ? 1 : 2;
      } else if (key == 'sword' || key == 'bow' || _pureAdItems.contains(key)) {
        adLean += key == 'sword' || key == 'bow' ? 1 : 2;
      }
    }
    return (adLean: adLean, apLean: apLean);
  }

  /// Returns true when [itemId] is a strongly wrong-role item for [role].
  static bool _isOffRoleItem(String itemId, _UnitRole role) {
    final def = ItemsData.byId(itemId);
    if (def == null || def.isEmblem || def.isCrown || def.isConsumable) {
      return false;
    }
    if (def.passiveKey == 'thiefs_gloves') return false;
    final key = _canonicalItemKey(itemId);
    if (def.isComponent) {
      if (_isApRole(role) && (key == 'sword' || key == 'bow')) return true;
      if (_isAdRole(role) && (key == 'rod' || key == 'tear')) return true;
      if (_isHybridAsRole(role) && _tankComponents.contains(key)) return true;
      if (role == _UnitRole.tank &&
          (_adComponents.contains(key) || key == 'rod')) {
        return true;
      }
      if (_isCarryRole(role) && _tankComponents.contains(key)) return true;
      return false;
    }
    if (def.category == ItemCategory.support) return false;
    if (role == _UnitRole.tank) {
      return _pureAdItems.contains(key) ||
          _pureApItems.contains(key) ||
          (def.stats.ad >= 25 || def.stats.ap >= 30) &&
              def.stats.hp + def.stats.armor * 5 + def.stats.mr * 5 < 220;
    }
    if (_isHybridAsRole(role)) {
      // Preserves v26 invariant: ranged magic units NEVER hold pure AD items!
      if (_pureAdItems.contains(key)) return true;
      if (_pureTankItems.contains(key)) return true;
      if (_pureApCasterOnly.contains(key)) return true;
      return false;
    }
    if (_isApRole(role)) {
      if (_pureAdItems.contains(key)) return true;
      if (_pureTankItems.contains(key) && key != 'crownguard') return true;
      if (role == _UnitRole.meleeAp &&
          (key == 'bloodthirster' ||
              key == 'titans_resolve' ||
              key == 'edge_of_night' ||
              key == 'quicksilver')) {
        return false;
      }
      if (def.stats.ad >= 25 && def.stats.ap == 0) return true;
      if (def.stats.hp + def.stats.armor * 5 + def.stats.mr * 5 >= 380 &&
          def.stats.ap == 0) {
        return true;
      }
      return false;
    }
    if (_isAdRole(role)) {
      if (_pureApItems.contains(key) && key != 'morellonomicon') return true;
      if (_pureTankItems.contains(key)) return true;
      if (def.stats.ap >= 30 && def.stats.ad == 0) return true;
      if (def.stats.hp + def.stats.armor * 5 + def.stats.mr * 5 >= 380 &&
          def.stats.ad == 0) {
        return true;
      }
      return false;
    }
    return false;
  }

  /// Scores how well [itemId] fits a specific [unit] considering its exact 6-role
  /// classification, stats, already-equipped items (anti-redundancy + trifecta/EHP),
  /// 3-item stacking priority, and team-wide utility (anti-heal / shred / sunder).
  static double _scoreItemForUnit(
    String itemId,
    UnitInstance unit,
    ChampionDefinition champ, {
    required RankTier rankTier,
    required Set<String> teamItemKeys,
    required bool isMainCarry,
    required bool isSecondaryCarry,
    required bool isMainTank,
    bool isSecondaryTank = false,
    bool mainCarryFull = false,
    bool mainTankFull = false,
    required bool teamHasApCarry,
    required bool teamHasAdCarry,
  }) {
    final def = ItemsData.byId(itemId);
    if (def == null || def.isConsumable) return -999;
    if (def.isCrown) return 220;

    final role = _classifyUnitRole(champ);
    final key = _canonicalItemKey(itemId);
    final unitKeys = unit.itemIds.map(_canonicalItemKey).toSet();

    // Dedicated Thief's Gloves scoring: strong on empty secondary/fighter units, never overwrite items!
    if (def.passiveKey == 'thiefs_gloves') {
      if (unit.itemIds.isNotEmpty) return -999;
      if (!isMainCarry && !isMainTank) {
        final bonus = (role == _UnitRole.meleeAd || role == _UnitRole.meleeAp)
            ? 8.0
            : (champ.cost >= 3 ? 6.0 : 0.0);
        return 98.0 + bonus + unit.starLevel * 4.0;
      }
      return 64.0 + unit.starLevel * 3.0;
    }

    // Strict off-role rejection so AP casters NEVER get pure AD items, etc.
    if (_isOffRoleItem(itemId, role)) return -120;

    double score = 0;

    // 1. Role-specific BIS base score
    if (role == _UnitRole.rangedAd) {
      if (_adBis.contains(key)) {
        score = switch (key) {
          'infinity_edge' || 'guinsoo' || 'last_whisper' => 114,
          'giantslayer' || 'deathblade' || 'red_buff' => 106,
          'runaans' || 'guardbreaker' || 'spear_shojin' => 98,
          'bloodthirster' || 'hand_of_justice' || 'edge_of_night' => 94,
          _ => 88,
        };
      }
    } else if (role == _UnitRole.hybridAs) {
      if (_hybridAsBis.contains(key)) {
        score = switch (key) {
          'guinsoo' => 118,
          'giantslayer' => 114,
          'red_buff' => 112,
          'nashors' => 106,
          'hand_of_justice' || 'guardbreaker' || 'hextech_gunblade' => 104,
          'statikk_shiv' || 'spear_shojin' => 98,
          'jeweled_gauntlet' || 'quicksilver' => 92,
          _ => 88,
        };
      } else if (key == 'morellonomicon') {
        score = 92;
      }
    } else if (role == _UnitRole.meleeAd) {
      if (_meleeAdBis.contains(key)) {
        score = switch (key) {
          'bloodthirster' || 'titans_resolve' || 'steraks_gage' => 116,
          'edge_of_night' || 'hand_of_justice' => 108,
          'infinity_edge' || 'quicksilver' || 'last_whisper' => 100,
          _ => 90,
        };
      }
    } else if (role == _UnitRole.meleeAp) {
      if (_meleeApBis.contains(key)) {
        score = switch (key) {
          'jeweled_gauntlet' || 'bloodthirster' || 'hand_of_justice' => 115,
          'ionic_spark' || 'crownguard' || 'rabadons' => 108,
          'titans_resolve' || 'edge_of_night' || 'nashors' => 100,
          _ => 90,
        };
      }
    } else if (role == _UnitRole.apCarry) {
      if (_apBis.contains(key)) {
        final maxMana = champ.maxMana;
        score = switch (key) {
          'blue_buff' => maxMana <= 50 ? 118 : 88,
          'spear_shojin' => maxMana > 50 ? 118 : 96,
          'jeweled_gauntlet' || 'rabadons' => 114,
          'nashors' || 'archangels' => 106,
          'morellonomicon' || 'statikk_shiv' => 100,
          'hextech_gunblade' || 'adaptive_helm' || 'guardbreaker' => 96,
          'guinsoo' || 'red_buff' => teamHasAdCarry ? 64 : 76,
          'giantslayer' => teamHasAdCarry ? 72 : 84,
          _ => 88,
        };
      }
    } else if (role == _UnitRole.tank) {
      if (_tankBis.contains(key)) {
        score = switch (key) {
          'warmogs' || 'gargoyle' => 114,
          'sunfire' || 'bramble_vest' || 'dragons_claw' => 106,
          'redemption' || 'steadfast_heart' || 'protectors_vow' => 100,
          'crownguard' || 'evenshroud' || 'ionic_spark' => 98,
          _ => 90,
        };
      }
    }

    // 2. Dynamic stat-based score for special items (Radiant/Artifact/Shadow/Support/Seasonal)
    if (def.isSpecialTier || score == 0) {
      final s = def.stats;
      double statScore = 0;
      if (role == _UnitRole.tank) {
        statScore = s.hp * 0.08 +
            s.armor * 0.95 +
            s.mr * 0.95 +
            s.damageReduction * 260 +
            s.shield * 0.08;
      } else if (_isHybridAsRole(role)) {
        statScore = s.attackSpeed * 125 +
            s.damageAmp * 165 +
            s.ap * 0.95 +
            s.ad * 0.95 +
            s.critChance * 85 +
            s.lifesteal * 85 +
            s.manaPerSec * 8;
      } else if (_isApRole(role)) {
        statScore = s.ap * 1.45 +
            s.startMana * 0.8 +
            s.manaPerSec * 12 +
            s.critChance * 70 +
            s.attackSpeed * 55 +
            s.damageAmp * 160 +
            s.lifesteal * 85 +
            s.ad * 0.2;
      } else {
        statScore = s.ad * 1.45 +
            s.attackSpeed * 95 +
            s.critChance * 95 +
            s.damageAmp * 165 +
            s.lifesteal * 90 +
            s.hp * 0.03 +
            s.ap * 0.15;
      }
      if (def.isSpecialTier) {
        if (def.category == ItemCategory.radiant) statScore += 42;
        if (def.category == ItemCategory.artifact) statScore += 32;
        if (def.category == ItemCategory.shadow) statScore += 28;
        if (def.category == ItemCategory.support) {
          statScore += role == _UnitRole.tank || (!isMainCarry && !isMainTank)
              ? 40
              : 8;
        }
        score = max(score + (def.category == ItemCategory.radiant ? 32 : 20), statScore);
      } else {
        score = max(score, statScore);
      }
    }

    // 3. Strong 3-item stacking priority (finish Main Carry 3/3 & Main Tank 3/3 BEFORE scattering!)
    if (isMainCarry && _isCarryRole(role)) {
      score += 44;
      if (unit.itemIds.length == 1 || unit.itemIds.length == 2) {
        score += 10;
      }
    } else if (isMainTank && role == _UnitRole.tank) {
      score += 40;
      if (unit.itemIds.length == 1 || unit.itemIds.length == 2) {
        score += 8;
      }
    } else if (isSecondaryCarry && _isCarryRole(role)) {
      score += mainCarryFull ? 28 : 16;
    } else if (isSecondaryTank && role == _UnitRole.tank) {
      score += mainTankFull ? 24 : 12;
    } else {
      score -= 30;
    }
    score += champ.cost * 1.8 + unit.starLevel * 3.5;

    // 4. Anti-redundancy & item synergy on the same unit
    if (unitKeys.contains(key)) score -= 35;
    if (key == 'infinity_edge' && unitKeys.contains('jeweled_gauntlet')) {
      score -= 48;
    }
    if (key == 'jeweled_gauntlet' && unitKeys.contains('infinity_edge')) {
      score -= 48;
    }
    if (key == 'blue_buff' && unitKeys.contains('spear_shojin')) score -= 24;
    if (key == 'spear_shojin' && unitKeys.contains('blue_buff')) score -= 24;
    const uniqueDebuffKeys = {
      'sunfire',
      'morellonomicon',
      'red_buff',
      'evenshroud',
      'last_whisper',
      'ionic_spark',
      'statikk_shiv',
    };
    if (uniqueDebuffKeys.contains(key) && unitKeys.contains(key)) {
      score -= 45;
    }

    // Tank EHP balance: reward the stat the tank is missing most (HP / Armor / MR)
    if (role == _UnitRole.tank && unit.itemIds.isNotEmpty) {
      bool hasHp = false, hasAr = false, hasMr = false;
      for (final eq in unit.itemIds) {
        final ed = ItemsData.byId(eq);
        if (ed == null) continue;
        if (ed.stats.hp >= 220) hasHp = true;
        if (ed.stats.armor >= 22) hasAr = true;
        if (ed.stats.mr >= 22) hasMr = true;
      }
      if (!hasHp && def.stats.hp >= 220) score += 10;
      if (!hasAr && def.stats.armor >= 22) score += 10;
      if (!hasMr && def.stats.mr >= 22) score += 10;
    }

    // Carry trifecta balance: scaling + multiplier/crit + mana/AS/sustain
    if (_isCarryRole(role) && unit.itemIds.isNotEmpty) {
      bool hasManaOrAs = false, hasCritOrAmp = false, hasSustain = false;
      for (final eq in unit.itemIds) {
        final ek = _canonicalItemKey(eq);
        if (ek == 'blue_buff' ||
            ek == 'spear_shojin' ||
            ek == 'guinsoo' ||
            ek == 'nashors' ||
            ek == 'red_buff') {
          hasManaOrAs = true;
        }
        if (ek == 'infinity_edge' ||
            ek == 'jeweled_gauntlet' ||
            ek == 'rabadons' ||
            ek == 'deathblade' ||
            ek == 'giantslayer' ||
            ek == 'guardbreaker') {
          hasCritOrAmp = true;
        }
        if (ek == 'bloodthirster' ||
            ek == 'hand_of_justice' ||
            ek == 'hextech_gunblade' ||
            ek == 'edge_of_night') {
          hasSustain = true;
        }
      }
      if (!hasManaOrAs &&
          (key == 'blue_buff' ||
              key == 'spear_shojin' ||
              key == 'guinsoo' ||
              key == 'nashors')) {
        score += 12;
      }
      if (!hasCritOrAmp &&
          (key == 'infinity_edge' ||
              key == 'jeweled_gauntlet' ||
              key == 'rabadons' ||
              key == 'deathblade' ||
              key == 'giantslayer')) {
        score += 12;
      }
      if (!hasSustain &&
          (role == _UnitRole.meleeAd || role == _UnitRole.meleeAp) &&
          (key == 'bloodthirster' ||
              key == 'hand_of_justice' ||
              key == 'hextech_gunblade' ||
              key == 'edge_of_night')) {
        score += 16;
      }
    }

    // 5. Team utility (anti-heal, shred for AP, sunder for AD) enabled across ALL ranks!
    final hasAntiHeal = teamItemKeys.contains('sunfire') ||
        teamItemKeys.contains('morellonomicon') ||
        teamItemKeys.contains('red_buff');
    final hasShred = teamItemKeys.contains('ionic_spark') ||
        teamItemKeys.contains('statikk_shiv');
    final hasSunder = teamItemKeys.contains('evenshroud') ||
        teamItemKeys.contains('last_whisper');
    final utilWeight = _isHighTier(rankTier)
        ? 18.0
        : (_isGoldPlus(rankTier) ? 14.0 : 10.0);
    if (!hasAntiHeal &&
        (key == 'sunfire' || key == 'morellonomicon' || key == 'red_buff')) {
      score += utilWeight;
    }
    if (teamHasApCarry &&
        !hasShred &&
        (key == 'ionic_spark' || key == 'statikk_shiv')) {
      score += utilWeight + 2;
    }
    if (teamHasAdCarry &&
        !hasSunder &&
        (key == 'evenshroud' || key == 'last_whisper')) {
      score += utilWeight + 2;
    }
    // Duplicate unique team-wide debuffs lose value
    if (teamItemKeys.contains(key) && uniqueDebuffKeys.contains(key)) {
      score -= 18;
    }

    return score;
  }

  /// Full-board item consolidation & globally optimal 6-role BIS crafting across ALL ranks
  /// (Bronze -> Challenger). Consolidates scattered completed items onto Main Carry (3/3)
  /// and Main Tank (3/3) before filling Secondary Carry/Tank, solves multi-pair component
  /// crafting globally via bounded DFS, protects carry slots from Crowns/Emblems, and
  /// actively reforges stranded off-role items in bag.
  static void _rebalanceAndEquipItems(
    PlayerState bot,
    SetDefinition set,
    RankTier rankTier,
    Random rng, {
    MatchState? match,
    int stage = 3,
    Set<String> coreTraits = const {},
    BotStyle strategy = BotStyle.flex,
  }) {
    if (bot.boardUnits.isEmpty) return;

    bool hasThiefGloves(UnitInstance u) =>
        u.itemIds.any((id) => ItemsData.byId(id)?.passiveKey == 'thiefs_gloves');

    bool canAcceptItem(UnitInstance u, String itemId) {
      if (u.itemIds.length >= 3) return false;
      if (hasThiefGloves(u)) return false;
      if (ItemsData.byId(itemId)?.passiveKey == 'thiefs_gloves' &&
          u.itemIds.isNotEmpty) {
        return false;
      }
      return true;
    }

    final boardSyn = SynergyCalculator.calculate(bot.boardUnits, set);
    final activeTraits = boardSyn.traits
        .where((t) => t.isActive)
        .map((t) => t.trait.id)
        .toSet();

    // 1. Full-Board Consolidation across ALL ranks (unequipping is free for every player!):
    //    Gather ALL bench items, loose components, off-role items, and scattered completed
    //    items into itemBag so the global optimizer can stack 3/3 onto Carry & Tank cleanly.
    for (final u in List<UnitInstance>.from(bot.benchUnits)) {
      if (u.itemIds.isNotEmpty) {
        ShopManager.unequipAllItemsFromUnit(bot, u);
      }
    }
    for (final u in bot.boardUnits) {
      if (u.itemIds.isNotEmpty) {
        ShopManager.unequipAllItemsFromUnit(bot, u);
      }
    }

    final tanks = bot.boardUnits.where((u) {
      final c = set.getChampion(u.championId);
      return c != null && _classifyUnitRole(c) == _UnitRole.tank;
    }).toList()
      ..sort((a, b) => _tankPriorityScore(b, set, coreTraits: coreTraits)
          .compareTo(_tankPriorityScore(a, set, coreTraits: coreTraits)));
    final carries = bot.boardUnits.where((u) {
      final c = set.getChampion(u.championId);
      return c != null && _isCarryRole(_classifyUnitRole(c));
    }).toList()
      ..sort((a, b) => _carryPriorityScore(
            b,
            set,
            coreTraits: coreTraits,
            activeTraits: activeTraits,
            strategy: strategy,
          ).compareTo(_carryPriorityScore(
            a,
            set,
            coreTraits: coreTraits,
            activeTraits: activeTraits,
            strategy: strategy,
          )));

    final mainCarry =
        carries.isNotEmpty ? carries.first : _primaryCarry(bot, set);
    final mainTank = tanks.isNotEmpty
        ? tanks.first
        : _primaryTank(bot, set, coreTraits: coreTraits);
    final secondaryCarry = carries.length >= 2 ? carries[1] : null;
    final secondaryTank = tanks.length >= 2 ? tanks[1] : null;

    if (bot.itemBag.isEmpty) return;

    final teamHasApCarry = carries.any((u) {
      final c = set.getChampion(u.championId);
      return c != null && _isApRole(_classifyUnitRole(c));
    });
    final teamHasAdCarry = carries.any((u) {
      final c = set.getChampion(u.championId);
      return c != null &&
          (_isAdRole(_classifyUnitRole(c)) ||
              _isHybridAsRole(_classifyUnitRole(c)));
    });

    Set<String> currentTeamItemKeys() => {
          for (final u in bot.boardUnits)
            for (final id in u.itemIds) _canonicalItemKey(id),
        };

    double scoreForUnit(
      String itemId,
      UnitInstance u,
      ChampionDefinition c,
      Set<String> teamKeys,
    ) {
      return _scoreItemForUnit(
        itemId,
        u,
        c,
        rankTier: rankTier,
        teamItemKeys: teamKeys,
        isMainCarry: u == mainCarry,
        isSecondaryCarry: u == secondaryCarry,
        isMainTank: u == mainTank,
        isSecondaryTank: u == secondaryTank,
        mainCarryFull: mainCarry != null &&
            (mainCarry.itemIds.length >= 3 || hasThiefGloves(mainCarry)),
        mainTankFull: mainTank != null &&
            (mainTank.itemIds.length >= 3 || hasThiefGloves(mainTank)),
        teamHasApCarry: teamHasApCarry,
        teamHasAdCarry: teamHasAdCarry,
      );
    }

    UnitInstance? bestUnitForCompleted(String itemId, Set<String> teamKeys) {
      UnitInstance? best;
      double bestScore = -1e9;
      for (final u in bot.boardUnits) {
        if (!canAcceptItem(u, itemId)) continue;
        final c = set.getChampion(u.championId);
        if (c == null) continue;
        final sc = scoreForUnit(itemId, u, c, teamKeys);
        if (sc > bestScore) {
          bestScore = sc;
          best = u;
        }
      }
      return bestScore > -50 ? best : null;
    }

    UnitInstance? bestUnitForEmblem(
      String itemId, {
      required bool allowMainCarry,
    }) {
      final def = ItemsData.byId(itemId)!;
      final emTrait = set.emblemTraitFor(itemId);
      final eligible = bot.boardUnits.where((u) {
        if (!canAcceptItem(u, itemId)) return false;
        if (!allowMainCarry && (u == mainCarry || u == mainTank)) return false;
        if (emTrait == null) return true;
        return !SynergyCalculator.effectiveTraitsOf(u, set)
            .contains(emTrait.id);
      }).toList();
      if (eligible.isEmpty) return null;
      eligible.sort((a, b) {
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        double sa = _carryPriorityScore(a, set,
            coreTraits: coreTraits,
            activeTraits: activeTraits,
            strategy: strategy);
        double sb = _carryPriorityScore(b, set,
            coreTraits: coreTraits,
            activeTraits: activeTraits,
            strategy: strategy);
        // Strongly keep Emblems off Main Carry & Main Tank so they keep 3/3 BIS slots!
        if (a != mainCarry) sa += 45;
        if (b != mainCarry) sb += 45;
        if (a != mainTank) sa += 15;
        if (b != mainTank) sb += 15;
        // Prefer 2★+ durable holders so the emblem stays alive in combat.
        sa += a.starLevel * 12;
        sb += b.starLevel * 12;
        // Match emblem component stat to unit role!
        final comp = def.emblemComponent;
        if (ca != null && comp != null) {
          final ra = _classifyUnitRole(ca);
          if (comp == 'rod' || comp == 'tear') sa += _isApRole(ra) ? 28 : -16;
          if (comp == 'sword' || comp == 'bow' || comp == 'glove') {
            sa += (_isAdRole(ra) || _isHybridAsRole(ra)) ? 28 : -16;
          }
          if (comp == 'vest' || comp == 'cloak' || comp == 'belt') {
            sa += ra == _UnitRole.tank ? 28 : -8;
          }
        }
        if (cb != null && comp != null) {
          final rb = _classifyUnitRole(cb);
          if (comp == 'rod' || comp == 'tear') sb += _isApRole(rb) ? 28 : -16;
          if (comp == 'sword' || comp == 'bow' || comp == 'glove') {
            sb += (_isAdRole(rb) || _isHybridAsRole(rb)) ? 28 : -16;
          }
          if (comp == 'vest' || comp == 'cloak' || comp == 'belt') {
            sb += rb == _UnitRole.tank ? 28 : -8;
          }
        }
        return sb.compareTo(sa);
      });
      return eligible.first;
    }

    UnitInstance? bestUnitForCrown(String itemId) {
      final nonCore = bot.boardUnits
          .where((u) => canAcceptItem(u, itemId) && u != mainCarry && u != mainTank)
          .toList()
        ..sort((a, b) => _carryPriorityScore(a, set,
                coreTraits: coreTraits,
                activeTraits: activeTraits,
                strategy: strategy)
            .compareTo(_carryPriorityScore(b, set,
                coreTraits: coreTraits,
                activeTraits: activeTraits,
                strategy: strategy)));
      if (nonCore.isNotEmpty) return nonCore.first;
      // Leave Crown in bag if only Main Carry/Main Tank have slots — bag Crowns still give +1 slot!
      return null;
    }

    int specialPriority(ItemDefinition def) {
      if (def.category == ItemCategory.radiant) return 0;
      if (def.category == ItemCategory.artifact) return 1;
      if (def.category == ItemCategory.shadow) return 2;
      if (def.passiveKey == 'thiefs_gloves') return 4;
      if (def.category == ItemCategory.support) return 5;
      return 3; // Standard & seasonal completed combat items
    }

    void placeCompletedAndSpecials() {
      // A. Place completed combat/special items first (highest tier first).
      final combatCompleted = bot.itemBag.where((id) {
        final def = ItemsData.byId(id);
        return def != null &&
            !def.isConsumable &&
            !def.isComponent &&
            !def.isCrown &&
            !def.isEmblem;
      }).toList()
        ..sort((a, b) => specialPriority(ItemsData.byId(a)!)
            .compareTo(specialPriority(ItemsData.byId(b)!)));

      // Place Thief's Gloves AFTER regular combat items so it never blocks BIS on Main Carry/Tank.
      final regularItems = combatCompleted
          .where((id) => ItemsData.byId(id)?.passiveKey != 'thiefs_gloves')
          .toList();
      final tgItems = combatCompleted
          .where((id) => ItemsData.byId(id)?.passiveKey == 'thiefs_gloves')
          .toList();

      for (final itemId in regularItems) {
        final teamKeys = currentTeamItemKeys();
        final target = bestUnitForCompleted(itemId, teamKeys);
        if (target != null && canAcceptItem(target, itemId)) {
          ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true, set: set);
        }
      }
      for (final itemId in tgItems) {
        final teamKeys = currentTeamItemKeys();
        final target = bestUnitForCompleted(itemId, teamKeys);
        if (target != null && canAcceptItem(target, itemId)) {
          ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true, set: set);
        }
      }

      // B. Place Emblems onto non-carry / non-tank units immediately (keeps carry/tank 3/3 open).
      final emblems = bot.itemBag
          .where((id) => ItemsData.byId(id)?.isEmblem ?? false)
          .toList();
      for (final itemId in emblems) {
        final target = bestUnitForEmblem(itemId, allowMainCarry: false);
        if (target != null && canAcceptItem(target, itemId)) {
          ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true, set: set);
        }
      }
    }

    placeCompletedAndSpecials();

    // 2. Globally optimal multi-pair component solver (bounded DFS across ALL ranks!).
    final existingKeys = currentTeamItemKeys();
    final desperate = bot.hp <= 40 || stage >= 5;

    ({double score, String resId, UnitInstance target})? evalPair(
      String compA,
      String compB,
      Set<String> keysSnapshot,
    ) {
      final res = ItemsData.combineItems(compA, compB);
      if (res == null) return null;

      if (res.isCrown) {
        final t = bestUnitForCrown(res.id) ??
            bot.boardUnits.where((u) => canAcceptItem(u, res.id)).firstOrNull;
        if (t == null) {
          // Even in bag, crafting a Crown gives +1 team slot immediately!
          return (score: 240.0, resId: res.id, target: bot.boardUnits.first);
        }
        return (score: 240.0, resId: res.id, target: t);
      }

      if (res.isEmblem) {
        final emTrait = set.emblemTraitFor(res.id);
        final target = bestUnitForEmblem(res.id, allowMainCarry: true);
        if (target == null) return null;
        final curCount = emTrait == null
            ? 0
            : bot.boardUnits
                .where((u) => SynergyCalculator.effectiveTraitsOf(u, set)
                    .contains(emTrait.id))
                .length;
        final hitBp = emTrait?.tiers
            .where((bp) => bp.count == curCount + 1)
            .firstOrNull;
        double emblemScore = hitBp != null ? 152.0 : (curCount >= 2 ? 98.0 : 40.0);
        if (emTrait != null && coreTraits.contains(emTrait.id)) {
          emblemScore += 36.0;
        }
        if (hitBp != null &&
            (hitBp.tier == 'gold' || hitBp.tier == 'prismatic')) {
          emblemScore += 36.0;
        }
        return (score: emblemScore, resId: res.id, target: target);
      }

      double bestUnitScore = -1e9;
      UnitInstance? bestUnit;
      for (final u in bot.boardUnits) {
        if (!canAcceptItem(u, res.id)) continue;
        final c = set.getChampion(u.championId);
        if (c == null) continue;
        final sc = scoreForUnit(res.id, u, c, keysSnapshot);
        if (sc > bestUnitScore) {
          bestUnitScore = sc;
          bestUnit = u;
        }
      }
      if (bestUnit == null) return null;
      return (score: bestUnitScore, resId: res.id, target: bestUnit);
    }

    // If > 8 components, greedily craft top pair until <= 8 so DFS stays ultra fast.
    while (true) {
      final comps = <int>[];
      for (int i = 0; i < bot.itemBag.length; i++) {
        if (ItemsData.byId(bot.itemBag[i])?.isComponent ?? false) comps.add(i);
      }
      if (comps.length <= 8) break;
      double bestScore = -1e9;
      int bestI = -1;
      int bestJ = -1;
      String? bestResId;
      UnitInstance? bestTarget;
      for (int a = 0; a < comps.length; a++) {
        for (int b = a + 1; b < comps.length; b++) {
          final cand = evalPair(
            bot.itemBag[comps[a]],
            bot.itemBag[comps[b]],
            existingKeys,
          );
          if (cand != null && cand.score > bestScore && cand.score > 10.0) {
            bestScore = cand.score;
            bestI = comps[a];
            bestJ = comps[b];
            bestResId = cand.resId;
            bestTarget = cand.target;
          }
        }
      }
      if (bestResId == null || bestTarget == null) break;
      bot.itemBag.removeAt(max(bestI, bestJ));
      bot.itemBag.removeAt(min(bestI, bestJ));
      if (ItemsData.byId(bestResId)?.isCrown == true &&
          bestUnitForCrown(bestResId) == null) {
        bot.itemBag.add(bestResId);
      } else {
        ShopManager.equipItemOnUnit(bot, bestTarget, bestResId, fromBag: false, set: set);
      }
      existingKeys.add(_canonicalItemKey(bestResId));
    }

    // Exact bounded DFS over remaining components (<= 8 -> at most 4 pairs).
    final remComps = <int>[];
    for (int i = 0; i < bot.itemBag.length; i++) {
      if (ItemsData.byId(bot.itemBag[i])?.isComponent ?? false) remComps.add(i);
    }
    if (remComps.length >= 2) {
      final compIds = [for (final idx in remComps) bot.itemBag[idx]];
      final coreEmpty = stage >= 3 &&
          ((mainCarry != null && mainCarry.itemIds.isEmpty) ||
              (mainTank != null && mainTank.itemIds.isEmpty));
      final minPairThreshold = desperate
          ? 10.0
          : (compIds.length >= 5 ? 10.0 : (coreEmpty ? 32.0 : 42.0));

      double bestPlanScore = -1.0;
      List<({int a, int b, String resId, UnitInstance target})> bestPlan =
          const [];
      final currentPlan =
          <({int a, int b, String resId, UnitInstance target})>[];
      int nodesVisited = 0;
      const maxNodes = 600;

      void dfs(int usedMask, double accScore, Set<String> keysSnap) {
        if (accScore > bestPlanScore) {
          bestPlanScore = accScore;
          bestPlan = List.of(currentPlan);
        }
        if (nodesVisited >= maxNodes) return;
        nodesVisited++;

        int first = -1;
        for (int i = 0; i < compIds.length; i++) {
          if ((usedMask & (1 << i)) == 0) {
            first = i;
            break;
          }
        }
        if (first == -1) return;

        final nextBaseMask = usedMask | (1 << first);
        // Try pairing `first` with each unused `j > first`, simulating exact slot occupancy!
        final cands =
            <({int j, double score, String resId, UnitInstance target})>[];
        for (int j = first + 1; j < compIds.length; j++) {
          if ((usedMask & (1 << j)) != 0) continue;
          final res = evalPair(compIds[first], compIds[j], keysSnap);
          if (res != null && res.score > minPairThreshold) {
            cands.add((
              j: j,
              score: res.score,
              resId: res.resId,
              target: res.target,
            ));
          }
        }
        cands.sort((x, y) => y.score.compareTo(x.score));
        for (final cand in cands.take(4)) {
          final isCrownInBag = ItemsData.byId(cand.resId)?.isCrown == true &&
              bestUnitForCrown(cand.resId) == null;
          if (!isCrownInBag) {
            cand.target.itemIds.add(cand.resId);
          }
          final addedKey = keysSnap.add(_canonicalItemKey(cand.resId));
          currentPlan.add((
            a: first,
            b: cand.j,
            resId: cand.resId,
            target: cand.target,
          ));
          dfs(nextBaseMask | (1 << cand.j), accScore + cand.score, keysSnap);
          currentPlan.removeLast();
          if (addedKey) keysSnap.remove(_canonicalItemKey(cand.resId));
          if (!isCrownInBag) {
            cand.target.itemIds.removeLast();
          }
          if (nodesVisited >= maxNodes) return;
        }
        // Option: leave `first` uncrafted (prevents slamming bad pairs when healthy!).
        dfs(nextBaseMask, accScore, keysSnap);
      }

      dfs(0, 0.0, Set<String>.from(existingKeys));

      // Apply the winning global pairing plan.
      final usedBagIndices = <int>{};
      for (final step in bestPlan) {
        usedBagIndices.add(remComps[step.a]);
        usedBagIndices.add(remComps[step.b]);
        final def = ItemsData.byId(step.resId);
        if (def?.isCrown == true && bestUnitForCrown(step.resId) == null) {
          bot.itemBag.add(step.resId);
        } else {
          ShopManager.equipItemOnUnit(bot, step.target, step.resId,
              fromBag: false, set: set);
        }
      }
      final sortedRemove = usedBagIndices.toList()
        ..sort((a, b) => b.compareTo(a));
      for (final idx in sortedRemove) {
        bot.itemBag.removeAt(idx);
      }
    }

    // 3. Fallback pass for any leftover Emblems if Main Carry/Main Tank still have free slots.
    final remEmblems = bot.itemBag
        .where((id) => ItemsData.byId(id)?.isEmblem ?? false)
        .toList();
    for (final itemId in remEmblems) {
      final target = bestUnitForEmblem(itemId, allowMainCarry: true);
      if (target != null && canAcceptItem(target, itemId)) {
        ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true, set: set);
      }
    }

    // 4. Active Reforger logic: reforge stranded completed items or useless Emblems left in bag!
    if (bot.reforgerCount > 0) {
      for (int i = 0; i < bot.itemBag.length; i++) {
        final id = bot.itemBag[i];
        final def = ItemsData.byId(id);
        if (def == null ||
            def.isConsumable ||
            def.isComponent ||
            def.isCrown) {
          continue;
        }
        bool isUselessEmblem = false;
        if (def.isEmblem) {
          final tr = set.emblemTraitFor(id);
          if (tr != null &&
              !coreTraits.contains(tr.id) &&
              !activeTraits.contains(tr.id)) {
            isUselessEmblem = true;
          }
        }
        // Any non-emblem completed item still stranded in bag couldn't fit any role!
        if (!def.isEmblem || isUselessEmblem) {
          if (ShopManager.reforgeBagItem(bot, i, rng)) {
            placeCompletedAndSpecials();
            final postEmblems = bot.itemBag
                .where((eid) => ItemsData.byId(eid)?.isEmblem ?? false)
                .toList();
            for (final eid in postEmblems) {
              final target = bestUnitForEmblem(eid, allowMainCarry: true);
              if (target != null && canAcceptItem(target, eid)) {
                ShopManager.equipItemOnUnit(bot, target, eid, fromBag: true, set: set);
              }
            }
          }
          break;
        }
      }
    }

    // 4b. Use Masterwork Upgrade, Lesser Duplicator, and Tome of Traits smartly.
    while (bot.itemBag.contains('masterwork_upgrade')) {
      final carry = _primaryCarry(bot, set);
      final candidates = List<UnitInstance>.from(bot.boardUnits)
        ..sort((a, b) {
          if (carry != null) {
            if (a.id == carry.id) return -1;
            if (b.id == carry.id) return 1;
          }
          return _carryPriorityScore(
            b,
            set,
            coreTraits: coreTraits,
            activeTraits: activeTraits,
            strategy: strategy,
          ).compareTo(
            _carryPriorityScore(
              a,
              set,
              coreTraits: coreTraits,
              activeTraits: activeTraits,
              strategy: strategy,
            ),
          );
        });
      UnitInstance? target;
      for (final u in candidates) {
        if (u.itemIds.any((id) => ItemsData.radiantUpgradeFor(id) != null)) {
          target = u;
          break;
        }
      }
      if (target == null) break;
      if (ShopManager.useMasterworkUpgrade(bot, target) == null) break;
    }

    if (match != null) {
      while (bot.itemBag.contains('lesser_duplicator')) {
        final eligible = bot.boardUnits.where((u) {
          final c = set.getChampion(u.championId);
          return c != null && c.cost <= 3 && u.starLevel < 3;
        }).toList();
        if (eligible.isEmpty) break;
        eligible.sort((a, b) {
          int score(UnitInstance u) {
            final c = set.getChampion(u.championId);
            final copies2 = ShopManager.countCopies(bot, u.championId, 2);
            final copies1 = ShopManager.countCopies(bot, u.championId, 1);
            int s = (c?.cost ?? 1) * 10;
            if (copies2 >= 2) s += 100;
            if (copies1 >= 2) s += 80;
            if (u.starLevel == 2) s += 40;
            return s;
          }
          return score(b).compareTo(score(a));
        });
        bool used = false;
        for (final target in eligible) {
          final canMerge =
              ShopManager.countCopies(bot, target.championId, 1) >= 2;
          if (!canMerge && bot.benchUnits.length >= 7) continue;
          if (ShopManager.useLesserDuplicator(match, bot, target, set)) {
            used = true;
            break;
          }
        }
        if (!used) break;
      }
    }

    while (bot.itemBag.contains('tome_of_traits')) {
      final tomeIdx = bot.itemBag.indexOf('tome_of_traits');
      if (tomeIdx == -1) break;
      final multiTraits = set.traits
          .where((t) => t.tiers.any((tier) => tier.count >= 2))
          .toList();
      if (multiTraits.isEmpty) break;
      final activeMulti = multiTraits
          .where((t) =>
              activeTraits.contains(t.id) || coreTraits.contains(t.id))
          .toList();
      final pool = activeMulti.isNotEmpty ? activeMulti : multiTraits;
      final pick = pool[rng.nextInt(pool.length)];
      final craftedMap = <String, String>{};
      for (final em in ItemsData.emblems) {
        final t = set.emblemTraitFor(em.id);
        if (t != null) craftedMap[t.id] = em.id;
      }
      final emblemId = craftedMap[pick.id] ?? 'emblem_trait_${pick.id}';
      bot.itemBag.removeAt(tomeIdx);
      bot.itemBag.add(emblemId);
      final target = bestUnitForEmblem(emblemId, allowMainCarry: true);
      if (target != null && canAcceptItem(target, emblemId)) {
        ShopManager.equipItemOnUnit(bot, target, emblemId, fromBag: true, set: set);
      }
    }

    // 5. Place Tactician's Crown / Cape / Shield onto lowest-priority non-core unit (or leave in bag!).
    final crowns = bot.itemBag
        .where((id) => ItemsData.byId(id)?.isCrown ?? false)
        .toList();
    for (final itemId in crowns) {
      final target = bestUnitForCrown(itemId);
      if (target != null && canAcceptItem(target, itemId)) {
        ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true, set: set);
      }
    }

    // 6. Equip leftover single components ONLY to matching-role units!
    //    (Hold incompatible components in bag; on Stage 1-2 healthy, also keep loose components safe.)
    if (stage >= 3 || bot.hp <= 60) {
      final bagCopy = List<String>.from(bot.itemBag);
      for (final itemId in bagCopy) {
        if (ItemsData.isConsumable(itemId)) continue;
        final item = ItemsData.byId(itemId);
        if (item == null || !item.isComponent) continue;
        if (itemId == 'spatula' || itemId == 'frying_pan') continue;

        UnitInstance? target;
        if (_tankComponents.contains(itemId)) {
          target = tanks.where((u) => canAcceptItem(u, itemId)).firstOrNull;
        } else if (_apComponents.contains(itemId)) {
          target = carries.where((u) {
            if (!canAcceptItem(u, itemId)) return false;
            final c = set.getChampion(u.championId);
            return c != null &&
                (_isApRole(_classifyUnitRole(c)) ||
                    (itemId == 'tear' && _isHybridAsRole(_classifyUnitRole(c))));
          }).firstOrNull;
        } else if (_adComponents.contains(itemId)) {
          target = carries.where((u) {
            if (!canAcceptItem(u, itemId)) return false;
            final c = set.getChampion(u.championId);
            if (c == null) return false;
            final r = _classifyUnitRole(c);
            return _isAdRole(r) || _isHybridAsRole(r);
          }).firstOrNull;
          // Glove is also decent on AP carries that don't have IE!
          if (target == null && itemId == 'glove') {
            target = carries.where((u) {
              if (!canAcceptItem(u, itemId)) return false;
              return !u.itemIds
                  .any((e) => _canonicalItemKey(e) == 'infinity_edge');
            }).firstOrNull;
          }
        }
        if (target != null) {
          ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true, set: set);
        }
      }
    }
  }

  /// Scores a Carousel slot for [bot] so bots pick components completing BIS items,
  /// Spatula/Frying Pan/Crown, or champions merging their targets / matching active traits.
  static double scoreCarouselSlot(
    PlayerState bot,
    SetDefinition set,
    String championId,
    String itemId,
  ) {
    final champ = set.getChampion(championId);
    final champCost = champ?.cost ?? 1;
    double score = champCost * 2.5;

    final itemDef = ItemsData.byId(itemId);
    final carry = _primaryCarry(bot, set);
    final carryChamp =
        carry != null ? set.getChampion(carry.championId) : null;
    final tank = _primaryTank(bot, set);

    if (itemDef != null) {
      if (itemDef.isCrown) {
        score += 36.0;
      } else if (itemId == 'spatula' || itemId == 'frying_pan') {
        score += bot.itemBag.contains('spatula') || bot.itemBag.contains('frying_pan')
            ? 30.0
            : 18.0;
      } else if (!itemDef.isComponent) {
        // Completed item on late Carousel: score against actual board roles!
        double bestFit = 6.0;
        final carryRole =
            carryChamp != null ? _classifyUnitRole(carryChamp) : null;
        for (final u in bot.boardUnits) {
          final c = set.getChampion(u.championId);
          if (c == null) continue;
          final fit = _scoreItemForUnit(
            itemId,
            u,
            c,
            rankTier: RankTier.diamond,
            teamItemKeys: const {},
            isMainCarry: u == carry,
            isSecondaryCarry: false,
            isMainTank: u == tank,
            teamHasApCarry: carryRole != null && _isApRole(carryRole),
            teamHasAdCarry: carryRole != null &&
                (_isAdRole(carryRole) || _isHybridAsRole(carryRole)),
          );
          if (fit > bestFit) bestFit = fit;
        }
        score += bestFit > 0 ? (bestFit * 0.24) : -6.0;
      } else {
        // Component: strong bonus if it matches carry direction or completes BIS with bag!
        final dir = _itemDirection(bot);
        final carryRole =
            carryChamp != null ? _classifyUnitRole(carryChamp) : null;
        final wantsAp = carryRole != null
            ? _isApRole(carryRole)
            : dir.apLean > dir.adLean;
        final wantsHybrid = carryRole != null && _isHybridAsRole(carryRole);
        if (wantsHybrid &&
            (itemId == 'bow' ||
                itemId == 'rod' ||
                itemId == 'glove' ||
                itemId == 'sword')) {
          score += 10.0;
        } else if (wantsAp && _apComponents.contains(itemId)) {
          score += 9.5;
        } else if (!wantsAp && _adComponents.contains(itemId)) {
          score += 9.5;
        }
        if (_tankComponents.contains(itemId)) score += 5.0;

        for (final existing in bot.itemBag) {
          final res = ItemsData.combineItems(existing, itemId);
          if (res == null) continue;
          if (res.isCrown) {
            score += 24.0;
            break;
          }
          if (carry != null &&
              carryChamp != null &&
              carry.itemIds.length < 3 &&
              !_isOffRoleItem(res.id, _classifyUnitRole(carryChamp))) {
            score += 12.0;
            break;
          }
          if (tank != null &&
              tank.itemIds.length < 3 &&
              _tankBis.contains(res.id)) {
            score += 9.0;
            break;
          }
        }
      }
    }

    // Champion synergy / merge bonus (only count truly active traits!)
    final raw = _totalRawCopies(bot, championId);
    if (raw == 2 || raw == 5 || raw == 8) {
      score += 14.0; // Immediate 2★ / 3★ merge!
    } else if (raw >= 3 && raw < 9) {
      score += 6.0;
    }
    if (champ != null && bot.boardUnits.isNotEmpty) {
      final syn = SynergyCalculator.calculate(bot.boardUnits, set);
      final activeTraits = syn.traits
          .where((t) => t.isActive)
          .map((t) => t.trait.id)
          .toSet();
      final hitsBreakpoint = syn.traits.any((t) =>
          !t.isActive &&
          t.trait.tiers.isNotEmpty &&
          t.trait.tiers.first.count - t.count == 1 &&
          champ.traits.contains(t.trait.id));
      if (champ.traits.any(activeTraits.contains)) score += 6.0;
      if (hitsBreakpoint) score += 8.0;
    }
    return score;
  }

  /// Picks the highest-value role-appropriate Armory item for a bot by evaluating
  /// every option against every eligible unit on the bot's board.
  static String pickBestArmoryItem(
    PlayerState bot,
    SetDefinition set,
    List<String> options,
    Random rng,
  ) {
    if (options.isEmpty) return 'warmogs';
    final carries = bot.boardUnits.where((u) {
      final c = set.getChampion(u.championId);
      return c != null && _isCarryRole(_classifyUnitRole(c));
    }).toList()
      ..sort((a, b) =>
          _carryPriorityScore(b, set).compareTo(_carryPriorityScore(a, set)));
    final mainCarry =
        carries.isNotEmpty ? carries.first : _primaryCarry(bot, set);
    final secondaryCarry = carries.length >= 2 ? carries[1] : null;
    final mainTank = _primaryTank(bot, set);
    final teamKeys = {
      for (final u in bot.boardUnits)
        for (final id in u.itemIds) _canonicalItemKey(id),
    };
    final teamHasApCarry = carries.any((u) {
      final c = set.getChampion(u.championId);
      return c != null && _isApRole(_classifyUnitRole(c));
    });
    final teamHasAdCarry = carries.any((u) {
      final c = set.getChampion(u.championId);
      return c != null && _isAdRole(_classifyUnitRole(c));
    });

    String best = options.first;
    double bestScore = -1e9;
    for (final id in options) {
      final def = ItemsData.byId(id);
      if (def == null) continue;
      if (def.isCrown) return id;
      double itemBest = -1e9;
      for (final u in bot.boardUnits) {
        final c = set.getChampion(u.championId);
        if (c == null) continue;
        final sc = _scoreItemForUnit(
          id,
          u,
          c,
          rankTier: RankTier.challenger,
          teamItemKeys: teamKeys,
          isMainCarry: u == mainCarry,
          isSecondaryCarry: u == secondaryCarry,
          isMainTank: u == mainTank,
          teamHasApCarry: teamHasApCarry,
          teamHasAdCarry: teamHasAdCarry,
        );
        if (sc > itemBest) itemBest = sc;
      }
      if (itemBest <= -1e8) {
        final s = def.stats;
        itemBest = s.ad * 1.1 + s.ap * 1.1 + s.hp * 0.08 + s.armor * 0.7 + s.mr * 0.7;
      }
      if (itemBest > bestScore) {
        bestScore = itemBest;
        best = id;
      }
    }
    return best;
  }

  static AugmentDefinition pickBotAugment(
    AugmentTier tier,
    RankTier rankTier,
    Random rng, {
    int seasonNumber = 6,
    PlayerState? bot,
    SetDefinition? set,
    int stage = 2,
  }) {
    final profile = RankBotProfile.forTier(rankTier);
    final rawPool = AugmentsData.forSeasonTier(seasonNumber, tier);
    final owned = bot?.augmentIds.toSet() ?? const <String>{};
    final filtered = rawPool.where((a) => !owned.contains(a.id)).toList();
    final pool = filtered.isNotEmpty ? filtered : rawPool;
    if (pool.isNotEmpty) {
      final activeTraitIds = (bot != null && set != null)
          ? SynergyCalculator.calculate(bot.boardUnits, set)
              .traits
              .where((t) => t.count > 0)
              .map((t) => t.trait.id)
              .toSet()
          : <String>{};
      final activeBuiltTraitIds = (bot != null && set != null)
          ? SynergyCalculator.calculate(bot.boardUnits, set)
              .traits
              .where((t) => t.isActive)
              .map((t) => t.trait.id)
              .toSet()
          : <String>{};
      final carry = (bot != null && set != null) ? _primaryCarry(bot, set) : null;
      final carryChamp =
          (carry != null && set != null) ? set.getChampion(carry.championId) : null;
      final carryRole =
          carryChamp != null ? _classifyUnitRole(carryChamp) : _UnitRole.rangedAd;
      final carryIsAp = _isApRole(carryRole);
      final style = bot?.botStyle ?? BotStyle.flex;
      final totalItems = bot == null
          ? 0
          : bot.itemBag.length +
              bot.units.fold<int>(0, (s, u) => s + u.itemIds.length);
      final itemStarved = totalItems < stage * 2;
      final hasChaseProgress = bot != null &&
          bot.units.any((u) => _totalRawCopies(bot, u.championId) >= 4 && _totalRawCopies(bot, u.championId) < 9);
      final lowHp = bot != null && bot.hp <= 45;

      int scoreAug(AugmentDefinition x) {
        int s = switch (x.effectType) {
          AugmentEffectType.extraMaxUnits => 106,
          AugmentEffectType.bonusRadiant => 98,
          AugmentEffectType.prismaticQuest => stage <= 3 ? 94 : 68,
          AugmentEffectType.bonusArtifact => 88,
          AugmentEffectType.bonusComponents => itemStarved ? 94 : 80,
          AugmentEffectType.bonusShadow => 84,
          AugmentEffectType.bonusSupport => 80,
          AugmentEffectType.bonusFryingPan => 86,
          AugmentEffectType.bonusDuplicator => hasChaseProgress ? 104 : 82,
          AugmentEffectType.bonusPowerSnax => 78,
          AugmentEffectType.bonusSeasonalItem => 82,
          AugmentEffectType.heroBuff => (x.heroChampionId != null &&
                  (bot?.units.any((u) => u.championId == x.heroChampionId) ?? false))
              ? 112
              : 58,
          AugmentEffectType.hackedDual => 88,
          AugmentEffectType.combatStats => stage >= 3 || lowHp ? 92 : 76,
          AugmentEffectType.bonusEmblem => 76,
          AugmentEffectType.freeRerollsPerRound =>
            lowHp ? 58 : (stage <= 2 ? 88 : 66),
          AugmentEffectType.bonusInterestCap =>
            lowHp ? 32 : (stage <= 2 ? 86 : 48),
          AugmentEffectType.goldNow => stage <= 2 ? 80 : 56,
          AugmentEffectType.xpNow => lowHp ? 48 : (stage <= 3 ? 76 : 62),
          AugmentEffectType.hpRegenPlayer => lowHp ? 88 : 40,
        };
        // TFT Strategy affinity bonus!
        switch (style) {
          case BotStyle.econ || BotStyle.lossStreak:
            if (!lowHp &&
                (x.effectType == AugmentEffectType.bonusInterestCap ||
                    x.effectType == AugmentEffectType.goldNow ||
                    x.effectType == AugmentEffectType.xpNow)) {
              s += 24;
            }
          case BotStyle.reroll || BotStyle.hyperRoll:
            if (x.effectType == AugmentEffectType.freeRerollsPerRound ||
                x.effectType == AugmentEffectType.bonusDuplicator) {
              s += 26;
            }
          case BotStyle.vertical:
            if (x.effectType == AugmentEffectType.bonusEmblem ||
                x.effectType == AugmentEffectType.bonusFryingPan ||
                x.effectType == AugmentEffectType.extraMaxUnits) {
              s += 26;
            }
          case BotStyle.aggro:
            if (x.effectType == AugmentEffectType.combatStats ||
                x.effectType == AugmentEffectType.heroBuff ||
                x.effectType == AugmentEffectType.bonusComponents) {
              s += 20;
            }
          case BotStyle.flex:
            if (x.effectType == AugmentEffectType.bonusComponents ||
                x.effectType == AugmentEffectType.combatStats ||
                x.effectType == AugmentEffectType.extraMaxUnits ||
                x.effectType == AugmentEffectType.bonusRadiant) {
              s += 14;
            }
        }
        // Huge synergy bonus when augment directly boosts an active/played trait!
        if (x.traitId != null) {
          if (activeBuiltTraitIds.contains(x.traitId)) {
            s += style == BotStyle.vertical ? 50 : 38;
          } else if (activeTraitIds.contains(x.traitId)) {
            s += style == BotStyle.vertical ? 36 : 26;
          } else {
            s -= 14;
          }
        }
        // Quantitative combat stat matching against carry damage profile!
        final cb = x.combatBonus;
        if (carry != null) {
          if (carryIsAp) {
            s += (cb.ap * 0.8 + cb.manaPerSec * 4 + cb.startMana * 0.4).round();
            if (cb.ad > 0 && cb.ap == 0) s -= 8;
          } else {
            s += (cb.ad * 0.8 + cb.attackSpeed * 50 + cb.critChance * 40).round();
            if (cb.ap > 0 && cb.ad == 0) s -= 8;
          }
          s += (cb.hp * 0.03 + cb.armor * 0.3 + cb.mr * 0.3 + cb.damageAmp * 50).round();
          // Fallback keyword check for augments storing flavor inside description
          final desc = x.description.toLowerCase();
          if (carryIsAp &&
              (desc.contains('smpt') || desc.contains('phép') || desc.contains('mana'))) {
            s += 10;
          } else if (!carryIsAp &&
              (desc.contains('smck') || desc.contains('công kích') || desc.contains('tốc đánh'))) {
            s += 10;
          }
        }
        return s;
      }

      final scored = List<AugmentDefinition>.from(pool)
        ..sort((a, b) => scoreAug(b).compareTo(scoreAug(a)));
      final topCount =
          min(profile.augmentTopChoices, scored.length).clamp(1, scored.length);
      return scored[rng.nextInt(topCount)];
    }
    return rawPool[rng.nextInt(rawPool.length)];
  }

  static UnitEnhancementDef _pickBestEnhancement(
    UnitInstance unit,
    SetDefinition set,
    List<UnitEnhancementDef> pool,
  ) {
    final champ = set.getChampion(unit.championId);
    final role = champ != null ? _classifyUnitRole(champ) : _UnitRole.tank;
    final wantRole = role == _UnitRole.tank
        ? 'tank'
        : (_isApRole(role) ? 'carry_ap' : 'carry_ad');
    final matched = pool.where((e) => e.role == wantRole).toList();
    return matched.isNotEmpty ? matched.first : pool.first;
  }

  static void pickBotAnomaly(PlayerState bot, SetDefinition set, Random rng) {
    final target = _primaryCarry(bot, set) ?? _primaryTank(bot, set);
    if (target == null || target.anomalyId != null) return;
    final anom = _pickBestEnhancement(target, set, AnomaliesPowerUpsData.anomalies);
    target.anomalyId = anom.id;
  }

  static void pickBotGodOffering(PlayerState bot, List<String> pairedGodIds, Random rng) {
    if (pairedGodIds.isEmpty) return;
    final pick = pairedGodIds[rng.nextInt(pairedGodIds.length)];
    bot.godVotes[pick] = (bot.godVotes[pick] ?? 0) + 1;
  }
}
