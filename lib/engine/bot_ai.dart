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

enum _UnitRole { rangedAd, meleeCarry, apCarry, tank }

class BotAI {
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
  };
  static const _meleeCarryBis = {
    'bloodthirster',
    'titans_resolve',
    'steraks_gage',
    'hand_of_justice',
    'edge_of_night',
    'infinity_edge',
    'quicksilver',
    'guinsoo',
    'guardbreaker',
    'last_whisper',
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
    'titans_resolve',
  };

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
  };

  static _UnitRole _classifyUnitRole(ChampionDefinition c) {
    final traits = c.traits.toSet();
    final isTankTrait = traits.any(_tankTraits.contains);
    final isMeleeCarryTrait = traits.any(_carryMeleeTraits.contains);
    final isCasterTrait = traits.any(_casterTraits.contains);

    if (c.range > 1) {
      return (c.ability.isMagic || isCasterTrait)
          ? _UnitRole.apCarry
          : _UnitRole.rangedAd;
    }
    if (isMeleeCarryTrait && !isTankTrait) return _UnitRole.meleeCarry;
    if (isTankTrait && !isMeleeCarryTrait) return _UnitRole.tank;
    if (isCasterTrait) return _UnitRole.apCarry;
    if (c.armor >= 42 || c.hp >= 780) return _UnitRole.tank;
    return c.ability.isMagic ? _UnitRole.tank : _UnitRole.meleeCarry;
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

    // Pause at optimal shop-odds level on Platinum+ when actively chasing a 3-cost+ 3★!
    if (profile.chasesHighCostThreeStars &&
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

    final shouldAllInChase = profile.chasesThreeStars &&
        match.stage >= 3 &&
        (maxChaseCopies >= 6 ||
            (profile.chasesHighCostThreeStars &&
                primaryChaseCost >= 3 &&
                maxChaseCopies >= 5));
    if (shouldAllInChase) {
      goldReserve = min(goldReserve, bot.hp <= panicHp ? 0 : 10);
      maxRolls = max(maxRolls, rankTier == RankTier.challenger ? 18 : 14);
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
    );

    // 6. Trim bench if nearly full (protecting 3★ targets!).
    if (bot.benchUnits.length >= PlayerState.maxBenchSize - 1) {
      _trimWeakestBench(match, bot, set, coreTraits, threeStarTargets);
    }

    // 7. Rebalance & globally optimal BIS crafting (scales cleanly from Bronze -> Challenger!).
    _rebalanceAndEquipItems(bot, set, rankTier, rng);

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
  /// Chosen/Headliner bonuses, emblems, strategy affinity, item direction (flex), and scouting!
  static Set<String> _pickCoreTraits(
    MatchState match,
    PlayerState bot,
    SetDefinition set, {
    required BotStyle strategy,
    required RankBotProfile profile,
  }) {
    // Detect AD vs AP item lean for flex pivoting
    int adLean = 0;
    int apLean = 0;
    final allItems = <String>[
      ...bot.itemBag,
      for (final u in bot.units) ...u.itemIds,
    ];
    for (final iid in allItems) {
      if (iid == 'rod' || iid == 'tear' || _apBis.contains(iid)) apLean++;
      if (iid == 'sword' || iid == 'bow' || _adBis.contains(iid)) adLean++;
    }

    final scores = <String, double>{};
    for (final u in bot.units) {
      final champ = set.getChampion(u.championId);
      if (champ == null) continue;
      double weight = (u.isChosen ? 4.5 : 1.0) +
          (u.starLevel - 1) * 1.4 +
          (champ.cost >= 4 ? 1.8 : (champ.cost == 3 ? 0.6 : 0.0));
      // Flex pivots dynamically around late-game 4/5-cost carries or 2★ 3-cost hits!
      if (strategy == BotStyle.flex && match.stage >= 3) {
        if (champ.cost >= 4) weight += 2.4;
        if (champ.cost == 3 && u.starLevel >= 2) weight += 1.6;
        if (apLean > adLean && champ.ability.isMagic) weight += 0.9;
        if (adLean > apLean && !champ.ability.isMagic) weight += 0.9;
      }
      // Diamond+ scouts contested copies and slightly shifts away from heavily contested lines
      if (profile.scoutsContested && !u.isChosen && u.starLevel == 1) {
        final contested = _countContestedCopies(match, bot, champ.id);
        if (contested >= 4) {
          weight *= 0.62;
        } else if (contested == 0) {
          weight *= 1.12;
        }
      }
      for (final tid in SynergyCalculator.effectiveTraitsOf(u, set)) {
        final tDef = set.getTrait(tid);
        if (tDef == null) continue;
        final maxBp = tDef.tiers.isNotEmpty ? tDef.tiers.last.count : 0;
        double verticalBonus = maxBp >= 4 ? 1.3 : 1.0;
        if (strategy == BotStyle.vertical) {
          verticalBonus = maxBp >= 6 ? 1.85 : (maxBp >= 5 ? 1.55 : 0.9);
        }
        scores[tid] = (scores[tid] ?? 0) + weight * verticalBonus;
      }
    }
    // Emblems in bag strongly steer commitment
    for (final iid in bot.itemBag) {
      final t = set.emblemTraitFor(iid);
      if (t != null) {
        scores[t.id] = (scores[t.id] ?? 0) + (strategy == BotStyle.vertical ? 9.5 : 6.5);
      }
    }
    final ranked = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ranked.take(2).map((e) => e.key).toSet();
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

  /// Picks up to 2 high-value 3★ chase targets based on raw copy count, pool feasibility, scouting, style, cost, and core traits.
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
    final isReroll = bot.botStyle == BotStyle.reroll || bot.botStyle == BotStyle.hyperRoll;
    final isHigh = _isHighTier(rankTier);
    final stage = match.stage;
    final candidates = <({String id, double score})>[];
    for (final entry in counts.entries) {
      final raw = entry.value;
      if (raw >= 9) continue; // Already 3★
      final champ = set.getChampion(entry.key);
      if (champ == null) continue;
      final contested = profile.scoutsContested
          ? _countContestedCopies(match, bot, entry.key)
          : 0;
      if (isHigh) {
        final possible = raw + (match.poolCounts[entry.key] ?? 0) + bot.duplicatorCount;
        if (possible < 9) continue; // Don't chase dead targets
      }
      if (profile.scoutsContested && contested >= 5 && raw < 6) {
        continue; // Avoid chasing heavily contested carries!
      }
      final onBoard = bot.boardUnits.any((u) => u.championId == entry.key);
      final inCore = champ.traits.any(coreTraits.contains);
      if (!onBoard && !inCore && raw < 3) continue;
      final minRaw = isHigh
          ? (champ.cost >= 4
              ? (stage >= 4 ? 2 : 3)
              : (champ.cost == 3 ? 2 : 4))
          : (isReroll
              ? (champ.cost <= 3 ? 2 : 4)
              : (stage >= 4 && champ.cost >= 3 ? 3 : 4));
      if (raw < minRaw) continue;
      double score = raw * 16.0 + champ.cost * 8.0;
      if (onBoard) score += 20.0;
      if (inCore) score += 18.0;
      if (isReroll && champ.cost <= 3) score += 22.0;
      if (!isReroll && champ.cost >= 3) score += 16.0;
      if (profile.scoutsContested) {
        if (contested >= 4) {
          score -= 42.0;
        } else if (contested >= 2) {
          score -= 14.0;
        } else if (contested == 0) {
          score += 18.0;
        }
      }
      if (isHigh) {
        if (champ.cost == 3) score += 48.0;
        if (champ.cost == 4 && stage >= 4) score += 72.0;
        if (champ.cost >= 5 && stage >= 5) score += 95.0;
      }
      candidates.add((id: entry.key, score: score));
    }
    candidates.sort((a, b) => b.score.compareTo(a.score));
    return candidates.take(2).map((e) => e.id).toSet();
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
      if (rawCopies >= 4) return false; // Never break a strong 3★ progress!
      final inCore = SynergyCalculator.effectiveTraitsOf(u, set).any(coreTraits.contains);
      if (protectVertical && inCore) return false;
      if (u.starLevel == 1 &&
          rawCopies == 1 &&
          champ.cost <= (match.stage >= 4 ? 2 : 1) &&
          (!inCore || aggressive)) {
        return true;
      }
      if (aggressive && match.stage >= 4 && u.starLevel == 1 && champ.cost <= 2 && !inCore && rawCopies <= 2) {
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
          .where((u) =>
              !u.isChosen &&
              !threeStarTargets.contains(u.championId) &&
              u.starLevel == 1 &&
              _totalRawCopies(bot, u.championId) == 1 &&
              (set.getChampion(u.championId)?.cost ?? 1) <= (strictEcon ? 3 : 2) &&
              !SynergyCalculator.effectiveTraitsOf(u, set).any(coreTraits.contains))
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
      if (val >= need && bot.units.length - toSell.length >= bot.level) {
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
    final rawCounts = <String, int>{};
    for (final u in bot.units) {
      rawCounts[u.championId] = _totalRawCopies(bot, u.championId);
    }

    final primaryHighRaw = highCostTargets.isEmpty
        ? 0
        : highCostTargets
            .map((id) => rawCounts[id] ?? 0)
            .fold<int>(0, (a, b) => max(a, b));
    final focusHighChase = _isHighTier(rankTier) &&
        highCostTargets.isNotEmpty &&
        primaryHighRaw >= 4;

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

      final matchesActive = champ.traits.any(activeTraitIds.contains);
      final matchesCore = champ.traits.any(coreTraits.contains);
      final isUpgrade = raw >= 1 && raw < 9;
      final isCarryTier = champ.cost >= 4 || champ.isDragon;
      final isChosenUpgrade = slot.isChosen && (matchesCore || champ.cost >= match.stage.clamp(1, 4));
      final willMerge = ShopManager.predictedMergeStar(bot, slot) > 0;
      final isChaseTarget = threeStarTargets.contains(champ.id) && raw < 9;
      final isHighChaseTarget = highCostTargets.contains(champ.id) && raw < 9;
      final chaseThreeStar = isChaseTarget || (raw >= 3 && raw < 9 && (matchesCore || matchesActive));

      // Diamond+ scouting: avoid cluttering bench with heavily contested 1-copy off-trait units
      if (profile.scoutsContested &&
          !willMerge &&
          !needBody &&
          !isChosenUpgrade &&
          raw == 0 &&
          _countContestedCopies(match, bot, champ.id) >= 5 &&
          !matchesCore) {
        continue;
      }

      // Vertical strategy strongly prioritizes collecting any core trait unit to reach 6/8+ breakpoints
      final verticalCorePick = strategy == BotStyle.vertical &&
          matchesCore &&
          bot.benchUnits.length < PlayerState.maxBenchSize;

      // While actively chasing a high-cost 3★ on high ranks, avoid filling bench with off-trait clutter
      if (focusHighChase &&
          !isHighChaseTarget &&
          !willMerge &&
          !needBody &&
          !matchesCore &&
          !isChosenUpgrade &&
          raw == 0 &&
          (bot.benchUnits.length >= 5 || !matchesActive)) {
        continue;
      }

      final shouldBuy = _isSmartTier(rankTier)
          ? (willMerge ||
              chaseThreeStar ||
              verticalCorePick ||
              needBody ||
              isChosenUpgrade ||
              (isUpgrade && (matchesCore || matchesActive || champ.cost >= 3 || match.stage <= 2)) ||
              (matchesCore && (champ.cost >= (match.stage - 1).clamp(1, 4) || bot.gold >= 24)) ||
              (matchesActive && champ.cost >= match.stage.clamp(1, 4) && bot.benchUnits.length < 7) ||
              (isCarryTier && !focusHighChase && bot.benchUnits.length < 7))
          : (willMerge || chaseThreeStar || verticalCorePick || needBody || isUpgrade || matchesActive || champ.cost >= 3 || slot.isChosen);

      if (shouldBuy) {
        if (ShopManager.buySlot(match, bot, set, i)) {
          rawCounts[champ.id] = _totalRawCopies(bot, champ.id);
        }
      }
    }
  }

  /// Evaluates total board combat + vertical synergy + role balance strength.
  static double _scoreBoard(
    List<UnitInstance> board,
    SetDefinition set, {
    double synergyWeight = 1.0,
  }) {
    final syn = SynergyCalculator.calculate(board, set);
    double score = 0;
    for (final t in syn.traits) {
      if (t.isActive) {
        score += (switch (t.activeTier?.tier) {
          'prismatic' => 220,
          'gold' => 135,
          'silver' => 68,
          _ => 30,
        }) * synergyWeight;
      } else if (t.trait.tiers.isNotEmpty) {
        final nextNeed = t.trait.tiers.first.count;
        if (nextNeed - t.count == 1) score += 9 * synergyWeight;
      }
    }
    int frontline = 0;
    int backline = 0;
    for (final u in board) {
      final c = set.getChampion(u.championId);
      final range = c?.range ?? 1;
      if (range <= 1) {
        frontline++;
      } else {
        backline++;
      }
      final starPower = switch (u.starLevel) {
        4 => 8.5,
        3 => 5.4,
        2 => 2.35,
        _ => 1.0,
      };
      score += (c?.cost ?? 1) * 11.5 * starPower;
      if (u.isChosen) score += 38;
      if (c?.isDragon ?? false) score += 30;
      score += u.itemIds.length * 13;
      if (u.anomalyId != null) score += 26;
      if (u.powerUpId != null) score += 24;
    }
    // Encourage healthy frontline/backline ratio on boards of 4+ units
    if (board.length >= 4) {
      if (frontline == 0) score -= 45;
      if (backline == 0) score -= 35;
      if (frontline >= 2 && backline >= 2) score += 20;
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
  }) {
    final all = List<UnitInstance>.from(bot.units);
    all.sort((a, b) {
      final ca = set.getChampion(a.championId);
      final cb = set.getChampion(b.championId);
      final mult = 1.0 + profile.aiIntelligence * 0.72;
      final lateScale = 18.0 + profile.aiIntelligence * 26.0;
      final lateCarryA = (match.stage >= 4 && (ca?.cost ?? 1) >= 4 && a.starLevel >= 2) ? lateScale : 0.0;
      final lateCarryB = (match.stage >= 4 && (cb?.cost ?? 1) >= 4 && b.starLevel >= 2) ? lateScale : 0.0;
      // Gently demote 1-cost non-3★ filler in late game on smart ranks to cap out!
      final fillerPenaltyA = (match.stage >= 5 && (ca?.cost ?? 1) == 1 && a.starLevel < 3 && !a.isChosen)
          ? profile.aiIntelligence * 16.0
          : 0.0;
      final fillerPenaltyB = (match.stage >= 5 && (cb?.cost ?? 1) == 1 && b.starLevel < 3 && !b.isChosen)
          ? profile.aiIntelligence * 16.0
          : 0.0;
      final sa = (ca?.cost ?? 1) * 13 * mult +
          a.starLevel * 26 +
          lateCarryA -
          fillerPenaltyA +
          (a.isChosen ? 36 : 0) +
          ((ca?.isDragon ?? false) ? 38 : 0) +
          a.itemIds.length * 9;
      final sb = (cb?.cost ?? 1) * 13 * mult +
          b.starLevel * 26 +
          lateCarryB -
          fillerPenaltyB +
          (b.isChosen ? 36 : 0) +
          ((cb?.isDragon ?? false) ? 38 : 0) +
          b.itemIds.length * 9;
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
      double bestScore = _scoreBoard(chosenBoard, set, synergyWeight: synergyWeight);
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
            final candScore = _scoreBoard(chosenBoard, set, synergyWeight: synergyWeight);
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
        final bLen = min(chosenBench.length, 5);
        final bdLen = min(chosenBoard.length, 6);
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
                final candScore = _scoreBoard(chosenBoard, set, synergyWeight: synergyWeight);
                if (candScore > bestScore + 8.0) {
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
        if (role == _UnitRole.meleeCarry && rankTier != RankTier.bronze) {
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
      _UnitRole.rangedAd || _UnitRole.apCarry => 14.0,
      _UnitRole.meleeCarry => 12.0,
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
    if (bot.boardUnits.isEmpty) return null;
    final carries = bot.boardUnits.toList()
      ..sort((a, b) => _carryPriorityScore(b, set).compareTo(_carryPriorityScore(a, set)));
    return carries.first;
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

  /// Unequips items from low-value item holders onto upgraded carries/tanks, then crafts
  /// globally optimal 4-role BIS completed items (ranged AD / melee carry / AP caster / tank)
  /// and assigns Emblems only to units that don't already have that trait!
  static void _rebalanceAndEquipItems(
    PlayerState bot,
    SetDefinition set,
    RankTier rankTier,
    Random rng,
  ) {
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
      return c != null && _classifyUnitRole(c) != _UnitRole.tank;
    }).toList()
      ..sort((a, b) => _carryPriorityScore(b, set).compareTo(_carryPriorityScore(a, set)));

    final mainCarry = carries.isNotEmpty ? carries.first : _primaryCarry(bot, set);
    final secondaryCarry = carries.length >= 2 ? carries[1] : null;
    final mainTank = tanks.isNotEmpty ? tanks.first : _primaryTank(bot, set);
    final mainCarryChamp = mainCarry != null ? set.getChampion(mainCarry.championId) : null;
    final mainCarryRole = mainCarryChamp != null ? _classifyUnitRole(mainCarryChamp) : _UnitRole.rangedAd;
    final isApCarry = mainCarryRole == _UnitRole.apCarry;
    final mainCarryMaxMana = mainCarryChamp?.maxMana ?? 60;

    // Free item unequip & transfer from item holders to carry/tank!
    if (_isSmartTier(rankTier) && (mainCarry != null || mainTank != null)) {
      for (final u in List<UnitInstance>.from(bot.benchUnits)) {
        if (u.itemIds.isNotEmpty) {
          ShopManager.unequipAllItemsFromUnit(bot, u);
        }
      }
      final topCarryScore = mainCarry != null ? _carryPriorityScore(mainCarry, set) : 0;
      for (final u in bot.boardUnits) {
        if (u == mainCarry || u == mainTank || u == secondaryCarry || u.itemIds.isEmpty) {
          continue;
        }
        final c = set.getChampion(u.championId);
        final isLowHolder = (c?.cost ?? 1) <= 2 && _carryPriorityScore(u, set) + 18 < topCarryScore;
        final hasRoom = (mainCarry != null && mainCarry.itemIds.length < 3) ||
            (mainTank != null && mainTank.itemIds.length < 3);
        if (isLowHolder && hasRoom) {
          ShopManager.unequipAllItemsFromUnit(bot, u);
        }
      }
      if (_isHighTier(rankTier)) {
        for (final u in [mainCarry, mainTank]) {
          if (u == null) continue;
          for (int idx = u.itemIds.length - 1; idx >= 0; idx--) {
            final def = ItemsData.byId(u.itemIds[idx]);
            if (def != null && def.isComponent) {
              ShopManager.unequipItemFromUnit(bot, u, idx);
            }
          }
        }
        // Smart Reforger usage: reforge a clearly off-role completed item on main carry/tank
        if (bot.itemBag.contains('reforger')) {
          for (final u in [mainCarry, mainTank]) {
            if (u == null || u.itemIds.isEmpty) continue;
            final isTankUnit = u == mainTank && u != mainCarry;
            final offRole = u.itemIds.any((id) {
              final def = ItemsData.byId(id);
              if (def == null || def.isComponent || def.isEmblem || def.isCrown) return false;
              if (def.passiveKey == 'thiefs_gloves') return false;
              if (isTankUnit) return _adBis.contains(id) || _apBis.contains(id);
              if (isApCarry) return _tankBis.contains(id) || id == 'runaans' || id == 'last_whisper';
              return _tankBis.contains(id) || id == 'blue_buff' || id == 'rabadons';
            });
            if (offRole) {
              ShopManager.useReforger(bot, u, rng);
              break;
            }
          }
        }
      }
    }

    if (bot.itemBag.isEmpty) return;

    // 1. Smart global BIS crafting & special item placement (all tiers use crafting in v7.2)!
    {
      final specials = bot.itemBag
          .where((id) {
            final def = ItemsData.byId(id);
            return def != null && !def.isConsumable && (def.isSpecialTier || def.isCrown || def.isEmblem);
          })
          .toList();
      for (final itemId in specials) {
        final def = ItemsData.byId(itemId)!;
        UnitInstance? target;
        if (def.isEmblem) {
          final emTrait = set.emblemTraitFor(itemId);
          // Only give emblem to a unit that does NOT already have that trait!
          final eligible = bot.boardUnits.where((u) {
            if (!canAcceptItem(u, itemId)) return false;
            if (emTrait == null) return true;
            return !SynergyCalculator.effectiveTraitsOf(u, set).contains(emTrait.id);
          }).toList()
            ..sort((a, b) => _carryPriorityScore(b, set).compareTo(_carryPriorityScore(a, set)));
          target = eligible.firstOrNull;
        } else if (def.isCrown) {
          target = bot.boardUnits.where((u) => canAcceptItem(u, itemId)).firstOrNull;
        } else {
          final tanky = def.stats.hp + def.stats.armor * 6 + def.stats.mr * 6 >
              (def.stats.ad + def.stats.ap) * 8;
          target = (tanky && mainTank != null && canAcceptItem(mainTank, itemId))
              ? mainTank
              : (mainCarry != null && canAcceptItem(mainCarry, itemId))
                  ? mainCarry
                  : bot.boardUnits.where((u) => canAcceptItem(u, itemId)).firstOrNull;
        }
        if (target != null && canAcceptItem(target, itemId)) {
          ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
        }
      }

      // Score ALL component pairs globally and craft the highest-value 4-role BIS item iteratively!
      final existingIds = {
        for (final u in bot.boardUnits) ...u.itemIds,
      };
      while (true) {
        final comps = <int>[];
        for (int i = 0; i < bot.itemBag.length; i++) {
          if (ItemsData.byId(bot.itemBag[i])?.isComponent ?? false) comps.add(i);
        }
        if (comps.length < 2) break;

        double bestScore = 0;
        int bestI = -1;
        int bestJ = -1;
        String? bestResId;
        UnitInstance? bestTarget;

        for (int a = 0; a < comps.length; a++) {
          for (int b = a + 1; b < comps.length; b++) {
            final idxA = comps[a];
            final idxB = comps[b];
            final res = ItemsData.combineItems(bot.itemBag[idxA], bot.itemBag[idxB]);
            if (res == null) continue;
            var (score, target) = _scoreCraftedItem(
              res.id,
              rankTier: rankTier,
              mainCarryRole: mainCarryRole,
              mainCarryMaxMana: mainCarryMaxMana.toDouble(),
              isApCarry: isApCarry,
              mainCarry: mainCarry,
              secondaryCarry: secondaryCarry,
              mainTank: mainTank,
              existingIds: existingIds,
              fallback: bot.boardUnits.first,
            );
            if (res.isEmblem) {
              final emTrait = set.emblemTraitFor(res.id);
              final eligible = bot.boardUnits.where((u) {
                if (!canAcceptItem(u, res.id)) return false;
                if (emTrait == null) return true;
                return !SynergyCalculator.effectiveTraitsOf(u, set)
                    .contains(emTrait.id);
              }).toList()
                ..sort((x, y) => _carryPriorityScore(y, set)
                    .compareTo(_carryPriorityScore(x, set)));
              if (eligible.isNotEmpty) {
                final curCount = emTrait == null
                    ? 0
                    : bot.boardUnits
                        .where((u) => SynergyCalculator.effectiveTraitsOf(u, set)
                            .contains(emTrait.id))
                        .length;
                final hitsBp = emTrait != null &&
                    emTrait.tiers.any((bp) => bp.count == curCount + 1);
                final emblemScore = hitsBp ? 132.0 : (curCount >= 2 ? 78.0 : 48.0);
                if (emblemScore > score) {
                  score = emblemScore;
                  target = eligible.first;
                }
              }
            }
            if (score > bestScore && target != null && canAcceptItem(target, res.id)) {
              bestScore = score;
              bestI = idxA;
              bestJ = idxB;
              bestResId = res.id;
              bestTarget = target;
            }
          }
        }

        if (bestResId == null || bestTarget == null || bestScore <= 0) break;
        final hi = max(bestI, bestJ);
        final lo = min(bestI, bestJ);
        bot.itemBag.removeAt(hi);
        bot.itemBag.removeAt(lo);
        ShopManager.equipItemOnUnit(bot, bestTarget, bestResId, fromBag: false);
        existingIds.add(bestResId);
      }
    }

    // 2. Equip remaining non-consumable items onto best role fit.
    const tankComps = {'vest', 'cloak', 'belt'};
    final bagCopy = List<String>.from(bot.itemBag);
    for (final itemId in bagCopy) {
      if (ItemsData.isConsumable(itemId)) continue;
      final item = ItemsData.byId(itemId);
      if (item != null && item.isEmblem) {
        final emTrait = set.emblemTraitFor(itemId);
        final target = bot.boardUnits.where((u) {
          if (!canAcceptItem(u, itemId)) return false;
          if (emTrait == null) return true;
          return !SynergyCalculator.effectiveTraitsOf(u, set).contains(emTrait.id);
        }).firstOrNull;
        if (target != null) {
          ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
          continue;
        }
      }
      final isTankItem = tankComps.contains(itemId) ||
          _tankBis.contains(itemId) ||
          (item != null && !item.isComponent && item.stats.armor + item.stats.hp > 320);

      UnitInstance? target;
      if (isTankItem && tanks.isNotEmpty) {
        target = tanks.where((u) => canAcceptItem(u, itemId)).firstOrNull;
      } else if (carries.isNotEmpty) {
        target = carries.where((u) => canAcceptItem(u, itemId)).firstOrNull;
      }
      target ??= bot.boardUnits.where((u) => canAcceptItem(u, itemId)).firstOrNull;
      if (target != null) {
        ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
      }
    }
  }

  static (double, UnitInstance?) _scoreCraftedItem(
    String itemId, {
    required RankTier rankTier,
    required _UnitRole mainCarryRole,
    required double mainCarryMaxMana,
    required bool isApCarry,
    required UnitInstance? mainCarry,
    required UnitInstance? secondaryCarry,
    required UnitInstance? mainTank,
    required Set<String> existingIds,
    required UnitInstance fallback,
  }) {
    final def = ItemsData.byId(itemId);
    if (def == null) return (0, null);
    if (def.isCrown) return (200, fallback);
    final dupPenalty = existingIds.contains(itemId) ? -14.0 : 0.0;
    final isMasterPlus = rankTier.index >= RankTier.master.index;

    // Master+ smart team utility check: value shred/sunder & anti-heal if missing!
    double utilityBonus = 0.0;
    if (isMasterPlus) {
      final hasAntiHeal = existingIds.contains('sunfire') ||
          existingIds.contains('morellonomicon') ||
          existingIds.contains('red_buff');
      final hasShred = existingIds.contains('ionic_spark') ||
          existingIds.contains('statikk_shiv');
      final hasSunder = existingIds.contains('evenshroud') ||
          existingIds.contains('last_whisper');
      if (!hasAntiHeal &&
          (itemId == 'sunfire' ||
              itemId == 'morellonomicon' ||
              itemId == 'red_buff')) {
        utilityBonus += 16.0;
      }
      if (isApCarry && !hasShred && (itemId == 'ionic_spark' || itemId == 'statikk_shiv')) {
        utilityBonus += 18.0;
      }
      if (!isApCarry && !hasSunder && (itemId == 'evenshroud' || itemId == 'last_whisper')) {
        utilityBonus += 18.0;
      }
    }

    if (mainCarry != null && mainCarry.itemIds.length < 3) {
      if (mainCarryRole == _UnitRole.meleeCarry && _meleeCarryBis.contains(itemId)) {
        final bonus = (itemId == 'bloodthirster' ||
                itemId == 'titans_resolve' ||
                itemId == 'steraks_gage' ||
                itemId == 'hand_of_justice' ||
                itemId == 'edge_of_night')
            ? 24.0
            : 12.0;
        return (90.0 + bonus + utilityBonus + dupPenalty, mainCarry);
      }
      if (mainCarryRole == _UnitRole.rangedAd && _adBis.contains(itemId)) {
        final bonus = (itemId == 'infinity_edge' ||
                itemId == 'guinsoo' ||
                itemId == 'last_whisper')
            ? 22.0
            : 10.0;
        return (88.0 + bonus + utilityBonus + dupPenalty, mainCarry);
      }
      if (isApCarry && _apBis.contains(itemId)) {
        double bonus = 10.0;
        if (itemId == 'blue_buff') bonus = mainCarryMaxMana <= 50 ? 25.0 : 8.0;
        if (itemId == 'spear_shojin') bonus = mainCarryMaxMana > 50 ? 25.0 : 12.0;
        if (itemId == 'jeweled_gauntlet' || itemId == 'rabadons') bonus = 22.0;
        return (88.0 + bonus + utilityBonus + dupPenalty, mainCarry);
      }
    }
    if (mainTank != null && mainTank.itemIds.length < 3 && _tankBis.contains(itemId)) {
      double bonus = 10.0;
      if (itemId == 'warmogs' || itemId == 'gargoyle' || itemId == 'sunfire' || itemId == 'bramble_vest') {
        bonus = 20.0;
      }
      // Smart shred/sunder match with main carry damage type!
      if (itemId == 'ionic_spark' && isApCarry) bonus = 24.0;
      if (itemId == 'evenshroud' && !isApCarry) bonus = 24.0;
      return (84.0 + bonus + utilityBonus + dupPenalty, mainTank);
    }
    if (secondaryCarry != null && secondaryCarry.itemIds.length < 3 &&
        (_adBis.contains(itemId) || _apBis.contains(itemId) || _meleeCarryBis.contains(itemId))) {
      return (64.0 + utilityBonus + dupPenalty, secondaryCarry);
    }
    if (_tankBis.contains(itemId) || _adBis.contains(itemId) || _apBis.contains(itemId)) {
      return (40.0 + utilityBonus + dupPenalty, fallback);
    }
    return (18.0 + utilityBonus, fallback);
  }

  /// Picks the highest-value role-appropriate Armory item for a bot.
  static String pickBestArmoryItem(
    PlayerState bot,
    SetDefinition set,
    List<String> options,
    Random rng,
  ) {
    if (options.isEmpty) return 'warmogs';
    final carry = _primaryCarry(bot, set);
    final isAp = carry != null && (set.getChampion(carry.championId)?.ability.isMagic ?? false);
    String best = options.first;
    double bestScore = -1;
    for (final id in options) {
      final def = ItemsData.byId(id);
      if (def == null) continue;
      double s = def.stats.ad * (isAp ? 0.6 : 1.4) +
          def.stats.ap * (isAp ? 1.4 : 0.6) +
          def.stats.hp * 0.08 +
          def.stats.armor * 0.6 +
          def.stats.mr * 0.6 +
          def.stats.attackSpeed * 80;
      if (def.category == ItemCategory.radiant) s += 35;
      if (def.category == ItemCategory.artifact) s += 28;
      if (def.isCrown) s += 90;
      if (s > bestScore) {
        bestScore = s;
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
      final carry = (bot != null && set != null) ? _primaryCarry(bot, set) : null;
      final carryIsAp = carry != null &&
          set != null &&
          (set.getChampion(carry.championId)?.ability.isMagic ?? false);
      final style = bot?.botStyle ?? BotStyle.flex;

      int scoreAug(AugmentDefinition x) {
        int s = switch (x.effectType) {
          AugmentEffectType.extraMaxUnits => 104,
          AugmentEffectType.bonusRadiant => 96,
          AugmentEffectType.prismaticQuest => 92,
          AugmentEffectType.bonusArtifact => 86,
          AugmentEffectType.bonusComponents => 80,
          AugmentEffectType.bonusShadow => 82,
          AugmentEffectType.bonusSupport => 78,
          AugmentEffectType.bonusFryingPan => 84,
          AugmentEffectType.bonusDuplicator => 82,
          AugmentEffectType.bonusPowerSnax => 76,
          AugmentEffectType.bonusSeasonalItem => 80,
          AugmentEffectType.heroBuff => 84,
          AugmentEffectType.hackedDual => 86,
          AugmentEffectType.combatStats => stage >= 3 ? 88 : 74,
          AugmentEffectType.bonusEmblem => 76,
          AugmentEffectType.freeRerollsPerRound => stage <= 2 ? 86 : 64,
          AugmentEffectType.bonusInterestCap => stage <= 2 ? 84 : 56,
          AugmentEffectType.goldNow => stage <= 2 ? 78 : 54,
          AugmentEffectType.xpNow => stage <= 3 ? 72 : 58,
          AugmentEffectType.hpRegenPlayer => (bot != null && bot.hp <= 40) ? 82 : 42,
        };
        // TFT Strategy affinity bonus!
        switch (style) {
          case BotStyle.econ || BotStyle.lossStreak:
            if (x.effectType == AugmentEffectType.bonusInterestCap ||
                x.effectType == AugmentEffectType.goldNow ||
                x.effectType == AugmentEffectType.xpNow) {
              s += 22;
            }
          case BotStyle.reroll || BotStyle.hyperRoll:
            if (x.effectType == AugmentEffectType.freeRerollsPerRound ||
                x.effectType == AugmentEffectType.bonusDuplicator) {
              s += 24;
            }
          case BotStyle.vertical:
            if (x.effectType == AugmentEffectType.bonusEmblem ||
                x.effectType == AugmentEffectType.bonusFryingPan) {
              s += 24;
            }
          case BotStyle.aggro:
            if (x.effectType == AugmentEffectType.combatStats ||
                x.effectType == AugmentEffectType.heroBuff ||
                x.effectType == AugmentEffectType.bonusComponents) {
              s += 18;
            }
          case BotStyle.flex:
            if (x.effectType == AugmentEffectType.bonusComponents ||
                x.effectType == AugmentEffectType.combatStats ||
                x.effectType == AugmentEffectType.extraMaxUnits) {
              s += 12;
            }
        }
        // Huge synergy bonus when augment directly boosts an active/played trait!
        if (x.traitId != null && activeTraitIds.contains(x.traitId)) {
          s += style == BotStyle.vertical ? 44 : 34;
        }
        // Match AD/AP combat augments to primary carry damage profile
        final desc = x.description.toLowerCase();
        if (carry != null) {
          if (carryIsAp && (desc.contains('smpt') || desc.contains('phép') || desc.contains('mana'))) {
            s += 14;
          } else if (!carryIsAp && (desc.contains('smck') || desc.contains('công kích') || desc.contains('tốc đánh'))) {
            s += 14;
          }
        }
        return s;
      }

      final scored = List<AugmentDefinition>.from(pool)
        ..sort((a, b) => scoreAug(b).compareTo(scoreAug(a)));
      final topCount = min(profile.augmentTopChoices, scored.length).clamp(1, scored.length);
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
    final wantRole = (champ?.range ?? 1) <= 1
        ? 'tank'
        : ((champ?.ability.isMagic ?? false) ? 'carry_ap' : 'carry_ad');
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
