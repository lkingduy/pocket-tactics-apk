enum OrbTier { gray, blue, gold, prismatic }

class LootOrb {
  final String id;
  final OrbTier tier;
  final double x; // normalized [0..1] on board canvas
  final double y;
  final int gold;
  final List<String> itemIds;
  final List<String> championIds;
  final int duplicators;
  final int removers;
  final int reforgers;
  bool collected;
  double age;
  double popTimer;
  final String summaryLabel;

  LootOrb({
    required this.id,
    required this.tier,
    required this.x,
    required this.y,
    this.gold = 0,
    List<String>? itemIds,
    List<String>? championIds,
    this.duplicators = 0,
    this.removers = 0,
    this.reforgers = 0,
    this.collected = false,
    this.age = 0,
    this.popTimer = 0,
    this.summaryLabel = '',
  })  : itemIds = itemIds ?? [],
        championIds = championIds ?? [];
}
