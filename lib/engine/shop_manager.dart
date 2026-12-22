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

  static const List<String> _chosenStats = ['hp', 'ad', 'ap', 'mana'];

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

  static String chosenStatLabel(String? type) => switch (type) {
        'hp' => '+400 Máu',
        'ad' => '+30 SMCK',
        'ap' => '+35 SMPT',
        'mana' => '-25% Mana',
        _ => '+200 Máu',
      };

  static String _headlinerEffectFor(ChampionDefinition champ) {
    if (champ.range <= 1 && champ.hp >= 760) return '+250 Máu & +20% TĐ';
    if (champ.ability.isMagic) return '+35 SMPT & +3 Mana/s';
    return '+30 SMCK & +20% Chí mạng';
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

    player.shopsSinceSpecial++;
    int specialSlotIndex = -1;

    if (set.mechanic == SetMechanic.chosen) {
      // Set 4 Chosen: Guaranteed at least every 2nd shop when player has no Chosen!
      if (!player.hasChosenUnit &&
          (player.shopsSinceSpecial >= 2 || rng.nextDouble() < 0.65)) {
        specialSlotIndex = rng.nextInt(5);
        player.shopsSinceSpecial = 0;
      }
    } else if (set.mechanic == SetMechanic.headliner) {
      // Set 10 Headliner: EVERY shop when player has no Headliner, every 4th shop otherwise!
      if (!player.hasChosenUnit || player.shopsSinceSpecial >= 4) {
        specialSlotIndex = rng.nextInt(5);
        player.shopsSinceSpecial = 0;
      }
    }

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
      final isSpecial = i == specialSlotIndex && (pool[pick.id] ?? 0) >= 3;
      final bonusTrait = isSpecial && pick.traits.isNotEmpty
          ? pick.traits[rng.nextInt(pick.traits.length)]
          : null;
      final chosenType =
          isSpecial && set.mechanic == SetMechanic.chosen
              ? _chosenStats[rng.nextInt(_chosenStats.length)]
              : null;
      final headlinerDesc =
          isSpecial && set.mechanic == SetMechanic.headliner
              ? _headlinerEffectFor(pick)
              : null;

      slots.add(ShopSlot(
        championId: pick.id,
        isChosen: isSpecial,
        bonusTraitId: bonusTrait,
        chosenStatType: chosenType,
        headlinerEffectDesc: headlinerDesc,
        cost: isSpecial ? pick.cost * 3 : pick.cost,
      ));
    }
    return slots;
  }

  /// Counts how many copies of [championId] exist at 1-star to highlight shop upgrades.
  static int countCopies(PlayerState player, String championId, int star) =>
      player.units
          .where((u) => u.championId == championId && u.starLevel == star)
          .length;

  /// Returns 2 or 3 if buying [slot] will immediately merge into a higher star, else 0.
  static int predictedMergeStar(PlayerState player, ShopSlot slot) {
    if (slot.isEmpty || slot.championId == null) return 0;
    final cid = slot.championId!;
    if (slot.isChosen) {
      return countCopies(player, cid, 2) >= 2 ? 3 : 0;
    }
    final c1 = countCopies(player, cid, 1);
    final c2 = countCopies(player, cid, 2);
    if (c1 >= 2 && c2 >= 2) return 3;
    if (c1 >= 2) return 2;
    return 0;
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

    // Headliner/Chosen replacement rule: if buying a special while already owning one, replace old only if empty bench? Allow buying if bench has space & auto-demote? Keep authentic TFT rule: can buy only if player sells old OR has no special.
    if (slot.isChosen && player.hasChosenUnit) {
      // Allow in Set 10 Headliner if player wants to swap later: auto-clear old flag.
      if (set.mechanic == SetMechanic.headliner) {
        for (final old in player.units) {
          if (old.isChosen) {
            old.isChosen = false;
            old.bonusTraitId = null;
            old.headlinerEffectDesc = null;
          }
        }
      } else {
        return false;
      }
    }

    final benchSlot = player.firstEmptyBenchSlot();
    final sameOneStars = countCopies(player, champ.id, 1);
    final canAutoMergeImmediately = !slot.isChosen && sameOneStars >= 2;
    if (benchSlot == null && !canAutoMergeImmediately) return false;

    player.gold -= slot.cost;
    match.poolCounts[champ.id] =
        max(0, (match.poolCounts[champ.id] ?? poolNeed) - poolNeed);

    final unit = UnitInstance(
      id: match.allocateUnitId(),
      championId: champ.id,
      starLevel: slot.isChosen ? 2 : 1,
      isChosen: slot.isChosen,
      bonusTraitId: slot.bonusTraitId,
      chosenStatType: slot.chosenStatType,
      headlinerEffectDesc: slot.headlinerEffectDesc,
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
        keeper.chosenStatType ??= sac1.chosenStatType ?? sac2.chosenStatType;
        keeper.headlinerEffectDesc ??=
            sac1.headlinerEffectDesc ?? sac2.headlinerEffectDesc;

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

  /// Uses a Champion Duplicator consumable to clone a 1★ copy of [target].
  static bool useDuplicator(
    MatchState match,
    PlayerState player,
    UnitInstance target,
  ) {
    if (player.duplicators <= 0) return false;
    final benchSlot = player.firstEmptyBenchSlot();
    final canAutoMerge = countCopies(player, target.championId, 1) >= 2;
    if (benchSlot == null && !canAutoMerge) return false;

    player.duplicators--;
    player.units.add(UnitInstance(
      id: match.allocateUnitId(),
      championId: target.championId,
      starLevel: 1,
      benchIndex: benchSlot,
    ));
    tryAutoCombine(player, target.championId);
    return true;
  }

  /// Uses a Magnetic Remover consumable to pop all items off [target] into bag.
  static bool useRemover(PlayerState player, UnitInstance target) {
    if (player.removers <= 0 || target.itemIds.isEmpty) return false;
    player.removers--;
    player.itemBag.addAll(target.itemIds);
    target.itemIds.clear();
    return true;
  }

  static bool equipItemOnUnit(
    PlayerState player,
    UnitInstance unit,
    String itemId, {
    bool fromBag = true,
  }) {
    final item = ItemsData.byId(itemId);
    if (item == null) return false;

    if (item.isComponent) {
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

    if (!fromBag) {
      player.itemBag.add(itemId);
    }
    return false;
  }
}
