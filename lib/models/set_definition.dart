import 'package:flutter/painting.dart';

/// Special seasonal mechanic that differentiates gameplay across seasons.
enum SetMechanic {
  classic,
  chosen,
  augments,
  dragons,
  headliner;

  static SetMechanic fromString(String value) {
    return switch (value) {
      'chosen' => SetMechanic.chosen,
      'augments' => SetMechanic.augments,
      'dragons' => SetMechanic.dragons,
      'headliner' => SetMechanic.headliner,
      _ => SetMechanic.classic,
    };
  }

  String get displayName => switch (this) {
        SetMechanic.classic => 'Nguyên Bản',
        SetMechanic.chosen => 'Tinh Anh (Chosen)',
        SetMechanic.augments => 'Lõi Công Nghệ',
        SetMechanic.dragons => 'Long Thần (2 ô)',
        SetMechanic.headliner => 'Siêu Sao (Headliner)',
      };

  String get shortBadge => switch (this) {
        SetMechanic.classic => 'CLASSIC',
        SetMechanic.chosen => 'TINH ANH',
        SetMechanic.augments => 'LÕI CN',
        SetMechanic.dragons => 'LONG THẦN',
        SetMechanic.headliner => 'SIÊU SAO',
      };
}

/// Crowd control types supported by the combat engine.
enum CcType {
  none,
  stun,
  knockup,
  freeze,
  chill,
  taunt;

  static CcType fromString(String value) {
    return switch (value) {
      'stun' => CcType.stun,
      'knockup' => CcType.knockup,
      'freeze' => CcType.freeze,
      'chill' => CcType.chill,
      'taunt' => CcType.taunt,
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
    required this.tiers,
  });

  Color get color => parseHexColor(colorHex);

  factory TraitDefinition.fromJson(Map<String, dynamic> json) {
    final tiersRaw = (json['tiers'] as List<dynamic>? ?? const []);
    final tiers = tiersRaw
        .map((e) => TraitTier.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.count.compareTo(b.count));
    return TraitDefinition(
      id: json['id'] as String,
      name: json['name'] as String,
      description: (json['description'] as String?) ?? '',
      colorHex: (json['color'] as String?) ?? '#7EC8E3',
      isOrigin: (json['isOrigin'] as bool?) ?? true,
      teamWide: (json['teamWide'] as bool?) ?? false,
      mechanicKey: json['mechanicKey'] as String?,
      emblemComponent: json['emblemComponent'] as String?,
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
  });

  factory AbilityDefinition.fromJson(Map<String, dynamic> json) {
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
      };
}

class ChampionDefinition {
  final String id;
  final String name;
  final int cost; // 1..10 (Set 7 Dragons are 8 or 10)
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
  }) : shopTier = shopTier ?? (cost > 5 ? 5 : (cost < 1 ? 1 : cost));

  Color get primary => parseHexColor(primaryColor);
  Color get secondary => parseHexColor(secondaryColor);
  Color get accent => parseHexColor(accentColor);
  bool get isDragon => slots >= 2;
  bool get isAssassinLike => ability.type == AbilityType.assassinStrike;

  factory ChampionDefinition.fromJson(Map<String, dynamic> json) {
    final parsedCost = (json['cost'] as num).toInt().clamp(1, 10);
    final parsedShopTier = ((json['shopTier'] as num?)?.toInt() ??
            (parsedCost >= 8 ? (parsedCost == 8 ? 4 : 5) : parsedCost))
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
    required this.themePrimary,
    required this.themeSecondary,
    required this.boardTileA,
    required this.boardTileB,
    required this.boardBorder,
    this.isCustom = false,
    required this.traits,
    required this.champions,
  });

  Color get primaryColor => parseHexColor(themePrimary);
  Color get secondaryColor => parseHexColor(themeSecondary);
  Color get tileAColor => parseHexColor(boardTileA);
  Color get tileBColor => parseHexColor(boardTileB);
  Color get borderColor => parseHexColor(boardBorder);

  ChampionDefinition? getChampion(String id) => championsById[id];
  TraitDefinition? getTrait(String id) => traitsById[id];

  /// Maps a generic Spatula emblem item ID (e.g. 'emblem_sword') to this season's Trait.
  TraitDefinition? emblemTraitFor(String itemId) {
    if (!itemId.startsWith('emblem_')) return null;
    final comp = itemId.substring('emblem_'.length);
    for (final t in traits) {
      if (t.emblemComponent == comp) return t;
    }
    return traits.isNotEmpty ? traits.first : null;
  }

  factory SetDefinition.fromJson(Map<String, dynamic> json,
      {bool isCustom = false}) {
    final traits = (json['traits'] as List<dynamic>)
        .map((e) => TraitDefinition.fromJson(e as Map<String, dynamic>))
        .toList();
    final champions = (json['champions'] as List<dynamic>)
        .map((e) => ChampionDefinition.fromJson(e as Map<String, dynamic>))
        .toList();

    return SetDefinition(
      id: json['id'] as String,
      seasonNumber: (json['seasonNumber'] as num?)?.toInt() ?? 0,
      name: json['name'] as String,
      subtitle: (json['subtitle'] as String?) ?? '',
      description: (json['description'] as String?) ?? '',
      mechanic: SetMechanic.fromString((json['mechanic'] as String?) ?? 'classic'),
      mechanicDescription: (json['mechanicDescription'] as String?) ?? '',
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
