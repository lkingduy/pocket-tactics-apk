import 'dart:math';
import '../data/anomalies_powerups_data.dart';
import '../data/augments_data.dart';
import '../data/charms_wisps_data.dart';
import '../data/items_data.dart';
import '../models/augment.dart';
import '../models/item.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';
import 'hex_grid.dart';
import 'shop_manager.dart';
import 'synergy_calculator.dart';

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

  static bool _isHighTier(BotDifficulty d) =>
      d == BotDifficulty.nightmare || d == BotDifficulty.legendary;

  static bool _isSmartTier(BotDifficulty d) =>
      d == BotDifficulty.veryHard || _isHighTier(d);

  static void runPlanningTurn(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Random rng,
  ) {
    if (!bot.alive) return;
    final diff = match.difficulty;

    // 1. Escalating stage bonuses on VeryHard / Nightmare / Legendary (Option A: "AI siêu gắt").
    if (match.stage >= 2 && match.round == 1) {
      switch (diff) {
        case BotDifficulty.veryHard:
          bot.gold += 3;
          ShopManager.addXp(bot, 2);
        case BotDifficulty.nightmare:
          bot.gold += 4;
          ShopManager.addXp(bot, 4);
          if (match.stage == 2 || match.stage == 4) {
            bot.itemBag.add(ItemsData.standardComponentIds[
                rng.nextInt(ItemsData.standardComponentIds.length)]);
          }
        case BotDifficulty.legendary:
          bot.gold += 6;
          ShopManager.addXp(bot, 6);
          if (match.stage == 2 || match.stage == 3 || match.stage == 4) {
            bot.itemBag.add(ItemsData.standardComponentIds[
                rng.nextInt(ItemsData.standardComponentIds.length)]);
          }
          if (match.stage == 4) {
            final radiant = ItemsData.radiantItems;
            if (radiant.isNotEmpty) {
              bot.itemBag.add(radiant[rng.nextInt(radiant.length)].id);
            }
          }
        default:
          break;
      }
    }

    // Extra free rerolls to sustain aggressive tempo on Nightmare/Legendary.
    if (diff == BotDifficulty.nightmare && match.stage >= 3) {
      bot.freeRerolls += 1;
    } else if (diff == BotDifficulty.legendary && match.stage >= 2) {
      bot.freeRerolls += match.stage >= 4 ? 2 : 1;
    }

    // 2. Determine leveling curve, gold reserve & roll-down budgets.
    final isRollDownRound = _isSmartTier(diff) &&
        ((match.stage == 3 && match.round == 2 && (bot.hp <= 78 || _avgStar(bot) < 1.5)) ||
            (match.stage == 4 && (match.round == 1 || match.round == 2)) ||
            (match.stage == 5 && match.round == 1));
    final panicHp = switch (diff) {
      BotDifficulty.legendary => 52,
      BotDifficulty.nightmare => 46,
      BotDifficulty.veryHard => 40,
      _ => 30,
    };

    final (targetLevel, goldReserve, maxRolls) = switch (diff) {
      BotDifficulty.easy => (
          (match.stage + 1).clamp(2, 7),
          0,
          1,
        ),
      BotDifficulty.hard => (
          switch (bot.botStyle) {
            BotStyle.aggro => (match.stage + 3).clamp(3, 9),
            BotStyle.econ => (match.stage + 2).clamp(3, 9),
            BotStyle.reroll => (match.stage + 2).clamp(3, 8),
            BotStyle.flex => (match.stage + 2).clamp(3, 9),
          },
          bot.hp <= 30 ? 0 : (bot.botStyle == BotStyle.econ ? 26 : 16),
          bot.hp <= 30 ? 5 : (bot.botStyle == BotStyle.reroll ? 4 : 3),
        ),
      BotDifficulty.veryHard => (
          _optimalTempoLevel(match.stage, match.round, bot.botStyle),
          (bot.hp <= panicHp || isRollDownRound)
              ? (match.stage <= 3 ? 20 : 10)
              : (match.stage >= 5 ? 10 : 30),
          bot.hp <= panicHp ? 10 : (isRollDownRound ? 9 : 5),
        ),
      BotDifficulty.nightmare => (
          _optimalTempoLevel(match.stage, match.round, bot.botStyle),
          bot.hp <= panicHp
              ? 0
              : (isRollDownRound ? 10 : (match.stage >= 5 ? 10 : (match.stage >= 3 ? 30 : 20))),
          bot.hp <= panicHp ? 16 : (isRollDownRound ? 14 : 7),
        ),
      BotDifficulty.legendary => (
          _optimalTempoLevel(match.stage, match.round, BotStyle.flex),
          bot.hp <= panicHp
              ? 0
              : (isRollDownRound ? 0 : (match.stage >= 6 ? 0 : (match.stage >= 3 ? 30 : 20))),
          bot.hp <= panicHp ? 22 : (isRollDownRound ? 18 : 10),
        ),
    };

    // 3. Pick committed core vertical traits based on current board, chosen, emblems & units.
    final coreTraits = _isSmartTier(diff)
        ? _pickCoreTraits(bot, set)
        : <String>{};

    // Clean obsolete bench units before spending so bots don't bench-lock and hit interest thresholds.
    if (_isSmartTier(diff)) {
      _pruneObsoleteUnits(match, bot, set, coreTraits, aggressive: isRollDownRound || bot.hp <= panicHp);
      _trimBenchForInterest(match, bot, set, coreTraits);
    }

    // Level up smoothly along TFT tempo curve.
    while (bot.level < targetLevel &&
        bot.gold >= goldReserve + 4 &&
        bot.hp > 0) {
      if (diff == BotDifficulty.easy && rng.nextDouble() < 0.55) break;
      bot.gold -= 4;
      ShopManager.addXp(bot, 4);
    }

    // 4. Roll & buy units (core vertical synergies, pairs, 4/5-cost carries, pool denial).
    final luckyChance = switch (diff) {
      BotDifficulty.legendary => 0.50,
      BotDifficulty.nightmare => 0.30,
      BotDifficulty.veryHard => 0.14,
      _ => 0.0,
    };
    int rollsLeft = maxRolls + (diff != BotDifficulty.easy && bot.hp <= panicHp ? 4 : 0);
    while (rollsLeft >= 0) {
      _buyUsefulUnits(match, bot, set, diff, coreTraits, rng);
      if (rollsLeft == 0) break;
      final rollCost = bot.freeRerolls > 0 ? 0 : 2;
      if (diff != BotDifficulty.easy &&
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
      final hack2 = match.activeHackIds.contains('hack_2star_shop');
      final lucky = (match.activeHackIds.contains('hack_lucky_shop') &&
              rng.nextDouble() < 0.28) ||
          (luckyChance > 0 && rng.nextDouble() < luckyChance);
      bot.shop = ShopManager.rollShop(
        bot,
        set,
        match.poolCounts,
        rng,
        hackTwoStarEnabled: hack2,
        hackLuckyShop: lucky,
        currentStage: match.stage,
      );
      rollsLeft--;
      if (_isSmartTier(diff) && bot.benchUnits.length >= PlayerState.maxBenchSize - 1) {
        _pruneObsoleteUnits(match, bot, set, coreTraits, aggressive: true);
      }
    }

    // 5. Optimize board composition (multi-pass local search) & tactical counter-positioning.
    _deployBestBoard(match, bot, set, diff, rng);

    // 6. Trim bench if nearly full.
    if (bot.benchUnits.length >= PlayerState.maxBenchSize - 1) {
      _trimWeakestBench(match, bot, set, coreTraits);
    }

    // 7. Rebalance (free unequip from item holders -> carry/tank) & globally optimal BIS crafting!
    _rebalanceAndEquipItems(bot, set, diff, rng);

    // 8. Use Duplicators smartly (pair / 3-star / high-cost carry).
    if (diff != BotDifficulty.easy && bot.duplicatorCount > 0 && bot.boardUnits.isNotEmpty) {
      _useBotDuplicator(match, bot, set, diff);
    }

    // 9. S12 Charms & S18 Wisps purchase for Hard+.
    if ((set.features.hasCharms || set.features.hasWisps) &&
        !bot.charmBoughtThisRound &&
        bot.offeredShopCharmId != null &&
        diff != BotDifficulty.easy) {
      final charm = CharmsWispsData.byId(bot.offeredShopCharmId);
      if (charm != null && bot.gold >= charm.cost) {
        final worthBuying = charm.effectType == 'gold' ||
            (bot.gold >= goldReserve + charm.cost) ||
            (bot.hp <= 42 && charm.category == 'combat') ||
            (_isHighTier(diff) && charm.cost <= 4 && match.stage >= 3);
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
    if (set.features.hasPowerUps && bot.powerSnaxCount > 0 && bot.boardUnits.isNotEmpty) {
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
    if (stage == 1) return 2;
    if (stage == 2) return round >= 5 ? 5 : 4;
    if (stage == 3) return round >= 5 ? 7 : (round >= 2 ? 6 : 5);
    if (stage == 4) return round >= 1 ? 8 : 7;
    if (stage == 5) return style == BotStyle.reroll ? 8 : 9;
    return 10;
  }

  /// Identifies top 2 committed vertical traits for this bot based on owned units,
  /// Chosen/Headliner bonuses, emblems, and vertical breakpoint depth.
  static Set<String> _pickCoreTraits(PlayerState bot, SetDefinition set) {
    final scores = <String, double>{};
    for (final u in bot.units) {
      final champ = set.getChampion(u.championId);
      if (champ == null) continue;
      final weight = (u.isChosen ? 4.5 : 1.0) +
          (u.starLevel - 1) * 1.4 +
          (champ.cost >= 4 ? 1.8 : (champ.cost == 3 ? 0.6 : 0.0));
      for (final tid in SynergyCalculator.effectiveTraitsOf(u, set)) {
        final tDef = set.getTrait(tid);
        if (tDef == null) continue;
        final verticalBonus = tDef.tiers.isNotEmpty && tDef.tiers.last.count >= 4 ? 1.3 : 1.0;
        scores[tid] = (scores[tid] ?? 0) + weight * verticalBonus;
      }
    }
    // Emblems in bag strongly steer commitment
    for (final iid in bot.itemBag) {
      final t = set.emblemTraitFor(iid);
      if (t != null) {
        scores[t.id] = (scores[t.id] ?? 0) + 6.5;
      }
    }
    final ranked = scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ranked.take(2).map((e) => e.key).toSet();
  }

  static void _pruneObsoleteUnits(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Set<String> coreTraits, {
    required bool aggressive,
  }) {
    if (match.stage <= 2 && bot.benchUnits.length < 7) return;
    final candidates = bot.benchUnits.where((u) {
      if (u.isChosen || u.starLevel >= 3) return false;
      final champ = set.getChampion(u.championId);
      if (champ == null) return false;
      final inCore = SynergyCalculator.effectiveTraitsOf(u, set).any(coreTraits.contains);
      if (u.starLevel == 1 &&
          ShopManager.countCopies(bot, u.championId, 1) == 1 &&
          champ.cost <= (match.stage >= 4 ? 2 : 1) &&
          (!inCore || aggressive)) {
        return true;
      }
      if (aggressive && match.stage >= 4 && u.starLevel == 1 && champ.cost <= 2 && !inCore) {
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
  ) {
    final activeTraits = SynergyCalculator.calculate(bot.boardUnits, set)
        .traits
        .where((t) => t.isActive)
        .map((t) => t.trait.id)
        .toSet();
    final spare = bot.benchUnits
        .where((u) => !u.isChosen && u.starLevel == 1 && ShopManager.countCopies(bot, u.championId, 1) <= 1)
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
  ) {
    final rem = bot.gold % 10;
    if (rem >= 7 && bot.gold < bot.interestCap * 10) {
      final need = 10 - rem;
      final candidates = bot.benchUnits
          .where((u) =>
              !u.isChosen &&
              u.starLevel == 1 &&
              ShopManager.countCopies(bot, u.championId, 1) == 1 &&
              (set.getChampion(u.championId)?.cost ?? 1) <= 2 &&
              !SynergyCalculator.effectiveTraitsOf(u, set).any(coreTraits.contains))
          .toList();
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
    BotDifficulty diff,
  ) {
    final board = List<UnitInstance>.from(bot.boardUnits);
    board.sort((a, b) {
      final ca = set.getChampion(a.championId);
      final cb = set.getChampion(b.championId);
      final copiesA = ShopManager.countCopies(bot, a.championId, a.starLevel);
      final copiesB = ShopManager.countCopies(bot, b.championId, b.starLevel);
      final scoreA = (copiesA == 2 ? 120 : 0) + (ca?.cost ?? 1) * 15 + a.starLevel * 12;
      final scoreB = (copiesB == 2 ? 120 : 0) + (cb?.cost ?? 1) * 15 + b.starLevel * 12;
      return scoreB.compareTo(scoreA);
    });
    if (board.isEmpty) return;
    final top = board.first;
    final topCost = set.getChampion(top.championId)?.cost ?? 1;
    final copies = ShopManager.countCopies(bot, top.championId, top.starLevel);
    if (!_isHighTier(diff) || copies == 2 || topCost >= 4 || match.stage >= 5) {
      ShopManager.useDuplicator(match, bot, top);
    }
  }

  static void _buyUsefulUnits(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    BotDifficulty diff,
    Set<String> coreTraits,
    Random rng,
  ) {
    final synResult = SynergyCalculator.calculate(bot.boardUnits, set);
    final activeTraitIds = synResult.traits.map((t) => t.trait.id).toSet();
    final ownedCounts = <String, int>{};
    for (final u in bot.units) {
      ownedCounts[u.championId] = (ownedCounts[u.championId] ?? 0) + 1;
    }

    // Pool denial: Nightmare/Legendary actively contest human's carry when rich or human has pair/2-star!
    final contestedIds = <String>{};
    if (_isHighTier(diff) && bot.benchUnits.length < 7) {
      final human = match.human;
      for (final u in human.boardUnits) {
        final c = set.getChampion(u.championId);
        if (c == null) continue;
        final isHighThreat = (c.cost >= 4 && (u.itemIds.length >= 2 || u.starLevel >= 2)) ||
            (diff == BotDifficulty.legendary && c.cost >= 3 && ShopManager.countCopies(human, u.championId, 2) >= 2);
        if (isHighThreat && bot.gold >= (diff == BotDifficulty.legendary ? 24 : 40)) {
          contestedIds.add(u.championId);
        }
      }
    }

    for (int i = 0; i < bot.shop.length; i++) {
      final slot = bot.shop[i];
      if (slot.isEmpty || bot.gold < slot.cost) continue;
      final champ = set.getChampion(slot.championId!);
      if (champ == null) continue;

      final needBody = ShopManager.usedTeamSlots(bot, set) < bot.maxTeamSlots;
      final copies = ownedCounts[champ.id] ?? 0;

      if (diff == BotDifficulty.easy) {
        if (needBody || (copies >= 1 && rng.nextDouble() < 0.45)) {
          if (ShopManager.buySlot(match, bot, set, i)) {
            ownedCounts[champ.id] = copies + 1;
          }
        }
        continue;
      }

      final matchesActive = champ.traits.any(activeTraitIds.contains);
      final matchesCore = champ.traits.any(coreTraits.contains);
      final isUpgrade = copies >= 1;
      final isCarryTier = champ.cost >= 4 || champ.isDragon;
      final isChosenUpgrade = slot.isChosen && (matchesCore || champ.cost >= match.stage.clamp(1, 4));
      final willMerge = ShopManager.predictedMergeStar(bot, slot) > 0;
      final isDenial = contestedIds.contains(champ.id) && (ownedCounts[champ.id] ?? 0) == 0;
      final chaseThreeStar = _isSmartTier(diff) && champ.cost >= 3 && matchesCore && copies >= 2;

      final shouldBuy = _isSmartTier(diff)
          ? (willMerge ||
              needBody ||
              isChosenUpgrade ||
              chaseThreeStar ||
              (isUpgrade && (matchesCore || matchesActive || champ.cost >= 3 || match.stage <= 2)) ||
              (matchesCore && (champ.cost >= (match.stage - 1).clamp(1, 4) || bot.gold >= 24)) ||
              (matchesActive && champ.cost >= match.stage.clamp(1, 4) && bot.benchUnits.length < 7) ||
              (isCarryTier && bot.benchUnits.length < 7) ||
              isDenial)
          : (willMerge || needBody || isUpgrade || matchesActive || champ.cost >= 3 || slot.isChosen);

      if (shouldBuy) {
        if (ShopManager.buySlot(match, bot, set, i)) {
          ownedCounts[champ.id] = copies + 1;
        }
      }
    }
  }

  /// Evaluates total board combat + vertical synergy + role balance strength.
  static double _scoreBoard(List<UnitInstance> board, SetDefinition set) {
    final syn = SynergyCalculator.calculate(board, set);
    double score = 0;
    for (final t in syn.traits) {
      if (t.isActive) {
        score += switch (t.activeTier?.tier) {
          'prismatic' => 170,
          'gold' => 95,
          'silver' => 52,
          _ => 26,
        };
      } else if (t.trait.tiers.isNotEmpty) {
        final nextNeed = t.trait.tiers.first.count;
        if (nextNeed - t.count == 1) score += 6;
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
        3 => 4.8,
        2 => 2.25,
        _ => 1.0,
      };
      score += (c?.cost ?? 1) * 11.5 * starPower;
      if (u.isChosen) score += 34;
      if (c?.isDragon ?? false) score += 28;
      score += u.itemIds.length * 12;
      if (u.anomalyId != null) score += 26;
      if (u.powerUpId != null) score += 24;
    }
    // Encourage healthy frontline/backline ratio on boards of 4+ units
    if (board.length >= 4) {
      if (frontline == 0) score -= 45;
      if (backline == 0) score -= 35;
      if (frontline >= 2 && backline >= 2) score += 18;
    }
    return score;
  }

  static void _deployBestBoard(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    BotDifficulty diff,
    Random rng,
  ) {
    final all = List<UnitInstance>.from(bot.units);
    all.sort((a, b) {
      final ca = set.getChampion(a.championId);
      final cb = set.getChampion(b.championId);
      final mult = diff == BotDifficulty.legendary
          ? 1.55
          : (_isSmartTier(diff) ? 1.40 : 1.0);
      final sa = (ca?.cost ?? 1) * 13 * mult +
          a.starLevel * 26 +
          (a.isChosen ? 36 : 0) +
          ((ca?.isDragon ?? false) ? 38 : 0) +
          a.itemIds.length * 9;
      final sb = (cb?.cost ?? 1) * 13 * mult +
          b.starLevel * 26 +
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

    // Multi-pass 1-swap local search for VeryHard / Nightmare / Legendary!
    if (_isSmartTier(diff) && chosenBoard.isNotEmpty && chosenBench.isNotEmpty) {
      double bestScore = _scoreBoard(chosenBoard, set);
      final maxPasses = _isHighTier(diff) ? 3 : 2;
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
            final candScore = _scoreBoard(chosenBoard, set);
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

    for (final u in bot.units) {
      u.boardRow = null;
      u.boardCol = null;
      u.benchIndex = null;
    }

    // Utilize S2 Elemental Hexes, S10 Spotlight Hexes & S17 God Hexes!
    final useSpotlights = (set.mechanic == SetMechanic.headliner ||
            set.features.hasElementalHexes ||
            set.features.hasGodsRealm) &&
        diff != BotDifficulty.easy;
    final availableSpots = useSpotlights
        ? List<List<int>>.from(match.spotlightHexes)
        : <List<int>>[];
    final placed = <HexCoord>{};

    // Counter-positioning for Nightmare / Legendary: scout human carry, assassins & hooks!
    bool flipCorner = false;
    if (_isHighTier(diff)) {
      final h = match.human;
      final rightThreats = h.boardUnits.where((u) {
        final c = set.getChampion(u.championId);
        final isThreat = (c?.traits.contains('assassin') ?? false) ||
            (c?.traits.contains('shade') ?? false) ||
            (u.itemIds.length >= 2) ||
            (c?.cost ?? 1) >= 4;
        return isThreat && (u.boardCol ?? 3) >= 4;
      }).length;
      final leftThreats = h.boardUnits.where((u) {
        final c = set.getChampion(u.championId);
        final isThreat = (c?.traits.contains('assassin') ?? false) ||
            (c?.traits.contains('shade') ?? false) ||
            (u.itemIds.length >= 2) ||
            (c?.cost ?? 1) >= 4;
        return isThreat && (u.boardCol ?? 3) <= 2;
      }).length;
      flipCorner = rightThreats > leftThreats;
    }

    final frontOrder = diff == BotDifficulty.easy
        ? ([0, 1, 2, 3, 4, 5, 6]..shuffle(rng))
        : [3, 2, 4, 1, 5, 0, 6];
    // Put main carry in safe corner, weakest backliner as bait on opposite corner!
    final backOrder = _isSmartTier(diff)
        ? (flipCorner ? [6, 0, 5, 1, 4, 2, 3] : [0, 6, 1, 5, 2, 4, 3])
        : [3, 2, 4, 1, 5, 0, 6];
    int frontIdx = 0;
    int backIdx = 0;

    // Sort tanks so Gargoyle Stoneplate tank takes center frontline first; carries get safe corner first.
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
        (_isSmartTier(diff) && rangedUnits.length >= 2) ? rangedUnits.last : null;

    for (final u in sortedBoard) {
      final champ = set.getChampion(u.championId);
      final isCarry = (u.isChosen || (champ?.cost ?? 1) >= 4 || u.itemIds.isNotEmpty);

      if (availableSpots.isNotEmpty && isCarry && u != baitUnit) {
        final spot = availableSpots.removeAt(0);
        final coord = HexCoord(spot[0], spot[1]);
        if (!placed.contains(coord)) {
          u.boardRow = coord.row;
          u.boardCol = coord.col;
          placed.add(coord);
          continue;
        }
      }

      HexCoord coord;
      if (u == baitUnit) {
        coord = HexCoord(HexGrid.playerMaxRow, flipCorner ? 0 : 6);
      } else if ((champ?.range ?? 1) <= 1) {
        coord = HexCoord(
          frontIdx < 7 ? HexGrid.playerMinRow : HexGrid.playerMinRow + 1,
          frontOrder[frontIdx % frontOrder.length],
        );
        frontIdx++;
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
    return c.cost * 14 +
        u.starLevel * 22 +
        (u.isChosen ? 28 : 0) +
        (c.isDragon ? 30 : 0) +
        (c.range > 1 ? 12 : 0) +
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
    final tanks = bot.boardUnits
        .where((u) => (set.getChampion(u.championId)?.range ?? 1) <= 1)
        .toList()
      ..sort((a, b) {
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        final sa = (ca?.hp ?? 500) * a.starLevel + (ca?.cost ?? 1) * 90;
        final sb = (cb?.hp ?? 500) * b.starLevel + (cb?.cost ?? 1) * 90;
        return sb.compareTo(sa);
      });
    return tanks.isEmpty ? null : tanks.first;
  }

  /// Unequips items from low-value item holders onto upgraded carries/tanks, then crafts
  /// globally optimal BIS completed items from component pairs and assigns every item by role.
  static void _rebalanceAndEquipItems(
    PlayerState bot,
    SetDefinition set,
    BotDifficulty diff,
    Random rng,
  ) {
    if (bot.boardUnits.isEmpty) return;

    if (diff == BotDifficulty.easy) {
      if (bot.itemBag.isEmpty) return;
      final bagCopy = List<String>.from(bot.itemBag);
      for (final itemId in bagCopy) {
        if (ItemsData.isConsumable(itemId)) continue;
        final target = bot.boardUnits[rng.nextInt(bot.boardUnits.length)];
        ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
      }
      return;
    }

    final tanks = bot.boardUnits
        .where((u) => (set.getChampion(u.championId)?.range ?? 1) <= 1)
        .toList()
      ..sort((a, b) {
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        final sa = (ca?.hp ?? 500) * a.starLevel + (ca?.cost ?? 1) * 85;
        final sb = (cb?.hp ?? 500) * b.starLevel + (cb?.cost ?? 1) * 85;
        return sb.compareTo(sa);
      });
    final carries = bot.boardUnits
        .where((u) => (set.getChampion(u.championId)?.range ?? 1) > 1)
        .toList()
      ..sort((a, b) => _carryPriorityScore(b, set).compareTo(_carryPriorityScore(a, set)));

    final mainCarry = carries.isNotEmpty ? carries.first : _primaryCarry(bot, set);
    final secondaryCarry = carries.length >= 2 ? carries[1] : null;
    final mainTank = tanks.isNotEmpty ? tanks.first : null;

    // Free item unequip & transfer from item holders (bench units OR low-cost placeholders) to carry/tank!
    if (_isSmartTier(diff) && (mainCarry != null || mainTank != null)) {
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
      // Pull loose components off mainCarry/mainTank into bag so we can craft optimal BIS completed pairs!
      if (_isHighTier(diff)) {
        for (final u in [mainCarry, mainTank]) {
          if (u == null) continue;
          for (int idx = u.itemIds.length - 1; idx >= 0; idx--) {
            final def = ItemsData.byId(u.itemIds[idx]);
            if (def != null && def.isComponent) {
              ShopManager.unequipItemFromUnit(bot, u, idx);
            }
          }
        }
      }
    }

    if (bot.itemBag.isEmpty) return;

    final isApCarry = mainCarry != null &&
        (set.getChampion(mainCarry.championId)?.ability.isMagic ?? false);

    // 1. Smart global BIS crafting from component pairs on VeryHard / Nightmare / Legendary!
    if (_isSmartTier(diff)) {
      // Place Tactician's Crown / radiant / artifact / seasonal exclusives on best role unit first!
      final specials = bot.itemBag
          .where((id) {
            final def = ItemsData.byId(id);
            return def != null && !def.isConsumable && (def.isSpecialTier || def.isCrown || def.isEmblem);
          })
          .toList();
      for (final itemId in specials) {
        final def = ItemsData.byId(itemId)!;
        final tanky = def.stats.hp + def.stats.armor * 6 + def.stats.mr * 6 >
            (def.stats.ad + def.stats.ap) * 8;
        final target = def.isCrown
            ? bot.boardUnits.firstWhere((u) => u.itemIds.length < 3, orElse: () => bot.boardUnits.first)
            : (tanky && mainTank != null && mainTank.itemIds.length < 3)
                ? mainTank
                : (mainCarry != null && mainCarry.itemIds.length < 3)
                    ? mainCarry
                    : bot.boardUnits.firstWhere((u) => u.itemIds.length < 3,
                        orElse: () => bot.boardUnits.first);
        if (target.itemIds.length < 3) {
          ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
        }
      }

      // Score ALL component pairs globally and craft the highest-value BIS item iteratively!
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
            final (score, target) = _scoreCraftedItem(
              res.id,
              isApCarry: isApCarry,
              mainCarry: mainCarry,
              secondaryCarry: secondaryCarry,
              mainTank: mainTank,
              existingIds: existingIds,
              fallback: bot.boardUnits.first,
            );
            if (score > bestScore && target != null && target.itemIds.length < 3) {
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

    // 2. Equip remaining non-consumable items (components / completed) onto best role fit.
    const tankComps = {'vest', 'cloak', 'belt'};
    final bagCopy = List<String>.from(bot.itemBag);
    for (final itemId in bagCopy) {
      if (ItemsData.isConsumable(itemId)) continue;
      final item = ItemsData.byId(itemId);
      final isTankItem = tankComps.contains(itemId) ||
          _tankBis.contains(itemId) ||
          (item != null && !item.isComponent && item.stats.armor + item.stats.hp > 320);

      UnitInstance? target;
      if (isTankItem && tanks.isNotEmpty) {
        target = tanks.where((u) => u.itemIds.length < 3).firstOrNull;
      } else if (carries.isNotEmpty) {
        target = carries.where((u) => u.itemIds.length < 3).firstOrNull;
      }
      target ??= bot.boardUnits.where((u) => u.itemIds.length < 3).firstOrNull;
      if (target != null) {
        ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
      }
    }
  }

  static (double, UnitInstance?) _scoreCraftedItem(
    String itemId, {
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

    if (mainCarry != null && mainCarry.itemIds.length < 3) {
      if (!isApCarry && _adBis.contains(itemId)) {
        final bonus = (itemId == 'infinity_edge' || itemId == 'guinsoo' || itemId == 'last_whisper') ? 22.0 : 10.0;
        return (88.0 + bonus + dupPenalty, mainCarry);
      }
      if (isApCarry && _apBis.contains(itemId)) {
        final bonus = (itemId == 'spear_shojin' || itemId == 'jeweled_gauntlet' || itemId == 'rabadons') ? 22.0 : 10.0;
        return (88.0 + bonus + dupPenalty, mainCarry);
      }
    }
    if (mainTank != null && mainTank.itemIds.length < 3 && _tankBis.contains(itemId)) {
      final bonus = (itemId == 'warmogs' || itemId == 'gargoyle' || itemId == 'sunfire' || itemId == 'bramble_vest') ? 20.0 : 10.0;
      return (84.0 + bonus + dupPenalty, mainTank);
    }
    if (secondaryCarry != null && secondaryCarry.itemIds.length < 3 &&
        (_adBis.contains(itemId) || _apBis.contains(itemId))) {
      return (62.0 + dupPenalty, secondaryCarry);
    }
    if (_tankBis.contains(itemId) || _adBis.contains(itemId) || _apBis.contains(itemId)) {
      return (40.0 + dupPenalty, fallback);
    }
    return (18.0, fallback);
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
    BotDifficulty diff,
    Random rng, {
    int seasonNumber = 6,
  }) {
    final pool = AugmentsData.forSeasonTier(seasonNumber, tier);
    if (_isSmartTier(diff)) {
      final scored = List<AugmentDefinition>.from(pool)
        ..sort((a, b) {
          int rank(AugmentDefinition x) => switch (x.effectType) {
                AugmentEffectType.extraMaxUnits => 100,
                AugmentEffectType.bonusRadiant => 94,
                AugmentEffectType.prismaticQuest => 90,
                AugmentEffectType.bonusArtifact => 84,
                AugmentEffectType.bonusComponents => 78,
                AugmentEffectType.combatStats => 75,
                AugmentEffectType.bonusEmblem => 72,
                AugmentEffectType.freeRerollsPerRound => 66,
                AugmentEffectType.bonusInterestCap => 62,
                _ => 40,
              };
          return rank(b).compareTo(rank(a));
        });
      final topCount = diff == BotDifficulty.legendary
          ? min(3, scored.length)
          : (diff == BotDifficulty.nightmare ? min(4, scored.length) : min(6, scored.length));
      return scored[rng.nextInt(topCount)];
    }
    return pool[rng.nextInt(pool.length)];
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
