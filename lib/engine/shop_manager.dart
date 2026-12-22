import 'dart:math';
import '../data/items_data.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';

class ShopManager {
  static const Map<int, int> poolSizeByCost = {
    1: 29,
    2: 22,
    3: 18,
    4: 12,
    5: 10,
  };

  /// XP required to advance from level L to L+1.
  static const Map<int, int> xpToNextLevel = {
    1: 2,
    2: 2,
    3: 6,
    4: 10,
    5: 20,
    6: 36,
    7: 56,
    8: 80,
  };

  /// Shop odds (%) for Costs [1, 2, 3, 4, 5] at Levels 1..9.
  static const Map<int, List<int>> shopOddsByLevel = {
    1: [100, 0, 0, 0, 0],
    2: [100, 0, 0, 0, 0],
    3: [75, 25, 0, 0, 0],
    4: [55, 30, 15, 0, 0],
    5: [45, 33, 20, 2, 0],
    6: [30, 40, 25, 5, 0],
    7: [20, 32, 33, 14, 1],
    8: [16, 22, 32, 24, 6],
    9: [10, 15, 25, 32, 18],
  };

  static Map<String, int> createInitialPool(SetDefinition set) {
    final pool = <String, int>{};
    for (final c in set.champions) {
      pool[c.id] = poolSizeByCost[c.cost] ?? 18;
    }
    return pool;
  }

  static int xpNeededFor(int level) => xpToNextLevel[level] ?? 999;

  static int addXp(PlayerState player, int amount) {
    int gainedLevels = 0;
    player.xp += amount;
    while (player.level < PlayerState.maxLevel) {
      final needed = xpNeededFor(player.level);
      if (player.xp >= needed) {
        player.xp -= needed;
        player.level++;
        gainedLevels++;
      } else {
        break;
      }
    }
    if (player.level >= PlayerState.maxLevel) {
      player.xp = 0;
    }
    return gainedLevels;
  }

  static int _rollCost(int level, Random rng) {
    final odds = shopOddsByLevel[level.clamp(1, 9)]!;
    final roll = rng.nextInt(100);
    int acc = 0;
    for (int i = 0; i < 5; i++) {
      acc += odds[i];
      if (roll < acc) return i + 1;
    }
    return 1;
  }

  static int usedTeamSlots(PlayerState player, SetDefinition set) {
    int used = 0;
    for (final u in player.boardUnits) {
      final c = set.getChampion(u.championId);
      used += c?.slots ?? 1;
    }
    return used;
  }

  static List<ShopSlot> rollShop(
    PlayerState player,
    SetDefinition set,
    Map<String, int> pool,
    Random rng,
  ) {
    final byCost = <int, List<ChampionDefinition>>{};
    for (final c in set.champions) {
      byCost.putIfAbsent(c.cost, () => []).add(c);
    }

    final supportsChosen = set.mechanic == SetMechanic.chosen ||
        set.mechanic == SetMechanic.headliner;
    final canOfferChosen =
        supportsChosen && !player.hasChosenUnit && rng.nextDouble() < 0.42;
    final chosenSlotIndex = canOfferChosen ? rng.nextInt(5) : -1;

    final slots = <ShopSlot>[];
    for (int i = 0; i < 5; i++) {
      final cost = _rollCost(player.level, rng);
      var candidates = (byCost[cost] ?? const [])
          .where((c) => (pool[c.id] ?? 0) > 0)
          .toList();
      if (candidates.isEmpty) {
        candidates =
            set.champions.where((c) => (pool[c.id] ?? 0) > 0).toList();
      }
      if (candidates.isEmpty) {
        slots.add(const ShopSlot());
        continue;
      }

      final pick = candidates[rng.nextInt(candidates.length)];
      final isChosen = i == chosenSlotIndex && (pool[pick.id] ?? 0) >= 3;
      final bonusTrait = isChosen && pick.traits.isNotEmpty
          ? pick.traits[rng.nextInt(pick.traits.length)]
          : null;
      slots.add(ShopSlot(
        championId: pick.id,
        isChosen: isChosen,
        bonusTraitId: bonusTrait,
        cost: isChosen ? pick.cost * 3 : pick.cost,
      ));
    }
    return slots;
  }

  /// Attempts to buy shop slot [slotIndex]. Returns true if successful.
  static bool buySlot(
    MatchState match,
    PlayerState player,
    SetDefinition set,
    int slotIndex,
  ) {
    if (slotIndex < 0 || slotIndex >= player.shop.length) return false;
    final slot = player.shop[slotIndex];
    if (slot.isEmpty) return false;
    if (player.gold < slot.cost) return false;

    final champ = set.getChampion(slot.championId!);
    if (champ == null) return false;

    final poolNeed = slot.isChosen ? 3 : 1;
    if ((match.poolCounts[champ.id] ?? 0) < poolNeed) return false;

    final benchSlot = player.firstEmptyBenchSlot();
    final sameOneStars =
        player.units.where((u) => u.championId == champ.id && u.starLevel == 1).length;
    final canAutoMergeImmediately = !slot.isChosen && sameOneStars >= 2;
    if (benchSlot == null && !canAutoMergeImmediately) return false;

    player.gold -= slot.cost;
    match.poolCounts[champ.id] = (match.poolCounts[champ.id] ?? poolNeed) - poolNeed;

    final unit = UnitInstance(
      id: match.allocateUnitId(),
      championId: champ.id,
      starLevel: slot.isChosen ? 2 : 1,
      isChosen: slot.isChosen,
      bonusTraitId: slot.bonusTraitId,
      benchIndex: benchSlot,
    );
    player.units.add(unit);
    player.shop[slotIndex] = slot.copyWith(purchased: true);

    tryAutoCombine(player, champ.id);
    return true;
  }

  /// Combines 3 copies of same star level into next star level (up to 3★).
  static bool tryAutoCombine(PlayerState player, String championId) {
    bool mergedAny = false;
    for (int star = 1; star <= 2; star++) {
      while (true) {
        final copies = player.units
            .where((u) => u.championId == championId && u.starLevel == star)
            .toList();
        if (copies.length < 3) break;

        // Prefer keeping a unit already on the board or chosen.
        copies.sort((a, b) {
          if (a.isOnBoard && !b.isOnBoard) return -1;
          if (!a.isOnBoard && b.isOnBoard) return 1;
          if (a.isChosen && !b.isChosen) return -1;
          if (!a.isChosen && b.isChosen) return 1;
          return 0;
        });

        final keeper = copies[0];
        final sac1 = copies[1];
        final sac2 = copies[2];
        keeper.starLevel = star + 1;
        keeper.isChosen = keeper.isChosen || sac1.isChosen || sac2.isChosen;
        keeper.bonusTraitId ??= sac1.bonusTraitId ?? sac2.bonusTraitId;

        // Merge items safely (max 3), overflow back to bag.
        final incomingItems = [...sac1.itemIds, ...sac2.itemIds];
        for (final itemId in incomingItems) {
          equipItemOnUnit(player, keeper, itemId, fromBag: false);
        }

        player.units.remove(sac1);
        player.units.remove(sac2);
        mergedAny = true;
      }
    }
    return mergedAny;
  }

  /// Returns refund value for selling a unit.
  static int sellValue(UnitInstance unit, SetDefinition set) {
    final champ = set.getChampion(unit.championId);
    final base = champ?.cost ?? 1;
    return switch (unit.starLevel) {
      2 => base == 1 ? 3 : base * 3 - 1,
      3 => base == 1 ? 9 : base * 9 - 1,
      _ => base,
    };
  }

  static void sellUnit(
    MatchState match,
    PlayerState player,
    SetDefinition set,
    UnitInstance unit,
  ) {
    final copies = switch (unit.starLevel) {
      2 => 3,
      3 => 9,
      _ => 1,
    };
    player.gold += sellValue(unit, set);
    match.poolCounts[unit.championId] =
        (match.poolCounts[unit.championId] ?? 0) + copies;
    player.itemBag.addAll(unit.itemIds);
    player.units.remove(unit);
  }

  /// Equips [itemId] onto [unit], auto-combining components if possible.
  /// Overflow goes back to [player.itemBag].
  static bool equipItemOnUnit(
    PlayerState player,
    UnitInstance unit,
    String itemId, {
    bool fromBag = true,
  }) {
    final item = ItemsData.byId(itemId);
    if (item == null) return false;

    if (item.isComponent) {
      // Check if unit already holds a component to combine with.
      final compIdx = unit.itemIds.indexWhere(
        (id) => ItemsData.byId(id)?.isComponent ?? false,
      );
      if (compIdx != -1) {
        final existingComp = unit.itemIds[compIdx];
        final combined = ItemsData.combineItems(existingComp, itemId);
        if (combined != null) {
          if (fromBag) player.itemBag.remove(itemId);
          unit.itemIds[compIdx] = combined.id;
          return true;
        }
      }
    }

    if (unit.itemIds.length < 3) {
      if (fromBag) player.itemBag.remove(itemId);
      unit.itemIds.add(itemId);
      return true;
    }

    // Full: return to bag if not already there.
    if (!fromBag) {
      player.itemBag.add(itemId);
    }
    return false;
  }
}
