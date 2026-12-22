import 'player_state.dart';

enum MatchPhase {
  planning,
  augmentSelect,
  combat,
  gameOver,
}

class MatchState {
  final String setId;
  int stage;
  int round;
  MatchPhase phase;
  double combatSpeed;
  final List<PlayerState> players;
  final Map<String, int> poolCounts;
  int nextUnitSerial;
  int eliminationCounter;
  List<String> offeredAugmentIds;
  String? currentOpponentId;
  String? currentPvEName;
  String? lastRoundSummary;
  int roundCounter;

  MatchState({
    required this.setId,
    this.stage = 1,
    this.round = 1,
    this.phase = MatchPhase.planning,
    this.combatSpeed = 1.0,
    required this.players,
    required this.poolCounts,
    this.nextUnitSerial = 1,
    this.eliminationCounter = 0,
    List<String>? offeredAugmentIds,
    this.currentOpponentId,
    this.currentPvEName,
    this.lastRoundSummary,
    this.roundCounter = 1,
  }) : offeredAugmentIds = offeredAugmentIds ?? [];

  bool get isPvERound {
    if (stage == 1 && round <= 3) return true;
    if (stage >= 2 && round == 7) return true;
    return false;
  }

  int get roundsInStage => stage == 1 ? 3 : 7;

  String get stageLabel => '$stage-$round';

  PlayerState get human => players.firstWhere((p) => p.isHuman);

  PlayerState? findPlayer(String id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<PlayerState> get alivePlayers => players.where((p) => p.alive).toList();

  /// Returns players sorted by live rank (alive by HP desc, dead by eliminationOrder desc).
  List<PlayerState> get rankedPlayers {
    final copy = List<PlayerState>.from(players);
    copy.sort((a, b) {
      if (a.alive && !b.alive) return -1;
      if (!a.alive && b.alive) return 1;
      if (a.alive && b.alive) {
        return b.hp.compareTo(a.hp);
      }
      return b.eliminationOrder.compareTo(a.eliminationOrder);
    });
    return copy;
  }

  int rankOf(String playerId) {
    final ranked = rankedPlayers;
    return ranked.indexWhere((p) => p.id == playerId) + 1;
  }

  String allocateUnitId() => 'u_${nextUnitSerial++}';

  Map<String, dynamic> toJson() => {
        'setId': setId,
        'stage': stage,
        'round': round,
        'phase': phase == MatchPhase.combat ? MatchPhase.planning.name : phase.name,
        'combatSpeed': combatSpeed,
        'players': players.map((p) => p.toJson()).toList(),
        'poolCounts': poolCounts,
        'nextUnitSerial': nextUnitSerial,
        'eliminationCounter': eliminationCounter,
        'offeredAugmentIds': offeredAugmentIds,
        'currentOpponentId': currentOpponentId,
        'currentPvEName': currentPvEName,
        'lastRoundSummary': lastRoundSummary,
        'roundCounter': roundCounter,
      };

  factory MatchState.fromJson(Map<String, dynamic> json) => MatchState(
        setId: json['setId'] as String,
        stage: (json['stage'] as num?)?.toInt() ?? 1,
        round: (json['round'] as num?)?.toInt() ?? 1,
        phase: MatchPhase.values.firstWhere(
          (e) => e.name == json['phase'],
          orElse: () => MatchPhase.planning,
        ),
        combatSpeed: (json['combatSpeed'] as num?)?.toDouble() ?? 1.0,
        players: (json['players'] as List<dynamic>)
            .map((e) => PlayerState.fromJson(e as Map<String, dynamic>))
            .toList(),
        poolCounts: (json['poolCounts'] as Map<String, dynamic>)
            .map((k, v) => MapEntry(k, (v as num).toInt())),
        nextUnitSerial: (json['nextUnitSerial'] as num?)?.toInt() ?? 1,
        eliminationCounter: (json['eliminationCounter'] as num?)?.toInt() ?? 0,
        offeredAugmentIds:
            (json['offeredAugmentIds'] as List<dynamic>? ?? const [])
                .cast<String>(),
        currentOpponentId: json['currentOpponentId'] as String?,
        currentPvEName: json['currentPvEName'] as String?,
        lastRoundSummary: json['lastRoundSummary'] as String?,
        roundCounter: (json['roundCounter'] as num?)?.toInt() ?? 1,
      );
}
