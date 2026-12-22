import 'dart:math';
import 'package:flutter/painting.dart';
import '../data/augments_data.dart';
import '../data/items_data.dart';
import '../models/augment.dart';
import '../models/combat_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import 'hex_grid.dart';
import 'synergy_calculator.dart';

class CombatEngine {
  static const double overtimeThreshold = 28.0;
  static const double maxCombatDuration = 46.0;

  final SetDefinition set;
  final List<List<int>> spotlightHexes;
  final List<CombatUnit> units = [];
  final List<Projectile> projectiles = [];
  final List<VisualEffect> effects = [];
  final List<FloatingText> floatingTexts = [];
  final Random _rng;

  double elapsed = 0;
  bool isOvertime = false;
  bool finished = false;
  CombatResult? result;
  int _projSerial = 1;

  CombatEngine({
    required this.set,
    required PlayerState player,
    PlayerState? enemyPlayer,
    int? pveStage,
    int? pveRound,
    this.spotlightHexes = const [],
    int seed = 0,
  }) : _rng = seed == 0 ? Random() : Random(seed) {
    _spawnTeam(player, team: 0, mirror: false);
    if (enemyPlayer != null) {
      _spawnTeam(enemyPlayer, team: 1, mirror: true);
    } else {
      _spawnPvEWave(pveStage ?? 1, pveRound ?? 1);
    }
    _applyOpeningJumps();
  }

  bool _isSpotlight(int row, int col) =>
      spotlightHexes.any((h) => h.length == 2 && h[0] == row && h[1] == col);

  StatBonus _augmentBonus(PlayerState p) {
    var b = const StatBonus();
    for (final aid in p.augmentIds) {
      final a = AugmentsData.byId(aid);
      if (a != null && a.effectType == AugmentEffectType.combatStats) {
        b = b + a.combatBonus;
      }
    }
    return b;
  }

  void _spawnTeam(PlayerState p, {required int team, required bool mirror}) {
    final board = p.boardUnits;
    final syn = SynergyCalculator.calculate(board, set);
    final augBonus = _augmentBonus(p);

    for (final u in board) {
      final champ = set.getChampion(u.championId);
      if (champ == null) continue;
      final coord = mirror
          ? HexGrid.mirrorForEnemy(u.boardRow!, u.boardCol!)
          : HexCoord(u.boardRow!, u.boardCol!);

      var itemBonus = const StatBonus();
      bool hasBurn = false;
      bool hasGiantSlayer = false;
      bool hasSpellCrit = false;
      bool hasRevive = false;
      for (final itemId in u.itemIds) {
        final item = ItemsData.byId(itemId);
        if (item == null) continue;
        itemBonus = itemBonus + item.stats;
        switch (item.passiveKey) {
          case 'burn':
            hasBurn = true;
          case 'giantSlayer':
            hasGiantSlayer = true;
          case 'spellCrit':
            hasSpellCrit = true;
          case 'revive':
            hasRevive = true;
        }
      }

      final starMult = switch (u.starLevel) {
        2 => 1.72,
        3 => 2.95,
        _ => 1.0,
      };

      // Set 4 Chosen & Set 10 Headliner distinct bonuses!
      double bonusHp = 0;
      double bonusAd = 0;
      double bonusAp = 0;
      double bonusAspd = 0;
      double bonusCrit = 0;
      double bonusManaPerSec = 0;
      double manaMult = 1.0;

      if (u.isChosen) {
        bonusHp += 180;
        if (set.mechanic == SetMechanic.chosen) {
          switch (u.chosenStatType) {
            case 'hp':
              bonusHp += 400;
            case 'ad':
              bonusAd += 30;
            case 'ap':
              bonusAp += 35;
            case 'mana':
              manaMult = 0.75;
            default:
              bonusHp += 200;
          }
        } else if (set.mechanic == SetMechanic.headliner) {
          if (champ.range <= 1 && champ.hp >= 760) {
            bonusHp += 250;
            bonusAspd += 0.20;
          } else if (champ.ability.isMagic) {
            bonusAp += 35;
            bonusManaPerSec += 3;
          } else {
            bonusAd += 30;
            bonusCrit += 0.20;
          }
        }
      }

      // Set 10 Spotlight Hexes (+18% HP & DMG Amp, doubled to +36% for K/DA or Headliner!)
      final onSpotlight =
          set.mechanic == SetMechanic.headliner && _isSpotlight(u.boardRow!, u.boardCol!);
      double spotlightAmp = 0;
      double spotlightHpMult = 1.0;
      if (onSpotlight) {
        final isKda = champ.traits.contains('kda');
        final mult = (isKda || u.isChosen) ? 2.0 : 1.0;
        spotlightAmp = 0.18 * mult;
        spotlightHpMult = 1.0 + 0.18 * mult;
      }

      final totalBonus = syn.teamBonus + augBonus + itemBonus;
      final maxHp =
          ((champ.hp * starMult) + totalBonus.hp + bonusHp) * spotlightHpMult;
      final ad = (champ.ad * starMult) + totalBonus.ad + bonusAd;
      final ap = 100.0 + totalBonus.ap + bonusAp;
      final aspd = (champ.attackSpeed * (1.0 + totalBonus.attackSpeed + bonusAspd))
          .clamp(0.4, 3.8);

      units.add(CombatUnit(
        uid: '${team}_${u.id}',
        championId: champ.id,
        name: champ.name,
        team: team,
        starLevel: u.starLevel,
        isChosen: u.isChosen,
        onSpotlight: onSpotlight,
        spriteArchetype: champ.spriteArchetype,
        primaryColor: champ.primary,
        secondaryColor: champ.secondary,
        accentColor: champ.accent,
        ability: champ.ability,
        itemIds: List<String>.from(u.itemIds),
        row: coord.row,
        col: coord.col,
        maxHp: maxHp,
        ad: ad,
        ap: ap,
        attackSpeed: aspd,
        range: champ.range,
        armor: champ.armor + totalBonus.armor,
        mr: champ.mr + totalBonus.mr,
        mana: champ.startMana.toDouble(),
        maxMana: (champ.maxMana * manaMult).clamp(25, 200),
        shield: totalBonus.shield,
        lifesteal: totalBonus.lifesteal.clamp(0.0, 0.75),
        critChance: (0.25 + totalBonus.critChance + bonusCrit).clamp(0.0, 1.0),
        manaPerSec: totalBonus.manaPerSec + bonusManaPerSec,
        damageAmp: totalBonus.damageAmp + spotlightAmp,
        damageReduction: totalBonus.damageReduction,
        hasBurn: hasBurn,
        hasGiantSlayer: hasGiantSlayer,
        hasSpellCrit: hasSpellCrit,
        hasRevive: hasRevive,
        facingRight: team == 0,
      ));
    }
  }

  void _spawnPvEWave(int stage, int round) {
    final configs = <(String, String, int, int, int, int, double, int)>[];
    if (stage == 1 && round == 1) {
      configs.addAll([
        ('Quái Đá', 'monster', 2, 2, 340, 26, 0.65, 1),
        ('Quái Đá', 'monster', 2, 4, 340, 26, 0.65, 1),
      ]);
    } else if (stage == 1 && round == 2) {
      configs.addAll([
        ('Quái Lửa', 'monster', 2, 1, 430, 32, 0.70, 1),
        ('Quái Lửa', 'monster', 2, 3, 470, 35, 0.70, 1),
        ('Quái Lửa', 'monster', 2, 5, 430, 32, 0.70, 1),
      ]);
    } else if (stage == 1 && round == 3) {
      configs.addAll([
        ('Sói Bóng Đêm', 'monster', 2, 1, 520, 42, 0.78, 1),
        ('Sói Thủ Lĩnh', 'brawler', 2, 3, 720, 50, 0.75, 1),
        ('Sói Bóng Đêm', 'monster', 2, 5, 520, 42, 0.78, 1),
        ('Cung Quái', 'archer', 0, 3, 450, 40, 0.80, 4),
      ]);
    } else if (stage == 2) {
      configs.addAll([
        ('Người Đá', 'tank', 2, 2, 1100, 62, 0.65, 1),
        ('Người Đá', 'tank', 2, 4, 1100, 62, 0.65, 1),
        ('Đá Nhỏ', 'monster', 1, 1, 680, 48, 0.75, 1),
        ('Đá Nhỏ', 'monster', 1, 5, 680, 48, 0.75, 1),
      ]);
    } else if (stage == 3) {
      configs.addAll([
        ('Sói Hắc Ám', 'assassin', 1, 1, 950, 82, 0.90, 1),
        ('Sói Hắc Ám', 'assassin', 1, 5, 950, 82, 0.90, 1),
        ('Sói Chúa', 'monster', 2, 3, 1850, 95, 0.85, 1),
        ('Sói Độc', 'monster', 2, 1, 980, 72, 0.82, 1),
        ('Sói Độc', 'monster', 2, 5, 980, 72, 0.82, 1),
      ]);
    } else if (stage == 4) {
      configs.addAll([
        ('Chim Mỏ Sắt', 'archer', 0, 1, 1150, 88, 0.95, 3),
        ('Chim Mỏ Sắt', 'archer', 0, 5, 1150, 88, 0.95, 3),
        ('Phượng Hoàng', 'dragon', 2, 3, 2800, 115, 0.88, 2),
        ('Cận Vệ Chim', 'monster', 2, 2, 1250, 80, 0.80, 1),
        ('Cận Vệ Chim', 'monster', 2, 4, 1250, 80, 0.80, 1),
      ]);
    } else {
      configs.addAll([
        ('Rồng Ngàn Tuổi', 'dragon', 2, 3, 5200 + stage * 600, 155, 0.92, 3),
        ('Rồng Con', 'monster', 2, 1, 1600, 95, 0.85, 1),
        ('Rồng Con', 'monster', 2, 5, 1600, 95, 0.85, 1),
      ]);
    }

    int idx = 0;
    for (final (name, arch, r, c, hp, ad, aspd, rng) in configs) {
      idx++;
      units.add(CombatUnit(
        uid: 'pve_$idx',
        championId: 'pve_$idx',
        name: name,
        team: 1,
        starLevel: stage >= 4 ? 2 : 1,
        isChosen: false,
        isPvE: true,
        spriteArchetype: arch,
        primaryColor: stage >= 5
            ? const Color(0xFF9333EA)
            : stage >= 3
                ? const Color(0xFFDC2626)
                : const Color(0xFF78716C),
        secondaryColor: const Color(0xFF1F2937),
        accentColor: const Color(0xFFFBBF24),
        ability: AbilityDefinition(
          name: 'Cú Đánh Quái',
          type: AbilityType.singleNuke,
          description: '',
          power: 100.0 + stage * 55.0,
        ),
        itemIds: const [],
        row: r,
        col: c,
        maxHp: hp.toDouble(),
        ad: ad.toDouble(),
        ap: 100,
        attackSpeed: aspd,
        range: rng,
        armor: 20 + stage * 6.0,
        mr: 20 + stage * 6.0,
        mana: 0,
        maxMana: 100,
        facingRight: false,
      ));
    }
  }

  void _applyOpeningJumps() {
    for (final u in units) {
      if (u.ability.type == AbilityType.assassinStrike && !u.jumped) {
        final targetRow = u.team == 0 ? 0 : HexGrid.rows - 1;
        final occ = _occupiedSet(exclude: u);
        if (!occ.contains(HexCoord(targetRow, u.col))) {
          u.row = targetRow;
          u.visualRow = targetRow.toDouble();
        } else {
          final alt = HexGrid.nextStepToward(u.row, u.col, targetRow, u.col, occ);
          if (alt != null) {
            u.row = alt.row;
            u.col = alt.col;
            u.visualRow = alt.row.toDouble();
            u.visualCol = alt.col.toDouble();
          }
        }
        u.jumped = true;
      }
    }
  }

  Set<HexCoord> _occupiedSet({CombatUnit? exclude}) {
    final s = <HexCoord>{};
    for (final u in units) {
      if (!u.alive || u == exclude) continue;
      s.add(HexCoord(u.row, u.col));
    }
    return s;
  }

  void tick(double dt) {
    if (finished) return;
    elapsed += dt;
    if (!isOvertime && elapsed >= overtimeThreshold) {
      isOvertime = true;
      floatingTexts.add(FloatingText(
        text: 'TĂNG TỐC!',
        row: 3.5,
        col: 3.0,
        color: const Color(0xFFFACC15),
        isBig: true,
        duration: 1.2,
      ));
    }

    for (final u in units) {
      final dr = u.row - u.visualRow;
      final dc = u.col - u.visualCol;
      u.visualRow += dr * (1.0 - exp(-dt * 12.0));
      u.visualCol += dc * (1.0 - exp(-dt * 12.0));
      final moveDist = sqrt(dr * dr + dc * dc);
      u.hopHeight = (moveDist * 14.0).clamp(0.0, 10.0);
      u.hitFlash = max(0, u.hitFlash - dt * 5.0);
      u.castFlash = max(0, u.castFlash - dt * 3.0);
      u.attackAnim = max(0, u.attackAnim - dt * 5.5);
      u.lungeOffsetX *= exp(-dt * 14.0);
      u.lungeOffsetY *= exp(-dt * 14.0);
    }

    for (final p in projectiles) {
      p.progress += dt * p.speed;
    }
    projectiles.removeWhere((p) => p.progress >= 1.0);

    for (final fx in effects) {
      fx.age += dt;
    }
    effects.removeWhere((fx) => fx.done);

    for (final ft in floatingTexts) {
      ft.age += dt;
    }
    floatingTexts.removeWhere((ft) => ft.done);

    final speedMult = isOvertime ? 2.6 : 1.0;

    for (final u in units) {
      if (!u.alive) continue;

      if (u.burnTimer > 0) {
        u.burnTimer -= dt;
        u.burnTickAcc += dt;
        if (u.burnTickAcc >= 1.0) {
          u.burnTickAcc -= 1.0;
          final burnDmg = u.maxHp * 0.03;
          _applyDamage(null, u, burnDmg, isMagic: true, canCrit: false, isDot: true);
          if (!u.alive) continue;
        }
      }

      if (u.manaPerSec > 0) {
        u.mana = min(u.maxMana, u.mana + u.manaPerSec * dt * speedMult);
      }

      final target = _findNearestEnemy(u);
      if (target == null) continue;
      u.targetId = target.uid;
      u.facingRight = target.col >= u.col;

      final dist = HexGrid.hexDistance(u.row, u.col, target.row, target.col);

      if (u.mana >= u.maxMana && dist <= u.range + 1) {
        u.mana = 0;
        _castAbility(u, target);
        u.attackCooldown = max(u.attackCooldown, 0.35 / speedMult);
        continue;
      }

      if (dist <= u.range) {
        u.attackCooldown -= dt * speedMult;
        if (u.attackCooldown <= 0) {
          _performAttack(u, target);
          u.attackCooldown = 1.0 / u.attackSpeed;
        }
      } else {
        u.moveCooldown -= dt * speedMult;
        if (u.moveCooldown <= 0) {
          final next = HexGrid.nextStepToward(
            u.row,
            u.col,
            target.row,
            target.col,
            _occupiedSet(exclude: u),
          );
          if (next != null) {
            u.row = next.row;
            u.col = next.col;
          }
          u.moveCooldown = 0.42;
        }
      }
    }

    final t0Alive = units.where((u) => u.alive && u.team == 0).length;
    final t1Alive = units.where((u) => u.alive && u.team == 1).length;
    if (t0Alive == 0 || t1Alive == 0 || elapsed >= maxCombatDuration) {
      finished = true;
      int winner = -1;
      if (t0Alive > 0 && t1Alive == 0) {
        winner = 0;
      } else if (t1Alive > 0 && t0Alive == 0) {
        winner = 1;
      } else {
        final hp0 = units
            .where((u) => u.alive && u.team == 0)
            .fold(0.0, (s, u) => s + u.hp);
        final hp1 = units
            .where((u) => u.alive && u.team == 1)
            .fold(0.0, (s, u) => s + u.hp);
        winner = hp0 >= hp1 ? 0 : 1;
      }
      final survivors = winner == 0 ? t0Alive : t1Alive;
      result = CombatResult(
        winnerTeam: winner,
        team0Survivors: t0Alive,
        team1Survivors: t1Alive,
        // Punchy authentic TFT damage scaling by surviving unit count
        damageToLoser: winner == -1 ? 0 : survivors * 2 + 2,
        isOvertime: isOvertime,
        duration: elapsed,
      );
    }
  }

  CombatUnit? _findNearestEnemy(CombatUnit u) {
    CombatUnit? best;
    int bestDist = 999;
    double bestHp = double.infinity;
    for (final e in units) {
      if (!e.alive || e.team == u.team) continue;
      final d = HexGrid.hexDistance(u.row, u.col, e.row, e.col);
      if (d < bestDist || (d == bestDist && e.hp < bestHp)) {
        bestDist = d;
        bestHp = e.hp;
        best = e;
      }
    }
    return best;
  }

  void _performAttack(CombatUnit attacker, CombatUnit target) {
    attacker.mana = min(attacker.maxMana, attacker.mana + 10);
    attacker.attackAnim = 1.0;
    if (attacker.range > 1) {
      projectiles.add(Projectile(
        id: 'p_${_projSerial++}',
        team: attacker.team,
        fromRow: attacker.visualRow,
        fromCol: attacker.visualCol,
        toRow: target.visualRow,
        toCol: target.visualCol,
        color: attacker.accentColor,
      ));
    } else {
      final dc = target.col - attacker.col;
      final dr = target.row - attacker.row;
      attacker.lungeOffsetX = dc.sign * 10.0;
      attacker.lungeOffsetY = dr.sign * 10.0;
      effects.add(VisualEffect(
        type: VfxType.burst,
        row: target.visualRow,
        col: target.visualCol,
        radiusHex: 0.42,
        color: attacker.accentColor,
        duration: 0.22,
      ));
    }
    _applyDamage(attacker, target, attacker.ad, isMagic: false, canCrit: true);
    if (attacker.hasBurn) {
      target.burnTimer = 4.0;
    }
  }

  void _castAbility(CombatUnit caster, CombatUnit primaryTarget) {
    caster.castFlash = 1.0;
    caster.attackAnim = 1.0;
    final starScale = switch (caster.starLevel) {
      2 => 1.55,
      3 => 2.40,
      _ => 1.0,
    };
    final power = caster.ability.power * starScale * (caster.ap / 100.0);
    final isMagic = caster.ability.isMagic;

    switch (caster.ability.type) {
      case AbilityType.singleNuke:
        projectiles.add(Projectile(
          id: 'p_${_projSerial++}',
          team: caster.team,
          fromRow: caster.visualRow,
          fromCol: caster.visualCol,
          toRow: primaryTarget.visualRow,
          toCol: primaryTarget.visualCol,
          color: caster.primaryColor,
          isSpell: true,
          speed: 3.2,
        ));
        _applyDamage(caster, primaryTarget, power,
            isMagic: isMagic, canCrit: caster.hasSpellCrit);
        effects.add(VisualEffect(
          type: VfxType.burst,
          row: primaryTarget.row.toDouble(),
          col: primaryTarget.col.toDouble(),
          radiusHex: 0.95,
          color: caster.primaryColor,
        ));

      case AbilityType.aoeBlast:
        final radius = max(1, caster.ability.radius);
        effects.add(VisualEffect(
          type: VfxType.ring,
          row: primaryTarget.row.toDouble(),
          col: primaryTarget.col.toDouble(),
          radiusHex: radius.toDouble() + 0.3,
          color: caster.primaryColor,
        ));
        for (final e in units) {
          if (!e.alive || e.team == caster.team) continue;
          if (HexGrid.hexDistance(
                  primaryTarget.row, primaryTarget.col, e.row, e.col) <=
              radius) {
            _applyDamage(caster, e, power,
                isMagic: isMagic, canCrit: caster.hasSpellCrit);
            if (caster.hasBurn) e.burnTimer = 4.0;
          }
        }

      case AbilityType.lineShot:
        final targets = units
            .where((e) => e.alive && e.team != caster.team)
            .toList()
          ..sort((a, b) => HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)
              .compareTo(HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)));
        final hitCount = min(3, targets.length);
        for (int i = 0; i < hitCount; i++) {
          final t = targets[i];
          projectiles.add(Projectile(
            id: 'p_${_projSerial++}',
            team: caster.team,
            fromRow: caster.visualRow,
            fromCol: caster.visualCol,
            toRow: t.visualRow,
            toCol: t.visualCol,
            color: caster.accentColor,
            isSpell: true,
            speed: 4.5,
          ));
          _applyDamage(caster, t, power * (i == 0 ? 1.0 : 0.72),
              isMagic: isMagic, canCrit: caster.hasSpellCrit);
        }

      case AbilityType.shieldBuff:
        caster.shield += power;
        effects.add(VisualEffect(
          type: VfxType.shield,
          row: caster.row.toDouble(),
          col: caster.col.toDouble(),
          radiusHex: 0.95,
          color: const Color(0xFF38BDF8),
        ));
        floatingTexts.add(FloatingText(
          text: '+${power.round()} K',
          row: caster.row.toDouble(),
          col: caster.col.toDouble(),
          color: const Color(0xFF7DD3FC),
        ));
        _applyDamage(caster, primaryTarget, power * 0.45,
            isMagic: isMagic, canCrit: false);

      case AbilityType.healTeam:
        final allies = units
            .where((a) => a.alive && a.team == caster.team)
            .toList()
          ..sort((a, b) => (a.hp / a.maxHp).compareTo(b.hp / b.maxHp));
        final count = min(max(2, caster.ability.radius), allies.length);
        for (int i = 0; i < count; i++) {
          final ally = allies[i];
          final heal = power * 0.75;
          ally.hp = min(ally.maxHp, ally.hp + heal);
          effects.add(VisualEffect(
            type: VfxType.heal,
            row: ally.row.toDouble(),
            col: ally.col.toDouble(),
            radiusHex: 0.9,
            color: const Color(0xFF34D399),
          ));
          floatingTexts.add(FloatingText(
            text: '+${heal.round()}',
            row: ally.row.toDouble(),
            col: ally.col.toDouble(),
            color: const Color(0xFF4ADE80),
          ));
        }

      case AbilityType.assassinStrike:
        final weakest = units
            .where((e) => e.alive && e.team != caster.team)
            .toList()
          ..sort((a, b) => a.hp.compareTo(b.hp));
        final target = weakest.isNotEmpty ? weakest.first : primaryTarget;
        effects.add(VisualEffect(
          type: VfxType.burst,
          row: target.row.toDouble(),
          col: target.col.toDouble(),
          radiusHex: 0.85,
          color: const Color(0xFFF43F5E),
        ));
        _applyDamage(caster, target, power, isMagic: isMagic, canCrit: true);

      case AbilityType.multiShot:
        final enemies = units
            .where((e) => e.alive && e.team != caster.team)
            .toList()
          ..shuffle(_rng);
        final count = min(max(2, caster.ability.radius), enemies.length);
        for (int i = 0; i < count; i++) {
          final e = enemies[i];
          projectiles.add(Projectile(
            id: 'p_${_projSerial++}',
            team: caster.team,
            fromRow: caster.visualRow,
            fromCol: caster.visualCol,
            toRow: e.visualRow,
            toCol: e.visualCol,
            color: caster.accentColor,
            isSpell: true,
            speed: 3.6,
          ));
          _applyDamage(caster, e, power,
              isMagic: isMagic, canCrit: caster.hasSpellCrit);
        }
    }
  }

  void _applyDamage(
    CombatUnit? attacker,
    CombatUnit target,
    double rawDamage, {
    required bool isMagic,
    required bool canCrit,
    bool isDot = false,
  }) {
    if (!target.alive) return;
    double dmg = rawDamage;

    if (attacker != null) {
      dmg *= (1.0 + attacker.damageAmp);
      if (isOvertime) dmg *= 1.5;
      if (attacker.hasGiantSlayer && target.maxHp >= 1400) {
        dmg *= 1.25;
      }
    }

    bool isCrit = false;
    if (attacker != null && canCrit && _rng.nextDouble() < attacker.critChance) {
      isCrit = true;
      dmg *= 1.45;
    }

    final resist = isMagic ? target.mr : target.armor;
    final mitigation = 100.0 / (100.0 + max(0.0, resist));
    dmg *= mitigation * (1.0 - target.damageReduction);
    dmg = max(1.0, dmg);

    if (target.shield > 0) {
      if (target.shield >= dmg) {
        target.shield -= dmg;
        dmg = 0;
      } else {
        dmg -= target.shield;
        target.shield = 0;
      }
    }

    target.hp -= dmg;
    target.hitFlash = isDot ? 0.25 : 1.0;
    target.mana = min(target.maxMana, target.mana + (dmg * 0.04).clamp(1.0, 8.0));

    if (attacker != null && attacker.lifesteal > 0 && dmg > 0) {
      attacker.hp = min(attacker.maxHp, attacker.hp + dmg * attacker.lifesteal);
    }

    if (dmg >= 1 && (!isDot || dmg >= 15)) {
      floatingTexts.add(FloatingText(
        text: isCrit ? '${dmg.round()}!' : '${dmg.round()}',
        row: target.visualRow - 0.15,
        col: target.visualCol + (_rng.nextDouble() - 0.5) * 0.25,
        color: isCrit
            ? const Color(0xFFFDE047)
            : isMagic
                ? const Color(0xFF93C5FD)
                : const Color(0xFFF8FAFC),
        isBig: isCrit,
      ));
    }

    if (target.hp <= 0) {
      if (target.hasRevive && !target.reviveUsed) {
        target.reviveUsed = true;
        target.hp = target.maxHp * 0.45;
        target.shield += 150;
        effects.add(VisualEffect(
          type: VfxType.heal,
          row: target.row.toDouble(),
          col: target.col.toDouble(),
          radiusHex: 1.0,
          color: const Color(0xFFA855F7),
        ));
        floatingTexts.add(FloatingText(
          text: 'HỒI SINH!',
          row: target.row.toDouble(),
          col: target.col.toDouble(),
          color: const Color(0xFFD8B4FE),
          isBig: true,
        ));
      } else {
        target.hp = 0;
        target.alive = false;
      }
    }
  }

  CombatResult runToCompletion() {
    const dt = 1.0 / 30.0;
    int safety = 0;
    while (!finished && safety < 2400) {
      tick(dt);
      safety++;
    }
    return result ??
        const CombatResult(
          winnerTeam: -1,
          team0Survivors: 0,
          team1Survivors: 0,
          damageToLoser: 0,
          isOvertime: true,
          duration: maxCombatDuration,
        );
  }
}
