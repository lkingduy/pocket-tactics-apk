import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import '../data/champion_combat_profiles.dart';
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
  final List<TacticianDamagePopup> tacticianPopups;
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
    this.tacticianPopups = const [],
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
        final isSpot = (set.mechanic == SetMechanic.headliner ||
                set.features.hasElementalHexes ||
                set.features.hasGodsRealm) &&
            _isSpotlight(r, c);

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

    // 9. Curved Tactician Damage Bolts & Impact Popups!
    _paintDamageBolts(canvas, size);
    _paintTacticianPopups(canvas, size);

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
    final lunge = t.attackAnim > 0 ? math.sin(t.attackAnim * math.pi) : 0.0;
    final lungeDir = t.facingRight ? 1.0 : -1.0;
    final pos = Offset(
      (t.x + t.recoilX) * size.width + lungeDir * lunge * 9.0,
      (t.y + t.recoilY) * size.height + (isHuman ? -lunge * 6.0 : lunge * 6.0),
    );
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
            : t.animState == TacticianAnimState.attack
                ? lunge * 8.0
                : math.sin(animTime * 3.0) * 1.4;
    final sz = math.min(size.width, size.height) * 0.145;

    // Attack charging aura ring around firing Tactician
    if (t.attackAnim > 0.05 && t.animState != TacticianAnimState.eliminated) {
      final auraColor = isHuman ? const Color(0xFFFACC15) : const Color(0xFFEF4444);
      final auraR = sz * (0.58 + (1.0 - t.attackAnim) * 0.35);
      canvas.drawCircle(
        pos + Offset(0, -hop),
        auraR,
        Paint()..color = auraColor.withValues(alpha: t.attackAnim * 0.25),
      );
      canvas.drawCircle(
        pos + Offset(0, -hop),
        auraR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6 * t.attackAnim
          ..color = auraColor.withValues(alpha: t.attackAnim * 0.9),
      );
    }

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
      final scaleBoost = 1.0 + lunge * 0.16;
      final dst = Rect.fromCenter(
        center: pos + Offset(0, -hop),
        width: sz * scaleBoost,
        height: sz * scaleBoost,
      );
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
      } else if (t.attackAnim > 0.25) {
        paint.colorFilter = ColorFilter.mode(
          (isHuman ? const Color(0xFFFACC15) : const Color(0xFFFB923C))
              .withValues(alpha: t.attackAnim * 0.35),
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
    const bw = 44.0;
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
    final labelText = isHuman ? '${t.displayHp}' : '${t.name} • ${t.displayHp}';
    final tp = TextPainter(
      text: TextSpan(
        text: labelText,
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
      // Bright charging halo right before & during launch of the Tactician comet
      if (bolt.isTacticianBolt && bolt.progress > -0.15 && bolt.progress < 0.35) {
        final origin = Offset(bolt.fromX * size.width, bolt.fromY * size.height);
        final pulse = (1.0 - ((bolt.progress + 0.15) / 0.50)).clamp(0.0, 1.0);
        canvas.drawCircle(
          origin,
          12 + (1.0 - pulse) * 20,
          Paint()..color = bolt.color.withValues(alpha: pulse * 0.38),
        );
        canvas.drawCircle(
          origin,
          14 + (1.0 - pulse) * 22,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0 * pulse
            ..color = const Color(0xFFFFFFFF).withValues(alpha: pulse * 0.85),
        );
      }

      if (bolt.progress < 0) continue;
      final t = bolt.progress.clamp(0.0, 1.0);
      final tailStart = (t - 0.28).clamp(0.0, 1.0);

      // 6-segment tapering bezier comet beam trail
      const segs = 6;
      for (int i = 0; i < segs; i++) {
        final t0 = tailStart + (t - tailStart) * (i / segs);
        final t1 = tailStart + (t - tailStart) * ((i + 1) / segs);
        final frac = (i + 1) / segs;
        final p0 = bolt.pointAt(t0, size);
        final p1 = bolt.pointAt(t1, size);
        canvas.drawLine(
          p0,
          p1,
          Paint()
            ..color = bolt.color.withValues(alpha: frac * 0.36)
            ..strokeWidth = (bolt.isTacticianBolt ? 16.0 : 10.0) * frac
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          p0,
          p1,
          Paint()
            ..color = bolt.color.withValues(alpha: frac * 0.88)
            ..strokeWidth = (bolt.isTacticianBolt ? 8.0 : 4.8) * frac
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          p0,
          p1,
          Paint()
            ..color = const Color(0xFFFFFFFF).withValues(alpha: frac * 0.92)
            ..strokeWidth = (bolt.isTacticianBolt ? 3.2 : 1.8) * frac
            ..strokeCap = StrokeCap.round,
        );
      }

      final cur = bolt.pointAt(t, size);
      // Glowing orb head
      canvas.drawCircle(
        cur,
        bolt.isTacticianBolt ? 13.5 : 8.5,
        Paint()..color = bolt.color.withValues(alpha: 0.42),
      );
      canvas.drawCircle(
        cur,
        bolt.isTacticianBolt ? 8.0 : 5.2,
        Paint()..color = bolt.color,
      );
      canvas.drawCircle(
        cur,
        bolt.isTacticianBolt ? 4.5 : 2.8,
        Paint()..color = const Color(0xFFFFFFFF),
      );
      // Trailing pixel sparkles
      for (int s = 1; s <= 3; s++) {
        final st = (t - s * 0.06).clamp(0.0, 1.0);
        final sp = bolt.pointAt(st, size) +
            Offset(
              math.sin(animTime * 28 + s * 2.1) * 5.0,
              math.cos(animTime * 24 + s * 1.7) * 5.0,
            );
        final sz = bolt.isTacticianBolt ? 4.0 : 3.0;
        canvas.drawRect(
          Rect.fromCenter(center: sp, width: sz, height: sz),
          Paint()..color = const Color(0xFFFFFFFF).withValues(alpha: 0.85 - s * 0.2),
        );
      }
    }
  }

  void _paintTacticianPopups(Canvas canvas, Size size) {
    for (final pop in tacticianPopups) {
      if (pop.done) continue;
      final t = (pop.age / pop.duration).clamp(0.0, 1.0);
      final alpha = (1.0 - math.pow(t, 2).toDouble()).clamp(0.0, 1.0);
      final pos = Offset(pop.x * size.width, pop.y * size.height - t * 34.0);
      final scale = t < 0.16 ? 1.35 - t * 1.8 : 1.0;

      final text = '-${pop.damage}';
      final strokeTp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 16 * scale,
            fontWeight: FontWeight.w900,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.2
              ..color = const Color(0xFF000000).withValues(alpha: alpha),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final fillTp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 16 * scale,
            fontWeight: FontWeight.w900,
            color: pop.color.withValues(alpha: alpha),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final drawAt = Offset(pos.dx - fillTp.width / 2, pos.dy - fillTp.height / 2);
      strokeTp.paint(canvas, drawAt);
      fillTp.paint(canvas, drawAt);
    }
  }

  void _paintCraftPreview(Canvas canvas, HexLayout layout, UnitInstance target, String itemId) {
    final (result, canEquip) = ShopManager.previewEquipResult(target, itemId);
    if (!canEquip || result == null) return;
    final center = layout.centerOf(target.boardRow!.toDouble(), target.boardCol!.toDouble());
    final champName = set.getChampion(target.championId)?.name ?? '';
    final String label;
    final Color borderColor;
    if (result.isConsumable) {
      borderColor = result.color;
      label = switch (result.id) {
        'duplicator' => '→ Nhân bản $champName!',
        'reforger' => '→ Rèn lại ${target.itemIds.length} đồ',
        'remover' => '→ Gỡ ${target.itemIds.length} đồ',
        _ => '→ ${result.name}',
      };
    } else {
      borderColor = const Color(0xFFFACC15);
      label = '→ ${ItemsData.displayNameFor(result.id, set)}';
    }
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: borderColor,
          fontSize: 10,
          fontWeight: FontWeight.w900,
        ),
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
        ..color = borderColor,
    );
    tp.paint(canvas, Offset(box.left + 7, box.top + 4));
  }

  void _paintAmbientParticles(Canvas canvas, Size size) {
    final pColor = switch (set.mechanic) {
      SetMechanic.chosen => const Color(0xFFF9A8D4),
      SetMechanic.augments => const Color(0xFF67E8F9),
      SetMechanic.dragons => const Color(0xFFFB923C),
      SetMechanic.headliner => const Color(0xFFE879F9),
      _ => set.primaryColor,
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

      // Render fading dash/blink afterimages behind moving unit
      if (u.afterimageTimer > 0.05) {
        final sprite = u.pveSpriteKey != null
            ? PixelAssetCache.instance.getPve(u.pveSpriteKey!)
            : PixelAssetCache.instance.getChibi(u.championId);
        if (sprite != null) {
          final ghostCol = u.combatProfile.element.primary;
          final starScale = (u.cost >= 8 || (u.spriteArchetype == 'dragon' && !u.isPvE))
              ? 1.56
              : (u.starLevel == 3 ? 1.44 : u.starLevel == 2 ? 1.32 : 1.24);
          final gSize = layout.radius * u.modelScale * depthScale * starScale * 1.12;
          for (int g = 0; g < 2; g++) {
            final frac = g == 0 ? 0.25 : 0.60;
            final gr = u.dashFromRow + (u.visualRow - u.dashFromRow) * frac;
            final gc = u.dashFromCol + (u.visualCol - u.dashFromCol) * frac;
            final gPos = layout.centerOfFloat(gr, gc);
            final gAlpha = (u.afterimageTimer * (g == 0 ? 0.28 : 0.44)).clamp(0.0, 0.55);
            final dst = Rect.fromCenter(center: gPos, width: gSize, height: gSize);
            canvas.save();
            if (!u.facingRight) {
              canvas.translate(gPos.dx, gPos.dy);
              canvas.scale(-1, 1);
              canvas.translate(-gPos.dx, -gPos.dy);
            }
            canvas.drawImageRect(
              sprite,
              Rect.fromLTWH(0, 0, sprite.width.toDouble(), sprite.height.toDouble()),
              dst,
              Paint()
                ..filterQuality = FilterQuality.none
                ..colorFilter = ColorFilter.mode(
                  ghostCol.withValues(alpha: gAlpha),
                  BlendMode.srcIn,
                ),
            );
            canvas.restore();
          }
        }
      }

      double bob = 0;
      double squashX = 1.0;
      double squashY = 1.0;
      double tilt = 0.0;
      double spinScaleX = 1.0;
      double extraOffsetX = 0.0;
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
          final side = u.attackSide;
          switch (u.combatProfile.attackStyle) {
            case AttackStyle.swordSlash:
              tilt = dir * swing * 0.28 * side;
              squashX = 1.0 + swing * 0.16;
              squashY = 1.0 - swing * 0.08;
            case AttackStyle.heavySlam:
              bob = -math.sin(u.attackAnim * math.pi * 0.85) * 9.0;
              tilt = dir * (u.attackAnim > 0.45 ? -0.22 : 0.34);
              squashX = 1.0 + (u.attackAnim < 0.45 ? swing * 0.20 : -0.06);
              squashY = 1.0 + (u.attackAnim >= 0.45 ? 0.14 : -swing * 0.16);
            case AttackStyle.twinDagger:
              tilt = dir * swing * 0.32;
              extraOffsetX = dir * swing * 4.0;
              squashX = 1.0 + swing * 0.18;
              squashY = 1.0 - swing * 0.12;
            case AttackStyle.spearThrust:
              tilt = dir * swing * 0.14;
              extraOffsetX = dir * swing * 6.0;
              squashX = 1.0 + swing * 0.22;
              squashY = 1.0 - swing * 0.10;
            case AttackStyle.brawlerPunch:
              tilt = dir * swing * 0.22 * side;
              extraOffsetX = dir * swing * 4.5;
              squashX = 1.0 + swing * 0.14;
              squashY = 1.0 - swing * 0.06;
            case AttackStyle.beastClaw:
              bob = -swing * 5.0;
              tilt = dir * swing * 0.30;
              squashX = 1.0 + swing * 0.18;
              squashY = 1.0 - swing * 0.10;
            case AttackStyle.bowArrow:
              // Crisp draw-and-release pullback
              tilt = -dir * swing * 0.14;
              squashX = 1.0 - swing * 0.10;
              squashY = 1.0 + swing * 0.08;
            case AttackStyle.gunBullet:
              // Sharp muzzle kickback
              tilt = -dir * swing * 0.18;
              extraOffsetX = -dir * swing * 3.5;
              squashX = 1.0 - swing * 0.08;
              squashY = 1.0 + swing * 0.06;
            case AttackStyle.thrownBlade:
              tilt = dir * swing * 0.26 * side;
              squashX = 1.0 + swing * 0.10;
              squashY = 1.0 - swing * 0.06;
            case AttackStyle.magicOrb:
              bob = -swing * 4.5;
              squashX = 1.0 - swing * 0.06;
              squashY = 1.0 + swing * 0.12;
            case AttackStyle.musicWave:
              bob = -swing * 4.0;
              tilt = math.sin(u.attackAnim * math.pi * 2) * 0.12;
              squashX = 1.0 + swing * 0.08;
              squashY = 1.0 + swing * 0.06;
            case AttackStyle.dragonBreath:
              bob = -swing * 6.0;
              tilt = dir * swing * 0.20;
              squashX = 1.0 + swing * 0.14;
              squashY = 1.0 + swing * 0.10;
          }
        case UnitAnimState.cast:
          final castP = math.sin(u.castAnim * math.pi);
          switch (u.combatProfile.castMotion) {
            case CastMotion.spin:
              // 2.5D horizontal spin illusion without flipping sprite upside-down
              final c = math.cos(u.spinAngle);
              spinScaleX = c.abs().clamp(0.18, 1.0) * (c < 0 ? -1.0 : 1.0);
              tilt = math.sin(u.spinAngle) * 0.10;
              bob = -3.0 - math.sin(u.spinAngle * 2).abs() * 3.0;
            case CastMotion.leapSlam:
              // Airborne stretch on ascent, heavy squash near impact
              final ascending = u.castAnim > 0.4;
              squashX = ascending ? 0.90 : 1.24;
              squashY = ascending ? 1.18 : 0.80;
              tilt = dir * (ascending ? -0.16 : 0.26);
            case CastMotion.blinkBackstab:
              tilt = dir * castP * 0.34;
              squashX = 1.0 + castP * 0.22;
              squashY = 1.0 - castP * 0.14;
            case CastMotion.dashThrough:
              tilt = dir * castP * 0.30;
              extraOffsetX = dir * castP * 5.0;
              squashX = 1.0 + castP * 0.20;
              squashY = 1.0 - castP * 0.10;
            case CastMotion.channelBeam:
              extraOffsetX = math.sin(animTime * 48) * 1.4 * castP;
              tilt = -dir * castP * 0.08;
              squashX = 1.0 + castP * 0.12;
              squashY = 1.0 + castP * 0.12;
            case CastMotion.channelVolley:
              extraOffsetX = -dir * (0.5 + 0.5 * math.sin(animTime * 36)) * 2.5;
              tilt = -dir * 0.12 * castP;
              squashX = 1.0 + castP * 0.08;
              squashY = 1.0 + castP * 0.08;
            case CastMotion.channelSky:
              squashX = 1.0 + castP * 0.14;
              squashY = 1.0 + castP * 0.18;
            case CastMotion.fortifyRoar:
              squashX = 1.0 + castP * 0.20;
              squashY = 1.0 + castP * 0.20;
              bob = -castP * 4.0;
            case CastMotion.sanctuaryPulse:
              squashX = 1.0 + castP * 0.12;
              squashY = 1.0 + castP * 0.16;
          }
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

      final totalJump = u.hopHeight + u.knockupHeight + u.castJumpHeight;
      final shadowPos = layout.centerOfFloat(u.visualRow, u.visualCol) +
          Offset(u.lungeOffsetX + u.recoilOffsetX, u.lungeOffsetY);
      final center = shadowPos + Offset(extraOffsetX, bob - totalJump);

      _drawUnitToken(
        canvas,
        center: center,
        shadowCenter: shadowPos,
        jumpHeight: totalJump,
        championId: u.championId,
        pveSpriteKey: u.pveSpriteKey,
        radius: layout.radius * u.modelScale * depthScale,
        archetype: u.spriteArchetype,
        primary: u.primaryColor,
        secondary: u.secondaryColor,
        accent: u.combatProfile.element.primary,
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
        squashX: squashX * spinScaleX,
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
    Offset? shadowCenter,
    double jumpHeight = 0.0,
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
    final pulse = 1.0 + attackAnim * 0.06 + castAnim * 0.08;
    final drawSize = radius * starScale * pulse;
    final isDead = animState == UnitAnimState.death;
    final alpha = isDead ? (1.0 - deathProgress).clamp(0.0, 1.0) : 1.0;

    // Ground shadow & team ring (shrinks slightly when jumping/knocked up)
    if (!isDead) {
      final sc = shadowCenter ?? center;
      final shadowScale = (1.0 - jumpHeight * 0.012).clamp(0.55, 1.0);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(sc.dx, sc.dy + radius * 0.46),
          width: radius * 1.15 * shadowScale,
          height: radius * 0.34 * shadowScale,
        ),
        Paint()..color = const Color(0x99000000),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(sc.dx, sc.dy + radius * 0.46),
          width: radius * 1.22,
          height: radius * 0.38,
        ),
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
      final sc = shadowCenter ?? center;
      final auraR = radius * (0.75 + (1.0 - castAnim) * 0.85);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(sc.dx, sc.dy + radius * 0.42),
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

    // Apply anchored bottom-pivot animation transform (squash, stretch, spin, tilt, flip, death tumble)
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
          accent.withValues(alpha: (castFlash * 0.50).clamp(0.0, 0.85)),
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
      final sec = fx.secondaryColor ?? const Color(0xFFFFFFFF);

      switch (fx.type) {
        case VfxType.spinSlash:
          final startA = fx.t * math.pi * 5;
          for (int k = 0; k < 3; k++) {
            canvas.drawArc(
              Rect.fromCircle(center: center, radius: r),
              startA + k * (2 * math.pi / 3),
              math.pi * 0.48,
              false,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 4.6
                ..color = fx.color.withValues(alpha: alpha * 0.9),
            );
            canvas.drawArc(
              Rect.fromCircle(center: center, radius: r * 0.92),
              startA + k * (2 * math.pi / 3) + 0.08,
              math.pi * 0.36,
              false,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1.8
                ..color = sec.withValues(alpha: alpha),
            );
          }

        case VfxType.laserBeam:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          final w = (1.0 - fx.t * 0.45);
          canvas.drawLine(from, to,
              Paint()..color = fx.color.withValues(alpha: alpha * 0.38)..strokeWidth = 22 * w..strokeCap = StrokeCap.round);
          canvas.drawLine(from, to,
              Paint()..color = fx.color.withValues(alpha: alpha * 0.88)..strokeWidth = 11 * w..strokeCap = StrokeCap.round);
          canvas.drawLine(from, to,
              Paint()..color = sec.withValues(alpha: alpha)..strokeWidth = 4.2 * w..strokeCap = StrokeCap.round);

        case VfxType.meteor:
          canvas.drawCircle(
            center,
            layout.radius * fx.radiusHex,
            Paint()..style = PaintingStyle.stroke..strokeWidth = 2.4..color = fx.color.withValues(alpha: alpha * 0.85),
          );
          final fallY = center.dy - (1.0 - (fx.t / 0.65).clamp(0.0, 1.0)) * 155;
          if (fx.t < 0.65) {
            // Trail
            canvas.drawLine(
              Offset(center.dx, fallY - 26),
              Offset(center.dx, fallY),
              Paint()..color = fx.color.withValues(alpha: 0.7)..strokeWidth = 8,
            );
            canvas.drawRect(Rect.fromCenter(center: Offset(center.dx, fallY), width: 22, height: 22), Paint()..color = sec);
            canvas.drawRect(Rect.fromCenter(center: Offset(center.dx, fallY), width: 15, height: 15), Paint()..color = fx.color);
            canvas.drawRect(Rect.fromCenter(center: Offset(center.dx, fallY), width: 8, height: 8), Paint()..color = const Color(0xFFFFFFFF));
          } else {
            canvas.drawCircle(center, r * 1.15, Paint()..color = fx.color.withValues(alpha: alpha * 0.68));
            canvas.drawCircle(center, r * 0.7, Paint()..color = sec.withValues(alpha: alpha * 0.7));
          }

        case VfxType.lightningArc:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row - 2, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          final path = Path()..moveTo(from.dx, from.dy);
          const segs = 6;
          for (int i = 1; i < segs; i++) {
            final pt = Offset.lerp(from, to, i / segs)!;
            final jitter = math.sin(i * 19 + animTime * 45) * 10;
            path.lineTo(pt.dx + jitter, pt.dy + math.cos(i * 13) * 4);
          }
          path.lineTo(to.dx, to.dy);
          canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 4.6..color = fx.color.withValues(alpha: alpha));
          canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.8..color = sec.withValues(alpha: alpha));

        case VfxType.iceNova:
          canvas.drawPath(
            layout.hexPath(center, scale: fx.radiusHex * (0.45 + fx.t * 0.85)),
            Paint()..style = PaintingStyle.stroke..strokeWidth = 3.5..color = fx.color.withValues(alpha: alpha),
          );
          for (int k = 0; k < 6; k++) {
            final a = k * (math.pi / 3) + 0.2;
            final shardPos = center + Offset(math.cos(a) * r * 0.78, math.sin(a) * r * 0.56);
            canvas.drawRect(
              Rect.fromCenter(center: shardPos, width: 6, height: 6),
              Paint()..color = sec.withValues(alpha: alpha),
            );
          }

        case VfxType.knockupCrack:
          for (int k = 0; k < 6; k++) {
            final ang = k * (math.pi / 3);
            canvas.drawLine(
              center,
              center + Offset(math.cos(ang) * r, math.sin(ang) * r * 0.7),
              Paint()..strokeWidth = 2.8..color = fx.color.withValues(alpha: alpha),
            );
          }

        case VfxType.dashTrail:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          canvas.drawLine(from, to, Paint()..strokeWidth = 7.0..color = fx.color.withValues(alpha: alpha * 0.55));
          canvas.drawLine(from, to, Paint()..strokeWidth = 2.4..color = sec.withValues(alpha: alpha * 0.8));

        case VfxType.starMerge:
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

        // --- NEW STYLE-SPECIFIC ATTACK & SIGNATURE VFX ---
        case VfxType.swordArc:
          final slashR = layout.radius * fx.radiusHex * (0.7 + fx.t * 0.45);
          canvas.drawArc(
            Rect.fromCircle(center: center, radius: slashR),
            fx.angle - math.pi * 0.48,
            math.pi * 0.96,
            false,
            Paint()..style = PaintingStyle.stroke..strokeWidth = 5.5 * alpha..strokeCap = StrokeCap.round..color = fx.color.withValues(alpha: alpha),
          );
          canvas.drawArc(
            Rect.fromCircle(center: center, radius: slashR * 0.90),
            fx.angle - math.pi * 0.38,
            math.pi * 0.76,
            false,
            Paint()..style = PaintingStyle.stroke..strokeWidth = 2.2 * alpha..color = sec.withValues(alpha: alpha),
          );

        case VfxType.heavyCrack:
          final cr = layout.radius * fx.radiusHex * (0.55 + fx.t * 0.55);
          canvas.drawOval(
            Rect.fromCenter(center: center, width: cr * 2.0, height: cr * 1.15),
            Paint()..style = PaintingStyle.stroke..strokeWidth = 3.2 * alpha..color = fx.color.withValues(alpha: alpha * 0.85),
          );
          for (int k = 0; k < 7; k++) {
            final a = k * (2 * math.pi / 7) + fx.angle;
            final p1 = center + Offset(math.cos(a) * cr * 0.35, math.sin(a) * cr * 0.2);
            final p2 = center + Offset(math.cos(a + 0.14) * cr * 1.05, math.sin(a + 0.14) * cr * 0.65);
            canvas.drawLine(p1, p2, Paint()..strokeWidth = 2.6..color = sec.withValues(alpha: alpha));
          }
          // Pixel rubble dust chunks
          for (int k = 0; k < 4; k++) {
            final a = k * 1.6 + 0.4;
            final px = center.dx + math.cos(a) * cr * (0.5 + fx.t * 0.6);
            final py = center.dy - fx.t * 16 + math.sin(a) * 6;
            canvas.drawRect(Rect.fromCenter(center: Offset(px, py), width: 4.5, height: 4.5), Paint()..color = fx.color.withValues(alpha: alpha));
          }

        case VfxType.daggerCross:
          final len = layout.radius * fx.radiusHex * (0.55 + fx.t * 0.5);
          final p = Paint()..strokeWidth = 4.2 * alpha..strokeCap = StrokeCap.square..color = fx.color.withValues(alpha: alpha);
          final pc = Paint()..strokeWidth = 1.8 * alpha..color = sec.withValues(alpha: alpha);
          final d1 = Offset(math.cos(fx.angle + 0.78) * len, math.sin(fx.angle + 0.78) * len);
          final d2 = Offset(math.cos(fx.angle - 0.78) * len, math.sin(fx.angle - 0.78) * len);
          canvas.drawLine(center - d1, center + d1, p);
          canvas.drawLine(center - d1, center + d1, pc);
          canvas.drawLine(center - d2, center + d2, p);
          canvas.drawLine(center - d2, center + d2, pc);

        case VfxType.spearPierce:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          canvas.drawLine(from, to, Paint()..strokeWidth = 5.0 * alpha..color = fx.color.withValues(alpha: alpha));
          canvas.drawLine(from, to, Paint()..strokeWidth = 2.0 * alpha..color = sec.withValues(alpha: alpha));
          canvas.drawRect(Rect.fromCenter(center: to, width: 7 * alpha + 2, height: 7 * alpha + 2), Paint()..color = sec.withValues(alpha: alpha));

        case VfxType.punchShock:
          final pr = layout.radius * fx.radiusHex * (0.35 + fx.t * 0.95);
          canvas.drawCircle(center, pr, Paint()..style = PaintingStyle.stroke..strokeWidth = 4.0 * alpha..color = fx.color.withValues(alpha: alpha));
          for (int k = 0; k < 5; k++) {
            final a = fx.angle + (k - 2) * 0.35;
            final p1 = center + Offset(math.cos(a) * pr * 0.55, math.sin(a) * pr * 0.55);
            final p2 = center + Offset(math.cos(a) * pr * 1.15, math.sin(a) * pr * 1.15);
            canvas.drawLine(p1, p2, Paint()..strokeWidth = 2.2..color = sec.withValues(alpha: alpha));
          }

        case VfxType.clawRake:
          final len = layout.radius * fx.radiusHex * 0.95;
          final dir = Offset(math.cos(fx.angle), math.sin(fx.angle));
          final perp = Offset(-dir.dy, dir.dx);
          for (int s = -1; s <= 1; s++) {
            final off = perp * (s * 6.5);
            canvas.drawLine(
              center - dir * (len * 0.55) + off,
              center + dir * (len * 0.65) + off,
              Paint()..strokeWidth = 3.2 * alpha..color = fx.color.withValues(alpha: alpha),
            );
            canvas.drawLine(
              center - dir * (len * 0.45) + off,
              center + dir * (len * 0.55) + off,
              Paint()..strokeWidth = 1.4 * alpha..color = sec.withValues(alpha: alpha),
            );
          }

        case VfxType.muzzleFlash:
          final sz = layout.radius * fx.radiusHex * (1.2 - fx.t * 0.5);
          canvas.drawRect(Rect.fromCenter(center: center, width: sz * 1.5, height: sz * 0.6), Paint()..color = fx.color.withValues(alpha: alpha));
          canvas.drawRect(Rect.fromCenter(center: center, width: sz * 0.7, height: sz * 1.4), Paint()..color = fx.color.withValues(alpha: alpha));
          canvas.drawRect(Rect.fromCenter(center: center, width: sz * 0.65, height: sz * 0.65), Paint()..color = sec.withValues(alpha: alpha));

        case VfxType.hookChain:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          final reach = fx.t < 0.45 ? (fx.t / 0.45) : (1.0 - (fx.t - 0.45) / 0.55).clamp(0.0, 1.0);
          final tip = Offset.lerp(from, to, reach)!;
          canvas.drawLine(from, tip, Paint()..strokeWidth = 2.8..color = fx.color.withValues(alpha: 0.9));
          // Chain links
          const links = 7;
          for (int i = 1; i < links; i++) {
            final pt = Offset.lerp(from, tip, i / links)!;
            canvas.drawRect(Rect.fromCenter(center: pt, width: 5, height: 5), Paint()..color = sec);
          }
          // Claw head
          canvas.drawRect(Rect.fromCenter(center: tip, width: 11, height: 11), Paint()..color = fx.color);
          canvas.drawRect(Rect.fromCenter(center: tip, width: 5, height: 5), Paint()..color = sec);

        case VfxType.sniperLine:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          canvas.drawLine(from, to, Paint()..strokeWidth = 2.0..color = fx.color.withValues(alpha: 0.75 + 0.25 * math.sin(animTime * 40)));
          // Pixel crosshair reticle at target
          canvas.drawCircle(to, 11 * (1.0 - fx.t * 0.35), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.8..color = fx.color);
          canvas.drawLine(to + const Offset(-14, 0), to + const Offset(14, 0), Paint()..strokeWidth = 1.4..color = sec);
          canvas.drawLine(to + const Offset(0, -14), to + const Offset(0, 14), Paint()..strokeWidth = 1.4..color = sec);

        case VfxType.coneBarrage:
        case VfxType.dragonCone:
          final isDragon = fx.type == VfxType.dragonCone;
          final coneLen = layout.radius * fx.radiusHex * (isDragon ? (0.65 + fx.t * 0.5) : 0.95);
          final halfSpread = isDragon ? 0.62 : 0.50;
          final path = Path()
            ..moveTo(center.dx, center.dy)
            ..lineTo(
              center.dx + math.cos(fx.angle - halfSpread) * coneLen,
              center.dy + math.sin(fx.angle - halfSpread) * coneLen,
            )
            ..lineTo(
              center.dx + math.cos(fx.angle + halfSpread) * coneLen,
              center.dy + math.sin(fx.angle + halfSpread) * coneLen,
            )
            ..close();
          canvas.drawPath(path, Paint()..color = fx.color.withValues(alpha: alpha * (isDragon ? 0.52 : 0.38)));
          canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.0..color = sec.withValues(alpha: alpha * 0.85));
          // Animated spray sparks inside cone
          for (int k = 0; k < 6; k++) {
            final frac = ((fx.t * 1.4 + k * 0.17) % 1.0);
            final a = fx.angle + (k - 2.5) * (halfSpread * 0.36);
            final sp = center + Offset(math.cos(a) * coneLen * frac, math.sin(a) * coneLen * frac);
            canvas.drawRect(Rect.fromCenter(center: sp, width: 6, height: 6), Paint()..color = sec.withValues(alpha: alpha));
          }

        case VfxType.tornadoWave:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          final cur = Offset.lerp(from, to, fx.t)!;
          for (int ring = 0; ring < 3; ring++) {
            final ry = cur.dy - ring * 9.0;
            final rw = layout.radius * (0.45 + ring * 0.28);
            final wobble = math.sin(animTime * 28 + ring * 1.8) * 5.0;
            canvas.drawOval(
              Rect.fromCenter(center: Offset(cur.dx + wobble, ry), width: rw * 2, height: rw * 0.55),
              Paint()..style = PaintingStyle.stroke..strokeWidth = 3.2..color = (ring.isEven ? fx.color : sec).withValues(alpha: alpha),
            );
          }

        case VfxType.executeMark:
          final er = layout.radius * fx.radiusHex * (0.95 - fx.t * 0.25);
          final p = Paint()..strokeWidth = 5.0 * alpha..color = fx.color.withValues(alpha: alpha);
          final pCore = Paint()..strokeWidth = 2.0 * alpha..color = sec.withValues(alpha: alpha);
          canvas.drawLine(center + Offset(-er, -er), center + Offset(er, er), p);
          canvas.drawLine(center + Offset(er, -er), center + Offset(-er, er), p);
          canvas.drawLine(center + Offset(-er * 0.85, -er * 0.85), center + Offset(er * 0.85, er * 0.85), pCore);
          canvas.drawLine(center + Offset(er * 0.85, -er * 0.85), center + Offset(-er * 0.85, er * 0.85), pCore);

        case VfxType.shadowClone:
          final sc = layout.radius * fx.radiusHex * 0.9;
          canvas.drawOval(
            Rect.fromCenter(center: center + Offset(0, sc * 0.45), width: sc * 1.4, height: sc * 0.45),
            Paint()..color = sec.withValues(alpha: alpha * 0.75),
          );
          canvas.drawRect(Rect.fromCenter(center: center, width: sc * 0.7, height: sc * 1.15), Paint()..color = sec.withValues(alpha: alpha * 0.65));
          canvas.drawRect(Rect.fromCenter(center: center - Offset(0, sc * 0.5), width: sc * 0.5, height: sc * 0.5), Paint()..color = fx.color.withValues(alpha: alpha * 0.6));

        case VfxType.timeDome:
          final tr = layout.radius * fx.radiusHex;
          canvas.drawCircle(center, tr, Paint()..color = fx.color.withValues(alpha: alpha * 0.16));
          canvas.drawCircle(center, tr, Paint()..style = PaintingStyle.stroke..strokeWidth = 3.0..color = fx.color.withValues(alpha: alpha));
          // Rotating clock hands
          final hAng = fx.t * math.pi * 4;
          canvas.drawLine(center, center + Offset(math.cos(hAng) * tr * 0.75, math.sin(hAng) * tr * 0.75), Paint()..strokeWidth = 2.6..color = sec.withValues(alpha: alpha));
          canvas.drawLine(center, center + Offset(math.cos(hAng * 0.25) * tr * 0.48, math.sin(hAng * 0.25) * tr * 0.48), Paint()..strokeWidth = 3.2..color = fx.color.withValues(alpha: alpha));

        case VfxType.skyPillar:
          final pw = layout.radius * 0.78 * (1.0 - fx.t * 0.45);
          canvas.drawRect(
            Rect.fromLTWH(center.dx - pw, center.dy - 210, pw * 2, 224),
            Paint()..color = fx.color.withValues(alpha: alpha * 0.55),
          );
          canvas.drawRect(
            Rect.fromLTWH(center.dx - pw * 0.45, center.dy - 210, pw * 0.9, 224),
            Paint()..color = sec.withValues(alpha: alpha * 0.9),
          );
          canvas.drawOval(
            Rect.fromCenter(center: center + const Offset(0, 8), width: pw * 2.8, height: pw * 0.9),
            Paint()..style = PaintingStyle.stroke..strokeWidth = 2.6..color = fx.color.withValues(alpha: alpha),
          );

        case VfxType.runeCircle:
          final rr = layout.radius * fx.radiusHex * (0.75 + fx.t * 0.35);
          canvas.save();
          canvas.translate(center.dx, center.dy + layout.radius * 0.35);
          canvas.scale(1.0, 0.48);
          canvas.rotate(fx.t * math.pi * 1.5);
          canvas.drawCircle(Offset.zero, rr, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.8..color = fx.color.withValues(alpha: alpha));
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: rr * 1.35, height: rr * 1.35), Paint()..style = PaintingStyle.stroke..strokeWidth = 2.0..color = sec.withValues(alpha: alpha * 0.85));
          canvas.restore();

        case VfxType.musicPulse:
          final mr = layout.radius * fx.radiusHex * (0.4 + fx.t * 0.8);
          canvas.drawCircle(center, mr, Paint()..style = PaintingStyle.stroke..strokeWidth = 3.2..color = fx.color.withValues(alpha: alpha));
          for (int k = 0; k < 4; k++) {
            final a = k * (math.pi / 2) + fx.t * 2.4;
            final np = center + Offset(math.cos(a) * mr, math.sin(a) * mr * 0.7 - fx.t * 14);
            canvas.drawRect(Rect.fromCenter(center: np, width: 5, height: 7), Paint()..color = sec.withValues(alpha: alpha));
            canvas.drawRect(Rect.fromLTWH(np.dx + 2, np.dy - 6, 2, 7), Paint()..color = fx.color.withValues(alpha: alpha));
          }

        case VfxType.hexShield:
          canvas.drawPath(
            layout.hexPath(center, scale: fx.radiusHex * (0.85 + fx.t * 0.25)),
            Paint()..color = fx.color.withValues(alpha: alpha * 0.24),
          );
          canvas.drawPath(
            layout.hexPath(center, scale: fx.radiusHex * (0.85 + fx.t * 0.25)),
            Paint()..style = PaintingStyle.stroke..strokeWidth = 3.2..color = sec.withValues(alpha: alpha),
          );

        case VfxType.groundScorch:
          final sr = layout.radius * fx.radiusHex * (0.55 + fx.t * 0.5);
          canvas.drawOval(
            Rect.fromCenter(center: center + const Offset(0, 6), width: sr * 2.1, height: sr * 1.15),
            Paint()..color = fx.color.withValues(alpha: alpha * 0.45),
          );
          for (int k = 0; k < 5; k++) {
            final a = k * 1.25 + fx.t * 2;
            final fp = center + Offset(math.cos(a) * sr * 0.65, math.sin(a) * sr * 0.35 - fx.t * 18);
            canvas.drawRect(Rect.fromCenter(center: fp, width: 5.5, height: 7.5), Paint()..color = sec.withValues(alpha: alpha));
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
      final prog = p.progress.clamp(0.0, 1.0);
      final pos = Offset.lerp(from, to, prog)!;
      final prevPos = Offset.lerp(from, to, (prog - 0.14).clamp(0.0, 1.0))!;
      final ang = math.atan2(to.dy - from.dy, to.dx - from.dx);
      final core = p.element.core;
      final sc = p.scale;

      // Subtle motion trail
      canvas.drawLine(
        prevPos,
        pos,
        Paint()
          ..color = p.color.withValues(alpha: p.isSpell ? 0.55 : 0.42)
          ..strokeWidth = (p.isSpell ? 4.2 : 2.2) * sc,
      );

      canvas.save();
      canvas.translate(pos.dx, pos.dy);

      switch (p.style) {
        case ProjectileStyle.arrow:
          canvas.rotate(ang);
          // Wooden/ice shaft
          canvas.drawRect(Rect.fromLTWH(-10 * sc, -1.3 * sc, 18 * sc, 2.6 * sc), Paint()..color = p.color);
          // Glowing arrowhead
          canvas.drawRect(Rect.fromLTWH(5 * sc, -3.2 * sc, 5 * sc, 6.4 * sc), Paint()..color = core);
          // Fletching tail
          canvas.drawRect(Rect.fromLTWH(-12 * sc, -3.0 * sc, 4 * sc, 6.0 * sc), Paint()..color = core.withValues(alpha: 0.85));

        case ProjectileStyle.bullet:
          canvas.rotate(ang);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 11 * sc, height: 3.6 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromCenter(center: Offset(2.5 * sc, 0), width: 4.5 * sc, height: 2.2 * sc), Paint()..color = const Color(0xFFFFFFFF));

        case ProjectileStyle.rocket:
          canvas.rotate(ang);
          // Smoke puff behind rocket
          canvas.drawRect(Rect.fromCenter(center: Offset(-11 * sc, 0), width: 6 * sc, height: 6 * sc), Paint()..color = const Color(0xAA94A3B8));
          // Body
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 14 * sc, height: 6.5 * sc), Paint()..color = const Color(0xFF334155));
          // Warhead nose
          canvas.drawRect(Rect.fromLTWH(4 * sc, -3.5 * sc, 5 * sc, 7.0 * sc), Paint()..color = p.color);
          // Flame exhaust
          canvas.drawRect(Rect.fromLTWH(-9 * sc, -2.5 * sc, 4 * sc, 5.0 * sc), Paint()..color = const Color(0xFFFEF08A));

        case ProjectileStyle.card:
          canvas.rotate(p.spinPhase);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 10 * sc, height: 13 * sc), Paint()..color = const Color(0xFF0F172A));
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 8 * sc, height: 11 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 4 * sc, height: 4 * sc), Paint()..color = const Color(0xFFFFFFFF));

        case ProjectileStyle.blade:
          canvas.rotate(p.spinPhase * 1.4);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 14 * sc, height: 3.4 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 3.4 * sc, height: 14 * sc), Paint()..color = core);

        case ProjectileStyle.spear:
          canvas.rotate(ang);
          canvas.drawRect(Rect.fromLTWH(-12 * sc, -1.6 * sc, 20 * sc, 3.2 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromLTWH(6 * sc, -3.8 * sc, 7 * sc, 7.6 * sc), Paint()..color = core);

        case ProjectileStyle.musicNote:
          canvas.drawRect(Rect.fromCenter(center: Offset(-2 * sc, 2 * sc), width: 6 * sc, height: 4.5 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromLTWH(0, -8 * sc, 2.2 * sc, 11 * sc), Paint()..color = core);
          canvas.drawRect(Rect.fromLTWH(0, -8 * sc, 6 * sc, 2.6 * sc), Paint()..color = p.color);

        case ProjectileStyle.fireball:
          final pulse = 1.0 + 0.14 * math.sin(p.spinPhase * 2);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 11 * sc * pulse, height: 11 * sc * pulse), Paint()..color = p.element.secondary);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 8 * sc, height: 8 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 4 * sc, height: 4 * sc), Paint()..color = const Color(0xFFFEF08A));

        case ProjectileStyle.boomerang:
          canvas.rotate(p.spinPhase * 1.6);
          canvas.drawCircle(Offset.zero, 7.5 * sc, Paint()..color = p.color.withValues(alpha: 0.45));
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 11 * sc, height: 11 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 6 * sc, height: 6 * sc), Paint()..color = const Color(0xFFFFFFFF));

        case ProjectileStyle.orb:
          final sz = (p.isSpell ? 8.5 : 5.6) * sc;
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: sz * 1.5, height: sz * 1.5), Paint()..color = p.color.withValues(alpha: 0.45));
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: sz, height: sz), Paint()..color = p.color);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: sz * 0.48, height: sz * 0.48), Paint()..color = core);
      }

      canvas.restore();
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
