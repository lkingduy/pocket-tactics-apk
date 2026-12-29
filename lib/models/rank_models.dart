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
        RankTier.bronze => 'Bot biết ghép đồ, xếp bài cơ bản (+10% chỉ số)',
        RankTier.silver => 'Bot tích lợi tức, ghép BIS & lên 2★ sớm (+20%)',
        RankTier.gold => 'Bot săn 3★, roll-down chuẩn nhịp (+32%)',
        RankTier.platinum => 'Bot xoay bài meta, tối ưu tộc/hệ Vàng (+46%)',
        RankTier.diamond => 'Bot soi bài, dùng Búa Rèn & săn 3★ giá cao (+60%)',
        RankTier.master => 'Bot +1 ô từ Stage 5, đồ hoàn chỉnh & 3★ mạnh (+78%)',
        RankTier.grandmaster => 'Bot +1 ô từ Stage 4, Ánh Sáng & Tạo Tác (+100%)',
        RankTier.challenger => 'Bot tối đa (+120% HP/AD/AP, +50% TĐ, +42% KĐST)',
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
  final double botStatBuffPct; // Applied ONLY to enemy bot HP/AD/AP (+10% -> +120%)
  final double botAsBuffPct; // Applied ONLY to enemy bot Attack Speed (+5% -> +50%)
  final double botResistFlat; // Applied ONLY to enemy bot Armor/MR (+4 -> +55)
  final double botDamageAmp; // Applied ONLY to enemy bot Damage Amp (0% -> +42%)
  final double botStartMana; // Applied ONLY to enemy bot Start Mana (0 -> +25)
  final double botOmnivamp; // Applied ONLY to enemy bot Omnivamp (0% -> +10%)
  final int bonusSlotStage; // 0 = none, 5 = +1 slot at Stage 5+, 4 = +1 slot at Stage 4+
  final double pveStatBuffPct; // Always 0.0: PvE rounds are strictly difficulty-independent.
  final int goldStipendPerRound;
  final int stageBonusGold;
  final int stageBonusXp;
  final int interestTarget; // 20..50
  final int maxRollsBase;
  final int panicHp;
  final double freeRerollChance;
  final double luckyChance;
  final double focusedChaseChance; // For bot's own 3★ chase
  final double synergyScoreWeight;
  final bool optimizesBis;
  final bool usesSmartPositioning;
  final bool chasesThreeStars;
  final bool chasesHighCostThreeStars;
  final bool usesConsumablesSmartly;

  const RankBotProfile({
    required this.tier,
    required this.botStatBuffPct,
    this.botAsBuffPct = 0.0,
    this.botResistFlat = 0.0,
    this.botDamageAmp = 0.0,
    this.botStartMana = 0.0,
    this.botOmnivamp = 0.0,
    this.bonusSlotStage = 0,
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
            botStatBuffPct: 0.10,
            botAsBuffPct: 0.05,
            botResistFlat: 4.0,
            botDamageAmp: 0.00,
            botStartMana: 0.0,
            botOmnivamp: 0.00,
            bonusSlotStage: 0,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 1,
            stageBonusGold: 2,
            stageBonusXp: 2,
            interestTarget: 20,
            maxRollsBase: 3,
            panicHp: 32,
            freeRerollChance: 0.15,
            luckyChance: 0.02,
            focusedChaseChance: 0.05,
            synergyScoreWeight: 1.0,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: false,
            chasesHighCostThreeStars: false,
            usesConsumablesSmartly: true,
          ),
        RankTier.silver => const RankBotProfile(
            tier: RankTier.silver,
            botStatBuffPct: 0.20,
            botAsBuffPct: 0.10,
            botResistFlat: 8.0,
            botDamageAmp: 0.04,
            botStartMana: 0.0,
            botOmnivamp: 0.00,
            bonusSlotStage: 0,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 2,
            stageBonusGold: 4,
            stageBonusXp: 3,
            interestTarget: 30,
            maxRollsBase: 5,
            panicHp: 36,
            freeRerollChance: 0.30,
            luckyChance: 0.05,
            focusedChaseChance: 0.10,
            synergyScoreWeight: 1.2,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: false,
            usesConsumablesSmartly: true,
          ),
        RankTier.gold => const RankBotProfile(
            tier: RankTier.gold,
            botStatBuffPct: 0.32,
            botAsBuffPct: 0.15,
            botResistFlat: 15.0,
            botDamageAmp: 0.08,
            botStartMana: 4.0,
            botOmnivamp: 0.00,
            bonusSlotStage: 0,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 3,
            stageBonusGold: 6,
            stageBonusXp: 4,
            interestTarget: 40,
            maxRollsBase: 7,
            panicHp: 40,
            freeRerollChance: 0.50,
            luckyChance: 0.08,
            focusedChaseChance: 0.18,
            synergyScoreWeight: 1.4,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: false,
            usesConsumablesSmartly: true,
          ),
        RankTier.platinum => const RankBotProfile(
            tier: RankTier.platinum,
            botStatBuffPct: 0.46,
            botAsBuffPct: 0.22,
            botResistFlat: 22.0,
            botDamageAmp: 0.14,
            botStartMana: 8.0,
            botOmnivamp: 0.03,
            bonusSlotStage: 0,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 4,
            stageBonusGold: 8,
            stageBonusXp: 6,
            interestTarget: 50,
            maxRollsBase: 9,
            panicHp: 44,
            freeRerollChance: 0.75,
            luckyChance: 0.12,
            focusedChaseChance: 0.28,
            synergyScoreWeight: 1.6,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
          ),
        RankTier.diamond => const RankBotProfile(
            tier: RankTier.diamond,
            botStatBuffPct: 0.60,
            botAsBuffPct: 0.28,
            botResistFlat: 30.0,
            botDamageAmp: 0.20,
            botStartMana: 12.0,
            botOmnivamp: 0.05,
            bonusSlotStage: 0,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 5,
            stageBonusGold: 10,
            stageBonusXp: 8,
            interestTarget: 50,
            maxRollsBase: 11,
            panicHp: 48,
            freeRerollChance: 1.0,
            luckyChance: 0.18,
            focusedChaseChance: 0.42,
            synergyScoreWeight: 1.8,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
          ),
        RankTier.master => const RankBotProfile(
            tier: RankTier.master,
            botStatBuffPct: 0.78,
            botAsBuffPct: 0.35,
            botResistFlat: 40.0,
            botDamageAmp: 0.28,
            botStartMana: 18.0,
            botOmnivamp: 0.07,
            bonusSlotStage: 5,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 7,
            stageBonusGold: 12,
            stageBonusXp: 10,
            interestTarget: 50,
            maxRollsBase: 13,
            panicHp: 52,
            freeRerollChance: 1.0,
            luckyChance: 0.24,
            focusedChaseChance: 0.54,
            synergyScoreWeight: 2.0,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
          ),
        RankTier.grandmaster => const RankBotProfile(
            tier: RankTier.grandmaster,
            botStatBuffPct: 1.00,
            botAsBuffPct: 0.42,
            botResistFlat: 48.0,
            botDamageAmp: 0.34,
            botStartMana: 22.0,
            botOmnivamp: 0.08,
            bonusSlotStage: 4,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 8,
            stageBonusGold: 14,
            stageBonusXp: 12,
            interestTarget: 50,
            maxRollsBase: 15,
            panicHp: 56,
            freeRerollChance: 1.0,
            luckyChance: 0.30,
            focusedChaseChance: 0.64,
            synergyScoreWeight: 2.15,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
          ),
        RankTier.challenger => const RankBotProfile(
            tier: RankTier.challenger,
            botStatBuffPct: 1.20,
            botAsBuffPct: 0.50,
            botResistFlat: 55.0,
            botDamageAmp: 0.42,
            botStartMana: 25.0,
            botOmnivamp: 0.10,
            bonusSlotStage: 4,
            pveStatBuffPct: 0.00,
            goldStipendPerRound: 10,
            stageBonusGold: 18,
            stageBonusXp: 14,
            interestTarget: 50,
            maxRollsBase: 18,
            panicHp: 60,
            freeRerollChance: 1.0,
            luckyChance: 0.38,
            focusedChaseChance: 0.72,
            synergyScoreWeight: 2.30,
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
      botAsBuffPct: lerpD(base.botAsBuffPct, next.botAsBuffPct),
      botResistFlat: lerpD(base.botResistFlat, next.botResistFlat),
      botDamageAmp: lerpD(base.botDamageAmp, next.botDamageAmp),
      botStartMana: lerpD(base.botStartMana, next.botStartMana),
      botOmnivamp: lerpD(base.botOmnivamp, next.botOmnivamp),
      bonusSlotStage: base.bonusSlotStage,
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
