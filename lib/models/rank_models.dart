import 'package:flutter/painting.dart';

/// 8 TFT Ranked tiers per season (Bronze -> Master have divisions V..I,
/// Grandmaster & Challenger use 0..1000 LP ladders).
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

  int get maxLp => hasDivisions ? 100 : 1000;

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

/// Persistent Ranked progression snapshot for one specific TFT season.
class SeasonRankState {
  final String setId;
  final RankTier tier;
  final int division; // 5..1 for Bronze..Master, 0 for Grandmaster/Challenger
  final int lp; // 0..99 (or 0..1000 for GM/Challenger)
  final bool demotionShieldActive;
  final RankTier peakTier;
  final int peakDivision;
  final int peakLp;
  final int gamesPlayed;
  final int top4Count;
  final int winsCount;

  const SeasonRankState({
    required this.setId,
    this.tier = RankTier.bronze,
    this.division = 5,
    this.lp = 0,
    this.demotionShieldActive = false,
    this.peakTier = RankTier.bronze,
    this.peakDivision = 5,
    this.peakLp = 0,
    this.gamesPlayed = 0,
    this.top4Count = 0,
    this.winsCount = 0,
  });

  factory SeasonRankState.initial(String setId) => SeasonRankState(setId: setId);

  String get shortLabel => tier.hasDivisions
      ? '${tier.displayName} ${RankTier.divisionRoman(division)}'
      : tier.displayName;

  String get displayLabel => '$shortLabel · $lp LP';

  double get progressRatio => (lp / tier.maxLp).clamp(0.0, 1.0);

  double get top4Rate => gamesPlayed > 0 ? top4Count / gamesPlayed : 0.0;

  /// Monotonic integer score for comparing peak ranks.
  int get rankValue {
    final divOffset = tier.hasDivisions ? (5 - division) * 100 : 0;
    return tier.index * 1000 + divOffset + lp;
  }

  Map<String, dynamic> toJson() => {
        'setId': setId,
        'tier': tier.name,
        'division': division,
        'lp': lp,
        'demotionShieldActive': demotionShieldActive,
        'peakTier': peakTier.name,
        'peakDivision': peakDivision,
        'peakLp': peakLp,
        'gamesPlayed': gamesPlayed,
        'top4Count': top4Count,
        'winsCount': winsCount,
      };

  factory SeasonRankState.fromJson(Map<String, dynamic> json) {
    final tier = RankTier.fromString(json['tier'] as String?);
    return SeasonRankState(
      setId: (json['setId'] as String?) ?? 'set_01_classic',
      tier: tier,
      division: (json['division'] as num?)?.toInt() ?? (tier.hasDivisions ? 5 : 0),
      lp: (json['lp'] as num?)?.toInt() ?? 0,
      demotionShieldActive: (json['demotionShieldActive'] as bool?) ?? false,
      peakTier: RankTier.fromString(json['peakTier'] as String?),
      peakDivision: (json['peakDivision'] as num?)?.toInt() ?? 5,
      peakLp: (json['peakLp'] as num?)?.toInt() ?? 0,
      gamesPlayed: (json['gamesPlayed'] as num?)?.toInt() ?? 0,
      top4Count: (json['top4Count'] as num?)?.toInt() ?? 0,
      winsCount: (json['winsCount'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Result returned when applying a match placement to a [SeasonRankState].
class RankUpdateResult {
  final SeasonRankState before;
  final SeasonRankState after;
  final int placement;
  final int lpDelta;
  final bool promotedTier;
  final bool promotedDivision;
  final bool demotedDivision;
  final bool demotionShieldTriggered;
  final String statusMessage;

  const RankUpdateResult({
    required this.before,
    required this.after,
    required this.placement,
    required this.lpDelta,
    required this.promotedTier,
    required this.promotedDivision,
    required this.demotedDivision,
    required this.demotionShieldTriggered,
    required this.statusMessage,
  });
}

/// Official TFT-style LP calculation with major-tier floor protection.
class RankCalculator {
  static const List<int> standardLpDeltas = [45, 32, 20, 10, -10, -20, -32, -45];
  static const List<int> apexLpDeltas = [40, 28, 18, 8, -12, -22, -35, -48];

  static int lpDeltaForPlacement(RankTier tier, int placement) {
    final idx = (placement - 1).clamp(0, 7);
    return tier.hasDivisions ? standardLpDeltas[idx] : apexLpDeltas[idx];
  }

  static RankUpdateResult applyPlacement(SeasonRankState current, int placement) {
    final safePlace = placement.clamp(1, 8);
    final delta = lpDeltaForPlacement(current.tier, safePlace);

    var tier = current.tier;
    var division = current.tier.hasDivisions ? current.division.clamp(1, 5) : 0;
    var lp = current.lp + delta;
    var shieldActive = current.demotionShieldActive;
    bool promotedTier = false;
    bool promotedDivision = false;
    bool demotedDivision = false;
    bool shieldTriggered = false;
    String status = delta >= 0 ? '+$delta LP' : '$delta LP';

    if (delta >= 0) {
      shieldActive = false;
      while (tier.hasDivisions && lp >= 100) {
        lp -= 100;
        if (division > 1) {
          division--;
          promotedDivision = true;
          status = 'THĂNG CẤP • ${tier.displayName} ${RankTier.divisionRoman(division)}';
        } else {
          final nextIdx = tier.index + 1;
          tier = RankTier.values[nextIdx];
          division = tier.hasDivisions ? 5 : 0;
          promotedTier = true;
          status = 'THĂNG BẬC • ${tier.displayName}!';
        }
      }
      if (tier == RankTier.grandmaster && lp >= 1000) {
        lp = (lp - 1000).clamp(0, 1000);
        tier = RankTier.challenger;
        division = 0;
        promotedTier = true;
        status = 'THĂNG BẬC • Thách Đấu!';
      } else if (tier == RankTier.challenger && lp > 1000) {
        lp = 1000;
      }
    } else if (lp < 0) {
      final atMajorFloor = tier.hasDivisions ? division == 5 : true;
      if (atMajorFloor) {
        // Major tier floor protection: never drop below V 0 LP (or GM/Challenger 0 LP).
        lp = 0;
        shieldActive = true;
        shieldTriggered = true;
        status = 'Khiên Bảo Vệ Rớt Hạng';
      } else if (current.lp > 0) {
        // First drop stops at 0 LP inside current division with demotion shield.
        lp = 0;
        shieldActive = true;
        shieldTriggered = true;
        status = 'Bảo Vệ Rớt Hạng (0 LP)';
      } else {
        // Losing at 0 LP in division IV..I drops down one division at 75 LP.
        division = (division + 1).clamp(1, 5);
        lp = 75;
        shieldActive = false;
        demotedDivision = true;
        status = 'Rớt xuống ${tier.displayName} ${RankTier.divisionRoman(division)} (75 LP)';
      }
    }

    final candidate = SeasonRankState(
      setId: current.setId,
      tier: tier,
      division: tier.hasDivisions ? division : 0,
      lp: lp.clamp(0, tier.maxLp),
      demotionShieldActive: shieldActive,
      peakTier: current.peakTier,
      peakDivision: current.peakDivision,
      peakLp: current.peakLp,
      gamesPlayed: current.gamesPlayed + 1,
      top4Count: current.top4Count + (safePlace <= 4 ? 1 : 0),
      winsCount: current.winsCount + (safePlace == 1 ? 1 : 0),
    );

    final isNewPeak = candidate.rankValue > current.rankValue;
    final after = SeasonRankState(
      setId: candidate.setId,
      tier: candidate.tier,
      division: candidate.division,
      lp: candidate.lp,
      demotionShieldActive: candidate.demotionShieldActive,
      peakTier: isNewPeak ? candidate.tier : current.peakTier,
      peakDivision: isNewPeak ? candidate.division : current.peakDivision,
      peakLp: isNewPeak ? candidate.lp : current.peakLp,
      gamesPlayed: candidate.gamesPlayed,
      top4Count: candidate.top4Count,
      winsCount: candidate.winsCount,
    );

    return RankUpdateResult(
      before: current,
      after: after,
      placement: safePlace,
      lpDelta: delta,
      promotedTier: promotedTier,
      promotedDivision: promotedDivision,
      demotedDivision: demotedDivision,
      demotionShieldTriggered: shieldTriggered,
      statusMessage: status,
    );
  }
}

/// Fair, balanced AI director profile for each of the 8 Ranked tiers.
/// Never touches player shop odds, pool fairness, or applies player debuffs.
class RankBotProfile {
  final RankTier tier;
  final double botStatBuffPct; // Applied ONLY to enemy bot HP/AD/AP (0% -> +12%)
  final double pveStatBuffPct; // Gentle PvE scaling at Master+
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
            pveStatBuffPct: 0.03,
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
            pveStatBuffPct: 0.05,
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
            pveStatBuffPct: 0.06,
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
}
