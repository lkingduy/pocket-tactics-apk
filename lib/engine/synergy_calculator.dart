import '../models/set_definition.dart';
import '../models/unit_instance.dart';

class ActiveTrait {
  final TraitDefinition trait;
  final int count;
  final TraitTier? activeTier;
  final TraitTier? nextTier;
  final int activeTierIndex; // 0 if inactive, 1..N if active

  const ActiveTrait({
    required this.trait,
    required this.count,
    required this.activeTier,
    required this.nextTier,
    this.activeTierIndex = 0,
  });

  bool get isActive => activeTier != null;
}

class ActiveTraitMechanic {
  final TraitDefinition trait;
  final int tierIndex;
  final TraitMechanicSpec spec;

  const ActiveTraitMechanic({
    required this.trait,
    required this.tierIndex,
    required this.spec,
  });
}

class SynergyResult {
  final List<ActiveTrait> traits;

  /// Only bonuses from traits marked [TraitDefinition.teamWide] == true.
  final StatBonus teamBonus;

  /// Bonuses scoped ONLY to units that possess that trait (or hold its Emblem).
  final Map<String, StatBonus> traitBonuses;

  /// Active special trait mechanic tiers keyed by [TraitDefinition.mechanicKey].
  final Map<String, int> activeMechanics;

  /// Data-driven active trait mechanic specifications for all 19 sets.
  final List<ActiveTraitMechanic> activeMechanicSpecs;

  const SynergyResult({
    required this.traits,
    required this.teamBonus,
    this.traitBonuses = const {},
    this.activeMechanics = const {},
    this.activeMechanicSpecs = const [],
  });

  /// Returns the combined synergy bonus applicable to a unit with [unitTraits].
  StatBonus bonusForUnit(Iterable<String> unitTraits) {
    var total = teamBonus;
    for (final tid in unitTraits) {
      final b = traitBonuses[tid];
      if (b != null) total = total + b;
    }
    return total;
  }

  bool isTraitActive(String traitId) =>
      traits.any((t) => t.trait.id == traitId && t.isActive);
}

class SynergyCalculator {
  /// Returns all traits a unit counts as having (innate + equipped Spatula Emblems + S19 Collab).
  static Set<String> effectiveTraitsOf(
    UnitInstance unit,
    SetDefinition set, {
    List<String> collabChampionIds = const [],
  }) {
    final champ = set.getChampion(unit.championId);
    final res = <String>{if (champ != null) ...champ.traits};
    if (set.features.hasCollabTrait &&
        collabChampionIds.contains(unit.championId) &&
        set.getTrait('collab') != null) {
      res.add('collab');
    }
    for (final itemId in unit.itemIds) {
      final emTrait = set.emblemTraitFor(itemId);
      if (emTrait != null) res.add(emTrait.id);
    }
    return res;
  }

  static SynergyResult calculate(
    List<UnitInstance> boardUnits,
    SetDefinition set, {
    List<String> collabChampionIds = const [],
  }) {
    final uniqueChamps = <String>{};
    final counts = <String, int>{};
    final isS19Kda = set.seasonNumber == 19 && set.getTrait('kda') != null;
    final kdaStarsByChamp = <String, int>{};

    for (final unit in boardUnits) {
      final champ = set.getChampion(unit.championId);
      if (champ == null) continue;
      final firstCopy = uniqueChamps.add(champ.id);
      final hasCollab = set.features.hasCollabTrait &&
          collabChampionIds.contains(champ.id) &&
          set.getTrait('collab') != null;

      if (firstCopy) {
        for (int i = 0; i < champ.traits.length; i++) {
          final tid = champ.traits[i];
          if (isS19Kda && tid == 'kda') {
            kdaStarsByChamp[champ.id] = unit.starLevel;
            continue;
          }
          final add = (i == 0 && champ.traitBonusCount > 1)
              ? champ.traitBonusCount
              : 1;
          counts[tid] = (counts[tid] ?? 0) + add;
        }
        if (hasCollab && !champ.traits.contains('collab')) {
          counts['collab'] = (counts['collab'] ?? 0) + 1;
        }
      } else if (isS19Kda && champ.traits.contains('kda')) {
        final prev = kdaStarsByChamp[champ.id] ?? 0;
        if (unit.starLevel > prev) kdaStarsByChamp[champ.id] = unit.starLevel;
      }

      // Equipped Spatula/Pan emblems grant +1 to the emblem trait only when not
      // innate to the champion and at most once per trait per unit instance.
      final unitEmblemTraits = <String>{};
      for (final itemId in unit.itemIds) {
        final emTrait = set.emblemTraitFor(itemId);
        if (emTrait != null &&
            !champ.traits.contains(emTrait.id) &&
            unitEmblemTraits.add(emTrait.id)) {
          if (isS19Kda && emTrait.id == 'kda') {
            final prev = kdaStarsByChamp[unit.id] ?? 0;
            if (unit.starLevel > prev) kdaStarsByChamp[unit.id] = unit.starLevel;
          } else {
            counts[emTrait.id] = (counts[emTrait.id] ?? 0) + 1;
          }
        }
      }
      // Chosen / Headliner adds +1 to its bonus trait even if another copy exists.
      if (unit.isChosen && unit.bonusTraitId != null) {
        final tid = unit.bonusTraitId!;
        if (isS19Kda && tid == 'kda') {
          kdaStarsByChamp['${unit.id}_chosen'] = 1;
        } else {
          counts[tid] = (counts[tid] ?? 0) + 1;
        }
      }
    }

    if (kdaStarsByChamp.isNotEmpty) {
      counts['kda'] = kdaStarsByChamp.values.fold(0, (a, b) => a + b);
    }

    final list = <ActiveTrait>[];
    var teamBonus = const StatBonus();
    final traitBonuses = <String, StatBonus>{};
    final activeMechanics = <String, int>{};
    final activeMechanicSpecs = <ActiveTraitMechanic>[];

    for (final entry in counts.entries) {
      final trait = set.getTrait(entry.key);
      if (trait == null) continue;
      final c = entry.value;
      TraitTier? active;
      TraitTier? next;
      int activeIdx = 0;
      for (int i = 0; i < trait.tiers.length; i++) {
        final t = trait.tiers[i];
        if (c >= t.count) {
          active = t;
          activeIdx = i + 1;
        } else {
          next ??= t;
        }
      }
      // Honor explicit exactCounts from TraitMechanicSpec (e.g. ninja/ace/emissary/mentor/rival).
      final exact = trait.mechanicSpec?.exactCounts;
      if (exact != null && exact.isNotEmpty) {
        if (!exact.contains(c)) {
          active = null;
          activeIdx = 0;
        }
      } else {
        // Legacy fallback exact-count rules if spec absent.
        if ((trait.id == 'ninja' ||
                trait.id == 'emissary' ||
                trait.id == 'mentor' ||
                trait.id == 'ace') &&
            c != 1 &&
            c != 4) {
          active = null;
          activeIdx = 0;
        }
        if (trait.id == 'rival' && c != 1) {
          active = null;
          activeIdx = 0;
        }
      }

      if (active != null) {
        if (trait.teamWide) {
          teamBonus = teamBonus + active.bonus;
        } else {
          traitBonuses[trait.id] =
              (traitBonuses[trait.id] ?? const StatBonus()) + active.bonus;
        }
        if (trait.mechanicKey != null) {
          final prev = activeMechanics[trait.mechanicKey!] ?? 0;
          if (activeIdx > prev) activeMechanics[trait.mechanicKey!] = activeIdx;
        }
        if (trait.mechanicSpec != null) {
          activeMechanicSpecs.add(ActiveTraitMechanic(
            trait: trait,
            tierIndex: activeIdx,
            spec: trait.mechanicSpec!,
          ));
        }
      }

      list.add(ActiveTrait(
        trait: trait,
        count: c,
        activeTier: active,
        nextTier: next,
        activeTierIndex: activeIdx,
      ));
    }

    list.sort((a, b) {
      if (a.isActive && !b.isActive) return -1;
      if (!a.isActive && b.isActive) return 1;
      final tierRankA = _tierRank(a.activeTier?.tier);
      final tierRankB = _tierRank(b.activeTier?.tier);
      if (tierRankA != tierRankB) return tierRankB.compareTo(tierRankA);
      return b.count.compareTo(a.count);
    });

    return SynergyResult(
      traits: list,
      teamBonus: teamBonus,
      traitBonuses: traitBonuses,
      activeMechanics: activeMechanics,
      activeMechanicSpecs: activeMechanicSpecs,
    );
  }

  static int _tierRank(String? tier) => switch (tier) {
        'prismatic' => 4,
        'gold' => 3,
        'silver' => 2,
        'bronze' => 1,
        _ => 0,
      };
}
