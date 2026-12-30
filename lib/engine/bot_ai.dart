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

enum _UnitRole { rangedAd, meleeAd, meleeAp, apCarry, tank }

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
    'shim_dravens_axe',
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
    'shim_moguls_mail',
    'shim_determined_investor',
    'art_talisman_ascension',
    'exo_chassis',
    'exo_cybercoil',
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

  static bool _isCarryRole(_UnitRole r) => r != _UnitRole.tank;

  static _UnitRole _classifyUnitRole(ChampionDefinition c) {
    final traits = c.traits.toSet();
    final isTankTrait = traits.any(_tankTraits.contains);
    final isMeleeCarryTrait = traits.any(_carryMeleeTraits.contains);
    final isCasterTrait = traits.any(_casterTraits.contains);
    final isRangedAdTrait = traits.any(_rangedAdTraits.contains);

    if (c.range > 1) {
      if (isCasterTrait && !isRangedAdTrait) return _UnitRole.apCarry;
      if (c.ability.isMagic) return _UnitRole.apCarry;
      return _UnitRole.rangedAd;
    }
    if (isMeleeCarryTrait && !isTankTrait) {
      return (c.ability.isMagic || isCasterTrait)
          ? _UnitRole.meleeAp
          : _UnitRole.meleeAd;
    }
    if (isTankTrait && !isMeleeCarryTrait) {
      // Pure frontline tank even if ability deals magic damage (e.g., Garen, Braum, Sejuani).
      return _UnitRole.tank;
    }
    if (isCasterTrait) return _UnitRole.meleeAp;
    if (c.armor >= 42 || c.hp >= 780) return _UnitRole.tank;
    if (c.ability.isMagic) {
      return (c.ad >= 60 && c.armor < 38) ? _UnitRole.meleeAp : _UnitRole.tank;
    }
    return _UnitRole.meleeAd;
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
              ? profile.interestTarget
              : max(10, profile.interestTarget - 10))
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
                    ? max(10, profile.interestTarget - 20)
                    : max(20, profile.interestTarget - 10)));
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
          goldReserve = profile.interestTarget;
          maxRolls = match.stage <= 2 ? 1 : 2;
        } else {
          goldReserve = profile.interestTarget;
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
          goldReserve = 0;
          maxRolls = profile.maxRollsBase + 8;
          isRollDownRound = true;
        } else if (shouldSlowRoll) {
          goldReserve = profile.interestTarget;
          maxRolls = profile.maxRollsBase + 8;
        } else {
          goldReserve = match.stage >= 6 ? 0 : profile.interestTarget;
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
          goldReserve = bot.hp <= panicHp ? 0 : min(30, profile.interestTarget);
          maxRolls = 1;
        } else if (isHyperWindow) {
          goldReserve = 10;
          maxRolls = profile.maxRollsBase + 9;
        } else if (bot.hp <= panicHp) {
          goldReserve = 0;
          maxRolls = profile.maxRollsBase + 6;
        } else {
          goldReserve = match.stage >= 6 ? 0 : profile.interestTarget;
          maxRolls = (primaryChaseCost <= 2 && maxChaseCopies >= 5 && match.stage <= 4)
              ? profile.maxRollsBase + 6
              : profile.maxRollsBase;
        }
      case BotStyle.lossStreak:
        // Open-Fort / Loss-Streak Comeback: protect 50g through Stage 2 & 3-1 while healthy,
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
          goldReserve = profile.interestTarget;
          maxRolls = 0;
        } else if (isStabilizeWindow) {
          goldReserve = 10;
          maxRolls = profile.maxRollsBase + 6;
        } else {
          goldReserve = match.stage >= 6 ? 0 : profile.interestTarget;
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
              : (match.stage >= 3 ? profile.interestTarget : 20);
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
          goldReserve = profile.interestTarget;
          maxRolls = profile.maxRollsBase + 6;
        } else {
          goldReserve = match.stage >= 6
              ? 0
              : (match.stage >= 3 ? profile.interestTarget : 20);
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

    // Pause at optimal shop-odds level on Platinum+ when actively chasing a feasible 3-cost+ 3★!
    if (!missedRerollPivot &&
        profile.chasesHighCostThreeStars &&
        highCostTargets.isNotEmpty &&
        maxChaseCopies >= 4) {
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
      goldReserve = min(goldReserve, bot.hp <= panicHp ? 0 : 10);
      maxRolls = max(maxRolls, rankTier == RankTier.challenger ? 20 : 15);
    }

    if (rankTier == RankTier.gold) {
      goldReserve = min(goldReserve, bot.hp <= panicHp ? 0 : profile.interestTarget);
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

    // 1. Halved economy bonus & preserved +1 team slot (Master Stage 5+, GM/Challenger Stage 4+).
    //    ZERO bonus items/special items and ZERO difficulty free rerolls!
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
    final coreTraits = _isCasualTier(rankTier)
        ? _pickCoreTraits(
            match,
            bot,
            set,
            strategy: strategy,
            profile: profile,
          ).take(1).toSet()
        : _pickCoreTraits(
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

    // Clean obsolete bench units before spending so bots don't bench-lock (NEVER prune 3★ targets!).
    if (!_isCasualTier(rankTier)) {
      _pruneObsoleteUnits(
        match,
        bot,
        set,
        coreTraits,
        threeStarTargets,
        strategy: strategy,
        aggressive: isRollDownRound || bot.hp <= panicHp || shouldAllInChase,
      );
      _trimBenchForInterest(
        match,
        bot,
        set,
        coreTraits,
        threeStarTargets,
        interestTarget: profile.interestTarget,
        strategy: strategy,
        isDiamondPlus: profile.scoutsContested,
      );
    }

    // Level up smoothly along strategy tempo curve (hyper-roll & slow-roll pause appropriately).
    while (bot.level < targetLevel &&
        bot.gold >= goldReserve + 4 &&
        bot.hp > 0) {
      bot.gold -= 4;
      ShopManager.addXp(bot, 4);
    }

    // 4. Roll & buy units — 100% FAIR ShopManager.rollShop identical to player odds!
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
      bot.shop = ShopManager.rollShop(
        bot,
        set,
        match.poolCounts,
        rng,
        hackTwoStarEnabled: match.activeHackIds.contains('hack_2star_shop'),
        hackLuckyShop: match.activeHackIds.contains('hack_lucky_shop') &&
            rng.nextDouble() < 0.28,
        currentStage: match.stage,
      );
      rollsLeft--;
      if (bot.benchUnits.length >= PlayerState.maxBenchSize - 1) {
        _pruneObsoleteUnits(
          match,
          bot,
          set,
          coreTraits,
          threeStarTargets,
          strategy: strategy,
          aggressive: !_isCasualTier(rankTier),
        );
      }
    }

    // 4b. Smart post-roll XP purchase to hit level spikes when excess gold remains.
    if (bot.level < PlayerState.maxLevel && bot.hp > 0) {
      final xpToNext = ShopManager.xpNeededFor(bot.level) - bot.xp;
      final skipHyperXp = strategy == BotStyle.hyperRoll && match.stage <= 2;
      if (!skipHyperXp &&
          xpToNext > 0 &&
          xpToNext <= 4 &&
          bot.gold >= 4 &&
          (!_isCasualTier(rankTier) || bot.gold >= 14)) {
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
    );

    // 6. Trim bench if nearly full (protecting 3★ targets!).
    if (bot.benchUnits.length >= PlayerState.maxBenchSize - 1) {
      _trimWeakestBench(match, bot, set, coreTraits, threeStarTargets);
    }

    // 7. Rebalance & globally optimal BIS crafting (scales cleanly from Bronze -> Challenger!).
    _rebalanceAndEquipItems(
      bot,
      set,
      rankTier,
      rng,
      stage: match.stage,
    );

    // 8. Use Duplicators smartly (pair / 3-star / high-cost carry).
    if (profile.usesConsumablesSmartly &&
        bot.duplicatorCount > 0 &&
        bot.boardUnits.isNotEmpty) {
      _useBotDuplicator(match, bot, set, rankTier);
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

    final scores = <String, double>{};
    final seenChamps = <String>{};
    for (final u in bot.units) {
      final champ = set.getChampion(u.championId);
      if (champ == null) continue;
      final isFirstCopy = seenChamps.add(champ.id);
      final role = _classifyUnitRole(champ);
      double weight = (u.isChosen ? 5.0 : (isFirstCopy ? 1.15 : 0.45)) +
          (u.starLevel - 1) * 1.45 +
          (champ.cost >= 4 ? 2.0 : (champ.cost == 3 ? 0.75 : 0.0)) +
          u.itemIds.length * 0.9;
      // Align core traits with AD/AP item direction across smart strategies!
      if (match.stage >= 2) {
        if (dir.apLean > dir.adLean + 1 && _isApRole(role)) weight += 1.25;
        if (dir.adLean > dir.apLean + 1 && _isAdRole(role)) weight += 1.25;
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

    final ranked = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    if (ranked.length <= 2) {
      return ranked.map((e) => e.key).toSet();
    }
    final first = ranked.first.key;
    final second = ranked[1].key;
    // Prefer a balanced pairing (don't lock into two pure backline traits with 0 frontline!)
    if (!_tankTraits.contains(first) && !_tankTraits.contains(second)) {
      final tankPick = ranked
          .skip(2)
          .take(3)
          .where((e) => _tankTraits.contains(e.key) && e.value >= ranked[1].value * 0.72)
          .firstOrNull;
      if (tankPick != null && strategy != BotStyle.vertical) {
        return {first, tankPick.key};
      }
    }
    return {first, second};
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

  /// Picks disciplined 3★ chase targets: focuses on 1 primary carry (plus optionally
  /// 1 secondary tank/carry on reroll comps or when already at 5+ copies), NEVER
  /// blindly chasing random off-role/low-value units! Checks pool feasibility,
  /// shop-odds level relevance, item direction, held items, and contested copies.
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

      // Contested check on Platinum+/Diamond+
      final contested = profile.scoutsContested
          ? _countContestedCopies(match, bot, entry.key)
          : 0;
      if (profile.scoutsContested && contested >= 4 && raw < 6) {
        continue; // Pivot away from heavily contested carry!
      }

      // Stage / level shop-odds sanity check: don't chase dead 1-cost at Lv8+ Stage 5!
      if (champ.cost == 1 && bot.level >= 7 && stage >= 4 && raw < 6) continue;
      if (champ.cost == 2 && bot.level >= 8 && stage >= 5 && raw < 6) continue;

      final ownedCopies = bot.units.where((u) => u.championId == entry.key);
      final onBoard = ownedCopies.any((u) => u.isOnBoard);
      final heldItems = ownedCopies.fold<int>(0, (s, u) => s + u.itemIds.length);
      final inCore = champ.traits.any(coreTraits.contains);
      if (!onBoard && !inCore && raw < 4) continue;

      // Minimum copy threshold: higher discipline for non-reroll comps so bots don't hoard everything!
      final minRaw = isReroll
          ? (champ.cost <= 3 ? (stage <= 3 ? 2 : 4) : 4)
          : (isHigh
              ? (champ.cost >= 4
                  ? (stage >= 4 ? 2 : 3)
                  : (champ.cost == 3
                      ? (heldItems > 0 ? 3 : 4)
                      : 5))
              : (stage >= 4 && champ.cost >= 3 ? 3 : 5));
      if (raw < minRaw) continue;

      double score = raw * 18.0 + champ.cost * 9.0;
      // Strongly prefer TRUE carries & itemized units over random trait-bot fillers!
      if (heldItems > 0) score += 26.0 + heldItems * 12.0;
      if (_isCarryRole(role)) score += 18.0;
      if (role == _UnitRole.tank && champ.cost >= 2) score += 8.0;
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

  static void _pruneObsoleteUnits(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Set<String> coreTraits,
    Set<String> threeStarTargets, {
    required BotStyle strategy,
    required bool aggressive,
  }) {
    if (match.stage <= 2 && bot.benchUnits.length < 7) return;
    final protectVertical = strategy == BotStyle.vertical;
    final candidates = bot.benchUnits.where((u) {
      if (u.isChosen || u.starLevel >= 3) return false;
      if (threeStarTargets.contains(u.championId)) return false;
      final champ = set.getChampion(u.championId);
      if (champ == null) return false;
      final rawCopies = _totalRawCopies(bot, u.championId);
      if (rawCopies >= 6) return false; // Protect near-3★ natural hits!
      final inCore =
          SynergyCalculator.effectiveTraitsOf(u, set).any(coreTraits.contains);
      if (protectVertical && inCore && rawCopies >= 1 && champ.cost >= 2) {
        return false;
      }
      // Clean 1-copy filler
      if (u.starLevel == 1 &&
          rawCopies == 1 &&
          champ.cost <= (match.stage >= 4 ? 2 : 1) &&
          (!inCore || aggressive)) {
        return true;
      }
      // Pivot cleanup: sell off non-target, non-core low-cost pairs in Stage 4+!
      if (aggressive &&
          match.stage >= 4 &&
          u.starLevel == 1 &&
          champ.cost <= 2 &&
          !inCore &&
          rawCopies <= 2) {
        return true;
      }
      if (aggressive &&
          match.stage >= 4 &&
          u.starLevel == 1 &&
          champ.cost == 1 &&
          !threeStarTargets.contains(u.championId) &&
          bot.units.length > bot.maxTeamSlots + 1) {
        return true;
      }
      if (aggressive &&
          match.stage >= 5 &&
          u.starLevel == 2 &&
          champ.cost == 1 &&
          !inCore &&
          bot.units.length > bot.maxTeamSlots + 2) {
        return true;
      }
      return false;
    }).toList()
      ..sort((a, b) {
        final ca = set.getChampion(a.championId)?.cost ?? 1;
        final cb = set.getChampion(b.championId)?.cost ?? 1;
        return ca.compareTo(cb);
      });

    int sold = 0;
    for (final u in candidates) {
      if (!aggressive && bot.benchUnits.length < 6) break;
      if (sold >= (aggressive ? 4 : 2)) break;
      if (bot.units.length - 1 < bot.maxTeamSlots) break;
      ShopManager.sellUnit(match, bot, set, u);
      sold++;
    }
  }

  static void _trimWeakestBench(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Set<String> coreTraits,
    Set<String> threeStarTargets,
  ) {
    final activeTraits = SynergyCalculator.calculate(bot.boardUnits, set)
        .traits
        .where((t) => t.isActive)
        .map((t) => t.trait.id)
        .toSet();
    final spare = bot.benchUnits
        .where((u) =>
            !u.isChosen &&
            !threeStarTargets.contains(u.championId) &&
            u.starLevel == 1 &&
            _totalRawCopies(bot, u.championId) <= 1)
        .toList()
      ..sort((a, b) {
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        final sa = (ca?.cost ?? 1) * 10 +
            ((ca?.traits.any(activeTraits.contains) ?? false) ? 12 : 0) +
            ((ca?.traits.any(coreTraits.contains) ?? false) ? 14 : 0);
        final sb = (cb?.cost ?? 1) * 10 +
            ((cb?.traits.any(activeTraits.contains) ?? false) ? 12 : 0) +
            ((cb?.traits.any(coreTraits.contains) ?? false) ? 14 : 0);
        return sa.compareTo(sb);
      });
    if (spare.isNotEmpty) {
      ShopManager.sellUnit(match, bot, set, spare.first);
    }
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
  }) {
    final capGold = min(bot.interestCap * 10, interestTarget);
    final rem = bot.gold % 10;
    final strictEcon = strategy == BotStyle.econ || strategy == BotStyle.lossStreak;
    final threshold = (strictEcon || isDiamondPlus) ? 6 : 7;
    if (rem >= threshold && bot.gold < capGold) {
      final need = 10 - rem;
      final candidates = bot.benchUnits
          .where((u) {
            if (u.isChosen || threeStarTargets.contains(u.championId)) {
              return false;
            }
            if (u.starLevel != 1) return false;
            final cost = set.getChampion(u.championId)?.cost ?? 1;
            final raw = _totalRawCopies(bot, u.championId);
            final inCore = SynergyCalculator.effectiveTraitsOf(u, set)
                .any(coreTraits.contains);
            if (inCore) return false;
            if (raw == 1 && cost <= (strictEcon ? 3 : 2)) return true;
            if (raw == 2 &&
                cost <= 2 &&
                (strictEcon || match.stage >= 4) &&
                !bot.boardUnits.any((b) => b.championId == u.championId)) {
              return true;
            }
            return false;
          })
          .toList()
        ..sort((a, b) => (set.getChampion(a.championId)?.cost ?? 1)
            .compareTo(set.getChampion(b.championId)?.cost ?? 1));
      int val = 0;
      final toSell = <UnitInstance>[];
      for (final u in candidates) {
        toSell.add(u);
        val += ShopManager.sellValue(u, set);
        if (val >= need) break;
      }
      if (val >= need && bot.units.length - toSell.length >= bot.maxTeamSlots) {
        for (final u in toSell) {
          ShopManager.sellUnit(match, bot, set, u);
        }
      }
    }
  }

  static void _useBotDuplicator(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    RankTier rankTier,
  ) {
    final board = List<UnitInstance>.from(bot.boardUnits);
    if (board.isEmpty) return;
    final dupes = bot.duplicatorCount;
    final isHigh = _isHighTier(rankTier);

    // Priority 1: Complete a 3★ immediately! (On high tiers prefer cost >= 3)
    final finishCandidates = board.where((u) {
      final raw = _totalRawCopies(bot, u.championId);
      return raw == 8 || (raw == 7 && dupes >= 2);
    }).toList()
      ..sort((a, b) => (set.getChampion(b.championId)?.cost ?? 1)
          .compareTo(set.getChampion(a.championId)?.cost ?? 1));
    if (finishCandidates.isNotEmpty) {
      ShopManager.useDuplicator(match, bot, finishCandidates.first);
      return;
    }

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
  }) {
    final synResult = SynergyCalculator.calculate(bot.boardUnits, set);
    final activeTraitIds = synResult.traits.map((t) => t.trait.id).toSet();
    final traitCounts = {
      for (final t in synResult.traits) t.trait.id: t.count,
    };
    final ownedBoardIds = bot.boardUnits.map((u) => u.championId).toSet();
    final rawCounts = <String, int>{};
    for (final u in bot.units) {
      rawCounts[u.championId] = _totalRawCopies(bot, u.championId);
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
        final next = cur + (champ.traitBonusCount > 1 && tid == champ.traits.first ? champ.traitBonusCount : 1);
        final exact = tDef.mechanicSpec?.exactCounts;
        if (exact != null && exact.isNotEmpty && !exact.contains(next)) {
          continue;
        }
        if (tDef.tiers.any((bp) => bp.count > cur && bp.count <= next)) {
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

      if (rankTier == RankTier.bronze) {
        final matchesCore = champ.traits.any(coreTraits.contains);
        if (needBody || raw >= 1 || matchesCore) {
          if (ShopManager.buySlot(match, bot, set, i)) {
            rawCounts[champ.id] = _totalRawCopies(bot, champ.id);
          }
        }
        continue;
      }

      final role = _classifyUnitRole(champ);
      final matchesActive = champ.traits.any(activeTraitIds.contains);
      final matchesCore = champ.traits.any(coreTraits.contains);
      final isChosenUpgrade =
          slot.isChosen && (matchesCore || champ.cost >= match.stage.clamp(1, 4));
      final willMerge = ShopManager.predictedMergeStar(bot, slot) > 0;
      final isChaseTarget = threeStarTargets.contains(champ.id) && raw < 9;
      final isHighChaseTarget = highCostTargets.contains(champ.id) && raw < 9;
      final unlocksBp = activatesOrUpgradesTrait(champ);
      final breaksSolo = breaksSoloExactTrait(champ);
      final matchesItemDir =
          (dir.apLean > dir.adLean + 1 && _isApRole(role)) ||
              (dir.adLean > dir.apLean + 1 && _isAdRole(role));
      final isCarryTier = champ.cost >= 4 || champ.isDragon;

      // Disciplined 3★ chasing: ONLY hoard copies for chosen 3★ carry targets
      // (or natural 6+ copy high-rolls / 4-5g carries), NEVER random 2★ trait-bots!
      final chaseThreeStar = isChaseTarget || (raw >= 6 && raw < 9);
      // Still allow buying a 2nd copy to make 2★ (raw == 1 -> pair, raw == 2 -> merge!)
      final makingTwoStar = raw == 1 &&
          (matchesCore || matchesActive || champ.cost >= 3 || match.stage <= 2 || needFrontline && role == _UnitRole.tank);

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
          bot.benchUnits.length < PlayerState.maxBenchSize;

      final frontlinePick = needFrontline &&
          role == _UnitRole.tank &&
          (matchesCore || matchesActive || unlocksBp) &&
          champ.cost >= (match.stage - 1).clamp(1, 4);

      final shouldBuy = _isSmartTier(rankTier)
          ? (willMerge ||
              chaseThreeStar ||
              verticalCorePick ||
              needBody ||
              isChosenUpgrade ||
              (unlocksBp && (matchesCore || champ.cost >= (match.stage - 1).clamp(1, 4) || bot.benchUnits.length < 7)) ||
              frontlinePick ||
              pivotCarryPick ||
              makingTwoStar ||
              (matchesCore && (champ.cost >= (match.stage - 1).clamp(1, 4) || (bot.gold >= 24 && !ownedBoardIds.contains(champ.id)))) ||
              (matchesActive && champ.cost >= match.stage.clamp(1, 4) && !ownedBoardIds.contains(champ.id) && bot.benchUnits.length < 7) ||
              (isCarryTier && !focusHighChase && bot.benchUnits.length < 7))
          : (willMerge || chaseThreeStar || verticalCorePick || needBody || makingTwoStar || unlocksBp || matchesActive || champ.cost >= 3 || slot.isChosen);

      if (shouldBuy) {
        if (ShopManager.buySlot(match, bot, set, i)) {
          rawCounts[champ.id] = _totalRawCopies(bot, champ.id);
        }
      }
    }
  }

  /// Evaluates total board combat + vertical synergy + breakpoint lookahead + role balance strength.
  static double _scoreBoard(
    List<UnitInstance> board,
    SetDefinition set, {
    double synergyWeight = 1.0,
    Set<String> coreTraits = const {},
    Set<String> traitAugmentIds = const {},
  }) {
    final syn = SynergyCalculator.calculate(board, set);
    double score = 0;
    for (final t in syn.traits) {
      if (t.isActive) {
        final baseTierScore = switch (t.activeTier?.tier) {
          'prismatic' => 240.0,
          'gold' => 148.0,
          'silver' => 76.0,
          _ => 34.0,
        };
        final depthBonus = (t.activeTierIndex - 1).clamp(0, 4) * 16.0;
        final coreBonus = coreTraits.contains(t.trait.id) ? 16.0 : 0.0;
        final augBonus = traitAugmentIds.contains(t.trait.id) ? 26.0 : 0.0;
        score += (baseTierScore + depthBonus + coreBonus + augBonus) * synergyWeight;
        // Also reward being 1 unit away from the NEXT breakpoint of an active trait!
        if (t.nextTier != null && t.nextTier!.count - t.count == 1) {
          score += 14.0 * synergyWeight;
        }
      } else if (t.trait.tiers.isNotEmpty) {
        final nextNeed = t.trait.tiers.first.count;
        if (nextNeed - t.count == 1) {
          score += (coreTraits.contains(t.trait.id) ? 15.0 : 9.0) * synergyWeight;
        }
      }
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
      // Strongly keep itemized units on the board!
      score += u.itemIds.length * 19;
      if (u.anomalyId != null) score += 28;
      if (u.powerUpId != null) score += 26;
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
  }) {
    final traitAugIds = <String>{
      for (final aid in bot.augmentIds)
        if (AugmentsData.byId(aid)?.traitId != null)
          AugmentsData.byId(aid)!.traitId!,
    };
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
          a.itemIds.length * 14;
      final sb = (cb?.cost ?? 1) * 13 * mult +
          b.starLevel * 26 +
          lateCarryB +
          coreB -
          fillerPenaltyB +
          (b.isChosen ? 36 : 0) +
          ((cb?.isDragon ?? false) ? 38 : 0) +
          b.itemIds.length * 14;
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
          );
      double bestScore = evalBoard(chosenBoard);
      final maxPasses = profile.boardSearchPasses.clamp(1, 4);
      for (int pass = 0; pass < maxPasses; pass++) {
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
      // 2-swap local search pass to unlock higher vertical trait breakpoints (Platinum+)!
      if (_isSmartTier(rankTier) && chosenBoard.length >= 2 && chosenBench.length >= 2) {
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
        final bdLen = min(chosenBoard.length, _isHighTier(rankTier) ? 8 : 6);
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
                  break outer2;
                } else {
                  chosenBoard[i1] = o1;
                  chosenBoard[i2] = o2;
                }
              }
            }
          }
        }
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

  static double _carryPriorityScore(UnitInstance u, SetDefinition set) {
    final c = set.getChampion(u.championId);
    if (c == null) return 0;
    final role = _classifyUnitRole(c);
    final roleBonus = switch (role) {
      _UnitRole.rangedAd || _UnitRole.apCarry => 16.0,
      _UnitRole.meleeAd || _UnitRole.meleeAp => 13.0,
      _UnitRole.tank => -4.0,
    };
    return c.cost * 14 +
        u.starLevel * 24 +
        (u.isChosen ? 28 : 0) +
        (c.isDragon ? 30 : 0) +
        roleBonus +
        (u.anomalyId != null ? 15 : 0) +
        (u.powerUpId != null ? 15 : 0);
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

  static UnitInstance? _primaryTank(PlayerState bot, SetDefinition set) {
    final tanks = bot.boardUnits.where((u) {
      final c = set.getChampion(u.championId);
      return c != null && _classifyUnitRole(c) == _UnitRole.tank;
    }).toList()
      ..sort((a, b) {
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        final sa = (ca?.hp ?? 500) * a.starLevel + (ca?.cost ?? 1) * 90;
        final sb = (cb?.hp ?? 500) * b.starLevel + (cb?.cost ?? 1) * 90;
        return sb.compareTo(sa);
      });
    if (tanks.isNotEmpty) return tanks.first;
    final melees = bot.boardUnits
        .where((u) => (set.getChampion(u.championId)?.range ?? 1) <= 1)
        .toList();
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
    if (_isApRole(role)) {
      if (_pureAdItems.contains(key)) return true;
      if (_pureTankItems.contains(key) && key != 'crownguard') return true;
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

  /// Scores how well [itemId] fits a specific [unit] considering its exact 5-role
  /// classification, stats, already-equipped items (anti-redundancy + trifecta/EHP),
  /// and team-wide utility (anti-heal / shred / sunder).
  static double _scoreItemForUnit(
    String itemId,
    UnitInstance unit,
    ChampionDefinition champ, {
    required RankTier rankTier,
    required Set<String> teamItemKeys,
    required bool isMainCarry,
    required bool isSecondaryCarry,
    required bool isMainTank,
    required bool teamHasApCarry,
    required bool teamHasAdCarry,
  }) {
    final def = ItemsData.byId(itemId);
    if (def == null || def.isConsumable) return -999;
    if (def.isCrown) return 220;

    final role = _classifyUnitRole(champ);
    final key = _canonicalItemKey(itemId);
    final unitKeys = unit.itemIds.map(_canonicalItemKey).toSet();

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
          'guinsoo' => maxMana <= 60 ? 78 : 92,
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

    // 3. Unit importance priority (carry/tank get BIS before filler units!)
    if (isMainCarry && _isCarryRole(role)) {
      score += 24;
    } else if (isMainTank && role == _UnitRole.tank) {
      score += 22;
    } else if (isSecondaryCarry && _isCarryRole(role)) {
      score += 6;
    } else {
      score -= 18;
    }
    score += champ.cost * 2.2 + unit.starLevel * 5.0;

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

    // 5. Team utility (anti-heal, shred for AP, sunder for AD) enabled from Gold+
    if (_isGoldPlus(rankTier)) {
      final hasAntiHeal = teamItemKeys.contains('sunfire') ||
          teamItemKeys.contains('morellonomicon') ||
          teamItemKeys.contains('red_buff');
      final hasShred = teamItemKeys.contains('ionic_spark') ||
          teamItemKeys.contains('statikk_shiv');
      final hasSunder = teamItemKeys.contains('evenshroud') ||
          teamItemKeys.contains('last_whisper');
      final utilWeight = _isHighTier(rankTier) ? 18.0 : 12.0;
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
    }

    return score;
  }

  /// Unequips items from low-value item holders onto upgraded carries/tanks, then crafts
  /// globally optimal 5-role BIS completed items (ranged AD / melee AD / melee AP / AP caster / tank),
  /// holds incompatible components instead of slamming bad items, and assigns Emblems cleanly.
  static void _rebalanceAndEquipItems(
    PlayerState bot,
    SetDefinition set,
    RankTier rankTier,
    Random rng, {
    int stage = 3,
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

    final tanks = bot.boardUnits.where((u) {
      final c = set.getChampion(u.championId);
      return c != null && _classifyUnitRole(c) == _UnitRole.tank;
    }).toList()
      ..sort((a, b) {
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        final sa = (ca?.hp ?? 500) * a.starLevel + (ca?.cost ?? 1) * 85;
        final sb = (cb?.hp ?? 500) * b.starLevel + (cb?.cost ?? 1) * 85;
        return sb.compareTo(sa);
      });
    final carries = bot.boardUnits.where((u) {
      final c = set.getChampion(u.championId);
      return c != null && _isCarryRole(_classifyUnitRole(c));
    }).toList()
      ..sort((a, b) =>
          _carryPriorityScore(b, set).compareTo(_carryPriorityScore(a, set)));

    final mainCarry =
        carries.isNotEmpty ? carries.first : _primaryCarry(bot, set);
    final secondaryCarry = carries.length >= 2 ? carries[1] : null;
    final mainTank = tanks.isNotEmpty ? tanks.first : _primaryTank(bot, set);

    // Silver/Gold always rescue items stranded on bench units.
    if (rankTier != RankTier.bronze) {
      for (final u in List<UnitInstance>.from(bot.benchUnits)) {
        if (u.itemIds.isNotEmpty) {
          ShopManager.unequipAllItemsFromUnit(bot, u);
        }
      }
    }

    // Platinum+: smart item transfer from low-cost holders & loose components back to bag!
    if (_isSmartTier(rankTier) && (mainCarry != null || mainTank != null)) {
      final topCarryScore =
          mainCarry != null ? _carryPriorityScore(mainCarry, set) : 0;
      for (final u in bot.boardUnits) {
        if (u == mainCarry ||
            u == mainTank ||
            u == secondaryCarry ||
            u.itemIds.isEmpty) {
          continue;
        }
        final c = set.getChampion(u.championId);
        final isLowHolder = (c?.cost ?? 1) <= 2 &&
            _carryPriorityScore(u, set) + 18 < topCarryScore;
        final hasRoom = (mainCarry != null && mainCarry.itemIds.length < 3) ||
            (mainTank != null && mainTank.itemIds.length < 3);
        if (isLowHolder && hasRoom) {
          ShopManager.unequipAllItemsFromUnit(bot, u);
        }
      }

      // Also strip loose components from ALL board units so global BIS pairing sees every component!
      for (final u in bot.boardUnits) {
        for (int idx = u.itemIds.length - 1; idx >= 0; idx--) {
          final def = ItemsData.byId(u.itemIds[idx]);
          if (def != null && def.isComponent) {
            ShopManager.unequipItemFromUnit(bot, u, idx);
          }
        }
      }

      // Also strip clearly off-role completed items from board units on Platinum+ (free Remover logic when bot has a remover, or high-tier optimization).
      if (bot.itemBag.contains('remover')) {
        for (final u in bot.boardUnits) {
          final c = set.getChampion(u.championId);
          if (c == null || u.itemIds.isEmpty) continue;
          final role = _classifyUnitRole(c);
          final hasBadItem = u.itemIds.any((id) => _isOffRoleItem(id, role));
          if (hasBadItem) {
            ShopManager.useRemover(bot, u);
            break;
          }
        }
      }

      // Smart Reforger usage: reforge clearly off-role completed items on main carry/tank.
      if (bot.itemBag.contains('reforger')) {
        for (final u in [mainCarry, mainTank, secondaryCarry]) {
          if (u == null || u.itemIds.isEmpty) continue;
          final c = set.getChampion(u.championId);
          if (c == null) continue;
          final role = _classifyUnitRole(c);
          final offRole = u.itemIds.any((id) {
            final def = ItemsData.byId(id);
            if (def == null || def.isComponent || def.isEmblem || def.isCrown) {
              return false;
            }
            return _isOffRoleItem(id, role);
          });
          if (offRole) {
            ShopManager.useReforger(bot, u, rng);
            break;
          }
        }
      }
    }

    if (bot.itemBag.isEmpty) return;

    final teamHasApCarry = carries.any((u) {
      final c = set.getChampion(u.championId);
      return c != null && _isApRole(_classifyUnitRole(c));
    });
    final teamHasAdCarry = carries.any((u) {
      final c = set.getChampion(u.championId);
      return c != null && _isAdRole(_classifyUnitRole(c));
    });

    Set<String> currentTeamItemKeys() => {
          for (final u in bot.boardUnits)
            for (final id in u.itemIds) _canonicalItemKey(id),
        };

    UnitInstance? bestUnitForSpecial(String itemId) {
      final def = ItemsData.byId(itemId)!;
      if (def.isEmblem) {
        final emTrait = set.emblemTraitFor(itemId);
        final eligible = bot.boardUnits.where((u) {
          if (!canAcceptItem(u, itemId)) return false;
          if (emTrait == null) return true;
          return !SynergyCalculator.effectiveTraitsOf(u, set)
              .contains(emTrait.id);
        }).toList();
        if (eligible.isEmpty) return null;
        eligible.sort((a, b) {
          final ca = set.getChampion(a.championId);
          final cb = set.getChampion(b.championId);
          double sa = _carryPriorityScore(a, set);
          double sb = _carryPriorityScore(b, set);
          // Match emblem component stat to unit role!
          final comp = def.emblemComponent;
          if (ca != null && comp != null) {
            final ra = _classifyUnitRole(ca);
            if (comp == 'rod' || comp == 'tear') sa += _isApRole(ra) ? 35 : -20;
            if (comp == 'sword' || comp == 'bow' || comp == 'glove') {
              sa += _isAdRole(ra) ? 35 : -20;
            }
            if (comp == 'vest' || comp == 'cloak' || comp == 'belt') {
              sa += ra == _UnitRole.tank ? 35 : -10;
            }
          }
          if (cb != null && comp != null) {
            final rb = _classifyUnitRole(cb);
            if (comp == 'rod' || comp == 'tear') sb += _isApRole(rb) ? 35 : -20;
            if (comp == 'sword' || comp == 'bow' || comp == 'glove') {
              sb += _isAdRole(rb) ? 35 : -20;
            }
            if (comp == 'vest' || comp == 'cloak' || comp == 'belt') {
              sb += rb == _UnitRole.tank ? 35 : -10;
            }
          }
          return sb.compareTo(sa);
        });
        return eligible.first;
      }
      if (def.isCrown) {
        return bot.boardUnits.where((u) => canAcceptItem(u, itemId)).firstOrNull;
      }
      final teamKeys = currentTeamItemKeys();
      UnitInstance? best;
      double bestScore = -1e9;
      for (final u in bot.boardUnits) {
        if (!canAcceptItem(u, itemId)) continue;
        final c = set.getChampion(u.championId);
        if (c == null) continue;
        final sc = _scoreItemForUnit(
          itemId,
          u,
          c,
          rankTier: rankTier,
          teamItemKeys: teamKeys,
          isMainCarry: u == mainCarry,
          isSecondaryCarry: u == secondaryCarry,
          isMainTank: u == mainTank,
          teamHasApCarry: teamHasApCarry,
          teamHasAdCarry: teamHasAdCarry,
        );
        if (sc > bestScore) {
          bestScore = sc;
          best = u;
        }
      }
      return bestScore > -50 ? best : null;
    }

    // 1. Place already-completed & special items (Crowns, Emblems, Radiants, Artifacts, Shadows, Support, Seasonal)
    final completedAndSpecials = bot.itemBag
        .where((id) {
          final def = ItemsData.byId(id);
          return def != null && !def.isConsumable && !def.isComponent;
        })
        .toList();
    for (final itemId in completedAndSpecials) {
      final target = bestUnitForSpecial(itemId);
      if (target != null && canAcceptItem(target, itemId)) {
        ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
      }
    }

    // 2. Globally score ALL component pairs across ALL eligible board units!
    final existingKeys = currentTeamItemKeys();
    final desperate = bot.hp <= 40 || stage >= 5;
    while (true) {
      final comps = <int>[];
      for (int i = 0; i < bot.itemBag.length; i++) {
        if (ItemsData.byId(bot.itemBag[i])?.isComponent ?? false) comps.add(i);
      }
      if (comps.length < 2) break;

      double bestScore = desperate ? 10.0 : 42.0; // Hold incompatible comps when healthy early!
      if (comps.length >= 5) bestScore = 10.0;
      int bestI = -1;
      int bestJ = -1;
      String? bestResId;
      UnitInstance? bestTarget;

      for (int a = 0; a < comps.length; a++) {
        for (int b = a + 1; b < comps.length; b++) {
          final idxA = comps[a];
          final idxB = comps[b];
          final res =
              ItemsData.combineItems(bot.itemBag[idxA], bot.itemBag[idxB]);
          if (res == null) continue;

          if (res.isCrown) {
            final t = bot.boardUnits
                .where((u) => canAcceptItem(u, res.id))
                .firstOrNull;
            if (t != null && 240.0 > bestScore) {
              bestScore = 240.0;
              bestI = idxA;
              bestJ = idxB;
              bestResId = res.id;
              bestTarget = t;
            }
            continue;
          }

          if (res.isEmblem) {
            final emTrait = set.emblemTraitFor(res.id);
            final eligible = bot.boardUnits.where((u) {
              if (!canAcceptItem(u, res.id)) return false;
              if (emTrait == null) return true;
              return !SynergyCalculator.effectiveTraitsOf(u, set)
                  .contains(emTrait.id);
            }).toList()
              ..sort((x, y) =>
                  _carryPriorityScore(y, set).compareTo(_carryPriorityScore(x, set)));
            if (eligible.isNotEmpty) {
              final curCount = emTrait == null
                  ? 0
                  : bot.boardUnits
                      .where((u) => SynergyCalculator.effectiveTraitsOf(u, set)
                          .contains(emTrait.id))
                      .length;
              final hitsBp = emTrait != null &&
                  emTrait.tiers.any((bp) => bp.count == curCount + 1);
              final emblemScore = hitsBp ? 148.0 : (curCount >= 2 ? 96.0 : 40.0);
              if (emblemScore > bestScore) {
                bestScore = emblemScore;
                bestI = idxA;
                bestJ = idxB;
                bestResId = res.id;
                bestTarget = eligible.first;
              }
            }
            continue;
          }

          for (final u in bot.boardUnits) {
            if (!canAcceptItem(u, res.id)) continue;
            final c = set.getChampion(u.championId);
            if (c == null) continue;
            final sc = _scoreItemForUnit(
              res.id,
              u,
              c,
              rankTier: rankTier,
              teamItemKeys: existingKeys,
              isMainCarry: u == mainCarry,
              isSecondaryCarry: u == secondaryCarry,
              isMainTank: u == mainTank,
              teamHasApCarry: teamHasApCarry,
              teamHasAdCarry: teamHasAdCarry,
            );
            if (sc > bestScore) {
              bestScore = sc;
              bestI = idxA;
              bestJ = idxB;
              bestResId = res.id;
              bestTarget = u;
            }
          }
        }
      }

      if (bestResId == null || bestTarget == null) break;
      final hi = max(bestI, bestJ);
      final lo = min(bestI, bestJ);
      bot.itemBag.removeAt(hi);
      bot.itemBag.removeAt(lo);
      ShopManager.equipItemOnUnit(bot, bestTarget, bestResId, fromBag: false);
      existingKeys.add(_canonicalItemKey(bestResId));
    }

    // 3. Equip leftover single components ONLY to matching-role units!
    //    (Never slap a Sword onto an AP mage or a Rod onto an AD archer.)
    final bagCopy = List<String>.from(bot.itemBag);
    for (final itemId in bagCopy) {
      if (ItemsData.isConsumable(itemId)) continue;
      final item = ItemsData.byId(itemId);
      if (item == null || !item.isComponent) continue;
      if (itemId == 'spatula' || itemId == 'frying_pan') continue; // Hold for emblem/crown!

      UnitInstance? target;
      if (_tankComponents.contains(itemId)) {
        target = tanks.where((u) => canAcceptItem(u, itemId)).firstOrNull;
      } else if (_apComponents.contains(itemId)) {
        target = carries.where((u) {
          if (!canAcceptItem(u, itemId)) return false;
          final c = set.getChampion(u.championId);
          return c != null && _isApRole(_classifyUnitRole(c));
        }).firstOrNull;
      } else if (_adComponents.contains(itemId)) {
        target = carries.where((u) {
          if (!canAcceptItem(u, itemId)) return false;
          final c = set.getChampion(u.championId);
          return c != null && _isAdRole(_classifyUnitRole(c));
        }).firstOrNull;
        // Glove is also decent on AP carries that don't have IE!
        if (target == null && itemId == 'glove') {
          target = carries.where((u) {
            if (!canAcceptItem(u, itemId)) return false;
            return !u.itemIds.any((e) => _canonicalItemKey(e) == 'infinity_edge');
          }).firstOrNull;
        }
      }
      if (target != null) {
        ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
      }
    }
  }

  /// Scores a Carousel slot for [bot] so bots pick components completing BIS items,
  /// Spatula/Frying Pan/Crown, or champions merging their targets / matching core traits.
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
    if (itemDef != null) {
      if (itemDef.isCrown) {
        score += 36.0;
      } else if (itemId == 'spatula' || itemId == 'frying_pan') {
        score += bot.itemBag.contains('spatula') || bot.itemBag.contains('frying_pan')
            ? 30.0
            : 18.0;
      } else if (!itemDef.isComponent) {
        // Completed item on late Carousel: score against actual board roles!
        final carry = _primaryCarry(bot, set);
        final tank = _primaryTank(bot, set);
        double bestFit = 6.0;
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
            teamHasApCarry: carry != null &&
                _isApRole(_classifyUnitRole(set.getChampion(carry.championId)!)),
            teamHasAdCarry: carry != null &&
                _isAdRole(_classifyUnitRole(set.getChampion(carry.championId)!)),
          );
          if (fit > bestFit) bestFit = fit;
        }
        score += bestFit > 0 ? (bestFit * 0.22) : -6.0;
      } else {
        // Component: HUGE bonus if it matches carry direction or completes a BIS item with bag!
        final dir = _itemDirection(bot);
        final carry = _primaryCarry(bot, set);
        final carryChamp =
            carry != null ? set.getChampion(carry.championId) : null;
        final wantsAp = carryChamp != null
            ? _isApRole(_classifyUnitRole(carryChamp))
            : dir.apLean > dir.adLean;
        if (wantsAp && _apComponents.contains(itemId)) score += 9.0;
        if (!wantsAp && _adComponents.contains(itemId)) score += 9.0;
        if (_tankComponents.contains(itemId)) score += 4.5;

        final tank = _primaryTank(bot, set);
        for (final existing in bot.itemBag) {
          final res = ItemsData.combineItems(existing, itemId);
          if (res == null) continue;
          if (res.isCrown) {
            score += 24.0;
            break;
          }
          if (carry != null &&
              carryChamp != null &&
              !_isOffRoleItem(res.id, _classifyUnitRole(carryChamp))) {
            score += 8.0;
            break;
          }
          if (tank != null && _tankBis.contains(res.id)) {
            score += 5.5;
            break;
          }
        }
      }
    }

    // Champion synergy / merge bonus
    final raw = _totalRawCopies(bot, championId);
    if (raw == 2 || raw == 5 || raw == 8) {
      score += 14.0; // Immediate 2★ / 3★ merge!
    } else if (raw >= 3 && raw < 9) {
      score += 6.0;
    }
    if (champ != null && bot.boardUnits.isNotEmpty) {
      final activeTraits = SynergyCalculator.calculate(bot.boardUnits, set)
          .traits
          .where((t) => t.count > 0)
          .map((t) => t.trait.id)
          .toSet();
      if (champ.traits.any(activeTraits.contains)) score += 5.0;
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
