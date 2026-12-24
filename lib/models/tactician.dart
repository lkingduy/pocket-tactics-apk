import 'package:flutter/painting.dart';

class TacticianDefinition {
  final String id;
  final String name;
  final String title;
  final String primaryHex;
  final String accentHex;
  final String assetPath;

  const TacticianDefinition({
    required this.id,
    required this.name,
    required this.title,
    required this.primaryHex,
    required this.accentHex,
    required this.assetPath,
  });

  Color get primaryColor => _hex(primaryHex);
  Color get accentColor => _hex(accentHex);

  static Color _hex(String hex) {
    final cleaned = hex.replaceAll('#', '').trim();
    final v = int.tryParse('FF$cleaned', radix: 16);
    return Color(v ?? 0xFFFACC15);
  }
}

enum TacticianAnimState { idle, walk, attack, hurt, celebrate, eliminated }

class TacticianEntity {
  final String playerId;
  final String tacticianId;
  final String name;
  double x; // normalized [0..1] on board canvas
  double y; // normalized [0..1] on board canvas
  double targetX;
  double targetY;
  bool facingRight;
  TacticianAnimState animState;
  double hitFlash;
  double attackAnim;
  double recoilX;
  double recoilY;
  double walkCycle;
  double stateTimer;
  double vx;
  double vy;
  int displayHp;
  int maxHp;

  TacticianEntity({
    required this.playerId,
    required this.tacticianId,
    required this.name,
    required this.x,
    required this.y,
    this.facingRight = true,
    this.animState = TacticianAnimState.idle,
    this.hitFlash = 0,
    this.attackAnim = 0,
    this.recoilX = 0,
    this.recoilY = 0,
    this.walkCycle = 0,
    this.stateTimer = 0,
    this.vx = 0,
    this.vy = 0,
    this.displayHp = 100,
    this.maxHp = 100,
  })  : targetX = x,
        targetY = y;

  void moveTo(double nx, double ny) {
    targetX = nx.clamp(0.06, 0.94);
    targetY = ny.clamp(0.08, 0.94);
    if ((targetX - x).abs() > 0.005) {
      facingRight = targetX >= x;
    }
    if (animState != TacticianAnimState.eliminated) {
      animState = TacticianAnimState.walk;
    }
  }
}

class TacticianTapRipple {
  final double x;
  final double y;
  final Color color;
  double age = 0;
  final double duration;

  TacticianTapRipple({
    required this.x,
    required this.y,
    this.color = const Color(0xFF4ADE80),
    this.duration = 0.45,
  });

  double get t => (age / duration).clamp(0.0, 1.0);
  bool get done => age >= duration;
}

class TacticianDamageBolt {
  final String id;
  final double fromX;
  final double fromY;
  final double toX;
  final double toY;
  final double ctrlX;
  final double ctrlY;
  final double delay;
  double progress; // negative while waiting for delay, 0..1 flying
  final int damage;
  final String targetPlayerId;
  final Color color;
  final bool isTacticianBolt;
  bool impacted;

  TacticianDamageBolt({
    required this.id,
    required this.fromX,
    required this.fromY,
    required this.toX,
    required this.toY,
    required this.ctrlX,
    required this.ctrlY,
    required this.delay,
    required this.damage,
    required this.targetPlayerId,
    required this.color,
    this.isTacticianBolt = false,
    this.impacted = false,
  }) : progress = -delay;

  bool get done => impacted && progress >= 1.0;

  /// Quadratic bezier point for t in [0..1].
  Offset pointAt(double t, Size size) {
    final ct = t.clamp(0.0, 1.0);
    final inv = 1.0 - ct;
    final x = inv * inv * fromX + 2 * inv * ct * ctrlX + ct * ct * toX;
    final y = inv * inv * fromY + 2 * inv * ct * ctrlY + ct * ct * toY;
    return Offset(x * size.width, y * size.height);
  }
}

class TacticianDamagePopup {
  final double x;
  final double y;
  final int damage;
  final Color color;
  double age = 0;
  final double duration;

  TacticianDamagePopup({
    required this.x,
    required this.y,
    required this.damage,
    required this.color,
    this.duration = 1.05,
  });

  bool get done => age >= duration;
}
