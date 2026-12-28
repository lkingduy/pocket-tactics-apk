import 'rank_models.dart';

/// Snapshot of a single champion on a final board inside match history.
class MatchUnitSnapshot {
  final String championId;
  final int starLevel;
  final List<String> itemIds;
  final bool isChosen;
  final double totalDamage;

  const MatchUnitSnapshot({
    required this.championId,
    required this.starLevel,
    required this.itemIds,
    this.isChosen = false,
    this.totalDamage = 0,
  });

  Map<String, dynamic> toJson() => {
        'championId': championId,
        'starLevel': starLevel,
        'itemIds': itemIds,
        if (isChosen) 'isChosen': isChosen,
        if (totalDamage > 0) 'totalDamage': totalDamage.round(),
      };

  factory MatchUnitSnapshot.fromJson(Map<String, dynamic> json) =>
      MatchUnitSnapshot(
        championId: (json['championId'] as String?) ?? '',
        starLevel: (json['starLevel'] as num?)?.toInt() ?? 1,
        itemIds: (json['itemIds'] as List<dynamic>? ?? const []).cast<String>(),
        isChosen: (json['isChosen'] as bool?) ?? false,
        totalDamage: (json['totalDamage'] as num?)?.toDouble() ?? 0,
      );
}

/// Snapshot of an active trait on a final board.
class MatchTraitSnapshot {
  final String traitId;
  final int count;
  final String tier; // bronze, silver, gold, prismatic
  final int tierIndex;

  const MatchTraitSnapshot({
    required this.traitId,
    required this.count,
    required this.tier,
    required this.tierIndex,
  });

  Map<String, dynamic> toJson() => {
        'traitId': traitId,
        'count': count,
        'tier': tier,
        'tierIndex': tierIndex,
      };

  factory MatchTraitSnapshot.fromJson(Map<String, dynamic> json) =>
      MatchTraitSnapshot(
        traitId: (json['traitId'] as String?) ?? '',
        count: (json['count'] as num?)?.toInt() ?? 0,
        tier: (json['tier'] as String?) ?? 'bronze',
        tierIndex: (json['tierIndex'] as num?)?.toInt() ?? 1,
      );
}

/// Summary of each of the 8 players in the match lobby.
class MatchPlayerSummary {
  final String playerId;
  final String name;
  final bool isHuman;
  final String tacticianId;
  final int placement;
  final int level;
  final int hpRemaining;
  final List<MatchUnitSnapshot> boardUnits;
  final List<MatchTraitSnapshot> activeTraits;
  final List<String> augmentIds;

  const MatchPlayerSummary({
    required this.playerId,
    required this.name,
    required this.isHuman,
    required this.tacticianId,
    required this.placement,
    required this.level,
    required this.hpRemaining,
    required this.boardUnits,
    required this.activeTraits,
    required this.augmentIds,
  });

  Map<String, dynamic> toJson() => {
        'playerId': playerId,
        'name': name,
        'isHuman': isHuman,
        'tacticianId': tacticianId,
        'placement': placement,
        'level': level,
        'hpRemaining': hpRemaining,
        'boardUnits': boardUnits.map((u) => u.toJson()).toList(),
        'activeTraits': activeTraits.map((t) => t.toJson()).toList(),
        'augmentIds': augmentIds,
      };

  factory MatchPlayerSummary.fromJson(Map<String, dynamic> json) =>
      MatchPlayerSummary(
        playerId: (json['playerId'] as String?) ?? '',
        name: (json['name'] as String?) ?? '',
        isHuman: (json['isHuman'] as bool?) ?? false,
        tacticianId: (json['tacticianId'] as String?) ?? 'pengu',
        placement: (json['placement'] as num?)?.toInt() ?? 8,
        level: (json['level'] as num?)?.toInt() ?? 1,
        hpRemaining: (json['hpRemaining'] as num?)?.toInt() ?? 0,
        boardUnits: (json['boardUnits'] as List<dynamic>? ?? const [])
            .map((e) => MatchUnitSnapshot.fromJson(e as Map<String, dynamic>))
            .toList(),
        activeTraits: (json['activeTraits'] as List<dynamic>? ?? const [])
            .map((e) => MatchTraitSnapshot.fromJson(e as Map<String, dynamic>))
            .toList(),
        augmentIds:
            (json['augmentIds'] as List<dynamic>? ?? const []).cast<String>(),
      );
}

/// Complete TFT-style match history entry (up to 20 per season, newest first).
class MatchHistoryEntry {
  final String matchId;
  final String setId;
  final int timestampMs;
  final int placement;
  final RankTier difficultyTier;
  final int difficultyDivision;
  final String stageReached;
  final int durationSeconds;
  final int playerLevel;
  final List<MatchUnitSnapshot> finalBoard;
  final List<MatchTraitSnapshot> activeTraits;
  final List<String> augments;
  final List<MatchPlayerSummary> lobbySummary;

  const MatchHistoryEntry({
    required this.matchId,
    required this.setId,
    required this.timestampMs,
    required this.placement,
    this.difficultyTier = RankTier.bronze,
    this.difficultyDivision = 5,
    required this.stageReached,
    required this.durationSeconds,
    required this.playerLevel,
    required this.finalBoard,
    required this.activeTraits,
    required this.augments,
    required this.lobbySummary,
  });

  DifficultyRank get difficulty =>
      DifficultyRank.normalized(difficultyTier, difficultyDivision);

  String get difficultyLabel => difficulty.displayLabel;

  String get formattedDuration {
    final m = durationSeconds ~/ 60;
    final s = durationSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> toJson() => {
        'matchId': matchId,
        'setId': setId,
        'timestampMs': timestampMs,
        'placement': placement,
        'difficultyTier': difficultyTier.name,
        'difficultyDivision':
            difficultyTier.hasDivisions ? difficultyDivision.clamp(1, 5) : 0,
        'stageReached': stageReached,
        'durationSeconds': durationSeconds,
        'playerLevel': playerLevel,
        'finalBoard': finalBoard.map((u) => u.toJson()).toList(),
        'activeTraits': activeTraits.map((t) => t.toJson()).toList(),
        'augments': augments,
        'lobbySummary': lobbySummary.map((p) => p.toJson()).toList(),
      };

  factory MatchHistoryEntry.fromJson(Map<String, dynamic> json) {
    RankTier parsedTier;
    int parsedDiv;
    if (json.containsKey('difficultyTier')) {
      parsedTier = RankTier.fromString(json['difficultyTier'] as String?);
      parsedDiv = (json['difficultyDivision'] as num?)?.toInt() ?? 5;
    } else {
      // Backward compatibility with v7.0 ranked match history entries.
      final legacyRank =
          (json['rankAfter'] as Map<String, dynamic>?) ??
              (json['rankBefore'] as Map<String, dynamic>?);
      parsedTier = RankTier.fromString(legacyRank?['tier'] as String?);
      parsedDiv = (legacyRank?['division'] as num?)?.toInt() ?? 5;
    }
    final normalized = DifficultyRank.normalized(parsedTier, parsedDiv);
    return MatchHistoryEntry(
      matchId: (json['matchId'] as String?) ?? '',
      setId: (json['setId'] as String?) ?? 'set_01_classic',
      timestampMs: (json['timestampMs'] as num?)?.toInt() ?? 0,
      placement: (json['placement'] as num?)?.toInt() ?? 8,
      difficultyTier: normalized.tier,
      difficultyDivision: normalized.division,
      stageReached: (json['stageReached'] as String?) ?? '1-1',
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      playerLevel: (json['playerLevel'] as num?)?.toInt() ?? 1,
      finalBoard: (json['finalBoard'] as List<dynamic>? ?? const [])
          .map((e) => MatchUnitSnapshot.fromJson(e as Map<String, dynamic>))
          .toList(),
      activeTraits: (json['activeTraits'] as List<dynamic>? ?? const [])
          .map((e) => MatchTraitSnapshot.fromJson(e as Map<String, dynamic>))
          .toList(),
      augments:
          (json['augments'] as List<dynamic>? ?? const []).cast<String>(),
      lobbySummary: (json['lobbySummary'] as List<dynamic>? ?? const [])
          .map((e) => MatchPlayerSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
