import 'unit_instance.dart';

enum BotDifficulty {
  easy,
  hard,
  veryHard,
  nightmare,
  legendary;

  String get displayName => switch (this) {
        BotDifficulty.easy => 'Dễ',
        BotDifficulty.hard => 'Khó',
        BotDifficulty.veryHard => 'Rất Khó',
        BotDifficulty.nightmare => 'Ác Mộng',
        BotDifficulty.legendary => 'Huyền Thoại',
      };

  String get shortLabel => switch (this) {
        BotDifficulty.easy => 'DỄ',
        BotDifficulty.hard => 'KHÓ',
        BotDifficulty.veryHard => 'RẤT KHÓ',
        BotDifficulty.nightmare => 'ÁC MỘNG',
        BotDifficulty.legendary => 'HUYỀN THOẠI',
      };

  String get description => switch (this) {
        BotDifficulty.easy => 'Bot đánh thông minh hơn (+vàng hỗ trợ), giữ lợi tức 10g & xếp bài hợp lý.',
        BotDifficulty.hard => 'Bot chuẩn Bạch Kim (+vàng/vòng), khóa tộc/hệ, săn 3★ & ghép đồ 4 vai trò.',
        BotDifficulty.veryHard => 'Bot Cao Thủ (+vàng/vòng): counter vị trí, tối ưu BIS, chọn lõi theo hệ & roll-down chuẩn.',
        BotDifficulty.nightmare => 'Bot Thách Đấu (+vàng lớn): AI siêu gắt, full BIS + săn 3★ + counter (+6.3% chỉ số bot, +9.45% PvE).',
        BotDifficulty.legendary => 'Bot CKTG ÁC CHIẾN (+vàng cực đại): AI tối đa, counter gắt + lõi chuẩn hệ (+12.6% máu / +11.3% công).',
      };

  static BotDifficulty fromString(String? value) => switch (value) {
        'easy' => BotDifficulty.easy,
        'veryHard' => BotDifficulty.veryHard,
        'nightmare' => BotDifficulty.nightmare,
        'legendary' => BotDifficulty.legendary,
        _ => BotDifficulty.hard,
      };
}

class ShopSlot {
  final String? championId;
  final bool isChosen;
  final String? bonusTraitId;
  final String? chosenStatType; // 'hp', 'ad', 'ap', 'mana'
  final String? headlinerEffectDesc;
  final int cost;
  final bool purchased;

  const ShopSlot({
    this.championId,
    this.isChosen = false,
    this.bonusTraitId,
    this.chosenStatType,
    this.headlinerEffectDesc,
    this.cost = 0,
    this.purchased = false,
  });

  bool get isEmpty => championId == null || purchased;

  ShopSlot copyWith({bool? purchased}) => ShopSlot(
        championId: championId,
        isChosen: isChosen,
        bonusTraitId: bonusTraitId,
        chosenStatType: chosenStatType,
        headlinerEffectDesc: headlinerEffectDesc,
        cost: cost,
        purchased: purchased ?? this.purchased,
      );

  Map<String, dynamic> toJson() => {
        'championId': championId,
        'isChosen': isChosen,
        'bonusTraitId': bonusTraitId,
        'chosenStatType': chosenStatType,
        'headlinerEffectDesc': headlinerEffectDesc,
        'cost': cost,
        'purchased': purchased,
      };

  factory ShopSlot.fromJson(Map<String, dynamic> json) => ShopSlot(
        championId: json['championId'] as String?,
        isChosen: (json['isChosen'] as bool?) ?? false,
        bonusTraitId: json['bonusTraitId'] as String?,
        chosenStatType: json['chosenStatType'] as String?,
        headlinerEffectDesc: json['headlinerEffectDesc'] as String?,
        cost: (json['cost'] as num?)?.toInt() ?? 0,
        purchased: (json['purchased'] as bool?) ?? false,
      );
}

enum BotStyle { aggro, econ, reroll, flex }

class PlayerState {
  static const int maxBenchSize = 9;
  static const int maxLevel = 10;
  static const int maxItemBagSize = 10;

  final String id;
  final String name;
  final bool isHuman;
  final String avatarColorHex;
  final BotStyle botStyle;
  final String tacticianId;

  int hp;
  int gold;
  int level;
  int xp;
  int winStreak;
  int lossStreak;
  int freeRerolls;
  int bonusMaxUnits;
  int bonusInterestCap;
  bool alive;
  int eliminationOrder; // 0 if alive; higher = survived longer

  // Round feedback & seasonal consumables
  int lastHpDelta;
  String? lastRoundResult; // 'W' or 'L'
  List<String> roundHistory; // stage history entries: 'W','L','P'
  int duplicators;
  int removers;
  int reforgers;
  int shopsSinceSpecial;
  int warlordWins; // Set 4 Warlord scaling
  int astralRolls; // Set 7 Astral shop tracker
  int heartsteelHearts;
  int heartsteelRounds;
  bool heartsteelRaisedStakes;

  // Extended seasonal player state (Sets 5, 9, 12, 13, 14, 15, 16, 17, 18, 19)
  bool divineBlessingClaimed; // Set 5 (<40 HP)
  String? selectedLegendId; // Set 9 Legend
  String? activeCharmId; // Set 12 Charm
  String? activeWispId; // Set 18 Wisp
  bool charmBoughtThisRound;
  String? offeredShopCharmId; // Set 12 Charm or Set 18 Wisp in shop slot
  int hackEggRoundsLeft; // Set 14 Hacked Egg countdown
  int hackEggTier; // 1=short, 2=med, 3=long
  int powerSnaxCount; // Set 15 Power Snax
  int powerRemoverCount; // Set 15 Power Remover
  List<String> unlockedChampionIds; // Sets 16 & 19 Unlocks
  Map<String, int> unlockProgress; // Sets 16 & 19 progress tracker
  Map<String, int> godVotes; // Set 17 God votes
  String? activeGodBoonId; // Set 17 4-7 Boon
  int prismaticQuestProgress; // Set 19 Prismatic Trait Quest
  int totalRerolls;
  int totalCasts;
  int totalKills;
  int totalGoldSpent;
  Map<String, int> traitStacks;
  Map<String, String> traitLastReward;
  Map<String, int> traitRoundCounters;

  final List<UnitInstance> units;
  final List<String> itemBag;
  final List<String> augmentIds;
  List<ShopSlot> shop;
  bool shopLocked;

  PlayerState({
    required this.id,
    required this.name,
    required this.isHuman,
    required this.avatarColorHex,
    this.botStyle = BotStyle.flex,
    this.tacticianId = 'pengu',
    this.hp = 100,
    this.gold = 2,
    this.level = 1,
    this.xp = 0,
    this.winStreak = 0,
    this.lossStreak = 0,
    this.freeRerolls = 0,
    this.bonusMaxUnits = 0,
    this.bonusInterestCap = 0,
    this.alive = true,
    this.eliminationOrder = 0,
    this.lastHpDelta = 0,
    this.lastRoundResult,
    List<String>? roundHistory,
    this.duplicators = 0,
    this.removers = 0,
    this.reforgers = 0,
    this.shopsSinceSpecial = 0,
    this.warlordWins = 0,
    this.astralRolls = 0,
    this.heartsteelHearts = 0,
    this.heartsteelRounds = 0,
    this.heartsteelRaisedStakes = false,
    this.divineBlessingClaimed = false,
    this.selectedLegendId,
    this.activeCharmId,
    this.activeWispId,
    this.charmBoughtThisRound = false,
    this.offeredShopCharmId,
    this.hackEggRoundsLeft = 0,
    this.hackEggTier = 0,
    this.powerSnaxCount = 0,
    this.powerRemoverCount = 0,
    List<String>? unlockedChampionIds,
    Map<String, int>? unlockProgress,
    Map<String, int>? godVotes,
    this.activeGodBoonId,
    this.prismaticQuestProgress = 0,
    this.totalRerolls = 0,
    this.totalCasts = 0,
    this.totalKills = 0,
    this.totalGoldSpent = 0,
    Map<String, int>? traitStacks,
    Map<String, String>? traitLastReward,
    Map<String, int>? traitRoundCounters,
    List<UnitInstance>? units,
    List<String>? itemBag,
    List<String>? augmentIds,
    List<ShopSlot>? shop,
    this.shopLocked = false,
  })  : roundHistory = roundHistory ?? [],
        unlockedChampionIds = unlockedChampionIds ?? [],
        unlockProgress = unlockProgress ?? {},
        godVotes = godVotes ?? {},
        traitStacks = traitStacks ?? {},
        traitLastReward = traitLastReward ?? {},
        traitRoundCounters = traitRoundCounters ?? {},
        units = units ?? [],
        itemBag = itemBag ?? [],
        augmentIds = augmentIds ?? [],
        shop = shop ?? List.generate(5, (_) => const ShopSlot());

  /// Counts Tactician's Crowns owned (in item bag or equipped on any unit).
  int get tacticianCrowns {
    int count = itemBag
        .where((id) =>
            id == 'tacticians_crown' ||
            id == 'tacticians_cape' ||
            id == 'tacticians_shield')
        .length;
    for (final u in units) {
      count += u.itemIds
          .where((id) =>
              id == 'tacticians_crown' ||
              id == 'tacticians_cape' ||
              id == 'tacticians_shield')
          .length;
    }
    return count;
  }

  int get duplicatorCount =>
      duplicators + itemBag.where((id) => id == 'duplicator').length;
  int get removerCount =>
      removers + itemBag.where((id) => id == 'remover').length;
  int get reforgerCount =>
      reforgers + itemBag.where((id) => id == 'reforger').length;

  int get maxTeamSlots => level + bonusMaxUnits + tacticianCrowns;

  List<UnitInstance> get boardUnits => units.where((u) => u.isOnBoard).toList();
  List<UnitInstance> get benchUnits => units.where((u) => u.isOnBench).toList();

  bool get hasChosenUnit => units.any((u) => u.isChosen);

  int? firstEmptyBenchSlot() {
    final used = benchUnits.map((u) => u.benchIndex!).toSet();
    for (int i = 0; i < maxBenchSize; i++) {
      if (!used.contains(i)) return i;
    }
    return null;
  }

  UnitInstance? unitAtBoard(int row, int col) {
    for (final u in units) {
      if (u.boardRow == row && u.boardCol == col) return u;
    }
    return null;
  }

  UnitInstance? unitAtBench(int index) {
    for (final u in units) {
      if (u.benchIndex == index) return u;
    }
    return null;
  }

  UnitInstance? findUnitById(String id) {
    for (final u in units) {
      if (u.id == id) return u;
    }
    return null;
  }

  int get interestCap => 5 + bonusInterestCap;
  int get currentInterest => (gold ~/ 10).clamp(0, interestCap);

  int get streakBonus {
    final s = winStreak > lossStreak ? winStreak : lossStreak;
    if (s >= 6) return 3;
    if (s >= 5) return 2;
    if (s >= 2) return 1;
    return 0;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isHuman': isHuman,
        'avatarColorHex': avatarColorHex,
        'botStyle': botStyle.name,
        'tacticianId': tacticianId,
        'hp': hp,
        'gold': gold,
        'level': level,
        'xp': xp,
        'winStreak': winStreak,
        'lossStreak': lossStreak,
        'freeRerolls': freeRerolls,
        'bonusMaxUnits': bonusMaxUnits,
        'bonusInterestCap': bonusInterestCap,
        'alive': alive,
        'eliminationOrder': eliminationOrder,
        'lastHpDelta': lastHpDelta,
        'lastRoundResult': lastRoundResult,
        'roundHistory': roundHistory,
        'duplicators': duplicators,
        'removers': removers,
        'reforgers': reforgers,
        'shopsSinceSpecial': shopsSinceSpecial,
        'warlordWins': warlordWins,
        'astralRolls': astralRolls,
        'heartsteelHearts': heartsteelHearts,
        'heartsteelRounds': heartsteelRounds,
        'heartsteelRaisedStakes': heartsteelRaisedStakes,
        if (divineBlessingClaimed) 'divineBlessingClaimed': divineBlessingClaimed,
        if (selectedLegendId != null) 'selectedLegendId': selectedLegendId,
        if (activeCharmId != null) 'activeCharmId': activeCharmId,
        if (activeWispId != null) 'activeWispId': activeWispId,
        if (charmBoughtThisRound) 'charmBoughtThisRound': charmBoughtThisRound,
        if (offeredShopCharmId != null) 'offeredShopCharmId': offeredShopCharmId,
        if (hackEggRoundsLeft > 0) 'hackEggRoundsLeft': hackEggRoundsLeft,
        if (hackEggTier > 0) 'hackEggTier': hackEggTier,
        if (powerSnaxCount > 0) 'powerSnaxCount': powerSnaxCount,
        if (powerRemoverCount > 0) 'powerRemoverCount': powerRemoverCount,
        if (unlockedChampionIds.isNotEmpty)
          'unlockedChampionIds': unlockedChampionIds,
        if (unlockProgress.isNotEmpty) 'unlockProgress': unlockProgress,
        if (godVotes.isNotEmpty) 'godVotes': godVotes,
        if (activeGodBoonId != null) 'activeGodBoonId': activeGodBoonId,
        if (prismaticQuestProgress > 0)
          'prismaticQuestProgress': prismaticQuestProgress,
        if (totalRerolls > 0) 'totalRerolls': totalRerolls,
        if (totalCasts > 0) 'totalCasts': totalCasts,
        if (totalKills > 0) 'totalKills': totalKills,
        if (totalGoldSpent > 0) 'totalGoldSpent': totalGoldSpent,
        if (traitStacks.isNotEmpty) 'traitStacks': traitStacks,
        if (traitLastReward.isNotEmpty) 'traitLastReward': traitLastReward,
        if (traitRoundCounters.isNotEmpty)
          'traitRoundCounters': traitRoundCounters,
        'units': units.map((u) => u.toJson()).toList(),
        'itemBag': itemBag,
        'augmentIds': augmentIds,
        'shop': shop.map((s) => s.toJson()).toList(),
        'shopLocked': shopLocked,
      };

  factory PlayerState.fromJson(Map<String, dynamic> json) {
    final legacyDupes = (json['duplicators'] as num?)?.toInt() ?? 0;
    final legacyRemovers = (json['removers'] as num?)?.toInt() ?? 0;
    final legacyReforgers = (json['reforgers'] as num?)?.toInt() ?? 0;
    final bag = List<String>.from(
        (json['itemBag'] as List<dynamic>? ?? const []).cast<String>());
    for (int i = 0; i < legacyDupes; i++) {
      bag.add('duplicator');
    }
    for (int i = 0; i < legacyRemovers; i++) {
      bag.add('remover');
    }
    for (int i = 0; i < legacyReforgers; i++) {
      bag.add('reforger');
    }
    return PlayerState(
        id: json['id'] as String,
        name: json['name'] as String,
        isHuman: (json['isHuman'] as bool?) ?? false,
        avatarColorHex: (json['avatarColorHex'] as String?) ?? '#60A5FA',
        botStyle: BotStyle.values.firstWhere(
          (e) => e.name == json['botStyle'],
          orElse: () => BotStyle.flex,
        ),
        tacticianId: (json['tacticianId'] as String?) ?? 'pengu',
        hp: (json['hp'] as num?)?.toInt() ?? 100,
        gold: (json['gold'] as num?)?.toInt() ?? 0,
        level: (json['level'] as num?)?.toInt() ?? 1,
        xp: (json['xp'] as num?)?.toInt() ?? 0,
        winStreak: (json['winStreak'] as num?)?.toInt() ?? 0,
        lossStreak: (json['lossStreak'] as num?)?.toInt() ?? 0,
        freeRerolls: (json['freeRerolls'] as num?)?.toInt() ?? 0,
        bonusMaxUnits: (json['bonusMaxUnits'] as num?)?.toInt() ?? 0,
        bonusInterestCap: (json['bonusInterestCap'] as num?)?.toInt() ?? 0,
        alive: (json['alive'] as bool?) ?? true,
        eliminationOrder: (json['eliminationOrder'] as num?)?.toInt() ?? 0,
        lastHpDelta: (json['lastHpDelta'] as num?)?.toInt() ?? 0,
        lastRoundResult: json['lastRoundResult'] as String?,
        roundHistory: (json['roundHistory'] as List<dynamic>? ?? const []).cast<String>(),
        duplicators: 0,
        removers: 0,
        reforgers: 0,
        shopsSinceSpecial: (json['shopsSinceSpecial'] as num?)?.toInt() ?? 0,
        warlordWins: (json['warlordWins'] as num?)?.toInt() ?? 0,
        astralRolls: (json['astralRolls'] as num?)?.toInt() ?? 0,
        heartsteelHearts: (json['heartsteelHearts'] as num?)?.toInt() ?? 0,
        heartsteelRounds: (json['heartsteelRounds'] as num?)?.toInt() ?? 0,
        heartsteelRaisedStakes:
            (json['heartsteelRaisedStakes'] as bool?) ?? false,
        divineBlessingClaimed:
            (json['divineBlessingClaimed'] as bool?) ?? false,
        selectedLegendId: json['selectedLegendId'] as String?,
        activeCharmId: json['activeCharmId'] as String?,
        activeWispId: json['activeWispId'] as String?,
        charmBoughtThisRound:
            (json['charmBoughtThisRound'] as bool?) ?? false,
        offeredShopCharmId: json['offeredShopCharmId'] as String?,
        hackEggRoundsLeft: (json['hackEggRoundsLeft'] as num?)?.toInt() ?? 0,
        hackEggTier: (json['hackEggTier'] as num?)?.toInt() ?? 0,
        powerSnaxCount: (json['powerSnaxCount'] as num?)?.toInt() ?? 0,
        powerRemoverCount: (json['powerRemoverCount'] as num?)?.toInt() ?? 0,
        unlockedChampionIds:
            (json['unlockedChampionIds'] as List<dynamic>? ?? const [])
                .cast<String>(),
        unlockProgress: (json['unlockProgress'] as Map<String, dynamic>? ?? const {})
            .map((k, v) => MapEntry(k, (v as num).toInt())),
        godVotes: (json['godVotes'] as Map<String, dynamic>? ?? const {})
            .map((k, v) => MapEntry(k, (v as num).toInt())),
        activeGodBoonId: json['activeGodBoonId'] as String?,
        prismaticQuestProgress:
            (json['prismaticQuestProgress'] as num?)?.toInt() ?? 0,
        totalRerolls: (json['totalRerolls'] as num?)?.toInt() ?? 0,
        totalCasts: (json['totalCasts'] as num?)?.toInt() ?? 0,
        totalKills: (json['totalKills'] as num?)?.toInt() ?? 0,
        totalGoldSpent: (json['totalGoldSpent'] as num?)?.toInt() ?? 0,
        traitStacks: (json['traitStacks'] as Map<String, dynamic>? ?? const {})
            .map((k, v) => MapEntry(k, (v as num).toInt())),
        traitLastReward: (json['traitLastReward'] as Map<String, dynamic>? ?? const {})
            .map((k, v) => MapEntry(k, v.toString())),
        traitRoundCounters:
            (json['traitRoundCounters'] as Map<String, dynamic>? ?? const {})
                .map((k, v) => MapEntry(k, (v as num).toInt())),
        units: (json['units'] as List<dynamic>? ?? const [])
            .map((e) => UnitInstance.fromJson(e as Map<String, dynamic>))
            .toList(),
        itemBag: bag,
        augmentIds:
            (json['augmentIds'] as List<dynamic>? ?? const []).cast<String>(),
        shop: (json['shop'] as List<dynamic>? ?? const [])
            .map((e) => ShopSlot.fromJson(e as Map<String, dynamic>))
            .toList(),
        shopLocked: (json['shopLocked'] as bool?) ?? false,
      );
  }
}
