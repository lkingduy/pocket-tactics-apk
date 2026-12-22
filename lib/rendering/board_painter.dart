import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import '../data/items_data.dart';
import '../engine/combat_engine.dart';
import '../engine/hex_grid.dart';
import '../engine/shop_manager.dart';
import '../models/combat_state.dart';
import '../models/loot_orb.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/tactician.dart';
import '../models/unit_instance.dart';
import '../services/pixel_asset_cache.dart';
import '../widgets/game/board_camera.dart';
import 'pixel_sprites.dart';

class BoardPainter extends CustomPainter {
  final SetDefinition set;
  final PlayerState viewedPlayer;
  final PlayerState? enemyPlayer;
  final CombatEngine? combat;
  final bool isCombat;
  final bool isScouting;
  final String? selectedUnitId;
  final String? selectedItemId;
  final bool itemEquipMode;
  final HexCoord? cursorHex;
  final HexCoord? hoverHex;
  final Offset? dragPointer;
  final UnitInstance? draggingUnit;
  final List<List<int>> spotlightHexes;
  final TacticianEntity? humanTactician;
  final TacticianEntity? enemyTactician;
  final List<LootOrb> lootOrbs;
  final List<TacticianDamageBolt> damageBolts;
  final List<VisualEffect> planningEffects;
  final double animTime;
  final BoardCamera? camera;

  BoardPainter({
    required this.set,
    required this.viewedPlayer,
    this.enemyPlayer,
    required this.combat,
    required this.isCombat,
    required this.isScouting,
    this.selectedUnitId,
    this.selectedItemId,
    this.itemEquipMode = false,
    this.cursorHex,
    this.hoverHex,
    this.dragPointer,
    this.draggingUnit,
    this.spotlightHexes = const [],
    this.humanTactician,
    this.enemyTactician,
    this.lootOrbs = const [],
    this.damageBolts = const [],
    this.planningEffects = const [],
    this.animTime = 0,
    this.camera,
  });

  bool _isSpotlight(int r, int c) =>
      spotlightHexes.any((h) => h.length == 2 && h[0] == r && h[1] == c);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final clip = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    canvas.save();
    canvas.clipRRect(clip);

    // Apply zoom/pan camera transform so arena, hexes, units & VFX move together
    canvas.save();
    camera?.applyToCanvas(canvas);

    // 1. Arena Backdrop
    final arenaImg = PixelAssetCache.instance.getArena(set.id);
    if (arenaImg != null) {
      paintImage(
        canvas: canvas,
        rect: rect,
        image: arenaImg,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.none,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            radius: 0.9,
            colors: const [Color(0x22060A12), Color(0x55060A12)],
          ).createShader(rect),
      );
    } else {
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            radius: 0.9,
            colors: [
              Color.lerp(set.tileAColor, set.primaryColor, 0.16)!,
              const Color(0xFF0A0E16),
            ],
          ).createShader(rect),
      );
    }

    // 2. Ambient particles
    _paintAmbientParticles(canvas, size);

    final layout = HexGrid.computeLayout(size);
    final highlightPlayerSide = !isCombat &&
        !isScouting &&
        (selectedUnitId != null || hoverHex != null || draggingUnit != null);

    // Compute attack range preview hexes if a player unit is selected during planning
    HexCoord? rangeOrigin;
    int rangeRadius = 0;
    if (!isCombat && selectedUnitId != null) {
      final sel = viewedPlayer.findUnitById(selectedUnitId!);
      if (sel != null && sel.isOnBoard) {
        rangeOrigin = HexCoord(sel.boardRow!, sel.boardCol!);
        rangeRadius = set.getChampion(sel.championId)?.range ?? 1;
      }
    }

    // 4. Translucent beveled pixel hex grid
    for (int r = 0; r < HexGrid.rows; r++) {
      for (int c = 0; c < HexGrid.cols; c++) {
        final center = layout.centerOf(r.toDouble(), c.toDouble());
        final path = layout.hexPath(center, scale: 0.93);
        final isPlayer = HexGrid.isPlayerSide(r);
        final isSpot = set.mechanic == SetMechanic.headliner && _isSpotlight(r, c);

        Color fill = isPlayer
            ? set.tileAColor.withValues(alpha: (r + c).isEven ? 0.34 : 0.24)
            : const Color(0xFF080D16).withValues(alpha: (r + c).isEven ? 0.38 : 0.28);

        if (rangeOrigin != null &&
            HexGrid.hexDistance(rangeOrigin.row, rangeOrigin.col, r, c) <= rangeRadius &&
            HexGrid.hexDistance(rangeOrigin.row, rangeOrigin.col, r, c) > 0) {
          fill = Color.lerp(fill, const Color(0xFF38BDF8), 0.22)!;
        }
        if (highlightPlayerSide && isPlayer) {
          fill = Color.lerp(fill, set.primaryColor, 0.22)!;
        }
        if (hoverHex?.row == r && hoverHex?.col == c && isPlayer) {
          fill = const Color(0x77FACC15);
        }
        if (isSpot) {
          final pulse = 0.5 + 0.5 * math.sin(animTime * 3.8 + c);
          fill = Color.lerp(const Color(0x55E879F9), const Color(0x6622D3EE), pulse)!;
        }

        canvas.drawPath(path, Paint()..color = fill);

        final stroke = isSpot
            ? Color.lerp(const Color(0xFFE879F9), const Color(0xFF22D3EE),
                0.5 + 0.5 * math.sin(animTime * 4))!
            : (r == HexGrid.playerMinRow)
                ? set.primaryColor.withValues(alpha: 0.55)
                : set.borderColor.withValues(alpha: isPlayer ? 0.52 : 0.28);

        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSpot ? 2.4 : 1.1
            ..color = stroke,
        );

        if (cursorHex?.row == r && cursorHex?.col == c) {
          canvas.drawPath(
            layout.hexPath(center, scale: 0.98),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.0
              ..color = const Color(0xFFFACC15),
          );
        }
      }
    }

    // 5. Loot Orbs on arena floor!
    _paintLootOrbs(canvas, size);

    // 6. Units, VFX, Projectiles, Floating Text
    if (isCombat && combat != null) {
      _paintCombatUnits(canvas, layout, combat!);
      _paintEffects(canvas, layout, combat!.effects);
      _paintProjectiles(canvas, layout, combat!);
      _paintFloatingText(canvas, layout, combat!);
    } else {
      _paintPlanningUnits(canvas, layout);
    }

    // 7. Planning / Star-merge / Orb-pop / Elimination VFX
    _paintEffects(canvas, layout, planningEffects);

    // 8. Tacticians (Linh Thú) + Walk destination ring
    if (!isScouting && humanTactician != null) {
      _paintTactician(canvas, size, humanTactician!, isHuman: true);
    }
    if (!isScouting && enemyTactician != null && isCombat) {
      _paintTactician(canvas, size, enemyTactician!, isHuman: false);
    }

    // 9. Curved Tactician Damage Bolts!
    _paintDamageBolts(canvas, size);

    // 10. Dragged Unit Ghost & Live Item Craft Preview Tooltip
    if (draggingUnit != null && dragPointer != null) {
      final champ = set.getChampion(draggingUnit!.championId);
      if (champ != null) {
        _drawUnitToken(
          canvas,
          center: dragPointer!,
          championId: champ.id,
          radius: layout.radius * 1.12,
          archetype: champ.spriteArchetype,
          primary: champ.primary,
          secondary: champ.secondary,
          accent: champ.accent,
          starLevel: draggingUnit!.starLevel,
          isChosen: draggingUnit!.isChosen,
          isDragon: champ.isDragon,
          team: 0,
          hpRatio: 1.0,
          shieldRatio: 0,
          manaRatio: 0,
          itemIds: draggingUnit!.itemIds,
        );
      }
    }

    if (selectedItemId != null && hoverHex != null && !isCombat && !isScouting) {
      final target = viewedPlayer.unitAtBoard(hoverHex!.row, hoverHex!.col);
      if (target != null) {
        _paintCraftPreview(canvas, layout, target, selectedItemId!);
      }
    }

    canvas.restore(); // End camera transform

    // 11. Screen-pinned Gold Interest Orbs along arena edges
    _paintInterestOrbs(canvas, size, viewedPlayer, isLeft: true);
    if (enemyPlayer != null) {
      _paintInterestOrbs(canvas, size, enemyPlayer!, isLeft: false);
    }

    canvas.restore(); // End clip
    canvas.drawRRect(
      clip,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = set.primaryColor.withValues(alpha: 0.55),
    );
  }

  void _paintInterestOrbs(Canvas canvas, Size size, PlayerState p, {required bool isLeft}) {
    final cap = p.interestCap.clamp(5, 7);
    final lit = p.currentInterest;
    final x = isLeft ? 16.0 : size.width - 16.0;
    final spacing = 19.0;
    final startY = isLeft ? size.height * 0.56 : size.height * 0.16;

    for (int i = 0; i < cap; i++) {
      final y = startY + i * spacing;
      final isLit = i < lit;
      final r = 5.8;
      canvas.drawCircle(
        Offset(x, y),
        r + 2.0,
        Paint()..color = const Color(0xAA0A0E17),
      );
      if (isLit) {
        final pulse = 0.75 + 0.25 * math.sin(animTime * 4 + i);
        canvas.drawCircle(
          Offset(x, y),
          r + 1.5,
          Paint()..color = const Color(0xFFFACC15).withValues(alpha: 0.35 * pulse),
        );
        canvas.drawCircle(
          Offset(x, y),
          r,
          Paint()..color = const Color(0xFFFACC15),
        );
        canvas.drawCircle(
          Offset(x - 1.5, y - 1.5),
          r * 0.35,
          Paint()..color = const Color(0xFFFEF9C3),
        );
      } else {
        canvas.drawCircle(
          Offset(x, y),
          r * 0.85,
          Paint()..color = const Color(0xFF334155),
        );
      }
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = isLit ? const Color(0xFFFEF08A) : const Color(0xFF475569),
      );
    }
  }

  void _paintLootOrbs(Canvas canvas, Size size) {
    for (final orb in lootOrbs) {
      if (orb.collected) continue;
      final bob = math.sin(animTime * 4.2 + orb.x * 10) * 3.0;
      final pos = Offset(orb.x * size.width, orb.y * size.height + bob);
      final auraColor = switch (orb.tier) {
        OrbTier.gray => const Color(0xFFCBD5E1),
        OrbTier.blue => const Color(0xFF38BDF8),
        OrbTier.gold => const Color(0xFFFACC15),
        OrbTier.prismatic => const Color(0xFFE879F9),
      };
      canvas.drawCircle(
        pos,
        15 + math.sin(animTime * 5) * 2.5,
        Paint()..color = auraColor.withValues(alpha: 0.28),
      );
      final img = PixelAssetCache.instance.getOrb(orb.tier);
      if (img != null) {
        final rect = Rect.fromCenter(center: pos, width: 24, height: 24);
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          rect,
          Paint()..filterQuality = FilterQuality.none,
        );
      } else {
        canvas.drawCircle(pos, 8, Paint()..color = auraColor);
      }
    }
  }

  void _paintTactician(Canvas canvas, Size size, TacticianEntity t, {required bool isHuman}) {
    final pos = Offset(t.x * size.width, t.y * size.height);
    if (isHuman && t.animState == TacticianAnimState.walk) {
      final dest = Offset(t.targetX * size.width, t.targetY * size.height);
      canvas.drawCircle(
        dest,
        7.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xAA22C55E),
      );
    }

    final hop = t.animState == TacticianAnimState.walk
        ? math.sin(t.walkCycle).abs() * 3.8
        : t.animState == TacticianAnimState.celebrate
            ? math.sin(animTime * 14).abs() * 6.0
            : math.sin(animTime * 3.0) * 1.4;
    final sz = math.min(size.width, size.height) * 0.145;

    // Shadow & ring
    canvas.drawOval(
      Rect.fromCenter(center: pos + Offset(0, sz * 0.36), width: sz * 0.72, height: sz * 0.24),
      Paint()..color = const Color(0x99000000),
    );
    canvas.drawOval(
      Rect.fromCenter(center: pos + Offset(0, sz * 0.36), width: sz * 0.84, height: sz * 0.30),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = isHuman ? const Color(0xFFFACC15) : const Color(0xFFF43F5E),
    );

    final img = PixelAssetCache.instance.getTactician(t.tacticianId);
    if (img != null && t.animState != TacticianAnimState.eliminated) {
      final dst = Rect.fromCenter(center: pos + Offset(0, -hop), width: sz, height: sz);
      canvas.save();
      if (!t.facingRight) {
        canvas.translate(dst.center.dx, dst.center.dy);
        canvas.scale(-1, 1);
        canvas.translate(-dst.center.dx, -dst.center.dy);
      }
      final paint = Paint()..filterQuality = FilterQuality.none;
      if (t.hitFlash > 0.1) {
        paint.colorFilter = ColorFilter.mode(
          const Color(0xCCEF4444).withValues(alpha: t.hitFlash * 0.75),
          BlendMode.srcATop,
        );
      }
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        dst,
        paint,
      );
      canvas.restore();
    }

    // HP Bar above Tactician
    const bw = 42.0;
    const bh = 5.0;
    final bTop = pos.dy - sz * 0.56;
    canvas.drawRect(
      Rect.fromLTWH(pos.dx - bw / 2 - 1, bTop - 1, bw + 2, bh + 2),
      Paint()..color = const Color(0xDD0A0E17),
    );
    final hpRatio = (t.displayHp / math.max(1, t.maxHp)).clamp(0.0, 1.0);
    canvas.drawRect(
      Rect.fromLTWH(pos.dx - bw / 2, bTop, bw * hpRatio, bh),
      Paint()..color = isHuman ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: '${t.displayHp}',
        style: TextStyle(
          color: isHuman ? const Color(0xFFFACC15) : const Color(0xFFFCA5A5),
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
          shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, bTop - 11));
  }

  void _paintDamageBolts(Canvas canvas, Size size) {
    for (final bolt in damageBolts) {
      if (bolt.progress < 0) continue;
      final t = bolt.progress.clamp(0.0, 1.0);
      final cur = bolt.pointAt(t, size);
      final prev = bolt.pointAt((t - 0.14).clamp(0.0, 1.0), size);
      canvas.drawLine(
        prev,
        cur,
        Paint()
          ..color = bolt.color.withValues(alpha: 0.75)
          ..strokeWidth = bolt.isTacticianBolt ? 6.0 : 3.5
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(
        cur,
        bolt.isTacticianBolt ? 7.5 : 5.0,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      canvas.drawCircle(
        cur,
        bolt.isTacticianBolt ? 10.5 : 7.0,
        Paint()..color = bolt.color.withValues(alpha: 0.45),
      );
    }
  }

  void _paintCraftPreview(Canvas canvas, HexLayout layout, UnitInstance target, String itemId) {
    final (result, canEquip) = ShopManager.previewEquipResult(target, itemId);
    if (!canEquip || result == null) return;
    final center = layout.centerOf(target.boardRow!.toDouble(), target.boardCol!.toDouble());
    final label = ItemsData.displayNameFor(result.id, set);
    final tp = TextPainter(
      text: TextSpan(
        text: '→ $label',
        style: const TextStyle(color: Color(0xFFFACC15), fontSize: 10, fontWeight: FontWeight.w900),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final box = Rect.fromCenter(
      center: center + Offset(0, -layout.radius * 1.35),
      width: tp.width + 14,
      height: tp.height + 8,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(5)),
      Paint()..color = const Color(0xEE0A0E17),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = const Color(0xFFFACC15),
    );
    tp.paint(canvas, Offset(box.left + 7, box.top + 4));
  }

  void _paintAmbientParticles(Canvas canvas, Size size) {
    final pColor = switch (set.mechanic) {
      SetMechanic.chosen => const Color(0xFFF9A8D4),
      SetMechanic.augments => const Color(0xFF67E8F9),
      SetMechanic.dragons => const Color(0xFFFB923C),
      SetMechanic.headliner => const Color(0xFFE879F9),
      _ => const Color(0xFFFDE047),
    };
    final paint = Paint()..isAntiAlias = false;
    for (int i = 0; i < 16; i++) {
      final seed = i * 73.13;
      final speed = 10.0 + (i % 5) * 4.5;
      final x = ((seed * 19 + animTime * (i.isEven ? 12 : -8)) % size.width).abs();
      final y = ((seed * 11 + animTime * (set.mechanic == SetMechanic.dragons ? -speed : speed)) %
              size.height)
          .abs();
      final alpha = 0.22 + 0.32 * (0.5 + 0.5 * math.sin(animTime * 2.5 + i));
      paint.color = pColor.withValues(alpha: alpha);
      final sz = (i % 3 == 0) ? 3.5 : 2.2;
      canvas.drawRect(Rect.fromLTWH(x, y, sz, sz), paint);
    }
  }

  void _paintPlanningUnits(Canvas canvas, HexLayout layout) {
    final board = viewedPlayer.boardUnits;
    for (int i = 0; i < board.length; i++) {
      final u = board[i];
      if (u == draggingUnit) continue;
      final champ = set.getChampion(u.championId);
      if (champ == null) continue;
      final center = layout.centerOf(u.boardRow!.toDouble(), u.boardCol!.toDouble());
      final isSelected = u.id == selectedUnitId;

      if (isSelected) {
        canvas.drawPath(
          layout.hexPath(center, scale: 0.94),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.8
            ..color = const Color(0xFFFACC15),
        );
      } else if (itemEquipMode && !isScouting) {
        canvas.drawPath(
          layout.hexPath(center, scale: 0.90),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = const Color(0xFF34D399),
        );
      }

      if (u.isChosen) {
        final glowR = layout.radius * (0.78 + 0.08 * math.sin(animTime * 4));
        canvas.drawCircle(
          center,
          glowR,
          Paint()..color = const Color(0xFFFBBF24).withValues(alpha: 0.26),
        );
      }

      // Subtle breathing idle animation during planning
      final phase = animTime * 3.2 + i * 1.1;
      final bob = math.sin(phase) * 1.8;
      final breatheY = 1.0 + math.sin(phase) * 0.035;
      final breatheX = 1.0 - math.sin(phase) * 0.025;
      final depthScale = 0.94 + (u.boardRow! / (HexGrid.rows - 1)) * 0.10;
      _drawUnitToken(
        canvas,
        center: center + Offset(0, bob),
        championId: champ.id,
        radius: layout.radius * depthScale,
        archetype: champ.spriteArchetype,
        primary: champ.primary,
        secondary: champ.secondary,
        accent: champ.accent,
        starLevel: u.starLevel,
        isChosen: u.isChosen,
        isDragon: champ.isDragon,
        team: isScouting ? 1 : 0,
        hpRatio: 1.0,
        shieldRatio: 0,
        manaRatio: champ.startMana / math.max(1, champ.maxMana),
        itemIds: u.itemIds,
        flipX: isScouting,
        squashX: breatheX,
        squashY: breatheY,
      );
    }
  }

  void _paintCombatUnits(Canvas canvas, HexLayout layout, CombatEngine engine) {
    // Draw dying units underneath living ones so collapse fades naturally
    final dying = engine.units
        .where((u) => !u.alive && u.deathProgress < 1.0)
        .toList()
      ..sort((a, b) => a.lastDeathRow.compareTo(b.lastDeathRow));
    for (final u in dying) {
      final t = u.deathProgress.clamp(0.0, 1.0);
      final depthScale = 0.94 + (u.lastDeathRow / (HexGrid.rows - 1)) * 0.10;
      final center = layout.centerOfFloat(u.lastDeathRow, u.lastDeathCol) +
          Offset(0, t * 8.0);
      _drawUnitToken(
        canvas,
        center: center,
        championId: u.championId,
        pveSpriteKey: u.pveSpriteKey,
        radius: layout.radius * u.modelScale * depthScale,
        archetype: u.spriteArchetype,
        primary: u.primaryColor,
        secondary: u.secondaryColor,
        accent: u.accentColor,
        starLevel: u.starLevel,
        isChosen: u.isChosen,
        isDragon: u.cost >= 8 || (u.spriteArchetype == 'dragon' && !u.isPvE),
        team: u.team,
        hpRatio: 0,
        shieldRatio: 0,
        manaRatio: 0,
        itemIds: const [],
        flipX: !u.facingRight,
        hitFlash: u.hitFlash,
        deathProgress: t,
        animState: UnitAnimState.death,
      );
    }

    final sorted = engine.units.where((u) => u.alive).toList()
      ..sort((a, b) => a.visualRow.compareTo(b.visualRow));
    for (int i = 0; i < sorted.length; i++) {
      final u = sorted[i];
      final depthScale = 0.94 + (u.visualRow / (HexGrid.rows - 1)) * 0.10;
      final phase = animTime * 4.0 + i * 1.3;

      double bob = 0;
      double squashX = 1.0;
      double squashY = 1.0;
      double tilt = 0.0;
      final dir = u.facingRight ? 1.0 : -1.0;

      switch (u.animState) {
        case UnitAnimState.walk:
          final hop = math.sin(u.walkPhase).abs();
          bob = -hop * 6.0;
          tilt = math.sin(u.walkPhase) * 0.16;
          squashX = 1.0 - hop * 0.08 + (1.0 - hop) * 0.06;
          squashY = 1.0 + hop * 0.08 - (1.0 - hop) * 0.05;
        case UnitAnimState.attack:
          final swing = math.sin(u.attackAnim * math.pi);
          tilt = dir * swing * 0.24;
          squashX = 1.0 + swing * 0.13;
          squashY = 1.0 - swing * 0.08;
        case UnitAnimState.cast:
          final castP = math.sin(u.castAnim * math.pi);
          bob = -castP * 9.0;
          squashX = 1.0 + castP * 0.16;
          squashY = 1.0 + castP * 0.18;
        case UnitAnimState.hit:
          tilt = -dir * u.hitFlash * 0.18;
          squashX = 1.0 + u.hitFlash * 0.10;
          squashY = 1.0 - u.hitFlash * 0.10;
        case UnitAnimState.death:
          break;
        case UnitAnimState.idle:
          bob = math.sin(phase) * 1.5;
          squashY = 1.0 + math.sin(phase) * 0.04;
          squashX = 1.0 - math.sin(phase) * 0.03;
      }

      final center = layout.centerOfFloat(u.visualRow, u.visualCol) +
          Offset(
            u.lungeOffsetX + u.recoilOffsetX,
            u.lungeOffsetY + bob - u.hopHeight - u.knockupHeight,
          );
      _drawUnitToken(
        canvas,
        center: center,
        championId: u.championId,
        pveSpriteKey: u.pveSpriteKey,
        radius: layout.radius * u.modelScale * depthScale,
        archetype: u.spriteArchetype,
        primary: u.primaryColor,
        secondary: u.secondaryColor,
        accent: u.accentColor,
        starLevel: u.starLevel,
        isChosen: u.isChosen,
        isDragon: u.cost >= 8 || (u.spriteArchetype == 'dragon' && !u.isPvE),
        team: u.team,
        hpRatio: (u.hp / math.max(1, u.maxHp)).clamp(0.0, 1.0),
        shieldRatio: (u.shield / math.max(1, u.maxHp)).clamp(0.0, 1.0),
        manaRatio: (u.mana / math.max(1, u.maxMana)).clamp(0.0, 1.0),
        itemIds: u.itemIds,
        thiefTempItems: u.thiefTempItems,
        flipX: !u.facingRight,
        hitFlash: u.hitFlash,
        castFlash: u.castFlash,
        castAnim: u.castAnim,
        attackAnim: u.attackAnim,
        squashX: squashX,
        squashY: squashY,
        tiltRad: tilt,
        animState: u.animState,
        isBurning: u.burnTimer > 0,
        isStunned: u.stunTimer > 0,
        isFrozen: u.freezeTimer > 0,
        isStealthed: u.isUntargetable,
        isSundered: u.sunderTimer > 0,
        isShredded: u.shredTimer > 0,
        onSpotlight: u.onSpotlight,
      );
    }
  }

  void _drawUnitToken(
    Canvas canvas, {
    required Offset center,
    required String championId,
    String? pveSpriteKey,
    required double radius,
    required String archetype,
    required Color primary,
    required Color secondary,
    required Color accent,
    required int starLevel,
    required bool isChosen,
    required bool isDragon,
    required int team,
    required double hpRatio,
    required double shieldRatio,
    required double manaRatio,
    required List<String> itemIds,
    List<String> thiefTempItems = const [],
    bool flipX = false,
    double hitFlash = 0,
    double castFlash = 0,
    double castAnim = 0,
    double attackAnim = 0,
    double squashX = 1.0,
    double squashY = 1.0,
    double tiltRad = 0.0,
    double deathProgress = 0.0,
    UnitAnimState animState = UnitAnimState.idle,
    bool isBurning = false,
    bool isStunned = false,
    bool isFrozen = false,
    bool isStealthed = false,
    bool isSundered = false,
    bool isShredded = false,
    bool onSpotlight = false,
  }) {
    final starScale = isDragon ? 1.56 : (starLevel == 3 ? 1.44 : starLevel == 2 ? 1.32 : 1.24);
    final pulse = 1.0 + attackAnim * 0.12 + castAnim * 0.08;
    final drawSize = radius * starScale * pulse;
    final isDead = animState == UnitAnimState.death;
    final alpha = isDead ? (1.0 - deathProgress).clamp(0.0, 1.0) : 1.0;

    // Ground shadow & team ring
    if (!isDead) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(center.dx, center.dy + radius * 0.46), width: radius * 1.15, height: radius * 0.34),
        Paint()..color = const Color(0x99000000),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(center.dx, center.dy + radius * 0.46), width: radius * 1.22, height: radius * 0.38),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isChosen || onSpotlight ? 2.4 : 1.6
          ..color = isChosen
              ? const Color(0xFFFBBF24)
              : onSpotlight
                  ? const Color(0xFFE879F9)
                  : (team == 0
                      ? const Color(0xFF38BDF8).withValues(alpha: 0.85)
                      : const Color(0xFFF43F5E).withValues(alpha: 0.85)),
      );
    }

    // Expanding cast aura ring under feet
    if (!isDead && castAnim > 0.08) {
      final auraR = radius * (0.75 + (1.0 - castAnim) * 0.85);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(center.dx, center.dy + radius * 0.42),
          width: auraR * 2.1,
          height: auraR * 0.72,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0 * castAnim
          ..color = accent.withValues(alpha: castAnim * 0.85),
      );
    }

    final ui.Image? sprite = pveSpriteKey != null
        ? PixelAssetCache.instance.getPve(pveSpriteKey)
        : PixelAssetCache.instance.getChibi(championId);

    // Apply anchored bottom-pivot animation transform (squash, stretch, tilt, flip, death tumble)
    final pivot = Offset(center.dx, center.dy + radius * 0.42);
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    if (isDead) {
      final fallDir = flipX ? -1.0 : 1.0;
      canvas.rotate(fallDir * deathProgress * (math.pi * 0.48));
      canvas.scale(1.0, (1.0 - deathProgress * 0.25).clamp(0.4, 1.0));
    } else {
      if (tiltRad != 0.0) canvas.rotate(tiltRad);
      canvas.scale(flipX ? -squashX : squashX, squashY);
    }
    canvas.translate(-pivot.dx, -pivot.dy);

    if (sprite != null) {
      final dst = Rect.fromCenter(
        center: Offset(center.dx, center.dy + radius * 0.02),
        width: drawSize * 1.18,
        height: drawSize * 1.18,
      );
      final paint = Paint()..filterQuality = FilterQuality.none;
      if (isDead) {
        paint.color = Color.fromRGBO(255, 255, 255, alpha * 0.85);
      } else if (isStealthed) {
        paint.color = const Color(0x66FFFFFF);
      }
      if (hitFlash > 0.15) {
        paint.colorFilter = ColorFilter.mode(
          const Color(0xCCFFFFFF).withValues(alpha: (hitFlash * 0.65).clamp(0.0, 1.0)),
          BlendMode.srcATop,
        );
      } else if (castFlash > 0.15) {
        paint.colorFilter = ColorFilter.mode(
          const Color(0x99FDE047).withValues(alpha: (castFlash * 0.55).clamp(0.0, 1.0)),
          BlendMode.srcATop,
        );
      }
      canvas.drawImageRect(
        sprite,
        Rect.fromLTWH(0, 0, sprite.width.toDouble(), sprite.height.toDouble()),
        dst,
        paint,
      );
    } else {
      PixelSprites.drawUnit(
        canvas,
        Rect.fromCenter(center: center, width: drawSize, height: drawSize),
        archetype: archetype,
        primary: primary,
        secondary: secondary,
        accent: accent,
        flipX: false, // handled by canvas transform
        hitFlash: hitFlash,
        castFlash: castFlash,
      );
    }
    canvas.restore();

    // Attack slash arc flare
    if (!isDead && attackAnim > 0.35 && animState == UnitAnimState.attack) {
      final dir = flipX ? -1.0 : 1.0;
      final slashA = flipX ? math.pi * 0.65 : -math.pi * 0.35;
      canvas.drawArc(
        Rect.fromCircle(
          center: center + Offset(dir * radius * 0.32, 0),
          radius: radius * 0.68,
        ),
        slashA,
        math.pi * 0.72,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2 * attackAnim
          ..strokeCap = StrokeCap.round
          ..color = accent.withValues(alpha: (attackAnim - 0.25).clamp(0.0, 0.9)),
      );
    }

    // Death pixel dust puff
    if (isDead) {
      for (int k = 0; k < 5; k++) {
        final px = center.dx + (k - 2) * radius * 0.22;
        final py = center.dy - deathProgress * radius * (0.4 + (k % 2) * 0.3);
        canvas.drawRect(
          Rect.fromCenter(center: Offset(px, py), width: 4.5, height: 4.5),
          Paint()..color = const Color(0xFFCBD5E1).withValues(alpha: alpha * 0.7),
        );
      }
      return; // Skip HP bar / stars / items for dying corpse
    }

    // Status / CC Visual Overlays!
    if (isFrozen) {
      canvas.drawRect(
        Rect.fromCenter(center: center, width: drawSize * 0.92, height: drawSize * 0.92),
        Paint()..color = const Color(0x5567E8F9),
      );
      canvas.drawRect(
        Rect.fromCenter(center: center, width: drawSize * 0.92, height: drawSize * 0.92),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFCCFBF1),
      );
    }
    if (isStunned) {
      for (int i = 0; i < 3; i++) {
        final a = animTime * 7 + i * (2 * math.pi / 3);
        final sx = center.dx + math.cos(a) * radius * 0.42;
        final sy = center.dy - radius * 0.96 + math.sin(a) * 3.5;
        canvas.drawRect(
          Rect.fromCenter(center: Offset(sx, sy), width: 4.5, height: 4.5),
          Paint()..color = const Color(0xFFFDE047),
        );
      }
    }
    if (isBurning) {
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(center.dx + radius * 0.42, center.dy - radius * 0.18 + math.sin(animTime * 16) * 2),
          width: 6,
          height: 8,
        ),
        Paint()..color = const Color(0xFFF97316),
      );
    }
    if (isSundered || isShredded) {
      canvas.drawCircle(
        Offset(center.dx - radius * 0.44, center.dy - radius * 0.25),
        4.0,
        Paint()..color = isSundered ? const Color(0xFFEF4444) : const Color(0xFF38BDF8),
      );
    }

    // Crisp segmented pixel HP / Shield / Mana bars
    final barW = radius * 1.46;
    final barH = math.max(4.5, radius * 0.18);
    final barLeft = center.dx - barW / 2;
    final barTop = center.dy - radius * 0.78;

    canvas.drawRect(
      Rect.fromLTWH(barLeft - 1.2, barTop - 1.2, barW + 2.4, barH + 5.8),
      Paint()..color = const Color(0xFF0A0D14),
    );
    canvas.drawRect(
      Rect.fromLTWH(barLeft, barTop, barW * hpRatio, barH),
      Paint()..color = team == 0 ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
    );
    if (shieldRatio > 0) {
      canvas.drawRect(
        Rect.fromLTWH(barLeft, barTop, (barW * shieldRatio).clamp(0.0, barW), barH),
        Paint()..color = const Color(0xFFF1F5F9).withValues(alpha: 0.90),
      );
    }
    for (int t = 1; t < 4; t++) {
      final tx = barLeft + barW * (t / 4.0);
      canvas.drawLine(
        Offset(tx, barTop),
        Offset(tx, barTop + barH),
        Paint()..color = const Color(0x55000000)..strokeWidth = 0.8,
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(barLeft, barTop + barH + 1.2, barW * manaRatio, 2.8),
      Paint()..color = const Color(0xFF38BDF8),
    );

    // Stars indicator
    final starColor = switch (starLevel) {
      3 => const Color(0xFFFACC15),
      2 => const Color(0xFFE2E8F0),
      _ => const Color(0xFFD97706),
    };
    final starPainter = TextPainter(
      text: TextSpan(
        text: '★' * starLevel,
        style: TextStyle(
          color: starColor,
          fontSize: math.max(8.5, radius * 0.3),
          fontWeight: FontWeight.w900,
          shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 2.5)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    starPainter.paint(canvas, Offset(center.dx - starPainter.width / 2, barTop - starPainter.height - 1));

    // Equipped 16x16 pixel item icons (including Thief's Gloves temp items!)
    final allIcons = [...itemIds.take(3), ...thiefTempItems.take(2)];
    if (allIcons.isNotEmpty) {
      final pipSize = math.max(8.5, radius * 0.30);
      final totalW = allIcons.length * (pipSize + 1.2);
      final startX = center.dx - totalW / 2;
      final py = center.dy + radius * 0.50;
      for (int i = 0; i < allIcons.length; i++) {
        final iid = allIcons[i];
        final isTemp = i >= itemIds.take(3).length;
        final rect = Rect.fromLTWH(startX + i * (pipSize + 1.2), py, pipSize, pipSize);
        canvas.drawRect(rect.inflate(0.8), Paint()..color = const Color(0xDD000000));
        final itemImg = PixelAssetCache.instance.getItem(iid);
        if (itemImg != null) {
          canvas.drawImageRect(
            itemImg,
            Rect.fromLTWH(0, 0, itemImg.width.toDouble(), itemImg.height.toDouble()),
            rect,
            Paint()
              ..filterQuality = FilterQuality.none
              ..color = isTemp ? const Color(0xBBFFFFFF) : const Color(0xFFFFFFFF),
          );
        }
      }
    }
  }

  void _paintEffects(Canvas canvas, HexLayout layout, List<VisualEffect> list) {
    for (final fx in list) {
      final center = layout.centerOfFloat(fx.row, fx.col);
      final alpha = (1.0 - fx.t).clamp(0.0, 1.0);
      final r = layout.radius * fx.radiusHex * (0.4 + fx.t * 0.95);

      switch (fx.type) {
        case VfxType.spinSlash:
          final startA = fx.t * math.pi * 4;
          for (int k = 0; k < 2; k++) {
            canvas.drawArc(
              Rect.fromCircle(center: center, radius: r),
              startA + k * math.pi,
              math.pi * 0.72,
              false,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 4.5
                ..color = fx.color.withValues(alpha: alpha * 0.85),
            );
          }
        case VfxType.laserBeam:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          canvas.drawLine(from, to, Paint()..color = fx.color.withValues(alpha: alpha * 0.45)..strokeWidth = 14);
          canvas.drawLine(from, to, Paint()..color = fx.color.withValues(alpha: alpha * 0.9)..strokeWidth = 7);
          canvas.drawLine(from, to, Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: alpha)..strokeWidth = 2.5);
        case VfxType.meteor:
          // Target reticle + falling orb
          canvas.drawCircle(center, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = fx.color.withValues(alpha: alpha * 0.85));
          final fallY = center.dy - (1.0 - fx.t) * 140;
          if (fx.t < 0.7) {
            canvas.drawCircle(Offset(center.dx, fallY), 12, Paint()..color = const Color(0xFFEF4444));
            canvas.drawCircle(Offset(center.dx, fallY), 7, Paint()..color = const Color(0xFFFEF08A));
          } else {
            canvas.drawCircle(center, r * 1.15, Paint()..color = fx.color.withValues(alpha: alpha * 0.65));
          }
        case VfxType.lightningArc:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row - 2, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          final path = Path()..moveTo(from.dx, from.dy);
          const segs = 5;
          for (int i = 1; i < segs; i++) {
            final pt = Offset.lerp(from, to, i / segs)!;
            final jitter = math.sin(i * 19 + animTime * 40) * 10;
            path.lineTo(pt.dx + jitter, pt.dy);
          }
          path.lineTo(to.dx, to.dy);
          canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 4.0..color = fx.color.withValues(alpha: alpha));
          canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.6..color = const Color(0xFFFFFFFF).withValues(alpha: alpha));
        case VfxType.iceNova:
          canvas.drawPath(
            layout.hexPath(center, scale: fx.radiusHex * (0.5 + fx.t * 0.8)),
            Paint()..style = PaintingStyle.stroke..strokeWidth = 3.5..color = const Color(0xFF67E8F9).withValues(alpha: alpha),
          );
        case VfxType.knockupCrack:
          for (int k = 0; k < 6; k++) {
            final ang = k * (math.pi / 3);
            canvas.drawLine(
              center,
              center + Offset(math.cos(ang) * r, math.sin(ang) * r * 0.7),
              Paint()..strokeWidth = 2.6..color = const Color(0xFFFACC15).withValues(alpha: alpha),
            );
          }
        case VfxType.dashTrail:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          canvas.drawLine(from, to, Paint()..strokeWidth = 6.0..color = fx.color.withValues(alpha: alpha * 0.6));
        case VfxType.starMerge:
          // Vertical golden pillar + expanding star particles!
          canvas.drawRect(
            Rect.fromLTWH(center.dx - 16 * (1 - fx.t * 0.5), center.dy - 90, 32 * (1 - fx.t * 0.5), 110),
            Paint()..color = fx.color.withValues(alpha: alpha * 0.5),
          );
          for (int k = 0; k < 8; k++) {
            final ang = k * (math.pi / 4) + fx.t * 2;
            final px = center.dx + math.cos(ang) * r;
            final py = center.dy + math.sin(ang) * r * 0.6;
            canvas.drawRect(Rect.fromCenter(center: Offset(px, py), width: 5, height: 5), Paint()..color = fx.color.withValues(alpha: alpha));
          }
        case VfxType.orbPop:
        case VfxType.eliminationBoom:
        case VfxType.goldSpark:
          canvas.drawCircle(center, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 3.5..color = fx.color.withValues(alpha: alpha));
          for (int k = 0; k < 6; k++) {
            final ang = k * (math.pi / 3);
            canvas.drawRect(
              Rect.fromCenter(center: center + Offset(math.cos(ang) * r, math.sin(ang) * r), width: 5, height: 5),
              Paint()..color = fx.color.withValues(alpha: alpha),
            );
          }
        default:
          canvas.drawCircle(
            center,
            r,
            Paint()
              ..color = fx.color.withValues(alpha: alpha * 0.68)
              ..style = fx.type == VfxType.burst ? PaintingStyle.fill : PaintingStyle.stroke
              ..strokeWidth = 3.5,
          );
      }
    }
  }

  void _paintProjectiles(Canvas canvas, HexLayout layout, CombatEngine engine) {
    for (final p in engine.projectiles) {
      final from = layout.centerOfFloat(p.fromRow, p.fromCol);
      final to = layout.centerOfFloat(p.toRow, p.toCol);
      final pos = Offset.lerp(from, to, p.progress.clamp(0.0, 1.0))!;
      final prevPos = Offset.lerp(from, to, (p.progress - 0.14).clamp(0.0, 1.0))!;
      canvas.drawLine(
        prevPos,
        pos,
        Paint()..color = p.color.withValues(alpha: 0.55)..strokeWidth = p.isSpell ? 4.0 : 2.2,
      );
      final sz = p.isSpell ? 7.5 : 4.8;
      canvas.drawRect(Rect.fromCenter(center: pos, width: sz * 1.4, height: sz * 1.4), Paint()..color = const Color(0xBB000000));
      canvas.drawRect(Rect.fromCenter(center: pos, width: sz, height: sz), Paint()..color = p.color);
    }
  }

  void _paintFloatingText(Canvas canvas, HexLayout layout, CombatEngine engine) {
    for (final ft in engine.floatingTexts) {
      final base = layout.centerOfFloat(ft.row, ft.col);
      final yOffset = -ft.t * layout.radius * 1.15;
      final alpha = (1.0 - ft.t * ft.t).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: ft.text,
          style: TextStyle(
            color: ft.color.withValues(alpha: alpha),
            fontSize: ft.isBig ? 14 : 11,
            fontWeight: FontWeight.w900,
            shadows: [Shadow(color: const Color(0xFF000000).withValues(alpha: alpha), blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(base.dx - tp.width / 2, base.dy - layout.radius * 0.7 + yOffset));
    }
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) => true;
}
