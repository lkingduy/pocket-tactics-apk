import 'player_state.dart';

enum MatchPhase {
  planning,
  portalSelect, // Set 6 Hextech Portals (1-1)
  carousel, // Set 1 Carousel Draft (1-1, 2-4, 3-4, 4-4)
  augmentSelect, // Set 6 Augments (2-1, 3-2, 4-2)
  treasureDragon, // Set 7 Treasure Dragon (2-7, 4-7)
  heartsteelCashout, // Set 10 Heartsteel Cashout / Raise the Stakes
  combat,
  gameOver,
}

class MatchState {
  final String setId;
  BotDifficulty difficulty;
  int stage;
  int round;
  MatchPhase phase;
  double combatSpeed;
  final List<PlayerState> players;
  final Map<String, int> poolCounts;
  int nextUnitSerial;
  int eliminationCounter;

  // Seasonal mechanic state
  String? activePortalId; // Set 6
  bool augmentRerollUsed; // Set 6 (1 free reroll per augment offering)
  List<String> offeredAugmentIds;
  List<String> offeredPortalIds;
  List<Map<String, dynamic>> carouselOffers; // Set 1: {championId, itemId, taken, takenBy}
  List<Map<String, dynamic>> treasureOffers; // Set 7: {type, id, value, label}
  List<List<int>> spotlightHexes; // Set 10: 3 glowing [row, col] player hexes

  // Round tracking & feedback
  String? currentOpponentId;
  String? currentPvEName;
  String? lastRoundSummary;
  List<String> roundFeed;
  int roundCounter;

  MatchState({
    required this.setId,
    this.difficulty = BotDifficulty.hard,
    this.stage = 1,
    this.round = 1,
    this.phase = MatchPhase.planning,
    this.combatSpeed = 1.0,
    required this.players,
    required this.poolCounts,
    this.nextUnitSerial = 1,
    this.eliminationCounter = 0,
    this.activePortalId,
    this.augmentRerollUsed = false,
    List<String>? offeredAugmentIds,
    List<String>? offeredPortalIds,
    List<Map<String, dynamic>>? carouselOffers,
    List<Map<String, dynamic>>? treasureOffers,
    List<List<int>>? spotlightHexes,
    this.currentOpponentId,
    this.currentPvEName,
    this.lastRoundSummary,
    List<String>? roundFeed,
    this.roundCounter = 1,
  })  : offeredAugmentIds = offeredAugmentIds ?? [],
        offeredPortalIds = offeredPortalIds ?? [],
        carouselOffers = carouselOffers ?? [],
        treasureOffers = treasureOffers ?? [],
        spotlightHexes = spotlightHexes ?? [],
        roundFeed = roundFeed ?? [];

  bool get isPvERound {
    if (stage == 1 && round <= 3) return true;
    if (stage >= 2 && round == 7) return true;
    return false;
  }

  bool isSpotlightHex(int row, int col) =>
      spotlightHexes.any((h) => h.length == 2 && h[0] == row && h[1] == col);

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

  /// Players sorted by live rank (alive by HP desc, dead by eliminationOrder desc).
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
        'difficulty': difficulty.name,
        'stage': stage,
        'round': round,
        'phase': phase == MatchPhase.combat ? MatchPhase.planning.name : phase.name,
        'combatSpeed': combatSpeed,
        'players': players.map((p) => p.toJson()).toList(),
        'poolCounts': poolCounts,
        'nextUnitSerial': nextUnitSerial,
        'eliminationCounter': eliminationCounter,
        'activePortalId': activePortalId,
        'augmentRerollUsed': augmentRerollUsed,
        'offeredAugmentIds': offeredAugmentIds,
        'offeredPortalIds': offeredPortalIds,
        'carouselOffers': carouselOffers,
        'treasureOffers': treasureOffers,
        'spotlightHexes': spotlightHexes,
        'currentOpponentId': currentOpponentId,
        'currentPvEName': currentPvEName,
        'lastRoundSummary': lastRoundSummary,
        'roundFeed': roundFeed,
        'roundCounter': roundCounter,
      };

  factory MatchState.fromJson(Map<String, dynamic> json) => MatchState(
        setId: json['setId'] as String,
        difficulty: BotDifficulty.fromString(json['difficulty'] as String?),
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
        activePortalId: json['activePortalId'] as String?,
        augmentRerollUsed: (json['augmentRerollUsed'] as bool?) ?? false,
        offeredAugmentIds:
            (json['offeredAugmentIds'] as List<dynamic>? ?? const [])
                .cast<String>(),
        offeredPortalIds:
            (json['offeredPortalIds'] as List<dynamic>? ?? const [])
                .cast<String>(),
        carouselOffers: (json['carouselOffers'] as List<dynamic>? ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        treasureOffers: (json['treasureOffers'] as List<dynamic>? ?? const [])
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList(),
        spotlightHexes: (json['spotlightHexes'] as List<dynamic>? ?? const [])
            .map((e) => (e as List<dynamic>).map((n) => (n as num).toInt()).toList())
            .toList(),
        currentOpponentId: json['currentOpponentId'] as String?,
        currentPvEName: json['currentPvEName'] as String?,
        lastRoundSummary: json['lastRoundSummary'] as String?,
        roundFeed: (json['roundFeed'] as List<dynamic>? ?? const []).cast<String>(),
        roundCounter: (json['roundCounter'] as num?)?.toInt() ?? 1,
      );
}
