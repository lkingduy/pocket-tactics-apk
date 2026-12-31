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
        RankTier.bronze => 'AI cơ bản, mua/ghép đồ đơn giản (chỉ số & roll công bằng)',
        RankTier.silver => 'AI giữ lợi tức 30g, ghép đồ chuẩn & bắt đầu lên 2★ sớm',
        RankTier.gold => 'AI áp dụng chiến thuật TFT, giữ 40g & roll-down đúng nhịp',
        RankTier.platinum => 'AI đủ 7 chiến thuật TFT, tối ưu BIS, xoay bài & đổi góc',
        RankTier.diamond => 'AI soi lobby tránh tranh bài, dùng Búa Rèn & giữ 50g chuẩn',
        RankTier.master => 'AI tối ưu sâu tộc/hệ +1 ô từ Stage 5, chọn Lõi theo bài',
        RankTier.grandmaster => 'AI xoay bài Fast 8/9, khắc chế vị trí & +1 ô từ Stage 4',
        RankTier.challenger => 'AI Thách Đấu tối ưu toàn diện, soi bài & +1 ô từ Stage 4',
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
/// Never buffs bot champion combat stats, never alters PvE monster strength, and
/// grants zero free rerolls. v7.5.0 grants +2 bonus gold per round across all tiers
/// and a hard-capped (<=10%) needed-champion roll boost for bots only.
class RankBotProfile {
  static const double maxTotalRollBoost = 0.10;

  final RankTier tier;
  final double botStatBuffPct; // Always 0.0: champion stats match player 100%.
  final double botAsBuffPct; // Always 0.0: champion stats match player 100%.
  final double botResistFlat; // Always 0.0: champion stats match player 100%.
  final double botDamageAmp; // Always 0.0: champion stats match player 100%.
  final double botStartMana; // Always 0.0: champion stats match player 100%.
  final double botOmnivamp; // Always 0.0: champion stats match player 100%.
  final int bonusSlotStage; // 0 = none, 5 = +1 slot at Stage 5+, 4 = +1 slot at Stage 4+
  final double pveStatBuffPct; // Always 0.0: PvE rounds are strictly difficulty-independent.
  final int goldStipendPerRound; // v7.5.0: +2g per round over v7.4.0 for all tiers
  final int stageBonusGold; // Halved (50%) from v7.2.0
  final int stageBonusXp;
  final int interestTarget; // 20..50
  final int maxRollsBase;
  final int panicHp;
  final double freeRerollChance; // Always 0.0: no difficulty free rerolls.
  final double luckyChance; // v7.5.0: core-trait needed-champion boost (sum <= 0.10).
  final double focusedChaseChance; // v7.5.0: 3★ target / pair upgrade boost (sum <= 0.10).
  final double synergyScoreWeight;
  final bool optimizesBis;
  final bool usesSmartPositioning;
  final bool chasesThreeStars;
  final bool chasesHighCostThreeStars;
  final bool usesConsumablesSmartly;
  final double aiIntelligence; // 0.15 (Bronze) -> 1.00 (Challenger)
  final bool usesAdvancedStrategies; // Gold+ unlocks advanced TFT strategy curves
  final bool scoutsContested; // Diamond+ scouts lobby contested copies
  final bool counterPositions; // Platinum+ counter-positions vs threats/carry
  final int boardSearchPasses; // 1..4 local search swap passes
  final int augmentTopChoices; // Bronze picks from top 8 -> Challenger picks #1

  double get totalRollBoost =>
      (luckyChance + focusedChaseChance).clamp(0.0, maxTotalRollBoost);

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
    this.aiIntelligence = 0.5,
    this.usesAdvancedStrategies = false,
    this.scoutsContested = false,
    this.counterPositions = false,
    this.boardSearchPasses = 1,
    this.augmentTopChoices = 4,
  });

  static RankBotProfile forTier(RankTier tier) => switch (tier) {
        RankTier.bronze => const RankBotProfile(
            tier: RankTier.bronze,
            botStatBuffPct: 0.0,
            botAsBuffPct: 0.0,
            botResistFlat: 0.0,
            botDamageAmp: 0.0,
            botStartMana: 0.0,
            botOmnivamp: 0.0,
            bonusSlotStage: 0,
            pveStatBuffPct: 0.0,
            goldStipendPerRound: 4,
            stageBonusGold: 1,
            stageBonusXp: 2,
            interestTarget: 20,
            maxRollsBase: 3,
            panicHp: 32,
            freeRerollChance: 0.0,
            luckyChance: 0.015,
            focusedChaseChance: 0.005,
            synergyScoreWeight: 1.0,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: false,
            chasesHighCostThreeStars: false,
            usesConsumablesSmartly: true,
            aiIntelligence: 0.15,
            usesAdvancedStrategies: false,
            scoutsContested: false,
            counterPositions: false,
            boardSearchPasses: 1,
            augmentTopChoices: 8,
          ),
        RankTier.silver => const RankBotProfile(
            tier: RankTier.silver,
            botStatBuffPct: 0.0,
            botAsBuffPct: 0.0,
            botResistFlat: 0.0,
            botDamageAmp: 0.0,
            botStartMana: 0.0,
            botOmnivamp: 0.0,
            bonusSlotStage: 0,
            pveStatBuffPct: 0.0,
            goldStipendPerRound: 5,
            stageBonusGold: 2,
            stageBonusXp: 3,
            interestTarget: 30,
            maxRollsBase: 5,
            panicHp: 36,
            freeRerollChance: 0.0,
            luckyChance: 0.020,
            focusedChaseChance: 0.010,
            synergyScoreWeight: 1.2,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: false,
            usesConsumablesSmartly: true,
            aiIntelligence: 0.28,
            usesAdvancedStrategies: false,
            scoutsContested: false,
            counterPositions: false,
            boardSearchPasses: 1,
            augmentTopChoices: 6,
          ),
        RankTier.gold => const RankBotProfile(
            tier: RankTier.gold,
            botStatBuffPct: 0.0,
            botAsBuffPct: 0.0,
            botResistFlat: 0.0,
            botDamageAmp: 0.0,
            botStartMana: 0.0,
            botOmnivamp: 0.0,
            bonusSlotStage: 0,
            pveStatBuffPct: 0.0,
            goldStipendPerRound: 5,
            stageBonusGold: 3,
            stageBonusXp: 4,
            interestTarget: 40,
            maxRollsBase: 7,
            panicHp: 40,
            freeRerollChance: 0.0,
            luckyChance: 0.030,
            focusedChaseChance: 0.020,
            synergyScoreWeight: 1.4,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: false,
            usesConsumablesSmartly: true,
            aiIntelligence: 0.42,
            usesAdvancedStrategies: true,
            scoutsContested: false,
            counterPositions: false,
            boardSearchPasses: 2,
            augmentTopChoices: 5,
          ),
        RankTier.platinum => const RankBotProfile(
            tier: RankTier.platinum,
            botStatBuffPct: 0.0,
            botAsBuffPct: 0.0,
            botResistFlat: 0.0,
            botDamageAmp: 0.0,
            botStartMana: 0.0,
            botOmnivamp: 0.0,
            bonusSlotStage: 0,
            pveStatBuffPct: 0.0,
            goldStipendPerRound: 6,
            stageBonusGold: 4,
            stageBonusXp: 6,
            interestTarget: 50,
            maxRollsBase: 9,
            panicHp: 44,
            freeRerollChance: 0.0,
            luckyChance: 0.035,
            focusedChaseChance: 0.025,
            synergyScoreWeight: 1.6,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
            aiIntelligence: 0.56,
            usesAdvancedStrategies: true,
            scoutsContested: false,
            counterPositions: true,
            boardSearchPasses: 2,
            augmentTopChoices: 4,
          ),
        RankTier.diamond => const RankBotProfile(
            tier: RankTier.diamond,
            botStatBuffPct: 0.0,
            botAsBuffPct: 0.0,
            botResistFlat: 0.0,
            botDamageAmp: 0.0,
            botStartMana: 0.0,
            botOmnivamp: 0.0,
            bonusSlotStage: 0,
            pveStatBuffPct: 0.0,
            goldStipendPerRound: 6,
            stageBonusGold: 5,
            stageBonusXp: 8,
            interestTarget: 50,
            maxRollsBase: 11,
            panicHp: 48,
            freeRerollChance: 0.0,
            luckyChance: 0.045,
            focusedChaseChance: 0.035,
            synergyScoreWeight: 1.8,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
            aiIntelligence: 0.70,
            usesAdvancedStrategies: true,
            scoutsContested: true,
            counterPositions: true,
            boardSearchPasses: 3,
            augmentTopChoices: 3,
          ),
        RankTier.master => const RankBotProfile(
            tier: RankTier.master,
            botStatBuffPct: 0.0,
            botAsBuffPct: 0.0,
            botResistFlat: 0.0,
            botDamageAmp: 0.0,
            botStartMana: 0.0,
            botOmnivamp: 0.0,
            bonusSlotStage: 5,
            pveStatBuffPct: 0.0,
            goldStipendPerRound: 7,
            stageBonusGold: 6,
            stageBonusXp: 10,
            interestTarget: 50,
            maxRollsBase: 13,
            panicHp: 52,
            freeRerollChance: 0.0,
            luckyChance: 0.050,
            focusedChaseChance: 0.040,
            synergyScoreWeight: 2.0,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
            aiIntelligence: 0.82,
            usesAdvancedStrategies: true,
            scoutsContested: true,
            counterPositions: true,
            boardSearchPasses: 3,
            augmentTopChoices: 2,
          ),
        RankTier.grandmaster => const RankBotProfile(
            tier: RankTier.grandmaster,
            botStatBuffPct: 0.0,
            botAsBuffPct: 0.0,
            botResistFlat: 0.0,
            botDamageAmp: 0.0,
            botStartMana: 0.0,
            botOmnivamp: 0.0,
            bonusSlotStage: 4,
            pveStatBuffPct: 0.0,
            goldStipendPerRound: 8,
            stageBonusGold: 7,
            stageBonusXp: 12,
            interestTarget: 50,
            maxRollsBase: 15,
            panicHp: 56,
            freeRerollChance: 0.0,
            luckyChance: 0.050,
            focusedChaseChance: 0.045,
            synergyScoreWeight: 2.15,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
            aiIntelligence: 0.91,
            usesAdvancedStrategies: true,
            scoutsContested: true,
            counterPositions: true,
            boardSearchPasses: 4,
            augmentTopChoices: 2,
          ),
        RankTier.challenger => const RankBotProfile(
            tier: RankTier.challenger,
            botStatBuffPct: 0.0,
            botAsBuffPct: 0.0,
            botResistFlat: 0.0,
            botDamageAmp: 0.0,
            botStartMana: 0.0,
            botOmnivamp: 0.0,
            bonusSlotStage: 4,
            pveStatBuffPct: 0.0,
            goldStipendPerRound: 9,
            stageBonusGold: 9,
            stageBonusXp: 14,
            interestTarget: 50,
            maxRollsBase: 18,
            panicHp: 60,
            freeRerollChance: 0.0,
            luckyChance: 0.050,
            focusedChaseChance: 0.050,
            synergyScoreWeight: 2.30,
            optimizesBis: true,
            usesSmartPositioning: true,
            chasesThreeStars: true,
            chasesHighCostThreeStars: true,
            usesConsumablesSmartly: true,
            aiIntelligence: 1.00,
            usesAdvancedStrategies: true,
            scoutsContested: true,
            counterPositions: true,
            boardSearchPasses: 4,
            augmentTopChoices: 1,
          ),
      };

  /// Smoothly interpolates numeric bot tuning across divisions V..I while keeping
  /// major tier capability unlocks and guaranteeing zero stat buff, zero free rerolls,
  /// zero PvE buff/debuff, and luckyChance + focusedChaseChance <= 0.10.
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

    var lucky = lerpD(base.luckyChance, next.luckyChance);
    var focused = lerpD(base.focusedChaseChance, next.focusedChaseChance);
    final sum = lucky + focused;
    if (sum > maxTotalRollBoost) {
      final scale = maxTotalRollBoost / sum;
      lucky *= scale;
      focused *= scale;
    }

    return RankBotProfile(
      tier: tier,
      botStatBuffPct: 0.0,
      botAsBuffPct: 0.0,
      botResistFlat: 0.0,
      botDamageAmp: 0.0,
      botStartMana: 0.0,
      botOmnivamp: 0.0,
      bonusSlotStage: base.bonusSlotStage,
      pveStatBuffPct: 0.0,
      goldStipendPerRound:
          lerpI(base.goldStipendPerRound, next.goldStipendPerRound),
      stageBonusGold: lerpI(base.stageBonusGold, next.stageBonusGold),
      stageBonusXp: lerpI(base.stageBonusXp, next.stageBonusXp),
      interestTarget: lerpI(base.interestTarget, next.interestTarget),
      maxRollsBase: lerpI(base.maxRollsBase, next.maxRollsBase),
      panicHp: lerpI(base.panicHp, next.panicHp),
      freeRerollChance: 0.0,
      luckyChance: lucky,
      focusedChaseChance: focused,
      synergyScoreWeight:
          lerpD(base.synergyScoreWeight, next.synergyScoreWeight),
      optimizesBis: base.optimizesBis,
      usesSmartPositioning: base.usesSmartPositioning,
      chasesThreeStars: base.chasesThreeStars,
      chasesHighCostThreeStars: base.chasesHighCostThreeStars,
      usesConsumablesSmartly: base.usesConsumablesSmartly,
      aiIntelligence: lerpD(base.aiIntelligence, next.aiIntelligence),
      usesAdvancedStrategies: base.usesAdvancedStrategies,
      scoutsContested: base.scoutsContested,
      counterPositions: base.counterPositions,
      boardSearchPasses:
          lerpI(base.boardSearchPasses, next.boardSearchPasses),
      augmentTopChoices:
          lerpI(base.augmentTopChoices, next.augmentTopChoices),
    );
  }
}
