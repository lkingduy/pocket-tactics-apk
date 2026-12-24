import 'dart:math' as math;

class CarouselSlot {
  final int index;
  final String championId;
  final String itemId;
  final double baseAngle;
  String? takenByPlayerId;

  CarouselSlot({
    required this.index,
    required this.championId,
    required this.itemId,
    required this.baseAngle,
    this.takenByPlayerId,
  });

  bool get isTaken => takenByPlayerId != null;

  (double, double) positionAt(double rotationAngle, {double radius = 0.24}) {
    final a = baseAngle + rotationAngle;
    return (0.5 + math.cos(a) * radius, 0.5 + math.sin(a) * radius * 0.92);
  }
}

class CarouselActor {
  final String playerId;
  final String name;
  final String tacticianId;
  final int hp;
  final int hpRank; // 0 = lowest HP (released first)
  final bool isHuman;
  final double homeAngle;
  final double releaseAt;
  final double botReactionDelay;

  double x;
  double y;
  double targetX;
  double targetY;
  bool released;
  bool facingRight;
  int? pickedSlotIndex;
  String? pickedChampionId;
  String? pickedItemId;
  double walkCycle;

  CarouselActor({
    required this.playerId,
    required this.name,
    required this.tacticianId,
    required this.hp,
    required this.hpRank,
    required this.isHuman,
    required this.homeAngle,
    required this.releaseAt,
    this.botReactionDelay = 0.0,
    required this.x,
    required this.y,
    this.released = false,
    this.facingRight = true,
    this.pickedSlotIndex,
    this.pickedChampionId,
    this.pickedItemId,
    this.walkCycle = 0,
  })  : targetX = x,
        targetY = y;

  bool get hasPicked => pickedSlotIndex != null;
}

class CarouselState {
  static const double maxDuration = 38.0;

  final int stage;
  final int round;
  double elapsed;
  double rotationAngle;
  final List<CarouselSlot> slots;
  final List<CarouselActor> actors;
  bool finished;
  double postHumanTimer;
  int? humanTrackedSlotIndex;

  CarouselState({
    required this.stage,
    required this.round,
    this.elapsed = 0,
    this.rotationAngle = 0,
    required this.slots,
    required this.actors,
    this.finished = false,
    this.postHumanTimer = 0,
    this.humanTrackedSlotIndex,
  });

  CarouselActor? get humanActor {
    for (final a in actors) {
      if (a.isHuman) return a;
    }
    return null;
  }
}
