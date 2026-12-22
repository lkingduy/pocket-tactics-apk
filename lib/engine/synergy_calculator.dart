import '../models/set_definition.dart';
import '../models/unit_instance.dart';

class ActiveTrait {
  final TraitDefinition trait;
  final int count;
  final TraitTier? activeTier;
  final TraitTier? nextTier;

  const ActiveTrait({
    required this.trait,
    required this.count,
    required this.activeTier,
    required this.nextTier,
  });

  bool get isActive => activeTier != null;
}

class SynergyResult {
  final List<ActiveTrait> traits;
  final StatBonus teamBonus;

  const SynergyResult({
    required this.traits,
    required this.teamBonus,
  });
}

class SynergyCalculator {
  static SynergyResult calculate(
    List<UnitInstance> boardUnits,
    SetDefinition set,
  ) {
    final uniqueChamps = <String>{};
    final counts = <String, int>{};

    for (final unit in boardUnits) {
      final champ = set.getChampion(unit.championId);
      if (champ == null) continue;
      final firstCopy = uniqueChamps.add(champ.id);
      if (firstCopy) {
        for (int i = 0; i < champ.traits.length; i++) {
          final tid = champ.traits[i];
          // Dragons (slots >= 2) grant traitBonusCount (3) to their first/origin trait.
          final add = (i == 0 && champ.traitBonusCount > 1)
              ? champ.traitBonusCount
              : 1;
          counts[tid] = (counts[tid] ?? 0) + add;
        }
      }
      // Chosen / Headliner adds +1 to its bonus trait even if another copy exists.
      if (unit.isChosen && unit.bonusTraitId != null) {
        final tid = unit.bonusTraitId!;
        counts[tid] = (counts[tid] ?? 0) + 1;
      }
    }

    final list = <ActiveTrait>[];
    var totalBonus = const StatBonus();

    for (final entry in counts.entries) {
      final trait = set.getTrait(entry.key);
      if (trait == null) continue;
      final c = entry.value;
      TraitTier? active;
      TraitTier? next;
      for (final t in trait.tiers) {
        if (c >= t.count) {
          active = t;
        } else {
          next ??= t;
        }
      }
      if (active != null) {
        totalBonus = totalBonus + active.bonus;
      }
      list.add(ActiveTrait(
        trait: trait,
        count: c,
        activeTier: active,
        nextTier: next,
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

    return SynergyResult(traits: list, teamBonus: totalBonus);
  }

  static int _tierRank(String? tier) => switch (tier) {
        'prismatic' => 4,
        'gold' => 3,
        'silver' => 2,
        'bronze' => 1,
        _ => 0,
      };
}
