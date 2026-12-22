import 'unit_instance.dart';

enum BotDifficulty {
  easy,
  hard,
  veryHard;

  String get displayName => switch (this) {
        BotDifficulty.easy => 'Dễ',
        BotDifficulty.hard => 'Khó',
        BotDifficulty.veryHard => 'Rất Khó',
      };

  String get shortLabel => switch (this) {
        BotDifficulty.easy => 'DỄ',
        BotDifficulty.hard => 'KHÓ',
        BotDifficulty.veryHard => 'RẤT KHÓ',
      };

  String get description => switch (this) {
        BotDifficulty.easy => 'Bot đánh thư giãn, ít xoay bài, phù hợp tập đội hình & lên 3★.',
        BotDifficulty.hard => 'Bot giữ lợi tức chuẩn TFT, lên cấp đúng nhịp & ghép tộc/hệ tốt.',
        BotDifficulty.veryHard => 'Bot meta Thách Đấu: Fast-8/9, ghép đồ chuẩn BIS & xếp bài khắc chế.',
      };

  static BotDifficulty fromString(String? value) => switch (value) {
        'easy' => BotDifficulty.easy,
        'veryHard' => BotDifficulty.veryHard,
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
  static const int maxLevel = 9;

  final String id;
  final String name;
  final bool isHuman;
  final String avatarColorHex;
  final BotStyle botStyle;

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
  int lastHpDelta; // negative when took damage last round (e.g. -11)
  String? lastRoundResult; // 'W' or 'L'
  int duplicators; // Set 4 Lucky Lantern / Set 7 Treasure Dragon
  int removers; // Set 4 Lucky Lantern / Set 7 Treasure Dragon
  int shopsSinceSpecial; // Guarantees Chosen (Set 4) / Headliner (Set 10)
  int heartsteelHearts; // Set 10 Heartsteel stack
  int heartsteelRounds; // Set 10 counter toward 4-round cashout
  bool heartsteelRaisedStakes;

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
    this.duplicators = 0,
    this.removers = 0,
    this.shopsSinceSpecial = 0,
    this.heartsteelHearts = 0,
    this.heartsteelRounds = 0,
    this.heartsteelRaisedStakes = false,
    List<UnitInstance>? units,
    List<String>? itemBag,
    List<String>? augmentIds,
    List<ShopSlot>? shop,
    this.shopLocked = false,
  })  : units = units ?? [],
        itemBag = itemBag ?? [],
        augmentIds = augmentIds ?? [],
        shop = shop ?? List.generate(5, (_) => const ShopSlot());

  int get maxTeamSlots => level + bonusMaxUnits;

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
    if (s >= 5) return 3;
    if (s >= 4) return 2;
    if (s >= 2) return 1;
    return 0;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isHuman': isHuman,
        'avatarColorHex': avatarColorHex,
        'botStyle': botStyle.name,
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
        'duplicators': duplicators,
        'removers': removers,
        'shopsSinceSpecial': shopsSinceSpecial,
        'heartsteelHearts': heartsteelHearts,
        'heartsteelRounds': heartsteelRounds,
        'heartsteelRaisedStakes': heartsteelRaisedStakes,
        'units': units.map((u) => u.toJson()).toList(),
        'itemBag': itemBag,
        'augmentIds': augmentIds,
        'shop': shop.map((s) => s.toJson()).toList(),
        'shopLocked': shopLocked,
      };

  factory PlayerState.fromJson(Map<String, dynamic> json) => PlayerState(
        id: json['id'] as String,
        name: json['name'] as String,
        isHuman: (json['isHuman'] as bool?) ?? false,
        avatarColorHex: (json['avatarColorHex'] as String?) ?? '#60A5FA',
        botStyle: BotStyle.values.firstWhere(
          (e) => e.name == json['botStyle'],
          orElse: () => BotStyle.flex,
        ),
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
        duplicators: (json['duplicators'] as num?)?.toInt() ?? 0,
        removers: (json['removers'] as num?)?.toInt() ?? 0,
        shopsSinceSpecial: (json['shopsSinceSpecial'] as num?)?.toInt() ?? 0,
        heartsteelHearts: (json['heartsteelHearts'] as num?)?.toInt() ?? 0,
        heartsteelRounds: (json['heartsteelRounds'] as num?)?.toInt() ?? 0,
        heartsteelRaisedStakes:
            (json['heartsteelRaisedStakes'] as bool?) ?? false,
        units: (json['units'] as List<dynamic>? ?? const [])
            .map((e) => UnitInstance.fromJson(e as Map<String, dynamic>))
            .toList(),
        itemBag: (json['itemBag'] as List<dynamic>? ?? const []).cast<String>(),
        augmentIds:
            (json['augmentIds'] as List<dynamic>? ?? const []).cast<String>(),
        shop: (json['shop'] as List<dynamic>? ?? const [])
            .map((e) => ShopSlot.fromJson(e as Map<String, dynamic>))
            .toList(),
        shopLocked: (json['shopLocked'] as bool?) ?? false,
      );
}
