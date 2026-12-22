import 'package:flutter/painting.dart';
import 'set_definition.dart';

class CombatUnit {
  final String uid;
  final String championId;
  final String name;
  final int team; // 0 = player (bottom), 1 = enemy (top)
  final int starLevel;
  final bool isChosen;
  final bool isPvE;
  final String spriteArchetype;
  final Color primaryColor;
  final Color secondaryColor;
  final Color accentColor;
  final AbilityDefinition ability;
  final List<String> itemIds;

  // Grid & smooth visual position
  int row;
  int col;
  double visualRow;
  double visualCol;

  // Combat stats
  double maxHp;
  double hp;
  double shield;
  double ad;
  double ap; // 100 base = 1.0x multiplier
  double attackSpeed;
  int range;
  double armor;
  double mr;
  double mana;
  double maxMana;
  double lifesteal;
  double critChance;
  double manaPerSec;
  double damageAmp;
  double damageReduction;

  // Passives from items
  bool hasBurn;
  bool hasGiantSlayer;
  bool hasSpellCrit;
  bool hasRevive;
  bool reviveUsed;
  double burnTimer;
  double burnTickAcc;

  // State timers
  double attackCooldown;
  double moveCooldown;
  double hitFlash;
  double castFlash;
  double attackAnim; // 0..1 swing pulse
  double hopHeight; // visual jump offset while moving
  bool onSpotlight; // Set 10 spotlight hex
  double lungeOffsetX;
  double lungeOffsetY;
  bool facingRight;
  bool jumped;
  bool alive;
  String? targetId;

  CombatUnit({
    required this.uid,
    required this.championId,
    required this.name,
    required this.team,
    required this.starLevel,
    required this.isChosen,
    this.isPvE = false,
    required this.spriteArchetype,
    required this.primaryColor,
    required this.secondaryColor,
    required this.accentColor,
    required this.ability,
    required this.itemIds,
    required this.row,
    required this.col,
    required this.maxHp,
    required this.ad,
    required this.ap,
    required this.attackSpeed,
    required this.range,
    required this.armor,
    required this.mr,
    required this.mana,
    required this.maxMana,
    this.shield = 0,
    this.lifesteal = 0,
    this.critChance = 0.25,
    this.manaPerSec = 0,
    this.damageAmp = 0,
    this.damageReduction = 0,
    this.hasBurn = false,
    this.hasGiantSlayer = false,
    this.hasSpellCrit = false,
    this.hasRevive = false,
    this.reviveUsed = false,
    this.burnTimer = 0,
    this.burnTickAcc = 0,
    this.attackCooldown = 0.2,
    this.moveCooldown = 0.0,
    this.hitFlash = 0,
    this.castFlash = 0,
    this.attackAnim = 0,
    this.hopHeight = 0,
    this.onSpotlight = false,
    this.lungeOffsetX = 0,
    this.lungeOffsetY = 0,
    this.facingRight = true,
    this.jumped = false,
    this.alive = true,
    this.targetId,
  })  : hp = maxHp,
        visualRow = row.toDouble(),
        visualCol = col.toDouble();
}

class Projectile {
  final String id;
  final int team;
  final double fromRow;
  final double fromCol;
  final double toRow;
  final double toCol;
  final Color color;
  final bool isSpell;
  double progress; // 0..1
  final double speed;

  Projectile({
    required this.id,
    required this.team,
    required this.fromRow,
    required this.fromCol,
    required this.toRow,
    required this.toCol,
    required this.color,
    this.isSpell = false,
    this.progress = 0,
    this.speed = 3.8,
  });
}

enum VfxType { ring, burst, heal, shield }

class VisualEffect {
  final VfxType type;
  final double row;
  final double col;
  final double radiusHex;
  final Color color;
  double age;
  final double duration;

  VisualEffect({
    required this.type,
    required this.row,
    required this.col,
    required this.radiusHex,
    required this.color,
    this.age = 0,
    this.duration = 0.45,
  });

  double get t => (age / duration).clamp(0.0, 1.0);
  bool get done => age >= duration;
}

class FloatingText {
  final String text;
  final double row;
  final double col;
  final Color color;
  final bool isBig;
  double age;
  final double duration;

  FloatingText({
    required this.text,
    required this.row,
    required this.col,
    required this.color,
    this.isBig = false,
    this.age = 0,
    this.duration = 0.75,
  });

  double get t => (age / duration).clamp(0.0, 1.0);
  bool get done => age >= duration;
}

class CombatResult {
  final int winnerTeam; // 0 = player, 1 = enemy, -1 = draw
  final int team0Survivors;
  final int team1Survivors;
  final int damageToLoser;
  final bool isOvertime;
  final double duration;

  const CombatResult({
    required this.winnerTeam,
    required this.team0Survivors,
    required this.team1Survivors,
    required this.damageToLoser,
    required this.isOvertime,
    required this.duration,
  });
}
