import 'package:flutter/painting.dart';

/// Special seasonal mechanic that differentiates gameplay across all 19 TFT seasons.
enum SetMechanic {
  classic, // S1
  elements, // S2: Elemental Hexes
  galaxies, // S3: Galaxies
  chosen, // S4: Chosen + Lantern
  reckoning, // S5: Shadow/Radiant Armory + Divine Blessing
  augments, // S6: Hextech Portals + Augments
  dragons, // S7: 2-slot Dragons + Treasure Dragon + Shimmerscale
  heroAugments, // S8: Hero Augments
  legends, // S9: Region Portals + Legends
  headliner, // S10: Headliner + Spotlights + Heartsteel
  encounters, // S11: Encounters + Inkshadow Tattoos
  charms, // S12: Shop Charms + Frying Pan
  anomaly, // S13: Anomaly 4-6 + Chem-Baron
  hacks, // S14: Cyber City Hacks + Exotech
  powerUps, // S15: Power Snax Power Ups
  unlockables, // S16: Unlockable Champions
  spaceGods, // S17: Realm of the Gods (replaces Carousel)
  wisps, // S18: Shop Wisps + Hidden Traits
  prismaticTour; // S19: Unlocks 2.0 (7g) + Collab + Prismatic Quests

  static SetMechanic fromString(String value) {
    return switch (value) {
      'elements' => SetMechanic.elements,
      'galaxies' => SetMechanic.galaxies,
      'chosen' => SetMechanic.chosen,
      'reckoning' => SetMechanic.reckoning,
      'augments' => SetMechanic.augments,
      'dragons' => SetMechanic.dragons,
      'heroAugments' => SetMechanic.heroAugments,
      'legends' => SetMechanic.legends,
      'headliner' => SetMechanic.headliner,
      'encounters' => SetMechanic.encounters,
      'charms' => SetMechanic.charms,
      'anomaly' => SetMechanic.anomaly,
      'hacks' => SetMechanic.hacks,
      'powerUps' => SetMechanic.powerUps,
      'unlockables' => SetMechanic.unlockables,
      'spaceGods' => SetMechanic.spaceGods,
      'wisps' => SetMechanic.wisps,
      'prismaticTour' => SetMechanic.prismaticTour,
      _ => SetMechanic.classic,
    };
  }

  String get displayName => switch (this) {
        SetMechanic.classic => 'Nguyên Bản',
        SetMechanic.elements => 'Ô Nguyên Tố',
        SetMechanic.galaxies => 'Vô Hạn Thiên Hà',
        SetMechanic.chosen => 'Tinh Anh (Chosen)',
        SetMechanic.reckoning => 'Ánh Sáng & Phúc Lành',
        SetMechanic.augments => 'Lõi Công Nghệ',
        SetMechanic.dragons => 'Long Thần (2 ô)',
        SetMechanic.heroAugments => 'Lõi Anh Hùng',
        SetMechanic.legends => 'Huyền Thoại & Cổng',
        SetMechanic.headliner => 'Siêu Sao (Headliner)',
        SetMechanic.encounters => 'Kỳ Ngộ (Encounters)',
        SetMechanic.charms => 'Bùa (Charms)',
        SetMechanic.anomaly => 'Dị Thường (Anomaly)',
        SetMechanic.hacks => 'Biến Cố Hack',
        SetMechanic.powerUps => 'Thức Tỉnh (Power Ups)',
        SetMechanic.unlockables => 'Mở Khóa Tướng',
        SetMechanic.spaceGods => 'Cõi Chư Thần',
        SetMechanic.wisps => 'Tinh Linh Rừng (Wisps)',
        SetMechanic.prismaticTour => 'Tour Kim Cương',
      };

  String get shortBadge => switch (this) {
        SetMechanic.classic => 'CLASSIC',
        SetMechanic.elements => 'NGUYÊN TỐ',
        SetMechanic.galaxies => 'THIÊN HÀ',
        SetMechanic.chosen => 'TINH ANH',
        SetMechanic.reckoning => 'ÁNH SÁNG',
        SetMechanic.augments => 'LÕI CN',
        SetMechanic.dragons => 'LONG THẦN',
        SetMechanic.heroAugments => 'ANH HÙNG',
        SetMechanic.legends => 'HUYỀN THOẠI',
        SetMechanic.headliner => 'SIÊU SAO',
        SetMechanic.encounters => 'KỲ NGỘ',
        SetMechanic.charms => 'BÙA',
        SetMechanic.anomaly => 'DỊ THƯỜNG',
        SetMechanic.hacks => 'HACK',
        SetMechanic.powerUps => 'THỨC TỈNH',
        SetMechanic.unlockables => 'MỞ KHÓA',
        SetMechanic.spaceGods => 'CHƯ THẦN',
        SetMechanic.wisps => 'TINH LINH',
        SetMechanic.prismaticTour => 'PRISMATIC',
      };
}

/// Feature flags describing every layered seasonal system active for a set.
class SeasonFeatures {
  final bool hasCarousel;
  final bool hasAugments;
  final bool hasPortals;
  final bool hasGalaxies;
  final bool hasElementalHexes;
  final bool hasRadiantArmory;
  final bool hasShadowArmory;
  final bool hasArtifactArmory;
  final bool hasHeroAugments;
  final bool hasLegends;
  final bool hasEncounters;
  final bool hasCharms;
  final bool hasAnomaly;
  final bool hasHacks;
  final bool hasPowerUps;
  final bool hasUnlocks;
  final bool hasGodsRealm;
  final bool hasWisps;
  final bool hasCollabTrait;
  final bool hasPrismaticQuests;
  final bool hasFryingPan;
  final String? seasonalItemGroup; // shimmerscale, inkshadow, chembaron, exotech

  const SeasonFeatures({
    this.hasCarousel = true,
    this.hasAugments = false,
    this.hasPortals = false,
    this.hasGalaxies = false,
    this.hasElementalHexes = false,
    this.hasRadiantArmory = false,
    this.hasShadowArmory = false,
    this.hasArtifactArmory = false,
    this.hasHeroAugments = false,
    this.hasLegends = false,
    this.hasEncounters = false,
    this.hasCharms = false,
    this.hasAnomaly = false,
    this.hasHacks = false,
    this.hasPowerUps = false,
    this.hasUnlocks = false,
    this.hasGodsRealm = false,
    this.hasWisps = false,
    this.hasCollabTrait = false,
    this.hasPrismaticQuests = false,
    this.hasFryingPan = false,
    this.seasonalItemGroup,
  });

  /// Historically accurate defaults derived from seasonNumber (S1-S5: NO Augments, S6-S19: Augments).
  factory SeasonFeatures.forSeason(int seasonNumber, SetMechanic mechanic) {
    return SeasonFeatures(
      hasCarousel: seasonNumber != 17 && mechanic != SetMechanic.spaceGods,
      hasAugments: seasonNumber >= 6,
      hasPortals: seasonNumber == 6 || seasonNumber == 9 || seasonNumber == 10,
      hasGalaxies: seasonNumber == 3 || mechanic == SetMechanic.galaxies,
      hasElementalHexes: seasonNumber == 2 || mechanic == SetMechanic.elements,
      hasRadiantArmory: seasonNumber == 5 || seasonNumber == 9 || seasonNumber == 11,
      hasShadowArmory: false,
      hasArtifactArmory: seasonNumber == 4 || seasonNumber == 9 || seasonNumber == 11 || seasonNumber == 16,
      hasHeroAugments: seasonNumber == 8 || mechanic == SetMechanic.heroAugments,
      hasLegends: seasonNumber == 9 || mechanic == SetMechanic.legends,
      hasEncounters: seasonNumber == 11 || seasonNumber == 13 || seasonNumber == 14 || seasonNumber == 15 || seasonNumber == 19,
      hasCharms: seasonNumber == 12 || mechanic == SetMechanic.charms,
      hasAnomaly: seasonNumber == 13 || mechanic == SetMechanic.anomaly,
      hasHacks: seasonNumber == 14 || mechanic == SetMechanic.hacks,
      hasPowerUps: seasonNumber == 15 || mechanic == SetMechanic.powerUps,
      hasUnlocks: seasonNumber == 16 || seasonNumber == 19 || mechanic == SetMechanic.unlockables || mechanic == SetMechanic.prismaticTour,
      hasGodsRealm: seasonNumber == 17 || mechanic == SetMechanic.spaceGods,
      hasWisps: seasonNumber == 18 || mechanic == SetMechanic.wisps,
      hasCollabTrait: seasonNumber == 19 || mechanic == SetMechanic.prismaticTour,
      hasPrismaticQuests: seasonNumber == 19 || mechanic == SetMechanic.prismaticTour,
      hasFryingPan: seasonNumber >= 12,
      seasonalItemGroup: switch (seasonNumber) {
        7 => 'shimmerscale',
        9 => 'zaun',
        11 => 'inkshadow',
        13 => 'chembaron',
        14 => 'exotech',
        _ => null,
      },
    );
  }

  factory SeasonFeatures.fromJson(
    Map<String, dynamic>? json,
    int seasonNumber,
    SetMechanic mechanic,
  ) {
    final base = SeasonFeatures.forSeason(seasonNumber, mechanic);
    if (json == null) return base;
    return SeasonFeatures(
      hasCarousel: (json['hasCarousel'] as bool?) ?? base.hasCarousel,
      hasAugments: (json['hasAugments'] as bool?) ?? base.hasAugments,
      hasPortals: (json['hasPortals'] as bool?) ?? base.hasPortals,
      hasGalaxies: (json['hasGalaxies'] as bool?) ?? base.hasGalaxies,
      hasElementalHexes: (json['hasElementalHexes'] as bool?) ?? base.hasElementalHexes,
      hasRadiantArmory: (json['hasRadiantArmory'] as bool?) ?? base.hasRadiantArmory,
      hasShadowArmory: (json['hasShadowArmory'] as bool?) ?? base.hasShadowArmory,
      hasArtifactArmory: (json['hasArtifactArmory'] as bool?) ?? base.hasArtifactArmory,
      hasHeroAugments: (json['hasHeroAugments'] as bool?) ?? base.hasHeroAugments,
      hasLegends: (json['hasLegends'] as bool?) ?? base.hasLegends,
      hasEncounters: (json['hasEncounters'] as bool?) ?? base.hasEncounters,
      hasCharms: (json['hasCharms'] as bool?) ?? base.hasCharms,
      hasAnomaly: (json['hasAnomaly'] as bool?) ?? base.hasAnomaly,
      hasHacks: (json['hasHacks'] as bool?) ?? base.hasHacks,
      hasPowerUps: (json['hasPowerUps'] as bool?) ?? base.hasPowerUps,
      hasUnlocks: (json['hasUnlocks'] as bool?) ?? base.hasUnlocks,
      hasGodsRealm: (json['hasGodsRealm'] as bool?) ?? base.hasGodsRealm,
      hasWisps: (json['hasWisps'] as bool?) ?? base.hasWisps,
      hasCollabTrait: (json['hasCollabTrait'] as bool?) ?? base.hasCollabTrait,
      hasPrismaticQuests: (json['hasPrismaticQuests'] as bool?) ?? base.hasPrismaticQuests,
      hasFryingPan: (json['hasFryingPan'] as bool?) ?? base.hasFryingPan,
      seasonalItemGroup: (json['seasonalItemGroup'] as String?) ?? base.seasonalItemGroup,
    );
  }

  Map<String, dynamic> toJson() => {
        'hasCarousel': hasCarousel,
        'hasAugments': hasAugments,
        'hasPortals': hasPortals,
        'hasGalaxies': hasGalaxies,
        'hasElementalHexes': hasElementalHexes,
        'hasRadiantArmory': hasRadiantArmory,
        'hasShadowArmory': hasShadowArmory,
        'hasArtifactArmory': hasArtifactArmory,
        'hasHeroAugments': hasHeroAugments,
        'hasLegends': hasLegends,
        'hasEncounters': hasEncounters,
        'hasCharms': hasCharms,
        'hasAnomaly': hasAnomaly,
        'hasHacks': hasHacks,
        'hasPowerUps': hasPowerUps,
        'hasUnlocks': hasUnlocks,
        'hasGodsRealm': hasGodsRealm,
        'hasWisps': hasWisps,
        'hasCollabTrait': hasCollabTrait,
        'hasPrismaticQuests': hasPrismaticQuests,
        'hasFryingPan': hasFryingPan,
        if (seasonalItemGroup != null) 'seasonalItemGroup': seasonalItemGroup,
      };
}

/// Crowd control types supported by the combat engine.
enum CcType {
  none,
  stun,
  knockup,
  freeze,
  chill,
  taunt,
  disarm;

  static CcType fromString(String value) {
    return switch (value) {
      'stun' => CcType.stun,
      'knockup' => CcType.knockup,
      'freeze' => CcType.freeze,
      'chill' => CcType.chill,
      'taunt' => CcType.taunt,
      'disarm' => CcType.disarm,
      _ => CcType.none,
    };
  }
}

/// Ability execution archetypes used by the combat engine.
enum AbilityType {
  singleNuke,
  aoeBlast,
  lineShot,
  shieldBuff,
  healTeam,
  assassinStrike,
  multiShot,
  spinWhirlwind,
  laserBeam,
  meteorStrike,
  knockupSlam,
  dashStrike,
  chainLightning,
  summonUnit,
  empowerBuff,
  executeStrike;

  static AbilityType fromString(String value) {
    return switch (value) {
      'aoeBlast' => AbilityType.aoeBlast,
      'lineShot' => AbilityType.lineShot,
      'shieldBuff' => AbilityType.shieldBuff,
      'healTeam' => AbilityType.healTeam,
      'assassinStrike' => AbilityType.assassinStrike,
      'multiShot' => AbilityType.multiShot,
      'spinWhirlwind' => AbilityType.spinWhirlwind,
      'laserBeam' => AbilityType.laserBeam,
      'meteorStrike' => AbilityType.meteorStrike,
      'knockupSlam' => AbilityType.knockupSlam,
      'dashStrike' => AbilityType.dashStrike,
      'chainLightning' => AbilityType.chainLightning,
      'summonUnit' => AbilityType.summonUnit,
      'empowerBuff' => AbilityType.empowerBuff,
      'executeStrike' => AbilityType.executeStrike,
      _ => AbilityType.singleNuke,
    };
  }
}

/// Targeting strategy for the composable multi-effect ability pipeline.
enum AbilityTargeting {
  current,
  nearest,
  farthest,
  lowestHp,
  highestHp,
  densestCluster,
  lowestHpAlly,
  self,
  randomEnemies,
  line;

  static AbilityTargeting? fromString(String? value) {
    if (value == null || value.isEmpty) return null;
    return switch (value) {
      'current' => AbilityTargeting.current,
      'nearest' => AbilityTargeting.nearest,
      'farthest' => AbilityTargeting.farthest,
      'lowestHp' => AbilityTargeting.lowestHp,
      'highestHp' => AbilityTargeting.highestHp,
      'densestCluster' => AbilityTargeting.densestCluster,
      'lowestHpAlly' => AbilityTargeting.lowestHpAlly,
      'self' => AbilityTargeting.self,
      'randomEnemies' => AbilityTargeting.randomEnemies,
      'line' => AbilityTargeting.line,
      _ => null,
    };
  }
}

/// Atomic effect types executed by [AbilityEffectPipeline].
enum AbilityEffectType {
  damage,
  shield,
  selfHeal,
  allyHeal,
  cc,
  pull,
  push,
  throwUnit,
  dashToTarget,
  blinkBackline,
  untargetable,
  manaDrain,
  manaGrant,
  manaRefundOnKill,
  execute,
  permanentStack,
  transform,
  clone,
  revive,
  summon,
  buffAs,
  buffStats,
  debuffResists,
  burnWound,
  dotDamage,
  damageReductionBuff,
  allyShield,
  allyMaxHpBuff,
  ccImmune,
  invulnerableParry,
  allyRevive,
  allyBuffStats;

  static AbilityEffectType fromString(String value) {
    return switch (value) {
      'damage' => AbilityEffectType.damage,
      'shield' => AbilityEffectType.shield,
      'selfHeal' => AbilityEffectType.selfHeal,
      'allyHeal' => AbilityEffectType.allyHeal,
      'cc' => AbilityEffectType.cc,
      'pull' => AbilityEffectType.pull,
      'push' => AbilityEffectType.push,
      'throwUnit' => AbilityEffectType.throwUnit,
      'dashToTarget' => AbilityEffectType.dashToTarget,
      'blinkBackline' => AbilityEffectType.blinkBackline,
      'untargetable' => AbilityEffectType.untargetable,
      'manaDrain' => AbilityEffectType.manaDrain,
      'manaGrant' => AbilityEffectType.manaGrant,
      'manaRefundOnKill' => AbilityEffectType.manaRefundOnKill,
      'execute' => AbilityEffectType.execute,
      'permanentStack' => AbilityEffectType.permanentStack,
      'transform' => AbilityEffectType.transform,
      'clone' => AbilityEffectType.clone,
      'revive' => AbilityEffectType.revive,
      'summon' => AbilityEffectType.summon,
      'buffAs' => AbilityEffectType.buffAs,
      'buffStats' => AbilityEffectType.buffStats,
      'debuffResists' => AbilityEffectType.debuffResists,
      'burnWound' => AbilityEffectType.burnWound,
      'dotDamage' => AbilityEffectType.dotDamage,
      'damageReductionBuff' => AbilityEffectType.damageReductionBuff,
      'allyShield' => AbilityEffectType.allyShield,
      'allyMaxHpBuff' => AbilityEffectType.allyMaxHpBuff,
      'ccImmune' => AbilityEffectType.ccImmune,
      'invulnerableParry' => AbilityEffectType.invulnerableParry,
      'allyRevive' => AbilityEffectType.allyRevive,
      'allyBuffStats' => AbilityEffectType.allyBuffStats,
      _ => AbilityEffectType.damage,
    };
  }
}

/// Data-driven trait mechanic specification executed by [TraitMechanics].
class TraitMechanicSpec {
  final String atom;
  final String scope; // trait | team | adjacent | frontline | backline | spotlight | strongest
  final String trigger; // static | combatStart | periodic | onAttack | onCast | onKill | onLowHp | onDeath | postRound
  final List<Map<String, double>> tierParams;
  final String? summonKey;
  final List<int> exactCounts;

  const TraitMechanicSpec({
    required this.atom,
    this.scope = 'trait',
    this.trigger = 'static',
    this.tierParams = const [],
    this.summonKey,
    this.exactCounts = const [],
  });

  Map<String, double> paramsForTier(int activeTierIndex) {
    if (tierParams.isEmpty) return const {};
    final idx = (activeTierIndex - 1).clamp(0, tierParams.length - 1);
    return tierParams[idx];
  }

  double param(int activeTierIndex, String key, [double fallback = 0.0]) {
    final p = paramsForTier(activeTierIndex);
    return p[key] ?? fallback;
  }

  factory TraitMechanicSpec.fromJson(Map<String, dynamic> json) {
    final rawParams = (json['tierParams'] as List<dynamic>? ?? const []);
    final parsedParams = <Map<String, double>>[];
    for (final entry in rawParams) {
      if (entry is Map) {
        parsedParams.add(
          entry.map((k, v) => MapEntry(k.toString(), (v as num).toDouble())),
        );
      }
    }
    return TraitMechanicSpec(
      atom: (json['atom'] as String?) ?? 'stat_bonus',
      scope: (json['scope'] as String?) ?? 'trait',
      trigger: (json['trigger'] as String?) ?? 'static',
      tierParams: parsedParams,
      summonKey: json['summonKey'] as String?,
      exactCounts: (json['exactCounts'] as List<dynamic>? ?? const [])
          .map((e) => (e as num).toInt())
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'atom': atom,
        if (scope != 'trait') 'scope': scope,
        if (trigger != 'static') 'trigger': trigger,
        if (tierParams.isNotEmpty) 'tierParams': tierParams,
        if (summonKey != null) 'summonKey': summonKey,
        if (exactCounts.isNotEmpty) 'exactCounts': exactCounts,
      };
}

/// Composable ability effect executed alongside a champion's primary cast.
class AbilityEffectSpec {
  final AbilityEffectType type;
  final double value;
  final List<double>? starValues;
  final double ratio;
  final double duration;
  final int radius;
  final int count;
  final String? statKey;
  final String? summonKey;
  final bool isMagic;
  final bool isTrueDamage;
  final CcType ccType;
  final String? targetMode;

  const AbilityEffectSpec({
    required this.type,
    this.value = 0,
    this.starValues,
    this.ratio = 0,
    this.duration = 0,
    this.radius = 1,
    this.count = 1,
    this.statKey,
    this.summonKey,
    this.isMagic = true,
    this.isTrueDamage = false,
    this.ccType = CcType.none,
    this.targetMode,
  });

  double valueForStar(int starLevel, {double fallbackScale = 1.0}) {
    final sv = starValues;
    if (sv != null && sv.isNotEmpty) {
      if (starLevel <= 1) return sv[0];
      if (starLevel == 2) return sv.length >= 2 ? sv[1] : sv[0] * 1.5;
      if (starLevel == 3) return sv.length >= 3 ? sv[2] : sv.last * 1.6;
      return (sv.length >= 3 ? sv[2] : sv.last) * 1.65;
    }
    return value * fallbackScale;
  }

  factory AbilityEffectSpec.fromJson(Map<String, dynamic> json) {
    final rawStar = json['starValues'] as List<dynamic>?;
    return AbilityEffectSpec(
      type: AbilityEffectType.fromString((json['type'] as String?) ?? 'damage'),
      value: (json['value'] as num?)?.toDouble() ?? 0,
      starValues: rawStar?.map((e) => (e as num).toDouble()).toList(),
      ratio: (json['ratio'] as num?)?.toDouble() ?? 0,
      duration: (json['duration'] as num?)?.toDouble() ?? 0,
      radius: (json['radius'] as num?)?.toInt() ?? 1,
      count: (json['count'] as num?)?.toInt() ?? 1,
      statKey: json['statKey'] as String?,
      summonKey: json['summonKey'] as String?,
      isMagic: (json['isMagic'] as bool?) ?? true,
      isTrueDamage: (json['isTrueDamage'] as bool?) ?? false,
      ccType: CcType.fromString((json['ccType'] as String?) ?? 'none'),
      targetMode: json['targetMode'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'type': type.name,
        if (value != 0) 'value': value,
        if (starValues != null) 'starValues': starValues,
        if (ratio != 0) 'ratio': ratio,
        if (duration != 0) 'duration': duration,
        if (radius != 1) 'radius': radius,
        if (count != 1) 'count': count,
        if (statKey != null) 'statKey': statKey,
        if (summonKey != null) 'summonKey': summonKey,
        if (!isMagic) 'isMagic': isMagic,
        if (isTrueDamage) 'isTrueDamage': isTrueDamage,
        if (ccType != CcType.none) 'ccType': ccType.name,
        if (targetMode != null) 'targetMode': targetMode,
      };
}

Color parseHexColor(String hex, {Color fallback = const Color(0xFF8899AA)}) {
  final cleaned = hex.replaceAll('#', '').trim();
  if (cleaned.length == 6) {
    final val = int.tryParse('FF$cleaned', radix: 16);
    if (val != null) return Color(val);
  } else if (cleaned.length == 8) {
    final val = int.tryParse(cleaned, radix: 16);
    if (val != null) return Color(val);
  }
  return fallback;
}

class StatBonus {
  final double hp;
  final double ad;
  final double ap;
  final double attackSpeed; // additive decimal e.g. 0.25 = +25%
  final double armor;
  final double mr;
  final double shield;
  final double lifesteal; // 0..1
  final double critChance; // 0..1
  final double manaPerSec;
  final double damageAmp; // additive multiplier e.g. 0.15 = +15% dmg
  final double damageReduction; // 0..0.6
  final double startMana;

  const StatBonus({
    this.hp = 0,
    this.ad = 0,
    this.ap = 0,
    this.attackSpeed = 0,
    this.armor = 0,
    this.mr = 0,
    this.shield = 0,
    this.lifesteal = 0,
    this.critChance = 0,
    this.manaPerSec = 0,
    this.damageAmp = 0,
    this.damageReduction = 0,
    this.startMana = 0,
  });

  factory StatBonus.fromJson(Map<String, dynamic> json) {
    return StatBonus(
      hp: (json['hp'] as num?)?.toDouble() ?? 0,
      ad: (json['ad'] as num?)?.toDouble() ?? 0,
      ap: (json['ap'] as num?)?.toDouble() ?? 0,
      attackSpeed: (json['attackSpeed'] as num?)?.toDouble() ?? 0,
      armor: (json['armor'] as num?)?.toDouble() ?? 0,
      mr: (json['mr'] as num?)?.toDouble() ?? 0,
      shield: (json['shield'] as num?)?.toDouble() ?? 0,
      lifesteal: (json['lifesteal'] as num?)?.toDouble() ?? 0,
      critChance: (json['critChance'] as num?)?.toDouble() ?? 0,
      manaPerSec: (json['manaPerSec'] as num?)?.toDouble() ?? 0,
      damageAmp: (json['damageAmp'] as num?)?.toDouble() ?? 0,
      damageReduction: (json['damageReduction'] as num?)?.toDouble() ?? 0,
      startMana: (json['startMana'] as num?)?.toDouble() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        if (hp != 0) 'hp': hp,
        if (ad != 0) 'ad': ad,
        if (ap != 0) 'ap': ap,
        if (attackSpeed != 0) 'attackSpeed': attackSpeed,
        if (armor != 0) 'armor': armor,
        if (mr != 0) 'mr': mr,
        if (shield != 0) 'shield': shield,
        if (lifesteal != 0) 'lifesteal': lifesteal,
        if (critChance != 0) 'critChance': critChance,
        if (manaPerSec != 0) 'manaPerSec': manaPerSec,
        if (damageAmp != 0) 'damageAmp': damageAmp,
        if (damageReduction != 0) 'damageReduction': damageReduction,
        if (startMana != 0) 'startMana': startMana,
      };

  StatBonus operator +(StatBonus other) => StatBonus(
        hp: hp + other.hp,
        ad: ad + other.ad,
        ap: ap + other.ap,
        attackSpeed: attackSpeed + other.attackSpeed,
        armor: armor + other.armor,
        mr: mr + other.mr,
        shield: shield + other.shield,
        lifesteal: lifesteal + other.lifesteal,
        critChance: critChance + other.critChance,
        manaPerSec: manaPerSec + other.manaPerSec,
        damageAmp: damageAmp + other.damageAmp,
        damageReduction:
            (damageReduction + other.damageReduction).clamp(0.0, 0.6),
        startMana: startMana + other.startMana,
      );
}

class TraitTier {
  final int count;
  final String label;
  final String tier; // bronze, silver, gold, prismatic
  final StatBonus bonus;

  const TraitTier({
    required this.count,
    required this.label,
    required this.tier,
    required this.bonus,
  });

  factory TraitTier.fromJson(Map<String, dynamic> json) {
    return TraitTier(
      count: (json['count'] as num).toInt(),
      label: (json['label'] as String?) ?? '',
      tier: (json['tier'] as String?) ?? 'bronze',
      bonus: StatBonus.fromJson(
        (json['bonus'] as Map<String, dynamic>?) ?? const {},
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'count': count,
        'label': label,
        'tier': tier,
        'bonus': bonus.toJson(),
      };
}

class TraitDefinition {
  final String id;
  final String name;
  final String description;
  final String colorHex;
  final bool isOrigin;
  final bool teamWide;
  final String? mechanicKey;
  final String? emblemComponent;
  final String? panEmblemComponent;
  final TraitMechanicSpec? mechanicSpec;
  final List<TraitTier> tiers;

  const TraitDefinition({
    required this.id,
    required this.name,
    required this.description,
    required this.colorHex,
    required this.isOrigin,
    this.teamWide = false,
    this.mechanicKey,
    this.emblemComponent,
    this.panEmblemComponent,
    this.mechanicSpec,
    required this.tiers,
  });

  Color get color => parseHexColor(colorHex);

  factory TraitDefinition.fromJson(Map<String, dynamic> json) {
    final tiersRaw = (json['tiers'] as List<dynamic>? ?? const []);
    final tiers = tiersRaw
        .map((e) => TraitTier.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.count.compareTo(b.count));
    final specRaw = json['mechanicSpec'] as Map<String, dynamic>?;
    return TraitDefinition(
      id: json['id'] as String,
      name: json['name'] as String,
      description: (json['description'] as String?) ?? '',
      colorHex: (json['color'] as String?) ?? '#7EC8E3',
      isOrigin: (json['isOrigin'] as bool?) ?? true,
      teamWide: (json['teamWide'] as bool?) ?? false,
      mechanicKey: json['mechanicKey'] as String?,
      emblemComponent: json['emblemComponent'] as String?,
      panEmblemComponent: json['panEmblemComponent'] as String?,
      mechanicSpec: specRaw != null ? TraitMechanicSpec.fromJson(specRaw) : null,
      tiers: tiers,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'color': colorHex,
        'isOrigin': isOrigin,
        if (teamWide) 'teamWide': teamWide,
        if (mechanicKey != null) 'mechanicKey': mechanicKey,
        if (emblemComponent != null) 'emblemComponent': emblemComponent,
        if (panEmblemComponent != null) 'panEmblemComponent': panEmblemComponent,
        if (mechanicSpec != null) 'mechanicSpec': mechanicSpec!.toJson(),
        'tiers': tiers.map((t) => t.toJson()).toList(),
      };
}

class AbilityDefinition {
  final String name;
  final AbilityType type;
  final String description;
  final double power; // base value at 1-star (scales 1.0 / 1.55 / 2.4)
  final bool isMagic;
  final int radius; // for AoE or target count for multiShot
  final CcType ccType;
  final double ccDuration;
  final bool sunder;
  final bool shred;
  final bool wound;
  final bool isTrueDamage;
  final double shieldPower;
  final double asBuff;
  final String? summonId;
  final String vfxStyle;
  final AbilityTargeting? targeting;
  final List<double>? starScaling;
  final List<AbilityEffectSpec> effects;
  final String? customHandlerKey;
  final String? signatureKey;
  final bool? dealsDamage;
  final String? castMode;

  const AbilityDefinition({
    required this.name,
    required this.type,
    required this.description,
    required this.power,
    this.isMagic = true,
    this.radius = 1,
    this.ccType = CcType.none,
    this.ccDuration = 0,
    this.sunder = false,
    this.shred = false,
    this.wound = false,
    this.isTrueDamage = false,
    this.shieldPower = 0,
    this.asBuff = 0,
    this.summonId,
    this.vfxStyle = 'default',
    this.targeting,
    this.starScaling,
    this.effects = const [],
    this.customHandlerKey,
    this.signatureKey,
    this.dealsDamage,
    this.castMode,
  });

  /// Returns authentic `[1★, 2★, 3★]` scaled power when available, extrapolating
  /// 4★ cleanly, or falling back to [fallbackScale] × [power].
  /// Values are rounded to whole numbers so combat and UI share exact integers.
  double effectivePowerForStar(
    int starLevel,
    double fallbackScale, {
    int cost = 1,
  }) {
    final fallbackVal = fallbackScale * power;
    final s = starScaling;
    if (s != null && s.isNotEmpty) {
      if (starLevel <= 1) return s[0].roundToDouble();
      if (starLevel == 2) {
        return (s.length >= 2 ? s[1] : s[0] * 1.55).roundToDouble();
      }
      final scaled3 = (s.length >= 3 ? s[2] : s.last * 1.6).roundToDouble();
      if (starLevel == 3) return scaled3;
      final scaled4 = (scaled3 * 1.65).roundToDouble();
      return cost >= 4
          ? (scaled4 > fallbackVal ? scaled4 : fallbackVal.roundToDouble())
          : scaled4;
    }
    return fallbackVal.roundToDouble();
  }

  factory AbilityDefinition.fromJson(Map<String, dynamic> json) {
    final rawScaling = json['starScaling'] as List<dynamic>?;
    final rawEffects = json['effects'] as List<dynamic>?;
    return AbilityDefinition(
      name: json['name'] as String,
      type: AbilityType.fromString((json['type'] as String?) ?? 'singleNuke'),
      description: (json['description'] as String?) ?? '',
      power: (json['power'] as num?)?.toDouble() ?? 160,
      isMagic: (json['isMagic'] as bool?) ?? true,
      radius: (json['radius'] as num?)?.toInt() ?? 1,
      ccType: CcType.fromString((json['ccType'] as String?) ?? 'none'),
      ccDuration: (json['ccDuration'] as num?)?.toDouble() ?? 0,
      sunder: (json['sunder'] as bool?) ?? false,
      shred: (json['shred'] as bool?) ?? false,
      wound: (json['wound'] as bool?) ?? false,
      isTrueDamage: (json['isTrueDamage'] as bool?) ?? false,
      shieldPower: (json['shieldPower'] as num?)?.toDouble() ?? 0,
      asBuff: (json['asBuff'] as num?)?.toDouble() ?? 0,
      summonId: json['summonId'] as String?,
      vfxStyle: (json['vfxStyle'] as String?) ?? 'default',
      targeting: AbilityTargeting.fromString(json['targeting'] as String?),
      starScaling: rawScaling?.map((e) => (e as num).toDouble()).toList(),
      effects: rawEffects == null
          ? const []
          : rawEffects
              .map((e) => AbilityEffectSpec.fromJson(e as Map<String, dynamic>))
              .toList(),
      customHandlerKey: json['customHandlerKey'] as String?,
      signatureKey: json['signatureKey'] as String?,
      dealsDamage: json['dealsDamage'] as bool?,
      castMode: json['castMode'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': type.name,
        'description': description,
        'power': power,
        'isMagic': isMagic,
        'radius': radius,
        if (ccType != CcType.none) 'ccType': ccType.name,
        if (ccDuration > 0) 'ccDuration': ccDuration,
        if (sunder) 'sunder': sunder,
        if (shred) 'shred': shred,
        if (wound) 'wound': wound,
        if (isTrueDamage) 'isTrueDamage': isTrueDamage,
        if (shieldPower > 0) 'shieldPower': shieldPower,
        if (asBuff > 0) 'asBuff': asBuff,
        if (summonId != null) 'summonId': summonId,
        if (vfxStyle != 'default') 'vfxStyle': vfxStyle,
        if (targeting != null) 'targeting': targeting!.name,
        if (starScaling != null) 'starScaling': starScaling,
        if (effects.isNotEmpty)
          'effects': effects.map((e) => e.toJson()).toList(),
        if (customHandlerKey != null) 'customHandlerKey': customHandlerKey,
        if (signatureKey != null) 'signatureKey': signatureKey,
        if (dealsDamage != null) 'dealsDamage': dealsDamage,
        if (castMode != null) 'castMode': castMode,
      };
}

class ChampionDefinition {
  final String id;
  final String name;
  final int cost; // 1..10 (Set 7 Dragons are 8/10, Set 19 Unlocks are 7)
  final int shopTier; // 1..5 shop odds bucket
  final List<String> traits;
  final int hp;
  final int ad;
  final double attackSpeed;
  final int range; // 1 = melee, 2-4 = ranged
  final int armor;
  final int mr;
  final int startMana;
  final int maxMana;
  final int slots; // 1 normally, 2 for Dragons/Colossus
  final int traitBonusCount; // 1 normally, 3 for Dragon origin in Set 7
  final String spriteArchetype;
  final String primaryColor;
  final String secondaryColor;
  final String accentColor;
  final AbilityDefinition ability;
  final bool isUnlockable; // Sets 16 & 19 unlockable units
  final String? unlockDesc; // Human-readable Vietnamese unlock quest
  final String? unlockKey; // e.g. 'level', 'rerolls', 'kills', 'casts', 'goldSpent', 'traits', 'stage', 'items'
  final int unlockTarget;

  const ChampionDefinition({
    required this.id,
    required this.name,
    required this.cost,
    int? shopTier,
    required this.traits,
    required this.hp,
    required this.ad,
    required this.attackSpeed,
    required this.range,
    required this.armor,
    required this.mr,
    required this.startMana,
    required this.maxMana,
    this.slots = 1,
    this.traitBonusCount = 1,
    required this.spriteArchetype,
    required this.primaryColor,
    required this.secondaryColor,
    required this.accentColor,
    required this.ability,
    this.isUnlockable = false,
    this.unlockDesc,
    this.unlockKey,
    this.unlockTarget = 0,
  }) : shopTier = shopTier ?? (cost > 5 ? 5 : (cost < 1 ? 1 : cost));

  Color get primary => parseHexColor(primaryColor);
  Color get secondary => parseHexColor(secondaryColor);
  Color get accent => parseHexColor(accentColor);
  bool get isDragon => slots >= 2;
  bool get isAssassinLike => ability.type == AbilityType.assassinStrike;

  factory ChampionDefinition.fromJson(Map<String, dynamic> json) {
    final parsedCost = (json['cost'] as num).toInt().clamp(1, 10);
    final parsedShopTier = ((json['shopTier'] as num?)?.toInt() ??
            (parsedCost >= 8 ? (parsedCost == 8 ? 4 : 5) : (parsedCost >= 6 ? 5 : parsedCost)))
        .clamp(1, 5);
    return ChampionDefinition(
      id: json['id'] as String,
      name: json['name'] as String,
      cost: parsedCost,
      shopTier: parsedShopTier,
      traits: (json['traits'] as List<dynamic>).cast<String>(),
      hp: (json['hp'] as num).toInt(),
      ad: (json['ad'] as num).toInt(),
      attackSpeed: (json['attackSpeed'] as num).toDouble(),
      range: (json['range'] as num).toInt(),
      armor: (json['armor'] as num?)?.toInt() ?? 25,
      mr: (json['mr'] as num?)?.toInt() ?? 25,
      startMana: (json['startMana'] as num?)?.toInt() ?? 0,
      maxMana: (json['maxMana'] as num?)?.toInt() ?? 80,
      slots: (json['slots'] as num?)?.toInt() ?? 1,
      traitBonusCount: (json['traitBonusCount'] as num?)?.toInt() ?? 1,
      spriteArchetype: (json['spriteArchetype'] as String?) ?? 'knight',
      primaryColor: (json['primaryColor'] as String?) ?? '#5DADE2',
      secondaryColor: (json['secondaryColor'] as String?) ?? '#2E4053',
      accentColor: (json['accentColor'] as String?) ?? '#F4D03F',
      ability: AbilityDefinition.fromJson(
        json['ability'] as Map<String, dynamic>,
      ),
      isUnlockable: (json['isUnlockable'] as bool?) ?? false,
      unlockDesc: json['unlockDesc'] as String?,
      unlockKey: json['unlockKey'] as String?,
      unlockTarget: (json['unlockTarget'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'cost': cost,
        'shopTier': shopTier,
        'traits': traits,
        'hp': hp,
        'ad': ad,
        'attackSpeed': attackSpeed,
        'range': range,
        'armor': armor,
        'mr': mr,
        'startMana': startMana,
        'maxMana': maxMana,
        if (slots != 1) 'slots': slots,
        if (traitBonusCount != 1) 'traitBonusCount': traitBonusCount,
        'spriteArchetype': spriteArchetype,
        'primaryColor': primaryColor,
        'secondaryColor': secondaryColor,
        'accentColor': accentColor,
        'ability': ability.toJson(),
        if (isUnlockable) 'isUnlockable': isUnlockable,
        if (unlockDesc != null) 'unlockDesc': unlockDesc,
        if (unlockKey != null) 'unlockKey': unlockKey,
        if (unlockTarget > 0) 'unlockTarget': unlockTarget,
      };
}

class SetDefinition {
  final String id;
  final int seasonNumber;
  final String name;
  final String subtitle;
  final String description;
  final SetMechanic mechanic;
  final String mechanicDescription;
  final SeasonFeatures features;
  final String themePrimary;
  final String themeSecondary;
  final String boardTileA;
  final String boardTileB;
  final String boardBorder;
  final bool isCustom;
  final List<TraitDefinition> traits;
  final List<ChampionDefinition> champions;

  late final Map<String, TraitDefinition> traitsById = {
    for (final t in traits) t.id: t,
  };
  late final Map<String, ChampionDefinition> championsById = {
    for (final c in champions) c.id: c,
  };

  SetDefinition({
    required this.id,
    required this.seasonNumber,
    required this.name,
    required this.subtitle,
    required this.description,
    required this.mechanic,
    required this.mechanicDescription,
    SeasonFeatures? features,
    required this.themePrimary,
    required this.themeSecondary,
    required this.boardTileA,
    required this.boardTileB,
    required this.boardBorder,
    this.isCustom = false,
    required this.traits,
    required this.champions,
  }) : features = features ?? SeasonFeatures.forSeason(seasonNumber, mechanic);

  Color get primaryColor => parseHexColor(themePrimary);
  Color get secondaryColor => parseHexColor(themeSecondary);
  Color get tileAColor => parseHexColor(boardTileA);
  Color get tileBColor => parseHexColor(boardTileB);
  Color get borderColor => parseHexColor(boardBorder);

  ChampionDefinition? getChampion(String id) => championsById[id];
  TraitDefinition? getTrait(String id) => traitsById[id];

  /// Maps a Spatula, Frying Pan, or uncraftable Trait emblem item ID to this season's Trait.
  TraitDefinition? emblemTraitFor(String itemId) {
    if (itemId.startsWith('emblem_trait_')) {
      final tid = itemId.substring('emblem_trait_'.length);
      return traitsById[tid];
    }
    bool isMultiTier(TraitDefinition t) =>
        t.tiers.any((tier) => tier.count >= 2);
    if (itemId.startsWith('emblem_pan_')) {
      final comp = itemId.substring('emblem_pan_'.length);
      // 1. Explicit Frying Pan emblem component declared in JSON.
      for (final t in traits) {
        if (t.panEmblemComponent == comp) return t;
      }
      // 2. Fallback for custom sets without panEmblemComponent:
      //    never duplicate a Spatula emblem and never pick a 1-unit unique trait.
      const order = [
        'sword',
        'bow',
        'rod',
        'tear',
        'vest',
        'cloak',
        'belt',
        'glove',
      ];
      final spatulaClaimedIds = <String>{
        for (final t in traits)
          if (t.emblemComponent != null && order.contains(t.emblemComponent))
            t.id,
      };
      final multiClasses =
          traits.where((t) => !t.isOrigin && isMultiTier(t)).toList();
      final multiOrigins =
          traits.where((t) => t.isOrigin && isMultiTier(t)).toList();
      final candidates = <TraitDefinition>[
        ...multiClasses.where((t) => !spatulaClaimedIds.contains(t.id)),
        ...multiOrigins.where((t) => !spatulaClaimedIds.contains(t.id)),
        ...multiClasses.where((t) => spatulaClaimedIds.contains(t.id)),
        ...multiOrigins.where((t) => spatulaClaimedIds.contains(t.id)),
      ];
      if (candidates.isNotEmpty) {
        final idx = order.indexOf(comp);
        final safeIdx = idx >= 0 ? idx : 0;
        return candidates[safeIdx % candidates.length];
      }
      final fallback = traits.where(isMultiTier).toList();
      return fallback.isNotEmpty
          ? fallback.first
          : (traits.isNotEmpty ? traits.first : null);
    }
    if (!itemId.startsWith('emblem_')) return null;
    final comp = itemId.substring('emblem_'.length);
    for (final t in traits) {
      if (t.emblemComponent == comp) return t;
    }
    final multi = traits.where(isMultiTier).toList();
    return multi.isNotEmpty
        ? multi.first
        : (traits.isNotEmpty ? traits.first : null);
  }

  factory SetDefinition.fromJson(Map<String, dynamic> json,
      {bool isCustom = false}) {
    final traits = (json['traits'] as List<dynamic>)
        .map((e) => TraitDefinition.fromJson(e as Map<String, dynamic>))
        .toList();
    final champions = (json['champions'] as List<dynamic>)
        .map((e) => ChampionDefinition.fromJson(e as Map<String, dynamic>))
        .toList();
    final seasonNum = (json['seasonNumber'] as num?)?.toInt() ?? 0;
    final mech = SetMechanic.fromString((json['mechanic'] as String?) ?? 'classic');

    return SetDefinition(
      id: json['id'] as String,
      seasonNumber: seasonNum,
      name: json['name'] as String,
      subtitle: (json['subtitle'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      mechanic: mech,
      mechanicDescription: (json['mechanicDescription'] as String?) ?? '',
      features: SeasonFeatures.fromJson(
        json['features'] as Map<String, dynamic>?,
        seasonNum,
        mech,
      ),
      themePrimary: (json['themePrimary'] as String?) ?? '#3B82F6',
      themeSecondary: (json['themeSecondary'] as String?) ?? '#1E293B',
      boardTileA: (json['boardTileA'] as String?) ?? '#1E2A38',
      boardTileB: (json['boardTileB'] as String?) ?? '#18222E',
      boardBorder: (json['boardBorder'] as String?) ?? '#33485E',
      isCustom: isCustom,
      traits: traits,
      champions: champions,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'seasonNumber': seasonNumber,
        'name': name,
        'subtitle': subtitle,
        'description': description,
        'mechanic': mechanic.name,
        'mechanicDescription': mechanicDescription,
        'features': features.toJson(),
        'themePrimary': themePrimary,
        'themeSecondary': themeSecondary,
        'boardTileA': boardTileA,
        'boardTileB': boardTileB,
        'boardBorder': boardBorder,
        'traits': traits.map((t) => t.toJson()).toList(),
        'champions': champions.map((c) => c.toJson()).toList(),
      };

  /// Validates structural integrity of a set definition (used for custom JSON import).
  List<String> validate() {
    final errors = <String>[];
    if (id.trim().isEmpty) errors.add('Thiếu mã mùa (id).');
    if (name.trim().isEmpty) errors.add('Thiếu tên mùa (name).');
    if (traits.isEmpty) errors.add('Mùa phải có ít nhất 1 tộc/hệ.');
    if (champions.length < 5) errors.add('Mùa phải có ít nhất 5 tướng.');
    final traitIds = traits.map((t) => t.id).toSet();
    final champIds = <String>{};
    for (final c in champions) {
      if (!champIds.add(c.id)) {
        errors.add('Trùng id tướng: ${c.id}');
      }
      for (final tid in c.traits) {
        if (!traitIds.contains(tid)) {
          errors.add('Tướng ${c.name} tham chiếu tộc/hệ không tồn tại: $tid');
        }
      }
    }
    return errors;
  }
}
