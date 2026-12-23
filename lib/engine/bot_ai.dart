import 'dart:math';
import '../data/anomalies_powerups_data.dart';
import '../data/augments_data.dart';
import '../data/charms_wisps_data.dart';
import '../data/items_data.dart';
import '../models/augment.dart';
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
  };

  static bool _isHighTier(BotDifficulty d) =>
      d == BotDifficulty.nightmare || d == BotDifficulty.legendary;

  static void runPlanningTurn(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Random rng,
  ) {
    if (!bot.alive) return;
    final diff = match.difficulty;

    // 1. Leveling & Econ curve tailored to Difficulty (up to Level 10).
    //    Nightmare & Legendary are 100% FAIR: ZERO free gold, XP, items, or stat buffs!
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
          bot.botStyle == BotStyle.econ ? 30 : 18,
          bot.botStyle == BotStyle.reroll ? 3 : 2,
        ),
      BotDifficulty.veryHard => (
          (match.stage + 3).clamp(4, 10),
          match.stage >= 4 ? 10 : 28,
          bot.hp < 40 ? 6 : 4,
        ),
      BotDifficulty.nightmare => (
          _optimalTempoLevel(match.stage, match.round, bot.botStyle),
          bot.hp <= 30 ? 0 : (match.stage >= 5 ? 10 : (match.stage >= 3 ? 50 : 20)),
          bot.hp <= 30 ? 10 : 5,
        ),
      BotDifficulty.legendary => (
          _optimalTempoLevel(match.stage, match.round, BotStyle.flex),
          bot.hp <= 38 ? 0 : (match.stage >= 6 ? 0 : (match.stage >= 3 ? 50 : 30)),
          bot.hp <= 38 ? 14 : 7,
        ),
    };

    // Keep legacy veryHard boost only on veryHard; Nightmare & Legendary stay 100% fair!
    if (diff == BotDifficulty.veryHard && match.stage >= 2 && match.round == 1) {
      bot.gold += 3;
      ShopManager.addXp(bot, 2);
    }

    // Legendary sells unneeded bench 1-stars to cross a 10g interest threshold before spending.
    if (diff == BotDifficulty.legendary) {
      _trimBenchForInterest(match, bot, set);
    }

    // Level up smoothly along TFT tempo curve.
    while (bot.level < targetLevel &&
        bot.gold >= goldReserve + 4 &&
        bot.hp > 0) {
      if (diff == BotDifficulty.easy && rng.nextDouble() < 0.55) break;
      bot.gold -= 4;
      ShopManager.addXp(bot, 4);
    }

    // 2. Roll & buy units (smart synergy, upgrades, pairs, pool denial).
    final panicHp = diff == BotDifficulty.legendary ? 38 : 30;
    int rollsLeft = maxRolls + (diff != BotDifficulty.easy && bot.hp <= panicHp ? 3 : 0);
    while (rollsLeft >= 0) {
      _buyUsefulUnits(match, bot, set, diff, rng);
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
      final lucky = match.activeHackIds.contains('hack_lucky_shop') &&
          rng.nextDouble() < 0.25;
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
    }

    // 3. Optimize board composition & positioning (including Elemental/Spotlight/God Hexes!).
    _deployBestBoard(match, bot, set, diff, rng);

    // 4. Trim bench if nearly full.
    if (bot.benchUnits.length >= PlayerState.maxBenchSize - 1) {
      _trimWeakestBench(match, bot, set);
    }

    // 5. Equip items (Easy = random, Hard = carry, VeryHard+ = BIS Crafting & Role Matching!).
    _equipItems(bot, set, diff, rng);

    // 6. Use Duplicators smartly (pair/3-star/high-cost carry).
    if (diff != BotDifficulty.easy && bot.duplicatorCount > 0 && bot.boardUnits.isNotEmpty) {
      _useBotDuplicator(match, bot, set, diff);
    }

    // 7. S12 Charms & S18 Wisps purchase for Nightmare/Legendary (and occasionally Hard/VeryHard).
    if ((set.features.hasCharms || set.features.hasWisps) &&
        !bot.charmBoughtThisRound &&
        bot.offeredShopCharmId != null &&
        diff != BotDifficulty.easy) {
      final charm = CharmsWispsData.byId(bot.offeredShopCharmId);
      if (charm != null && bot.gold >= charm.cost) {
        final worthBuying = charm.effectType == 'gold' ||
            (bot.gold >= goldReserve + charm.cost) ||
            (bot.hp <= 35 && charm.category == 'combat') ||
            (_isHighTier(diff) && charm.cost <= 3 && match.stage >= 3);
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

    // 8. S15 Power Snax auto-assign on strongest carry.
    if (set.features.hasPowerUps && bot.powerSnaxCount > 0 && bot.boardUnits.isNotEmpty) {
      final target = _primaryCarry(bot, set);
      if (target != null && target.powerUpId == null) {
        final pu = _pickBestEnhancement(target, set, AnomaliesPowerUpsData.powerUps);
        target.powerUpId = pu.id;
        bot.powerSnaxCount--;
      }
    }
  }

  static int _optimalTempoLevel(int stage, int round, BotStyle style) {
    if (stage == 1) return 2;
    if (stage == 2) return round >= 5 ? 5 : 4;
    if (stage == 3) return round >= 5 ? 7 : 6;
    if (stage == 4) return round >= 2 ? 8 : 7;
    if (stage == 5) return style == BotStyle.reroll ? 8 : 9;
    return 10;
  }

  static void _trimWeakestBench(MatchState match, PlayerState bot, SetDefinition set) {
    final activeTraits = SynergyCalculator.calculate(bot.boardUnits, set)
        .traits
        .where((t) => t.isActive)
        .map((t) => t.trait.id)
        .toSet();
    final spare = bot.benchUnits
        .where((u) => u.starLevel == 1 && ShopManager.countCopies(bot, u.championId, 1) <= 1)
        .toList()
      ..sort((a, b) {
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        final sa = (ca?.cost ?? 1) * 10 +
            ((ca?.traits.any(activeTraits.contains) ?? false) ? 12 : 0);
        final sb = (cb?.cost ?? 1) * 10 +
            ((cb?.traits.any(activeTraits.contains) ?? false) ? 12 : 0);
        return sa.compareTo(sb);
      });
    if (spare.isNotEmpty) {
      ShopManager.sellUnit(match, bot, set, spare.first);
    }
  }

  static void _trimBenchForInterest(MatchState match, PlayerState bot, SetDefinition set) {
    final rem = bot.gold % 10;
    if (rem >= 7 && bot.gold < bot.interestCap * 10) {
      final need = 10 - rem;
      final candidates = bot.benchUnits
          .where((u) =>
              u.starLevel == 1 &&
              ShopManager.countCopies(bot, u.championId, 1) == 1 &&
              (set.getChampion(u.championId)?.cost ?? 1) <= 2)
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
      final scoreA = (copiesA == 2 ? 100 : 0) + (ca?.cost ?? 1) * 12 + a.starLevel * 10;
      final scoreB = (copiesB == 2 ? 100 : 0) + (cb?.cost ?? 1) * 12 + b.starLevel * 10;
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
    Random rng,
  ) {
    final synResult = SynergyCalculator.calculate(bot.boardUnits, set);
    final activeTraitIds = synResult.traits.map((t) => t.trait.id).toSet();
    final ownedCounts = <String, int>{};
    for (final u in bot.units) {
      ownedCounts[u.championId] = (ownedCounts[u.championId] ?? 0) + 1;
    }

    // Subtle fair pool denial for Legendary: contest human's 4/5/7-cost carry if rich.
    final contestedIds = <String>{};
    if (diff == BotDifficulty.legendary && bot.gold >= 50 && bot.benchUnits.length < 7) {
      final human = match.human;
      for (final u in human.boardUnits) {
        final c = set.getChampion(u.championId);
        if (c != null && c.cost >= 4 && u.itemIds.length >= 2) {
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

      final matchesTrait = champ.traits.any(activeTraitIds.contains);
      final isUpgrade = copies >= 1;
      final isStrong = champ.cost >= (_isHighTier(diff) ? 4 : (diff == BotDifficulty.veryHard ? 4 : 3)) ||
          champ.isDragon ||
          slot.isChosen;
      final willMerge = ShopManager.predictedMergeStar(bot, slot) > 0;
      final isDenial = contestedIds.contains(champ.id) && (ownedCounts[champ.id] ?? 0) == 0;

      // For Nightmare/Legendary, only buy units that genuinely improve synergy, upgrade, or power!
      final shouldBuy = _isHighTier(diff)
          ? (willMerge ||
              needBody ||
              (isUpgrade && (matchesTrait || champ.cost >= 3 || match.stage <= 2)) ||
              (matchesTrait && (champ.cost >= match.stage.clamp(1, 4) || bot.gold >= 30)) ||
              (isStrong && bot.benchUnits.length < 7) ||
              isDenial)
          : (willMerge || needBody || isUpgrade || matchesTrait || isStrong);

      if (shouldBuy) {
        if (ShopManager.buySlot(match, bot, set, i)) {
          ownedCounts[champ.id] = copies + 1;
        }
      }
    }
  }

  /// Evaluates total board combat + synergy strength (used by Nightmare & Legendary).
  static double _scoreBoard(List<UnitInstance> board, SetDefinition set) {
    final syn = SynergyCalculator.calculate(board, set);
    double score = 0;
    for (final t in syn.traits) {
      if (t.isActive) {
        score += switch (t.activeTier?.tier) {
          'prismatic' => 115,
          'gold' => 65,
          'silver' => 38,
          _ => 22,
        };
      }
    }
    for (final u in board) {
      final c = set.getChampion(u.championId);
      final starPower = switch (u.starLevel) {
        3 => 4.2,
        2 => 2.15,
        _ => 1.0,
      };
      score += (c?.cost ?? 1) * 10.5 * starPower;
      if (u.isChosen) score += 28;
      if (c?.isDragon ?? false) score += 24;
      score += u.itemIds.length * 10;
      if (u.anomalyId != null) score += 22;
      if (u.powerUpId != null) score += 20;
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
          ? 1.45
          : (diff == BotDifficulty.nightmare || diff == BotDifficulty.veryHard ? 1.35 : 1.0);
      final sa = (ca?.cost ?? 1) * 12 * mult +
          a.starLevel * 24 +
          (a.isChosen ? 32 : 0) +
          ((ca?.isDragon ?? false) ? 34 : 0) +
          a.itemIds.length * 7;
      final sb = (cb?.cost ?? 1) * 12 * mult +
          b.starLevel * 24 +
          (b.isChosen ? 32 : 0) +
          ((cb?.isDragon ?? false) ? 34 : 0) +
          b.itemIds.length * 7;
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

    // Legendary runs 1-swap local search to maximize real synergy breakpoints + board score!
    if (diff == BotDifficulty.legendary &&
        chosenBoard.isNotEmpty &&
        chosenBench.isNotEmpty) {
      double bestScore = _scoreBoard(chosenBoard, set);
      for (int bi = 0; bi < chosenBench.length; bi++) {
        final benchU = chosenBench[bi];
        final bSlots = set.getChampion(benchU.championId)?.slots ?? 1;
        for (int i = 0; i < chosenBoard.length; i++) {
          final boardU = chosenBoard[i];
          final uSlots = set.getChampion(boardU.championId)?.slots ?? 1;
          if (usedSlots - uSlots + bSlots > bot.maxTeamSlots) continue;
          chosenBoard[i] = benchU;
          final candScore = _scoreBoard(chosenBoard, set);
          if (candScore > bestScore + 1.0) {
            bestScore = candScore;
            chosenBench[bi] = boardU;
            usedSlots = usedSlots - uSlots + bSlots;
            break;
          } else {
            chosenBoard[i] = boardU;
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
    final useSpotlights = (set.mechanic == SetMechanic.headliner ||
            set.features.hasElementalHexes ||
            set.features.hasGodsRealm) &&
        diff != BotDifficulty.easy;
    final availableSpots = useSpotlights
        ? List<List<int>>.from(match.spotlightHexes)
        : <List<int>>[];
    final placed = <HexCoord>{};

    // Counter-positioning for Legendary: inspect human opponent's assassin/carry side!
    bool flipCorner = false;
    if (diff == BotDifficulty.legendary) {
      final h = match.human;
      final rightThreats = h.boardUnits.where((u) => (u.boardCol ?? 3) >= 4).length;
      final leftThreats = h.boardUnits.where((u) => (u.boardCol ?? 3) <= 2).length;
      flipCorner = rightThreats > leftThreats;
    }

    final frontOrder = diff == BotDifficulty.easy
        ? ([0, 1, 2, 3, 4, 5, 6]..shuffle(rng))
        : [3, 2, 4, 1, 5, 0, 6];
    final backOrder = (diff == BotDifficulty.veryHard || _isHighTier(diff))
        ? (flipCorner ? [6, 0, 5, 1, 4, 2, 3] : [0, 6, 1, 5, 2, 4, 3])
        : [3, 2, 4, 1, 5, 0, 6];
    int frontIdx = 0;
    int backIdx = 0;

    // Sort so Gargoyle tank grabs solo center hex first!
    chosenBoard.sort((a, b) {
      final ga = a.itemIds.any((id) => id.contains('gargoyle')) ? 1 : 0;
      final gb = b.itemIds.any((id) => id.contains('gargoyle')) ? 1 : 0;
      if (ga != gb) return gb.compareTo(ga);
      return 0;
    });

    for (final u in chosenBoard) {
      final champ = set.getChampion(u.championId);
      final isCarry = (u.isChosen || (champ?.cost ?? 1) >= 4 || u.itemIds.isNotEmpty);

      if (availableSpots.isNotEmpty && isCarry) {
        final spot = availableSpots.removeAt(0);
        final coord = HexCoord(spot[0], spot[1]);
        if (!placed.contains(coord)) {
          u.boardRow = coord.row;
          u.boardCol = coord.col;
          placed.add(coord);
          continue;
        }
      }

      final isFront = (champ?.range ?? 1) <= 1;
      HexCoord coord;
      if (isFront) {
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

  static UnitInstance? _primaryCarry(PlayerState bot, SetDefinition set) {
    final carries = bot.boardUnits.toList()
      ..sort((a, b) {
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        final sa = (ca?.cost ?? 1) * 12 + a.starLevel * 18 + (a.isChosen ? 22 : 0) + ((ca?.range ?? 1) > 1 ? 8 : 0);
        final sb = (cb?.cost ?? 1) * 12 + b.starLevel * 18 + (b.isChosen ? 22 : 0) + ((cb?.range ?? 1) > 1 ? 8 : 0);
        return sb.compareTo(sa);
      });
    return carries.isEmpty ? null : carries.first;
  }

  static UnitInstance? _primaryTank(PlayerState bot, SetDefinition set) {
    final tanks = bot.boardUnits
        .where((u) => (set.getChampion(u.championId)?.range ?? 1) <= 1)
        .toList()
      ..sort((a, b) => ((set.getChampion(b.championId)?.hp ?? 500) * b.starLevel)
          .compareTo((set.getChampion(a.championId)?.hp ?? 500) * a.starLevel));
    return tanks.isEmpty ? null : tanks.first;
  }

  static void _equipItems(
    PlayerState bot,
    SetDefinition set,
    BotDifficulty diff,
    Random rng,
  ) {
    if (bot.itemBag.isEmpty || bot.boardUnits.isEmpty) return;

    if (diff == BotDifficulty.easy) {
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
      ..sort((a, b) => ((set.getChampion(b.championId)?.hp ?? 500) * b.starLevel)
          .compareTo((set.getChampion(a.championId)?.hp ?? 500) * a.starLevel));
    final carries = bot.boardUnits
        .where((u) => (set.getChampion(u.championId)?.range ?? 1) > 1)
        .toList()
      ..sort((a, b) => ((set.getChampion(b.championId)?.cost ?? 1) * 10 + b.starLevel * 14)
          .compareTo((set.getChampion(a.championId)?.cost ?? 1) * 10 + a.starLevel * 14));

    // Nightmare & Legendary proactively craft BIS completed items from component pairs first!
    if (_isHighTier(diff)) {
      final mainCarry = carries.isNotEmpty ? carries.first : _primaryCarry(bot, set);
      final mainTank = tanks.isNotEmpty ? tanks.first : null;
      final isApCarry = mainCarry != null &&
          (set.getChampion(mainCarry.championId)?.ability.isMagic ?? false);

      // 1. Place Radiant/Artifact/Shadow/Seasonal exclusive items on best role unit first!
      final specials = bot.itemBag
          .where((id) => ItemsData.byId(id)?.isSpecialTier ?? false)
          .toList();
      for (final itemId in specials) {
        final def = ItemsData.byId(itemId)!;
        final tanky = def.stats.hp + def.stats.armor * 6 + def.stats.mr * 6 >
            (def.stats.ad + def.stats.ap) * 8;
        final target = (tanky && mainTank != null && mainTank.itemIds.length < 3)
            ? mainTank
            : (mainCarry != null && mainCarry.itemIds.length < 3)
                ? mainCarry
                : bot.boardUnits.firstWhere((u) => u.itemIds.length < 3,
                    orElse: () => bot.boardUnits.first);
        ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
      }

      // 2. Pair components into BIS items directly!
      bool crafted = true;
      while (crafted) {
        crafted = false;
        final comps = bot.itemBag
            .where((id) => ItemsData.byId(id)?.isComponent ?? false)
            .toList();
        for (int i = 0; i < comps.length && !crafted; i++) {
          for (int j = i + 1; j < comps.length && !crafted; j++) {
            final res = ItemsData.combineItems(comps[i], comps[j]);
            if (res == null) continue;
            final wantTank = _tankBis.contains(res.id) && mainTank != null && mainTank.itemIds.length < 3;
            final wantAp = isApCarry && _apBis.contains(res.id) && mainCarry.itemIds.length < 3;
            final wantAd = !isApCarry && mainCarry != null && _adBis.contains(res.id) && mainCarry.itemIds.length < 3;
            if (wantTank || wantAp || wantAd || res.isCrown) {
              bot.itemBag.remove(comps[i]);
              bot.itemBag.remove(comps[j]);
              final target = wantTank
                  ? mainTank
                  : (wantAp || wantAd)
                      ? mainCarry
                      : bot.boardUnits.first;
              ShopManager.equipItemOnUnit(bot, target, res.id, fromBag: false);
              crafted = true;
            }
          }
        }
      }
    }

    const tankComps = {'vest', 'cloak', 'belt'};
    final bagCopy = List<String>.from(bot.itemBag);
    for (final itemId in bagCopy) {
      if (ItemsData.isConsumable(itemId)) continue;
      final item = ItemsData.byId(itemId);
      final isTankItem = tankComps.contains(itemId) ||
          _tankBis.contains(itemId) ||
          (item != null && !item.isComponent && item.stats.armor + item.stats.hp > 320);

      UnitInstance target;
      if (isTankItem && tanks.isNotEmpty) {
        target = tanks.firstWhere((u) => u.itemIds.length < 3, orElse: () => tanks.first);
      } else if (carries.isNotEmpty) {
        target = carries.firstWhere((u) => u.itemIds.length < 3, orElse: () => carries.first);
      } else {
        target = bot.boardUnits.firstWhere((u) => u.itemIds.length < 3,
            orElse: () => bot.boardUnits.first);
      }
      ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
    }
  }

  static AugmentDefinition pickBotAugment(
    AugmentTier tier,
    BotDifficulty diff,
    Random rng, {
    int seasonNumber = 6,
  }) {
    final pool = AugmentsData.forSeasonTier(seasonNumber, tier);
    if (diff == BotDifficulty.veryHard || _isHighTier(diff)) {
      final strong = pool
          .where((a) =>
              a.effectType == AugmentEffectType.extraMaxUnits ||
              a.effectType == AugmentEffectType.bonusRadiant ||
              a.effectType == AugmentEffectType.bonusArtifact ||
              a.effectType == AugmentEffectType.prismaticQuest ||
              a.effectType == AugmentEffectType.combatStats ||
              a.effectType == AugmentEffectType.bonusComponents)
          .toList();
      if (strong.isNotEmpty) {
        if (diff == BotDifficulty.legendary) {
          // Prefer highest immediate impact (extraMaxUnits / radiant / prismaticQuest).
          final sTier = strong
              .where((a) =>
                  a.effectType == AugmentEffectType.extraMaxUnits ||
                  a.effectType == AugmentEffectType.bonusRadiant ||
                  a.effectType == AugmentEffectType.prismaticQuest)
              .toList();
          if (sTier.isNotEmpty) return sTier[rng.nextInt(sTier.length)];
        }
        return strong[rng.nextInt(strong.length)];
      }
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
