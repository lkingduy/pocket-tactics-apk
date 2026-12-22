import 'dart:math';
import '../data/augments_data.dart';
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

    // 1. Leveling strategy based on playstyle & stage.
    final targetLevel = switch (bot.botStyle) {
      BotStyle.aggro => (match.stage + 3).clamp(3, 8),
      BotStyle.econ => (match.stage + 2).clamp(3, 9),
      BotStyle.reroll => (match.stage + 2).clamp(3, 7),
      BotStyle.flex => (match.stage + 2).clamp(3, 8),
    };
    final goldReserve = bot.botStyle == BotStyle.econ
        ? 30
        : bot.botStyle == BotStyle.aggro
            ? 8
            : 20;

    while (bot.level < targetLevel &&
        bot.gold >= goldReserve + 4 &&
        bot.hp > 0) {
      bot.gold -= 4;
      ShopManager.addXp(bot, 4);
    }

    // 2. Roll & buy units favoring existing traits / pairs / high cost.
    int rollsLeft = bot.botStyle == BotStyle.reroll ? 3 : 2;
    if (bot.hp < 35) rollsLeft += 2;
    while (rollsLeft >= 0) {
      _buyUsefulUnits(match, bot, set);
      if (rollsLeft == 0) break;
      final rollCost = bot.freeRerolls > 0 ? 0 : 2;
      if (bot.gold < goldReserve + rollCost && bot.hp >= 35) break;
      if (bot.gold < rollCost) break;
      if (bot.freeRerolls > 0) {
        bot.freeRerolls--;
      } else {
        bot.gold -= 2;
      }
      bot.shop = ShopManager.rollShop(bot, set, match.poolCounts, rng);
      rollsLeft--;
    }

    // 3. Optimize board composition & positioning.
    _deployBestBoard(bot, set);

    // 4. Trim excess bench if full.
    if (bot.benchUnits.length >= PlayerState.maxBenchSize - 1) {
      final spare = bot.benchUnits
          .where((u) => u.starLevel == 1)
          .toList()
        ..sort((a, b) => (set.getChampion(a.championId)?.cost ?? 1)
            .compareTo(set.getChampion(b.championId)?.cost ?? 1));
      if (spare.isNotEmpty) {
        ShopManager.sellUnit(match, bot, set, spare.first);
      }
    }

    // 5. Equip items from bag onto strongest board carry.
    if (bot.itemBag.isNotEmpty && bot.boardUnits.isNotEmpty) {
      final carries = List<UnitInstance>.from(bot.boardUnits)
        ..sort((a, b) {
          final ca = set.getChampion(a.championId)?.cost ?? 1;
          final cb = set.getChampion(b.championId)?.cost ?? 1;
          final scoreA = ca * 10 + a.starLevel * 12;
          final scoreB = cb * 10 + b.starLevel * 12;
          return scoreB.compareTo(scoreA);
        });
      final bagCopy = List<String>.from(bot.itemBag);
      for (final itemId in bagCopy) {
        final target = carries.firstWhere(
          (u) => u.itemIds.length < 3,
          orElse: () => carries.first,
        );
        ShopManager.equipItemOnUnit(bot, target, itemId, fromBag: true);
      }
    }
  }

  static void _buyUsefulUnits(
    MatchState match,
    PlayerState bot,
    SetDefinition set,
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

      final copies = ownedCounts[champ.id] ?? 0;
      final matchesTrait = champ.traits.any(activeTraitIds.contains);
      final isUpgrade = copies >= 1;
      final isStrong = champ.cost >= 3 || slot.isChosen;
      final needBody = ShopManager.usedTeamSlots(bot, set) < bot.maxTeamSlots;

      if (needBody || isUpgrade || matchesTrait || isStrong) {
        if (ShopManager.buySlot(match, bot, set, i)) {
          ownedCounts[champ.id] = copies + 1;
        }
      }
    }
  }

  static void _deployBestBoard(PlayerState bot, SetDefinition set) {
    // Score units and pick the best fitting inside maxTeamSlots.
    final all = List<UnitInstance>.from(bot.units);
    all.sort((a, b) {
      final ca = set.getChampion(a.championId);
      final cb = set.getChampion(b.championId);
      final sa = (ca?.cost ?? 1) * 10 +
          a.starLevel * 18 +
          (a.isChosen ? 25 : 0) +
          ((ca?.isDragon ?? false) ? 28 : 0) +
          a.itemIds.length * 4;
      final sb = (cb?.cost ?? 1) * 10 +
          b.starLevel * 18 +
          (b.isChosen ? 25 : 0) +
          ((cb?.isDragon ?? false) ? 28 : 0) +
          b.itemIds.length * 4;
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

    // Clear all positions.
    for (final u in bot.units) {
      u.boardRow = null;
      u.boardCol = null;
      u.benchIndex = null;
    }

    // Frontline tanks/melee on row 4-5, ranged carries on row 6-7.
    final frontOrder = [3, 2, 4, 1, 5, 0, 6];
    int frontIdx = 0;
    int backIdx = 0;

    for (final u in chosenBoard) {
      final champ = set.getChampion(u.championId);
      final isFront = (champ?.range ?? 1) <= 1;
      if (isFront) {
        final col = frontOrder[frontIdx % frontOrder.length];
        final row = frontIdx < 7 ? HexGrid.playerMinRow : HexGrid.playerMinRow + 1;
        u.boardRow = row;
        u.boardCol = col;
        frontIdx++;
      } else {
        final col = frontOrder[backIdx % frontOrder.length];
        final row = backIdx < 7 ? HexGrid.playerMaxRow : HexGrid.playerMaxRow - 1;
        u.boardRow = row;
        u.boardCol = col;
        backIdx++;
      }
    }

    for (int i = 0; i < chosenBench.length && i < PlayerState.maxBenchSize; i++) {
      chosenBench[i].benchIndex = i;
    }
  }

  static AugmentDefinition pickBotAugment(AugmentTier tier, Random rng) {
    final pool = AugmentsData.byTier(tier);
    return pool[rng.nextInt(pool.length)];
  }
}
