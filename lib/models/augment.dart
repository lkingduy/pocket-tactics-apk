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

enum AugmentKind {
  general,
  trait,
  hero,
  legend,
  prismaticQuest,
  hacked;

  String get badge => switch (this) {
        AugmentKind.general => 'CHUNG',
        AugmentKind.trait => 'TỘC/HỆ',
        AugmentKind.hero => 'ANH HÙNG',
        AugmentKind.legend => 'HUYỀN THOẠI',
        AugmentKind.prismaticQuest => 'NHIỆM VỤ KC',
        AugmentKind.hacked => 'HACK',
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
  bonusArtifact,
  bonusRadiant,
  bonusSupport,
  bonusShadow,
  bonusEmblem,
  bonusFryingPan,
  bonusDuplicator,
  bonusPowerSnax,
  bonusSeasonalItem,
  heroBuff,
  prismaticQuest,
  hackedDual,
}

class AugmentDefinition {
  final String id;
  final String name;
  final String description;
  final AugmentTier tier;
  final AugmentEffectType effectType;
  final double value;
  final StatBonus combatBonus;
  final AugmentKind kind;
  final int? seasonNumber; // null = shared pool for S6-S19
  final String? legendId;
  final String? traitId;
  final String? heroChampionId;
  final String? seasonalGroup; // e.g. 'shimmerscale', 'inkshadow', 'chembaron', 'exotech'

  const AugmentDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.tier,
    required this.effectType,
    this.value = 0,
    this.combatBonus = const StatBonus(),
    this.kind = AugmentKind.general,
    this.seasonNumber,
    this.legendId,
    this.traitId,
    this.heroChampionId,
    this.seasonalGroup,
  });
}
