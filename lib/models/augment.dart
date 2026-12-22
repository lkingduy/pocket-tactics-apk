import 'package:flutter/painting.dart';
import 'set_definition.dart';

enum AugmentTier {
  silver,
  gold,
  prismatic;

  String get displayName => switch (this) {
        AugmentTier.silver => 'Bạc',
        AugmentTier.gold => 'Vàng',
        AugmentTier.prismatic => 'Kim Cương',
      };

  Color get color => switch (this) {
        AugmentTier.silver => const Color(0xFFB8C7D9),
        AugmentTier.gold => const Color(0xFFF5B727),
        AugmentTier.prismatic => const Color(0xFFC084FC),
      };
}

enum AugmentEffectType {
  goldNow,
  xpNow,
  extraMaxUnits,
  bonusComponents,
  bonusInterestCap,
  freeRerollsPerRound,
  combatStats,
  hpRegenPlayer,
}

class AugmentDefinition {
  final String id;
  final String name;
  final String description;
  final AugmentTier tier;
  final AugmentEffectType effectType;
  final double value;
  final StatBonus combatBonus;

  const AugmentDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.tier,
    required this.effectType,
    this.value = 0,
    this.combatBonus = const StatBonus(),
  });
}
