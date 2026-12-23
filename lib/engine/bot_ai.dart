import 'dart:math';
import '../data/augments_data.dart';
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
  static void runPlanningTurn(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    Random rng,
  ) {
    if (!bot.alive) return;
    final diff = match.difficulty;

    // 1. Leveling & Econ curve tailored to Difficulty (up to Level 10!).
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
    };

    // Very Hard bot gets small smart starting economy boost so late game feels genuinely challenging!
    if (diff == BotDifficulty.veryHard && match.stage >= 2 && match.round == 1) {
      bot.gold += 3;
      ShopManager.addXp(bot, 2);
    }

    while (bot.level < targetLevel &&
        bot.gold >= goldReserve + 4 &&
        bot.hp > 0) {
      if (diff == BotDifficulty.easy && rng.nextDouble() < 0.55) break;
      bot.gold -= 4;
      ShopManager.addXp(bot, 4);
    }

    // 2. Roll & buy units.
    int rollsLeft = maxRolls + (diff != BotDifficulty.easy && bot.hp < 35 ? 2 : 0);
    while (rollsLeft >= 0) {
      _buyUsefulUnits(match, bot, set, diff, rng);
      if (rollsLeft == 0) break;
      final rollCost = bot.freeRerolls > 0 ? 0 : 2;
      if (diff != BotDifficulty.easy && bot.gold < goldReserve + rollCost && bot.hp >= 35) {
        break;
      }
      if (bot.gold < rollCost) break;
      if (bot.freeRerolls > 0) {
        bot.freeRerolls--;
      } else {
        bot.gold -= 2;
      }
      bot.shop = ShopManager.rollShop(bot, set, match.poolCounts, rng);
      rollsLeft--;
    }

    // 3. Optimize board composition & positioning (including Set 10 Spotlight Hexes!).
    _deployBestBoard(match, bot, set, diff, rng);

    // 4. Trim bench if full.
    if (bot.benchUnits.length >= PlayerState.maxBenchSize - 1) {
      final spare = bot.benchUnits.where((u) => u.starLevel == 1).toList()
        ..sort((a, b) => (set.getChampion(a.championId)?.cost ?? 1)
            .compareTo(set.getChampion(b.championId)?.cost ?? 1));
      if (spare.isNotEmpty) {
        ShopManager.sellUnit(match, bot, set, spare.first);
      }
    }

    // 5. Equip items (Easy = random, Hard = carry, Very Hard = BIS role-matched).
    _equipItems(bot, set, diff, rng);

    // 6. Use Duplicators automatically on highest-cost pair (Hard/VeryHard).
    if (diff != BotDifficulty.easy && bot.duplicatorCount > 0 && bot.boardUnits.isNotEmpty) {
      final best = List<UnitInstance>.from(bot.boardUnits)
        ..sort((a, b) => (set.getChampion(b.championId)?.cost ?? 1)
            .compareTo(set.getChampion(a.championId)?.cost ?? 1));
      ShopManager.useDuplicator(match, bot, best.first);
    }
  }

  static void _buyUsefulUnits(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
    BotDifficulty diff,
    Random rng,
  ) {
    final activeTraitIds = SynergyCalculator.calculate(bot.boardUnits, set)
        .traits
        .map((t) => t.trait.id)
        .toSet();
    final ownedCounts = <String, int>{};
    for (final u in bot.units) {
      ownedCounts[u.championId] = (ownedCounts[u.championId] ?? 0) + 1;
    }

    for (int i = 0; i < bot.shop.length; i++) {
      final slot = bot.shop[i];
      if (slot.isEmpty || bot.gold < slot.cost) continue;
      final champ = set.getChampion(slot.championId!);
      if (champ == null) continue;

      final needBody = ShopManager.usedTeamSlots(bot, set) < bot.maxTeamSlots;
      final copies = ownedCounts[champ.id] ?? 0;

      if (diff == BotDifficulty.easy) {
        // Easy bot buys loosely without chasing synergies.
        if (needBody || (copies >= 1 && rng.nextDouble() < 0.45)) {
          if (ShopManager.buySlot(match, bot, set, i)) {
            ownedCounts[champ.id] = copies + 1;
          }
        }
        continue;
      }

      final matchesTrait = champ.traits.any(activeTraitIds.contains);
      final isUpgrade = copies >= 1;
      final isStrong = champ.cost >= (diff == BotDifficulty.veryHard ? 4 : 3) ||
          slot.isChosen;
      final willMerge = ShopManager.predictedMergeStar(bot, slot) > 0;

      if (willMerge || needBody || isUpgrade || matchesTrait || isStrong) {
        if (ShopManager.buySlot(match, bot, set, i)) {
          ownedCounts[champ.id] = copies + 1;
        }
      }
    }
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
      final mult = diff == BotDifficulty.veryHard ? 1.35 : 1.0;
      final sa = (ca?.cost ?? 1) * 12 * mult +
          a.starLevel * 22 +
          (a.isChosen ? 30 : 0) +
          ((ca?.isDragon ?? false) ? 32 : 0) +
          a.itemIds.length * 6;
      final sb = (cb?.cost ?? 1) * 12 * mult +
          b.starLevel * 22 +
          (b.isChosen ? 30 : 0) +
          ((cb?.isDragon ?? false) ? 32 : 0) +
          b.itemIds.length * 6;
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

    for (final u in bot.units) {
      u.boardRow = null;
      u.boardCol = null;
      u.benchIndex = null;
    }

    // Set 10 Spotlight Hex utilization for Hard/VeryHard!
    final availableSpots = set.mechanic == SetMechanic.headliner && diff != BotDifficulty.easy
        ? List<List<int>>.from(match.spotlightHexes)
        : <List<int>>[];
    final placed = <HexCoord>{};

    final frontOrder = diff == BotDifficulty.easy
        ? ([0, 1, 2, 3, 4, 5, 6]..shuffle(rng))
        : [3, 2, 4, 1, 5, 0, 6];
    final backOrder = diff == BotDifficulty.veryHard
        ? [0, 6, 1, 5, 2, 4, 3] // Corner-safe carry positioning!
        : [3, 2, 4, 1, 5, 0, 6];
    int frontIdx = 0;
    int backIdx = 0;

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

      // Avoid colliding with spotlight-assigned unit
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
      ..sort((a, b) => ((set.getChampion(b.championId)?.cost ?? 1) * 10 + b.starLevel * 12)
          .compareTo((set.getChampion(a.championId)?.cost ?? 1) * 10 + a.starLevel * 12));

    const tankComps = {'vest', 'cloak', 'belt'};
    final bagCopy = List<String>.from(bot.itemBag);
    for (final itemId in bagCopy) {
      if (ItemsData.isConsumable(itemId)) continue;
      final item = ItemsData.byId(itemId);
      final isTankItem = tankComps.contains(itemId) ||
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
    Random rng,
  ) {
    final pool = AugmentsData.byTier(tier);
    if (diff == BotDifficulty.veryHard) {
      // Favor high-impact combat/extra-unit/gold augments!
      final strong = pool
          .where((a) =>
              a.effectType == AugmentEffectType.extraMaxUnits ||
              a.effectType == AugmentEffectType.combatStats ||
              a.effectType == AugmentEffectType.bonusComponents)
          .toList();
      if (strong.isNotEmpty) return strong[rng.nextInt(strong.length)];
    }
    return pool[rng.nextInt(pool.length)];
  }
}
