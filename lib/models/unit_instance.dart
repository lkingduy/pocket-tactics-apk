class UnitInstance {
  final String id;
  final String championId;
  int starLevel; // 1, 2, 3
  final List<String> itemIds; // max 3
  bool isChosen; // also used for Headliner
  String? bonusTraitId;
  String? chosenStatType; // 'hp', 'ad', 'ap', 'mana'
  String? headlinerEffectDesc;
  int? boardRow; // 4..7 on own board
  int? boardCol; // 0..6
  int? benchIndex; // 0..8

  UnitInstance({
    required this.id,
    required this.championId,
    this.starLevel = 1,
    List<String>? itemIds,
    this.isChosen = false,
    this.bonusTraitId,
    this.chosenStatType,
    this.headlinerEffectDesc,
    this.boardRow,
    this.boardCol,
    this.benchIndex,
  }) : itemIds = itemIds ?? [];

  bool get isOnBoard => boardRow != null && boardCol != null;
  bool get isOnBench => benchIndex != null;

  UnitInstance clone() => UnitInstance(
        id: id,
        championId: championId,
        starLevel: starLevel,
        itemIds: List<String>.from(itemIds),
        isChosen: isChosen,
        bonusTraitId: bonusTraitId,
        chosenStatType: chosenStatType,
        headlinerEffectDesc: headlinerEffectDesc,
        boardRow: boardRow,
        boardCol: boardCol,
        benchIndex: benchIndex,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'championId': championId,
        'starLevel': starLevel,
        'itemIds': itemIds,
        'isChosen': isChosen,
        'bonusTraitId': bonusTraitId,
        'chosenStatType': chosenStatType,
        'headlinerEffectDesc': headlinerEffectDesc,
        'boardRow': boardRow,
        'boardCol': boardCol,
        'benchIndex': benchIndex,
      };

  factory UnitInstance.fromJson(Map<String, dynamic> json) => UnitInstance(
        id: json['id'] as String,
        championId: json['championId'] as String,
        starLevel: (json['starLevel'] as num?)?.toInt() ?? 1,
        itemIds: (json['itemIds'] as List<dynamic>? ?? const []).cast<String>(),
        isChosen: (json['isChosen'] as bool?) ?? false,
        bonusTraitId: json['bonusTraitId'] as String?,
        chosenStatType: json['chosenStatType'] as String?,
        headlinerEffectDesc: json['headlinerEffectDesc'] as String?,
        boardRow: (json['boardRow'] as num?)?.toInt(),
        boardCol: (json['boardCol'] as num?)?.toInt(),
        benchIndex: (json['benchIndex'] as num?)?.toInt(),
      );
}
