import 'package:flutter/painting.dart';

/// 8 TFT difficulty tiers (Bronze -> Master have divisions V..I,
/// Grandmaster & Challenger are apex single tiers).
enum RankTier {
  bronze,
  silver,
  gold,
  platinum,
  diamond,
  master,
  grandmaster,
  challenger;

  String get displayName => switch (this) {
        RankTier.bronze => 'Đồng',
        RankTier.silver => 'Bạc',
        RankTier.gold => 'Vàng',
        RankTier.platinum => 'Bạch Kim',
        RankTier.diamond => 'Kim Cương',
        RankTier.master => 'Cao Thủ',
        RankTier.grandmaster => 'Đại Cao Thủ',
        RankTier.challenger => 'Thách Đấu',
      };

  String get shortLabel => switch (this) {
        RankTier.bronze => 'ĐỒNG',
        RankTier.silver => 'BẠC',
        RankTier.gold => 'VÀNG',
        RankTier.platinum => 'BẠCH KIM',
        RankTier.diamond => 'KIM CƯƠNG',
        RankTier.master => 'CAO THỦ',
        RankTier.grandmaster => 'ĐẠI CAO THỦ',
        RankTier.challenger => 'THÁCH ĐẤU',
      };

  String get shortDescription => switch (this) {
        RankTier.bronze => 'Bot cơ bản, ít xoay bài, dễ làm quen',
        RankTier.silver => 'Bot biết xếp vị trí & tích 20 vàng',
        RankTier.gold => 'Bot ghép đồ chuẩn & bắt đầu lên 3★',
        RankTier.platinum => 'Bot xoay bài linh hoạt, tích 40 vàng',
        RankTier.diamond => 'Bot soi bài, né sát thủ & săn 3★ giá cao',
        RankTier.master => 'Bot giữ 50 vàng, roll sâu & tối ưu tộc/hệ',
        RankTier.grandmaster => 'Bot chiến thuật cao, đội hình meta mạnh',
        RankTier.challenger => 'Bot tối đa trí tuệ, xoay bài chuẩn Thách Đấu',
      };

  Color get color => switch (this) {
        RankTier.bronze => const Color(0xFFB4693E),
        RankTier.silver => const Color(0xFFCBD5E1),
        RankTier.gold => const Color(0xFFFACC15),
        RankTier.platinum => const Color(0xFF2DD4BF),
        RankTier.diamond => const Color(0xFF60A5FA),
        RankTier.master => const Color(0xFFC084FC),
        RankTier.grandmaster => const Color(0xFFFB7185),
        RankTier.challenger => const Color(0xFF38BDF8),
      };

  Color get borderColor =>
      this == RankTier.challenger ? const Color(0xFFF5B942) : color;

  bool get hasDivisions =>
      this != RankTier.grandmaster && this != RankTier.challenger;

  static String divisionRoman(int division) => switch (division) {
        5 => 'V',
        4 => 'IV',
        3 => 'III',
        2 => 'II',
        1 => 'I',
        _ => '',
      };

  static RankTier fromString(String? value) {
    for (final t in RankTier.values) {
      if (t.name == value) return t;
    }
    return RankTier.bronze;
  }

  /// Seamless migration from legacy saved difficulty strings.
  static RankTier fromLegacyDifficulty(String? oldDiff) => switch (oldDiff) {
        'easy' => RankTier.bronze,
        'hard' => RankTier.gold,
        'veryHard' => RankTier.platinum,
        'nightmare' => RankTier.master,
        'legendary' => RankTier.challenger,
        _ => RankTier.bronze,
      };
}

/// Selected bot difficulty from Đồng V (index 0) up to Thách Đấu (index 31).
class DifficultyRank {
  final RankTier tier;
  final int division; // 5..1 for Bronze..Master, 0 for Grandmaster/Challenger

  const DifficultyRank({
    required this.tier,
    this.division = 5,
  });

  factory DifficultyRank.normalized(RankTier tier, [int division = 5]) =>
      DifficultyRank(
        tier: tier,
        division: tier.hasDivisions ? division.clamp(1, 5) : 0,
      );

  static const DifficultyRank defaultLevel =
      DifficultyRank(tier: RankTier.bronze, division: 5);

  /// All 32 ascending difficulty levels: Đồng V..I .. Cao Thủ V..I, Đại Cao Thủ, Thách Đấu.
  static final List<DifficultyRank> allLevels = List.unmodifiable([
    for (final tier in RankTier.values)
      if (tier.hasDivisions)
        for (final div in const [5, 4, 3, 2, 1])
          DifficultyRank(tier: tier, division: div)
      else
        DifficultyRank(tier: tier, division: 0),
  ]);

  String get displayLabel => tier.hasDivisions
      ? '${tier.displayName} ${RankTier.divisionRoman(division)}'
      : tier.displayName;

  int get levelIndex {
    final norm = DifficultyRank.normalized(tier, division);
    final idx = allLevels.indexOf(norm);
    return idx >= 0 ? idx : 0;
  }

  Map<String, dynamic> toJson() => {
        'tier': tier.name,
        'division': tier.hasDivisions ? division.clamp(1, 5) : 0,
      };

  factory DifficultyRank.fromJson(Map<String, dynamic> json) {
    final tier = RankTier.fromString(json['tier'] as String?);
    final rawDiv = (json['division'] as num?)?.toInt() ?? 5;
    return DifficultyRank.normalized(tier, rawDiv);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DifficultyRank &&
        other.tier == tier &&
        other.division == (tier.hasDivisions ? division.clamp(1, 5) : 0);
  }

  @override
  int get hashCode =>
      Object.hash(tier, tier.hasDivisions ? division.clamp(1, 5) : 0);

  @override
  String toString() => 'DifficultyRank($displayLabel)';
}

/// Fair, balanced AI director profile for each difficulty level (Đồng V -> Thách Đấu).
/// Never touches player shop odds, pool fairness, player stats, or PvE monster strength.
class RankBotProfile {
  final RankTier tier;
  final double botStatBuffPct; // Applied ONLY to enemy bot HP/AD/AP (0% -> +12%)
  final double pveStatBuffPct; // Always 0.0: PvE rounds are strictly difficulty-independent.
  final int goldStipendPerRound;
  final int stageBonusGold;
  final int stageBonusXp;
  final int interestTarget; // 10..50
  final int maxRollsBase;
  final int panicHp;
  final double freeRerollChance;
  final double luckyChance;
  final double focusedChaseChance; // For bot's own 3★ chase at Plat+
  final double synergyScoreWeight;
  final bool optimizesBis;
  final bool usesSmartPositioning;
  final bool chasesThreeStars;
  final bool chasesHighCostThreeStars;
  final bool usesConsumablesSmartly;

  const RankBotProfile({
    required this.tier,
    required this.botStatBuffPct,
    required this.pveStatBuffPct,
    required this.goldStipendPerRound,
    required this.stageBonusGold,
    required this.stageBonusXp,
    required this.interestTarget,
    required this.maxRollsBase,
    required this.panicHp,
    required this.freeRerollChance,
    required this.luckyChance,
    required this.focusedChaseChance,
    required this.synergyScoreWeight,
    required this.optimizesBis,
    required this.usesSmartPositioning,
    required this.chasesThreeStars,
    required this.chasesHighCostThreeStars,
    required this.usesConsumablesSmartly,
  });

  static RankBotProfile forTier(RankTier tier) => switch (tier) {
        RankTier.bronze => const RankBotProfile(
            tier: RankTier.bronze,
            botStatBuffPct: 0.00,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 0,
            stageBonusGold: 0,
            stageBonusXp: 0,
            interestTarget: 10,
            maxRollsBase: 2,
            panicHp: 28,
            freeRerollChance: 0.0,
            luckyChance: 0.0,
            focusedChaseChance: 0.0,
            synergyScoreWeight: 0.8,
            optimizesBis: false,
            usesSmartPositioning: false,
            chasesThreeStars: false,
            chasesHighCostThreeStars: false,
            usesConsumablesSmartly: false,
          ),
        RankTier.silver => const RankBotProfile(
            tier: RankTier.silver,
            botStatBuffPct: 0.00,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 1,
            stageBonusGold: 2,
            stageBonusXp: 1,
            interestTarget: 20,
            maxRollsBase: 3,
            panicHp: 32,
            freeRerollChance: 0.12,
            luckyChance: 0.0,
            focusedChaseChance: 0.0,
            synergyScoreWeight: 1.0,
            optimizesBis: false,
            usesSmartPositioning: true,
            chasesThreeStars: false,
            chasesHighCostThreeStars: false,
            usesConsumablesSmartly: false,
          ),
        RankTier.gold => const RankBotProfile(
            tier: RankTier.gold,
            botStatBuffPct: 0.02,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 2,
            stageBonusGold: 3,
            stageBonusXp: 2,
            interestTarget: 30,
            maxRollsBase: 4,
            panicHp: 36,
            freeRerollChance: 0.25,
            luckyChance: 0.02,
            focusedChaseChance: 0.0,
            synergyScoreWeight: 1.25,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: false,
            usesConsumablesSmartly: true,
          ),
        RankTier.platinum => const RankBotProfile(
            tier: RankTier.platinum,
            botStatBuffPct: 0.04,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 2,
            stageBonusGold: 4,
            stageBonusXp: 3,
            interestTarget: 40,
            maxRollsBase: 5,
            panicHp: 40,
            freeRerollChance: 0.38,
            luckyChance: 0.04,
            focusedChaseChance: 0.10,
            synergyScoreWeight: 1.42,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: false,
            usesConsumablesSmartly: true,
          ),
        RankTier.diamond => const RankBotProfile(
            tier: RankTier.diamond,
            botStatBuffPct: 0.06,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 3,
            stageBonusGold: 5,
            stageBonusXp: 3,
            interestTarget: 50,
            maxRollsBase: 6,
            panicHp: 44,
            freeRerollChance: 0.50,
            luckyChance: 0.06,
            focusedChaseChance: 0.18,
            synergyScoreWeight: 1.55,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
          ),
        RankTier.master => const RankBotProfile(
            tier: RankTier.master,
            botStatBuffPct: 0.08,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 4,
            stageBonusGold: 6,
            stageBonusXp: 4,
            interestTarget: 50,
            maxRollsBase: 6,
            panicHp: 46,
            freeRerollChance: 0.65,
            luckyChance: 0.08,
            focusedChaseChance: 0.26,
            synergyScoreWeight: 1.65,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
          ),
        RankTier.grandmaster => const RankBotProfile(
            tier: RankTier.grandmaster,
            botStatBuffPct: 0.10,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 4,
            stageBonusGold: 7,
            stageBonusXp: 4,
            interestTarget: 50,
            maxRollsBase: 7,
            panicHp: 50,
            freeRerollChance: 0.80,
            luckyChance: 0.10,
            focusedChaseChance: 0.34,
            synergyScoreWeight: 1.72,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
          ),
        RankTier.challenger => const RankBotProfile(
            tier: RankTier.challenger,
            botStatBuffPct: 0.12,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 5,
            stageBonusGold: 8,
            stageBonusXp: 5,
            interestTarget: 50,
            maxRollsBase: 8,
            panicHp: 52,
            freeRerollChance: 1.0,
            luckyChance: 0.12,
            focusedChaseChance: 0.42,
            synergyScoreWeight: 1.80,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
          ),
      };

  /// Smoothly interpolates numeric bot tuning across divisions V..I while keeping
  /// major tier capability unlocks and guaranteeing zero PvE buff/debuff.
  static RankBotProfile forRank(RankTier tier, [int division = 5]) {
    if (!tier.hasDivisions) return forTier(tier);
    final safeDiv = division.clamp(1, 5);
    final frac = (5 - safeDiv) / 5.0;
    if (frac == 0.0 || tier.index + 1 >= RankTier.values.length) {
      return forTier(tier);
    }
    final base = forTier(tier);
    final next = forTier(RankTier.values[tier.index + 1]);
    double lerpD(double a, double b) => a + (b - a) * frac;
    int lerpI(int a, int b) => (a + (b - a) * frac).round();

    return RankBotProfile(
      tier: tier,
      botStatBuffPct: lerpD(base.botStatBuffPct, next.botStatBuffPct),
      pveStatBuffPct: 0.00,
      goldStipendPerRound:
          lerpI(base.goldStipendPerRound, next.goldStipendPerRound),
      stageBonusGold: lerpI(base.stageBonusGold, next.stageBonusGold),
      stageBonusXp: lerpI(base.stageBonusXp, next.stageBonusXp),
      interestTarget: lerpI(base.interestTarget, next.interestTarget),
      maxRollsBase: lerpI(base.maxRollsBase, next.maxRollsBase),
      panicHp: lerpI(base.panicHp, next.panicHp),
      freeRerollChance: lerpD(base.freeRerollChance, next.freeRerollChance),
      luckyChance: lerpD(base.luckyChance, next.luckyChance),
      focusedChaseChance:
          lerpD(base.focusedChaseChance, next.focusedChaseChance),
      synergyScoreWeight:
          lerpD(base.synergyScoreWeight, next.synergyScoreWeight),
      optimizesBis: base.optimizesBis,
      usesSmartPositioning: base.usesSmartPositioning,
      chasesThreeStars: base.chasesThreeStars,
      chasesHighCostThreeStars: base.chasesHighCostThreeStars,
      usesConsumablesSmartly: base.usesConsumablesSmartly,
    );
  }
}
