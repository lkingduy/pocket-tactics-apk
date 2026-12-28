import 'player_state.dart';
import 'rank_models.dart';

enum MatchPhase {
  planning,
  portalSelect, // Set 6/9/10 Portals (1-1 before Carousel)
  legendSelect, // Set 9 Legends
  carousel, // Carousel Draft (S1-S16, S18-S19)
  godOfferingSelect, // Set 17 Realm of the Gods (replaces Carousel!)
  augmentSelect, // Sets 6-19 Augments (2-1, 3-2, 4-2)
  armorySelect, // Radiant / Shadow / Artifact / Seasonal Item Armory
  encounterEvent, // Set 11 Encounters + Opening Encounters (S13/14/15/19)
  treasureDragon, // Set 7 Treasure Dragon (2-7, 4-7)
  heartsteelCashout, // Set 10 Heartsteel Cashout / Raise the Stakes
  anomalySelect, // Set 13 Anomaly (4-6)
  powerUpSelect, // Set 15 Power Snax Power Ups
  hackChoice, // Set 14 Hacked Egg / Hacked Augment choice
  combat,
  gameOver,
}

class MatchState {
  final String setId;
  RankTier rankTier;
  int rankDivision;
  int rankLp;
  int startedAtMs;
  int stage;
  int round;
  MatchPhase phase;
  double combatSpeed;
  final List<PlayerState> players;
  final Map<String, int> poolCounts;
  int nextUnitSerial;
  int eliminationCounter;

  // Seasonal mechanic state (S1-S19)
  String? activePortalId;
  String? activeGalaxyId; // Set 3 Galaxy
  String? elementalHexType; // Set 2: 'inferno', 'ocean', 'cloud', 'mountain'
  bool augmentRerollUsed;
  List<String> offeredAugmentIds;
  List<String> offeredPortalIds;
  List<String> offeredLegendIds; // Set 9
  List<String> activeEncounterIds; // Set 11 & opening encounters
  String? pendingEncounterId;
  List<String> activeHackIds; // Set 14 Hacks
  List<String> pairedGodIds; // Set 17: 2 random Gods out of 9
  List<Map<String, dynamic>> pendingGodOfferings; // Set 17 choice cards
  String? armoryTitle;
  List<String> armoryItemOptions; // item IDs for Armory selection
  List<String> pendingAnomalyOptions; // Set 13 Anomaly IDs
  String? pendingAnomalyTargetUnitId;
  List<String> pendingPowerUpOptions; // Set 15 Power Up IDs
  String? pendingPowerUpUnitId;
  List<Map<String, dynamic>> pendingHackOptions; // Set 14 Hack choices
  List<String> collabChampionIds; // Set 19 dynamic Collab trait
  bool prismaticTourActive; // Set 19 Prismatic Tour encounter
  bool hasCarouselOverride; // true for S1-S16, S18-S19; false for S17
  List<Map<String, dynamic>> carouselOffers; // Legacy/fallback metadata
  List<Map<String, dynamic>> treasureOffers;
  List<List<int>> spotlightHexes; // Used for S2 Elemental, S10 Spotlight, S17 God Hexes

  // Round tracking & matchmaking
  String? currentOpponentId;
  String? currentPvEName;
  String? lastRoundSummary;
  List<String> roundFeed;
  List<String> recentOpponentIds;
  Map<String, String> stageResults; // e.g. {"1-2": "W", "2-1": "L"}
  int roundCounter;

  MatchState({
    required this.setId,
    this.rankTier = RankTier.bronze,
    this.rankDivision = 5,
    this.rankLp = 0,
    int? startedAtMs,
    this.stage = 1,
    this.round = 1,
    this.phase = MatchPhase.planning,
    this.combatSpeed = 1.0,
    required this.players,
    required this.poolCounts,
    this.nextUnitSerial = 1,
    this.eliminationCounter = 0,
    this.activePortalId,
    this.activeGalaxyId,
    this.elementalHexType,
    this.augmentRerollUsed = false,
    List<String>? offeredAugmentIds,
    List<String>? offeredPortalIds,
    List<String>? offeredLegendIds,
    List<String>? activeEncounterIds,
    this.pendingEncounterId,
    List<String>? activeHackIds,
    List<String>? pairedGodIds,
    List<Map<String, dynamic>>? pendingGodOfferings,
    this.armoryTitle,
    List<String>? armoryItemOptions,
    List<String>? pendingAnomalyOptions,
    this.pendingAnomalyTargetUnitId,
    List<String>? pendingPowerUpOptions,
    this.pendingPowerUpUnitId,
    List<Map<String, dynamic>>? pendingHackOptions,
    List<String>? collabChampionIds,
    this.prismaticTourActive = false,
    this.hasCarouselOverride = true,
    List<Map<String, dynamic>>? carouselOffers,
    List<Map<String, dynamic>>? treasureOffers,
    List<List<int>>? spotlightHexes,
    this.currentOpponentId,
    this.currentPvEName,
    this.lastRoundSummary,
    List<String>? roundFeed,
    List<String>? recentOpponentIds,
    Map<String, String>? stageResults,
    this.roundCounter = 1,
  })  : startedAtMs = startedAtMs ?? DateTime.now().millisecondsSinceEpoch,
        offeredAugmentIds = offeredAugmentIds ?? [],
        offeredPortalIds = offeredPortalIds ?? [],
        offeredLegendIds = offeredLegendIds ?? [],
        activeEncounterIds = activeEncounterIds ?? [],
        activeHackIds = activeHackIds ?? [],
        pairedGodIds = pairedGodIds ?? [],
        pendingGodOfferings = pendingGodOfferings ?? [],
        armoryItemOptions = armoryItemOptions ?? [],
        pendingAnomalyOptions = pendingAnomalyOptions ?? [],
        pendingPowerUpOptions = pendingPowerUpOptions ?? [],
        pendingHackOptions = pendingHackOptions ?? [],
        collabChampionIds = collabChampionIds ?? [],
        carouselOffers = carouselOffers ?? [],
        treasureOffers = treasureOffers ?? [],
        spotlightHexes = spotlightHexes ?? [],
        roundFeed = roundFeed ?? [],
        recentOpponentIds = recentOpponentIds ?? [],
        stageResults = stageResults ?? {};

  String get rankDisplayShort => rankTier.hasDivisions
      ? '${rankTier.displayName} ${RankTier.divisionRoman(rankDivision)}'
      : rankTier.displayName;

  /// Authentic TFT stage schedule: Stage 1 has 4 rounds (1-1 Carousel, 1-2..1-4 Minions).
  /// Stage 2+ has 7 rounds (X-1..3 PvP, X-4 Carousel, X-5..6 PvP, X-7 PvE).
  int get roundsInStage => stage == 1 ? 4 : 7;

  bool get isCarouselRound =>
      (stage == 1 && round == 1) || (stage >= 2 && round == 4);

  bool get isPvERound {
    if (stage == 1 && round >= 2 && round <= 4) return true;
    if (stage >= 2 && round == 7) return true;
    return false;
  }

  bool isSpotlightHex(int row, int col) =>
      spotlightHexes.any((h) => h.length == 2 && h[0] == row && h[1] == col);

  String get stageLabel => '$stage-$round';

  PlayerState get human => players.firstWhere((p) => p.isHuman);

  PlayerState? findPlayer(String id) {
    for (final p in players) {
      if (p.id == id) return p;
    }
    return null;
  }

  List<PlayerState> get alivePlayers => players.where((p) => p.alive).toList();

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
        'rankTier': rankTier.name,
        'rankDivision': rankDivision,
        'rankLp': rankLp,
        'startedAtMs': startedAtMs,
        'stage': stage,
        'round': round,
        'phase': phase == MatchPhase.combat ? MatchPhase.planning.name : phase.name,
        'combatSpeed': combatSpeed,
        'players': players.map((p) => p.toJson()).toList(),
        'poolCounts': poolCounts,
        'nextUnitSerial': nextUnitSerial,
        'eliminationCounter': eliminationCounter,
        'activePortalId': activePortalId,
        if (activeGalaxyId != null) 'activeGalaxyId': activeGalaxyId,
        if (elementalHexType != null) 'elementalHexType': elementalHexType,
        'augmentRerollUsed': augmentRerollUsed,
        'offeredAugmentIds': offeredAugmentIds,
        'offeredPortalIds': offeredPortalIds,
        if (offeredLegendIds.isNotEmpty) 'offeredLegendIds': offeredLegendIds,
        if (activeEncounterIds.isNotEmpty)
          'activeEncounterIds': activeEncounterIds,
        if (pendingEncounterId != null)
          'pendingEncounterId': pendingEncounterId,
        if (activeHackIds.isNotEmpty) 'activeHackIds': activeHackIds,
        if (pairedGodIds.isNotEmpty) 'pairedGodIds': pairedGodIds,
        if (pendingGodOfferings.isNotEmpty)
          'pendingGodOfferings': pendingGodOfferings,
        if (armoryTitle != null) 'armoryTitle': armoryTitle,
        if (armoryItemOptions.isNotEmpty)
          'armoryItemOptions': armoryItemOptions,
        if (pendingAnomalyOptions.isNotEmpty)
          'pendingAnomalyOptions': pendingAnomalyOptions,
        if (pendingAnomalyTargetUnitId != null)
          'pendingAnomalyTargetUnitId': pendingAnomalyTargetUnitId,
        if (pendingPowerUpOptions.isNotEmpty)
          'pendingPowerUpOptions': pendingPowerUpOptions,
        if (pendingPowerUpUnitId != null)
          'pendingPowerUpUnitId': pendingPowerUpUnitId,
        if (pendingHackOptions.isNotEmpty)
          'pendingHackOptions': pendingHackOptions,
        if (collabChampionIds.isNotEmpty)
          'collabChampionIds': collabChampionIds,
        if (prismaticTourActive) 'prismaticTourActive': prismaticTourActive,
        if (!hasCarouselOverride) 'hasCarouselOverride': hasCarouselOverride,
        'carouselOffers': carouselOffers,
        'treasureOffers': treasureOffers,
        'spotlightHexes': spotlightHexes,
        'currentOpponentId': currentOpponentId,
        'currentPvEName': currentPvEName,
        'lastRoundSummary': lastRoundSummary,
        'roundFeed': roundFeed,
        'recentOpponentIds': recentOpponentIds,
        'stageResults': stageResults,
        'roundCounter': roundCounter,
      };

  factory MatchState.fromJson(Map<String, dynamic> json) {
    final hasRank = json.containsKey('rankTier');
    final parsedTier = hasRank
        ? RankTier.fromString(json['rankTier'] as String?)
        : RankTier.fromLegacyDifficulty(json['difficulty'] as String?);
    return MatchState(
        setId: json['setId'] as String,
        rankTier: parsedTier,
        rankDivision: (json['rankDivision'] as num?)?.toInt() ??
            (parsedTier.hasDivisions ? 5 : 0),
        rankLp: (json['rankLp'] as num?)?.toInt() ?? 0,
        startedAtMs: (json['startedAtMs'] as num?)?.toInt(),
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
        activeGalaxyId: json['activeGalaxyId'] as String?,
        elementalHexType: json['elementalHexType'] as String?,
        augmentRerollUsed: (json['augmentRerollUsed'] as bool?) ?? false,
        offeredAugmentIds:
            (json['offeredAugmentIds'] as List<dynamic>? ?? const [])
                .cast<String>(),
        offeredPortalIds:
            (json['offeredPortalIds'] as List<dynamic>? ?? const [])
                .cast<String>(),
        offeredLegendIds:
            (json['offeredLegendIds'] as List<dynamic>? ?? const [])
                .cast<String>(),
        activeEncounterIds:
            (json['activeEncounterIds'] as List<dynamic>? ?? const [])
                .cast<String>(),
        pendingEncounterId: json['pendingEncounterId'] as String?,
        activeHackIds: (json['activeHackIds'] as List<dynamic>? ?? const [])
            .cast<String>(),
        pairedGodIds: (json['pairedGodIds'] as List<dynamic>? ?? const [])
            .cast<String>(),
        pendingGodOfferings:
            (json['pendingGodOfferings'] as List<dynamic>? ?? const [])
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList(),
        armoryTitle: json['armoryTitle'] as String?,
        armoryItemOptions:
            (json['armoryItemOptions'] as List<dynamic>? ?? const [])
                .cast<String>(),
        pendingAnomalyOptions:
            (json['pendingAnomalyOptions'] as List<dynamic>? ?? const [])
                .cast<String>(),
        pendingAnomalyTargetUnitId: json['pendingAnomalyTargetUnitId'] as String?,
        pendingPowerUpOptions:
            (json['pendingPowerUpOptions'] as List<dynamic>? ?? const [])
                .cast<String>(),
        pendingPowerUpUnitId: json['pendingPowerUpUnitId'] as String?,
        pendingHackOptions:
            (json['pendingHackOptions'] as List<dynamic>? ?? const [])
                .map((e) => Map<String, dynamic>.from(e as Map))
                .toList(),
        collabChampionIds:
            (json['collabChampionIds'] as List<dynamic>? ?? const [])
                .cast<String>(),
        prismaticTourActive: (json['prismaticTourActive'] as bool?) ?? false,
        hasCarouselOverride: (json['hasCarouselOverride'] as bool?) ?? true,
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
        recentOpponentIds:
            (json['recentOpponentIds'] as List<dynamic>? ?? const []).cast<String>(),
        stageResults: (json['stageResults'] as Map<String, dynamic>? ?? const {})
            .map((k, v) => MapEntry(k, v.toString())),
        roundCounter: (json['roundCounter'] as num?)?.toInt() ?? 1,
      );
  }
}
