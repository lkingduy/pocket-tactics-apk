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

enum AugmentTargetScope {
  team,
  strongestCarry,
  tankiestFrontline,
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

  // Declarative SSOT reward fields (eliminates aug.id hardcoding in GameController)
  final int instantGold;
  final int instantXp;
  final int instantFreeRerolls;
  final int freeRerollsPerRound;
  final int instantPlayerHp;
  final int bonusInterestCap;
  final int extraMaxUnits;
  final int bonusPowerSnax;
  final int bonusComponents;
  final int bonusArtifacts;
  final int bonusRadiants;
  final int bonusSupports;
  final int bonusShadows;
  final int bonusEmblems;
  final int bonusSeasonalItems;
  final int bonusDuplicators;
  final int bonusSpatulas;
  final int bonusFryingPans;
  final int bonusReforgers;
  final int unlockInstantCount;
  final int prismaticQuestSteps;
  final AugmentTargetScope targetScope;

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
    this.instantGold = 0,
    this.instantXp = 0,
    this.instantFreeRerolls = 0,
    this.freeRerollsPerRound = 0,
    this.instantPlayerHp = 0,
    this.bonusInterestCap = 0,
    this.extraMaxUnits = 0,
    this.bonusPowerSnax = 0,
    this.bonusComponents = 0,
    this.bonusArtifacts = 0,
    this.bonusRadiants = 0,
    this.bonusSupports = 0,
    this.bonusShadows = 0,
    this.bonusEmblems = 0,
    this.bonusSeasonalItems = 0,
    this.bonusDuplicators = 0,
    this.bonusSpatulas = 0,
    this.bonusFryingPans = 0,
    this.bonusReforgers = 0,
    this.unlockInstantCount = 0,
    this.prismaticQuestSteps = 0,
    this.targetScope = AugmentTargetScope.team,
  });
}
