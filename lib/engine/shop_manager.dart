import 'dart:math';
import '../data/charms_wisps_data.dart';
import '../data/items_data.dart';
import '../models/item.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';
import 'synergy_calculator.dart';

class ShopManager {
  /// Authentic TFT pool sizes by shopTier (1..5).
  static const Map<int, int> poolSizeByCost = {
    1: 30,
    2: 25,
    3: 18,
    4: 12,
    5: 10,
  };

  /// Authentic TFT XP required to advance from level L to L+1 (up to Level 10).
  static const Map<int, int> xpToNextLevel = {
    1: 2,
    2: 2,
    3: 6,
    4: 10,
    5: 20,
    6: 36,
    7: 48,
    8: 72,
    9: 84,
  };

  /// Authentic TFT Shop odds (%) for shopTiers [1, 2, 3, 4, 5] at Levels 1..10.
  static const Map<int, List<int>> shopOddsByLevel = {
    1: [100, 0, 0, 0, 0],
    2: [100, 0, 0, 0, 0],
    3: [75, 25, 0, 0, 0],
    4: [55, 30, 15, 0, 0],
    5: [45, 33, 20, 2, 0],
    6: [30, 40, 25, 5, 0],
    7: [19, 30, 40, 10, 1],
    8: [18, 25, 32, 22, 3],
    9: [10, 20, 25, 35, 10],
    10: [5, 10, 20, 40, 25],
  };

  static const List<String> _chosenStats = ['hp', 'ad', 'ap', 'mana'];

  static Map<String, int> createInitialPool(SetDefinition set) {
    final pool = <String, int>{};
    for (final c in set.champions) {
      pool[c.id] = poolSizeByCost[c.shopTier] ?? 18;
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

  static int _rollTier(int level, Random rng) {
    final odds = shopOddsByLevel[level.clamp(1, PlayerState.maxLevel)]!;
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

  static bool isChampionUnlocked(PlayerState player, ChampionDefinition c, SetDefinition set) {
    if (!c.isUnlockable || !set.features.hasUnlocks) return true;
    return player.unlockedChampionIds.contains(c.id);
  }

  static List<ShopSlot> rollShop(
    PlayerState player,
    SetDefinition set,
    Map<String, int> pool,
    Random rng, {
    bool hackTwoStarEnabled = false,
    bool hackLuckyShop = false,
    int currentStage = 1,
    String? guaranteedUnlockChampId,
    double botTraitBiasChance = 0.0,
    double botTargetBiasChance = 0.0,
    Set<String> preferredTraits = const {},
    Set<String> preferredChampionIds = const {},
  }) {
    final eligible = set.champions
        .where((c) => isChampionUnlocked(player, c, set))
        .toList();
    final byTier = <int, List<ChampionDefinition>>{};
    for (final c in eligible) {
      byTier.putIfAbsent(c.shopTier, () => []).add(c);
    }

    // Active board traits for S14 Lucky Shop tailoring
    final activeTraits = <String>{};
    if (hackLuckyShop) {
      for (final u in player.boardUnits) {
        final c = set.getChampion(u.championId);
        if (c != null) activeTraits.addAll(c.traits);
      }
    }

    player.shopsSinceSpecial++;
    int specialSlotIndex = -1;

    if (set.mechanic == SetMechanic.chosen) {
      if (!player.hasChosenUnit &&
          (player.shopsSinceSpecial >= 2 || rng.nextDouble() < 0.65)) {
        specialSlotIndex = rng.nextInt(5);
        player.shopsSinceSpecial = 0;
      }
    } else if (set.mechanic == SetMechanic.headliner) {
      if (!player.hasChosenUnit || player.shopsSinceSpecial >= 4) {
        specialSlotIndex = rng.nextInt(5);
        player.shopsSinceSpecial = 0;
      }
    }

    // Roll S12 Charm or S18 Wisp shop offer
    if ((set.features.hasCharms || set.features.hasWisps) &&
        !player.charmBoughtThisRound) {
      final charmPool = CharmsWispsData.poolForStage(
        currentStage,
        isWisp: set.features.hasWisps,
      );
      if (charmPool.isNotEmpty) {
        player.offeredShopCharmId = charmPool[rng.nextInt(charmPool.length)].id;
      }
    } else if (!set.features.hasCharms && !set.features.hasWisps) {
      player.offeredShopCharmId = null;
    }

    ChampionDefinition pickWeighted(
      List<ChampionDefinition> list,
      Map<String, int> drawnInShop,
    ) {
      int totalWeight = 0;
      for (final c in list) {
        final rem = (pool[c.id] ?? 0) - (drawnInShop[c.id] ?? 0);
        if (rem > 0) totalWeight += rem;
      }
      if (totalWeight <= 0) return list[rng.nextInt(list.length)];
      int target = rng.nextInt(totalWeight);
      for (final c in list) {
        final rem = (pool[c.id] ?? 0) - (drawnInShop[c.id] ?? 0);
        if (rem <= 0) continue;
        target -= rem;
        if (target < 0) return c;
      }
      return list.last;
    }

    final slots = <ShopSlot>[];
    final drawnInShop = <String, int>{};
    for (int i = 0; i < 5; i++) {
      // Guaranteed newly unlocked champion appears in slot 0 (S16/S19 authentic rule!)
      if (i == 0 && guaranteedUnlockChampId != null) {
        final uc = set.getChampion(guaranteedUnlockChampId);
        if (uc != null && (pool[uc.id] ?? 0) > 0) {
          drawnInShop[uc.id] = (drawnInShop[uc.id] ?? 0) + 1;
          slots.add(ShopSlot(
            championId: uc.id,
            cost: uc.cost,
          ));
          continue;
        }
      }

      int remainingOf(ChampionDefinition c) =>
          (pool[c.id] ?? 0) - (drawnInShop[c.id] ?? 0);

      final tier = _rollTier(player.level, rng);
      var candidates = (byTier[tier] ?? const [])
          .where((c) => remainingOf(c) > 0)
          .toList();
      if (candidates.isEmpty) {
        candidates = eligible.where((c) => remainingOf(c) > 0).toList();
      }
      if (candidates.isEmpty) {
        slots.add(const ShopSlot());
        continue;
      }

      final rawTarget =
          player.isHuman ? 0.0 : botTargetBiasChance.clamp(0.0, 0.10);
      final rawTrait =
          player.isHuman ? 0.0 : botTraitBiasChance.clamp(0.0, 0.10);
      final rawSum = rawTarget + rawTrait;
      final totalBias = rawSum.clamp(0.0, 0.10);
      final scale = rawSum > 0.10 ? (0.10 / rawSum) : 1.0;
      final targetCap = rawTarget * scale;

      ChampionDefinition pick;
      if (hackLuckyShop && activeTraits.isNotEmpty && rng.nextDouble() < 0.55) {
        final traitMatch = candidates
            .where((c) => c.traits.any(activeTraits.contains))
            .toList();
        pick = traitMatch.isNotEmpty
            ? pickWeighted(traitMatch, drawnInShop)
            : pickWeighted(candidates, drawnInShop);
      } else if (totalBias > 0) {
        final biasRoll = rng.nextDouble();
        if (biasRoll < targetCap && preferredChampionIds.isNotEmpty) {
          final targetMatch = candidates
              .where((c) => preferredChampionIds.contains(c.id))
              .toList();
          if (targetMatch.isNotEmpty) {
            pick = pickWeighted(targetMatch, drawnInShop);
          } else if (preferredTraits.isNotEmpty) {
            final traitMatch = candidates
                .where((c) => c.traits.any(preferredTraits.contains))
                .toList();
            pick = traitMatch.isNotEmpty
                ? pickWeighted(traitMatch, drawnInShop)
                : pickWeighted(candidates, drawnInShop);
          } else {
            pick = pickWeighted(candidates, drawnInShop);
          }
        } else if (biasRoll < totalBias && preferredTraits.isNotEmpty) {
          final traitMatch = candidates
              .where((c) => c.traits.any(preferredTraits.contains))
              .toList();
          pick = traitMatch.isNotEmpty
              ? pickWeighted(traitMatch, drawnInShop)
              : pickWeighted(candidates, drawnInShop);
        } else {
          pick = pickWeighted(candidates, drawnInShop);
        }
      } else {
        pick = pickWeighted(candidates, drawnInShop);
      }

      final remAfterCheck = remainingOf(pick);
      final isSpecial = i == specialSlotIndex && remAfterCheck >= 3;
      final isHack2 = !isSpecial &&
          hackTwoStarEnabled &&
          pick.cost <= 3 &&
          remAfterCheck >= 3 &&
          rng.nextDouble() < 0.14;
      final isTwoStarOffer = isSpecial || isHack2;

      drawnInShop[pick.id] =
          (drawnInShop[pick.id] ?? 0) + (isTwoStarOffer ? 3 : 1);

      final bonusTrait = isSpecial && pick.traits.isNotEmpty
          ? pick.traits[rng.nextInt(pick.traits.length)]
          : null;
      final chosenType = isSpecial && set.mechanic == SetMechanic.chosen
          ? _chosenStats[rng.nextInt(_chosenStats.length)]
          : null;
      final headlinerDesc = isSpecial && set.mechanic == SetMechanic.headliner
          ? _headlinerEffectFor(pick)
          : (isHack2 ? 'HACK 2★!' : null);

      slots.add(ShopSlot(
        championId: pick.id,
        isChosen: isTwoStarOffer,
        bonusTraitId: bonusTrait,
        chosenStatType: chosenType,
        headlinerEffectDesc: headlinerDesc,
        cost: isTwoStarOffer ? pick.cost * 3 : pick.cost,
      ));
    }
    return slots;
  }

  static int countCopies(PlayerState player, String championId, int star) =>
      player.units
          .where((u) => u.championId == championId && u.starLevel == star)
          .length;

  static int predictedMergeStar(PlayerState player, ShopSlot slot) {
    if (slot.isEmpty || slot.championId == null) return 0;
    final cid = slot.championId!;
    final c1 = countCopies(player, cid, 1);
    final c2 = countCopies(player, cid, 2);
    final c3 = countCopies(player, cid, 3);
    if (slot.isChosen) {
      if (c2 >= 2 && c3 >= 2) return 4;
      return c2 >= 2 ? 3 : 0;
    }
    if (c1 >= 2 && c2 >= 2 && c3 >= 2) return 4;
    if (c1 >= 2 && c2 >= 2) return 3;
    if (c1 >= 2) return 2;
    return 0;
  }

  /// Buys a shop slot. Returns the merged star level (2 or 3) via [onMerged] callback if merged.
  static bool buySlot(
    MatchState match,
    PlayerState player,
    SetDefinition set,
    int slotIndex, {
    void Function(UnitInstance mergedUnit, int newStar)? onMerged,
  }) {
    if (slotIndex < 0 || slotIndex >= player.shop.length) return false;
    final slot = player.shop[slotIndex];
    if (slot.isEmpty) return false;
    if (player.gold < slot.cost) return false;

    final champ = set.getChampion(slot.championId!);
    if (champ == null) return false;

    final poolNeed = slot.isChosen ? 3 : 1;
    if ((match.poolCounts[champ.id] ?? 0) < poolNeed) return false;

    final isHack2 = slot.headlinerEffectDesc == 'HACK 2★!';
    if (slot.isChosen && !isHack2 && player.hasChosenUnit) {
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
    final sameTwoStars = countCopies(player, champ.id, 2);
    final canAutoMergeImmediately =
        slot.isChosen ? sameTwoStars >= 2 : sameOneStars >= 2;
    if (benchSlot == null && !canAutoMergeImmediately) return false;

    player.gold -= slot.cost;
    player.totalGoldSpent += slot.cost;
    match.poolCounts[champ.id] =
        max(0, (match.poolCounts[champ.id] ?? poolNeed) - poolNeed);

    final unit = UnitInstance(
      id: match.allocateUnitId(),
      championId: champ.id,
      starLevel: slot.isChosen ? 2 : 1,
      isChosen: slot.isChosen && !isHack2,
      bonusTraitId: slot.bonusTraitId,
      chosenStatType: slot.chosenStatType,
      headlinerEffectDesc: isHack2 ? null : slot.headlinerEffectDesc,
      isHackedTwoStar: isHack2,
      benchIndex: benchSlot,
    );
    player.units.add(unit);
    player.shop[slotIndex] = slot.copyWith(purchased: true);

    final (mergedStar, keeper) = tryAutoCombineWithKeeper(player, champ.id);
    if (mergedStar >= 2 && keeper != null) {
      onMerged?.call(keeper, mergedStar);
    }
    return true;
  }

  /// Combines 3 copies of same star level into next star level (up to 4★).
  static bool tryAutoCombine(PlayerState player, String championId) {
    final (star, _) = tryAutoCombineWithKeeper(player, championId);
    return star >= 2;
  }

  /// Returns (highestMergedStar, keeperUnit). (0, null) if no merge happened.
  static (int, UnitInstance?) tryAutoCombineWithKeeper(
    PlayerState player,
    String championId,
  ) {
    int highestStar = 0;
    UnitInstance? lastKeeper;
    for (int star = 1; star <= 3; star++) {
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
        highestStar = max(highestStar, keeper.starLevel);
        lastKeeper = keeper;
      }
    }
    return (highestStar, lastKeeper);
  }

  static int sellValue(UnitInstance unit, SetDefinition set) {
    final champ = set.getChampion(unit.championId);
    final base = champ?.cost ?? 1;
    return switch (unit.starLevel) {
      2 => base == 1 ? 3 : base * 3 - 1,
      3 => base == 1 ? 9 : base * 9 - 1,
      4 => base == 1 ? 27 : base * 27 - 1,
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
      4 => 27,
      _ => 1,
    };
    player.gold += sellValue(unit, set);
    match.poolCounts[unit.championId] =
        (match.poolCounts[unit.championId] ?? 0) + copies;
    player.itemBag.addAll(unit.itemIds);
    player.units.remove(unit);
  }

  static bool _consumeUtility(
    PlayerState player,
    String itemId,
    int Function() getLegacy,
    void Function() decLegacy,
  ) {
    final bagIdx = player.itemBag.indexOf(itemId);
    if (bagIdx != -1) {
      player.itemBag.removeAt(bagIdx);
      return true;
    }
    if (getLegacy() > 0) {
      decLegacy();
      return true;
    }
    return false;
  }

  static bool useDuplicator(
    MatchState match,
    PlayerState player,
    UnitInstance target, {
    void Function(UnitInstance mergedUnit, int newStar)? onMerged,
  }) {
    if (player.duplicatorCount <= 0) return false;
    final benchSlot = player.firstEmptyBenchSlot();
    final canAutoMerge = countCopies(player, target.championId, 1) >= 2;
    if (benchSlot == null && !canAutoMerge) return false;

    _consumeUtility(
      player,
      'duplicator',
      () => player.duplicators,
      () => player.duplicators--,
    );
    player.units.add(UnitInstance(
      id: match.allocateUnitId(),
      championId: target.championId,
      starLevel: 1,
      benchIndex: benchSlot,
    ));
    final (mergedStar, keeper) =
        tryAutoCombineWithKeeper(player, target.championId);
    if (mergedStar >= 2 && keeper != null) {
      onMerged?.call(keeper, mergedStar);
    }
    return true;
  }

  /// Uses a Lesser Duplicator on a 1–3 cost unit to create a 1★ copy.
  static bool useLesserDuplicator(
    MatchState match,
    PlayerState player,
    UnitInstance target,
    SetDefinition set, {
    void Function(UnitInstance mergedUnit, int newStar)? onMerged,
  }) {
    final idx = player.itemBag.indexOf('lesser_duplicator');
    if (idx == -1) return false;
    final champ = set.getChampion(target.championId);
    if (champ == null || champ.cost > 3) return false;
    final benchSlot = player.firstEmptyBenchSlot();
    final canAutoMerge = countCopies(player, target.championId, 1) >= 2;
    if (benchSlot == null && !canAutoMerge) return false;

    player.itemBag.removeAt(idx);
    player.units.add(UnitInstance(
      id: match.allocateUnitId(),
      championId: target.championId,
      starLevel: 1,
      benchIndex: benchSlot,
    ));
    final (mergedStar, keeper) =
        tryAutoCombineWithKeeper(player, target.championId);
    if (mergedStar >= 2 && keeper != null) {
      onMerged?.call(keeper, mergedStar);
    }
    return true;
  }

  /// Uses a Masterwork Upgrade on a unit holding a standard combined item to
  /// upgrade one of its standard combined items into its exact Radiant counterpart.
  static String? useMasterworkUpgrade(
    PlayerState player,
    UnitInstance target,
  ) {
    final bagIdx = player.itemBag.indexOf('masterwork_upgrade');
    if (bagIdx == -1) return null;
    int upgradeSlot = -1;
    String? radiantId;
    for (int i = 0; i < target.itemIds.length; i++) {
      final cand = ItemsData.radiantUpgradeFor(target.itemIds[i]);
      if (cand != null && ItemsData.byId(cand) != null) {
        upgradeSlot = i;
        radiantId = cand;
        break;
      }
    }
    if (upgradeSlot == -1 || radiantId == null) return null;
    player.itemBag.removeAt(bagIdx);
    target.itemIds[upgradeSlot] = radiantId;
    return radiantId;
  }

  static bool useRemover(PlayerState player, UnitInstance target) {
    if (player.removerCount <= 0 || target.itemIds.isEmpty) return false;
    _consumeUtility(
      player,
      'remover',
      () => player.removers,
      () => player.removers--,
    );
    player.itemBag.addAll(target.itemIds);
    target.itemIds.clear();
    return true;
  }

  static String _reforgeReplacementFor(
    String id,
    ItemDefinition def,
    Random rng,
  ) {
    final stdComps = ItemsData.standardComponentIds;
    final combined = ItemsData.combinedItems.map((i) => i.id).toList();
    const crownPool = ['tacticians_crown', 'tacticians_cape', 'tacticians_shield'];
    if (id == 'spatula') return 'frying_pan';
    if (id == 'frying_pan') return 'spatula';
    if (def.isCrown) {
      final pool = crownPool.where((c) => c != id).toList();
      return pool[rng.nextInt(pool.length)];
    }
    if (def.isComponent) {
      final pool = stdComps.where((c) => c != id).toList();
      return pool[rng.nextInt(pool.length)];
    }
    if (def.isEmblem) {
      final pool = ItemsData.emblems
          .map((e) => e.id)
          .where((e) => e != id)
          .toList();
      return pool[rng.nextInt(pool.length)];
    }
    if (def.category == ItemCategory.radiant) {
      final pool = ItemsData.radiantItems
          .map((e) => e.id)
          .where((e) => e != id)
          .toList();
      return pool.isNotEmpty
          ? pool[rng.nextInt(pool.length)]
          : combined[rng.nextInt(combined.length)];
    }
    if (def.category == ItemCategory.artifact) {
      final pool = ItemsData.artifactItems
          .map((e) => e.id)
          .where((e) => e != id)
          .toList();
      return pool.isNotEmpty
          ? pool[rng.nextInt(pool.length)]
          : combined[rng.nextInt(combined.length)];
    }
    if (def.category == ItemCategory.shadow) {
      final pool = ItemsData.shadowItems
          .map((e) => e.id)
          .where((e) => e != id)
          .toList();
      return pool.isNotEmpty
          ? pool[rng.nextInt(pool.length)]
          : combined[rng.nextInt(combined.length)];
    }
    if (def.category == ItemCategory.support) {
      final pool = ItemsData.supportItems
          .map((e) => e.id)
          .where((e) => e != id)
          .toList();
      return pool.isNotEmpty
          ? pool[rng.nextInt(pool.length)]
          : combined[rng.nextInt(combined.length)];
    }
    if (def.category == ItemCategory.seasonal && def.seasonalGroup != null) {
      final pool = ItemsData.seasonalItemsFor(def.seasonalGroup!)
          .map((e) => e.id)
          .where((e) => e != id)
          .toList();
      if (pool.isNotEmpty) return pool[rng.nextInt(pool.length)];
    }
    final pool = combined.where((c) => c != id).toList();
    return pool[rng.nextInt(pool.length)];
  }

  /// Uses a Reforger to pop all items off [target] and reroll them into
  /// different items of the exact same tier (Radiant, Artifact, Support,
  /// Shadow, Seasonal, Emblem, Crown, Component, or Completed).
  static bool useReforger(
    PlayerState player,
    UnitInstance target,
    Random rng,
  ) {
    if (player.reforgerCount <= 0 || target.itemIds.isEmpty) return false;
    _consumeUtility(
      player,
      'reforger',
      () => player.reforgers,
      () => player.reforgers--,
    );
    for (final id in List<String>.from(target.itemIds)) {
      final def = ItemsData.byId(id);
      if (def == null) {
        player.itemBag.add(id);
      } else {
        player.itemBag.add(_reforgeReplacementFor(id, def, rng));
      }
    }
    target.itemIds.clear();
    return true;
  }

  /// Uses a Reforger to reroll a single item inside [player.itemBag] at [bagIndex]
  /// into a different random item of the same tier.
  static bool reforgeBagItem(
    PlayerState player,
    int bagIndex,
    Random rng,
  ) {
    if (player.reforgerCount <= 0) return false;
    if (bagIndex < 0 || bagIndex >= player.itemBag.length) return false;
    final id = player.itemBag[bagIndex];
    final def = ItemsData.byId(id);
    if (def == null || def.isConsumable) return false;

    final removedIdx = player.itemBag.indexOf('reforger');
    int adjustedIdx = bagIndex;
    if (removedIdx != -1) {
      if (removedIdx == bagIndex) return false;
      player.itemBag.removeAt(removedIdx);
      if (removedIdx < bagIndex) adjustedIdx--;
    } else if (player.reforgers > 0) {
      player.reforgers--;
    } else {
      return false;
    }

    player.itemBag[adjustedIdx] = _reforgeReplacementFor(id, def, rng);
    return true;
  }

  /// Removes a single equipped item at [itemIndex] back into the item bag (free).
  static bool unequipItemFromUnit(
    PlayerState player,
    UnitInstance unit,
    int itemIndex,
  ) {
    if (itemIndex < 0 || itemIndex >= unit.itemIds.length) return false;
    final removed = unit.itemIds.removeAt(itemIndex);
    player.itemBag.add(removed);
    return true;
  }

  /// Removes all equipped items from [unit] back into the item bag (free).
  static bool unequipAllItemsFromUnit(
    PlayerState player,
    UnitInstance unit,
  ) {
    if (unit.itemIds.isEmpty) return false;
    player.itemBag.addAll(unit.itemIds);
    unit.itemIds.clear();
    return true;
  }

  /// Combines two component items inside [player.itemBag] at distinct indices.
  /// Places the crafted item at [toIndex] (adjusted if [fromIndex] < [toIndex]).
  static ItemDefinition? combineInBag(
    PlayerState player,
    int fromIndex,
    int toIndex,
  ) {
    if (fromIndex == toIndex) return null;
    if (fromIndex < 0 ||
        fromIndex >= player.itemBag.length ||
        toIndex < 0 ||
        toIndex >= player.itemBag.length) {
      return null;
    }
    final combined = ItemsData.combineItems(
      player.itemBag[fromIndex],
      player.itemBag[toIndex],
    );
    if (combined == null) return null;
    player.itemBag.removeAt(fromIndex);
    final adjustedTo = fromIndex < toIndex ? toIndex - 1 : toIndex;
    player.itemBag[adjustedTo] = combined.id;
    return combined;
  }

  /// Returns true when equipping [candidateItemId] (emblem) would grant a trait
  /// that [unit] already possesses innately or via an already-equipped emblem.
  static bool wouldDuplicateEmblemTrait(
    UnitInstance unit,
    String candidateItemId,
    SetDefinition? set,
  ) {
    if (set == null) return false;
    final emTrait = set.emblemTraitFor(candidateItemId);
    if (emTrait == null) return false;
    return SynergyCalculator.effectiveTraitsOf(unit, set).contains(emTrait.id);
  }

  /// Live craft preview when dragging/hovering [itemId] over [unit].
  static (ItemDefinition? result, bool canEquip) previewEquipResult(
    UnitInstance unit,
    String itemId, {
    SetDefinition? set,
  }) {
    final item = ItemsData.byId(itemId);
    if (item == null) return (null, false);
    if (item.isConsumable) {
      if (item.id == 'duplicator') return (item, true);
      if (item.id == 'reforger' || item.id == 'remover') {
        return (item, unit.itemIds.isNotEmpty);
      }
      return (null, false);
    }
    if (item.isComponent) {
      final hasTG = unit.itemIds
          .any((id) => ItemsData.byId(id)?.passiveKey == 'thiefs_gloves');
      if (hasTG) return (null, false);
      final compIdx = unit.itemIds.indexWhere(
        (id) => ItemsData.byId(id)?.isComponent ?? false,
      );
      if (compIdx != -1) {
        final combined = ItemsData.combineItems(unit.itemIds[compIdx], itemId);
        if (combined != null) {
          if (wouldDuplicateEmblemTrait(unit, combined.id, set)) {
            return (null, false);
          }
          return (combined, true);
        }
      }
    }
    final existingTG = unit.itemIds
        .any((id) => ItemsData.byId(id)?.passiveKey == 'thiefs_gloves');
    if (existingTG) return (null, false);
    if (item.passiveKey == 'thiefs_gloves' && unit.itemIds.isNotEmpty) {
      return (null, false);
    }
    if (wouldDuplicateEmblemTrait(unit, itemId, set)) {
      return (null, false);
    }
    if (unit.itemIds.length < 3) return (item, true);
    return (null, false);
  }

  static bool equipItemOnUnit(
    PlayerState player,
    UnitInstance unit,
    String itemId, {
    bool fromBag = true,
    int? bagIndex,
    SetDefinition? set,
  }) {
    final item = ItemsData.byId(itemId);
    if (item == null || item.isConsumable) return false;

    void removeFromBag() {
      if (!fromBag) return;
      if (bagIndex != null &&
          bagIndex >= 0 &&
          bagIndex < player.itemBag.length &&
          player.itemBag[bagIndex] == itemId) {
        player.itemBag.removeAt(bagIndex);
      } else {
        player.itemBag.remove(itemId);
      }
    }

    final existingTG = unit.itemIds
        .any((id) => ItemsData.byId(id)?.passiveKey == 'thiefs_gloves');
    if (existingTG ||
        (item.passiveKey == 'thiefs_gloves' && unit.itemIds.isNotEmpty)) {
      if (!fromBag) {
        player.itemBag.add(itemId);
      }
      return false;
    }

    if (item.isComponent) {
      final compIdx = unit.itemIds.indexWhere(
        (id) => ItemsData.byId(id)?.isComponent ?? false,
      );
      if (compIdx != -1) {
        final existingComp = unit.itemIds[compIdx];
        final combined = ItemsData.combineItems(existingComp, itemId);
        if (combined != null) {
          if (wouldDuplicateEmblemTrait(unit, combined.id, set)) {
            if (!fromBag) {
              player.itemBag.add(itemId);
            }
            return false;
          }
          removeFromBag();
          unit.itemIds[compIdx] = combined.id;
          return true;
        }
      }
    }

    if (wouldDuplicateEmblemTrait(unit, itemId, set)) {
      if (!fromBag) {
        player.itemBag.add(itemId);
      }
      return false;
    }

    if (unit.itemIds.length < 3) {
      removeFromBag();
      unit.itemIds.add(itemId);
      return true;
    }

    if (!fromBag) {
      player.itemBag.add(itemId);
    }
    return false;
  }
}
