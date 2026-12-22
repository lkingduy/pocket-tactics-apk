import 'dart:math' as math;
import 'package:flutter/rendering.dart';
import '../data/items_data.dart';
import '../engine/combat_engine.dart';
import '../engine/hex_grid.dart';
import '../models/combat_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';
import 'pixel_sprites.dart';

class BoardPainter extends CustomPainter {
  final SetDefinition set;
  final PlayerState viewedPlayer;
  final CombatEngine? combat;
  final bool isCombat;
  final bool isScouting;
  final String? selectedUnitId;
  final bool itemEquipMode;
  final HexCoord? cursorHex; // Gamepad focus cursor
  final HexCoord? hoverHex; // Drag-over highlight
  final List<UnitInstance>? enemyPreviewUnits;

  BoardPainter({
    required this.set,
    required this.viewedPlayer,
    required this.combat,
    required this.isCombat,
    required this.isScouting,
    this.selectedUnitId,
    this.itemEquipMode = false,
    this.cursorHex,
    this.hoverHex,
    this.enemyPreviewUnits,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final layout = HexGrid.computeLayout(size);

    // Subtle arena vignette backdrop.
    final bgRect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          Color.lerp(set.tileAColor, set.primaryColor, 0.14)!,
          const Color(0xFF0A0E16),
        ],
        radius: 0.9,
      ).createShader(bgRect);
    canvas.drawRRect(
      RRect.fromRectAndRadius(bgRect, const Radius.circular(10)),
      bgPaint,
    );

    // Draw hex grid tiles.
    final tilePaint = Paint()..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    final highlightPlayerSide = !isCombat &&
        !isScouting &&
        (selectedUnitId != null || hoverHex != null);

    for (int r = 0; r < HexGrid.rows; r++) {
      for (int c = 0; c < HexGrid.cols; c++) {
        final center = layout.centerOf(r.toDouble(), c.toDouble());
        final path = layout.hexPath(center, scale: 0.94);
        final isPlayer = HexGrid.isPlayerSide(r);
        final isAlt = (r + c).isEven;

        Color fill = isAlt ? set.tileAColor : set.tileBColor;
        if (!isPlayer) {
          fill = Color.lerp(fill, const Color(0xFF090D14), 0.25)!;
        }
        if (highlightPlayerSide && isPlayer) {
          fill = Color.lerp(fill, set.primaryColor, 0.18)!;
        }
        if (hoverHex?.row == r && hoverHex?.col == c && isPlayer) {
          fill = Color.lerp(fill, const Color(0xFFFACC15), 0.35)!;
        }

        tilePaint.color = fill;
        canvas.drawPath(path, tilePaint);

        borderPaint.color = (r == HexGrid.playerMinRow)
            ? Color.lerp(set.borderColor, set.primaryColor, 0.3)!
            : set.borderColor.withValues(alpha: isPlayer ? 0.65 : 0.35);
        canvas.drawPath(path, borderPaint);

        // Gamepad cursor highlight.
        if (cursorHex?.row == r && cursorHex?.col == c) {
          final cursorPaint = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.8
            ..color = const Color(0xFFFACC15);
          canvas.drawPath(layout.hexPath(center, scale: 0.98), cursorPaint);
        }
      }
    }

    // Center divider accent line.
    final leftPt = layout.centerOf(3.5, -0.3);
    final rightPt = layout.centerOf(3.5, HexGrid.cols - 0.2);
    final dividerPaint = Paint()
      ..color = set.primaryColor.withValues(alpha: 0.28)
      ..strokeWidth = 1.5;
    canvas.drawLine(
      Offset(leftPt.dx, leftPt.dy),
      Offset(rightPt.dx, rightPt.dy),
      dividerPaint,
    );

    if (isCombat && combat != null) {
      _paintCombatUnits(canvas, layout, combat!);
      _paintEffects(canvas, layout, combat!);
      _paintProjectiles(canvas, layout, combat!);
      _paintFloatingText(canvas, layout, combat!);
    } else {
      _paintPlanningUnits(canvas, layout);
    }
  }

  void _paintPlanningUnits(Canvas canvas, HexLayout layout) {
    final board = viewedPlayer.boardUnits;
    for (final u in board) {
      final champ = set.getChampion(u.championId);
      if (champ == null) continue;
      final center = layout.centerOf(u.boardRow!.toDouble(), u.boardCol!.toDouble());
      final isSelected = u.id == selectedUnitId;

      if (isSelected) {
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.6
          ..color = const Color(0xFFFACC15);
        canvas.drawPath(layout.hexPath(center, scale: 0.92), ring);
      } else if (itemEquipMode && !isScouting) {
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = const Color(0xFF34D399);
        canvas.drawPath(layout.hexPath(center, scale: 0.88), ring);
      }

      if (u.isChosen) {
        final glow = Paint()
          ..color = const Color(0xFFFBBF24).withValues(alpha: 0.26);
        canvas.drawCircle(center, layout.radius * 0.82, glow);
      }

      _drawUnitToken(
        canvas,
        center: center,
        radius: layout.radius,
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
        name: champ.name,
        flipX: isScouting,
      );
    }
  }

  void _paintCombatUnits(
    Canvas canvas,
    HexLayout layout,
    CombatEngine engine,
  ) {
    final sorted = engine.units.where((u) => u.alive).toList()
      ..sort((a, b) => a.visualRow.compareTo(b.visualRow));
    for (final u in sorted) {
      final center = layout.centerOfFloat(u.visualRow, u.visualCol) +
          Offset(u.lungeOffsetX, u.lungeOffsetY);
      _drawUnitToken(
        canvas,
        center: center,
        radius: layout.radius,
        archetype: u.spriteArchetype,
        primary: u.primaryColor,
        secondary: u.secondaryColor,
        accent: u.accentColor,
        starLevel: u.starLevel,
        isChosen: u.isChosen,
        isDragon: u.spriteArchetype == 'dragon' && !u.isPvE,
        team: u.team,
        hpRatio: (u.hp / math.max(1, u.maxHp)).clamp(0.0, 1.0),
        shieldRatio: (u.shield / math.max(1, u.maxHp)).clamp(0.0, 1.0),
        manaRatio: (u.mana / math.max(1, u.maxMana)).clamp(0.0, 1.0),
        itemIds: u.itemIds,
        name: u.name,
        flipX: !u.facingRight,
        hitFlash: u.hitFlash,
        castFlash: u.castFlash,
        isBurning: u.burnTimer > 0,
      );
    }
  }

  void _drawUnitToken(
    Canvas canvas, {
    required Offset center,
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
    required String name,
    bool flipX = false,
    double hitFlash = 0,
    double castFlash = 0,
    bool isBurning = false,
  }) {
    final spriteScale = isDragon ? 1.52 : (starLevel == 3 ? 1.38 : 1.24);
    final spriteSize = radius * spriteScale;

    // Ground shadow.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + radius * 0.48),
        width: spriteSize * 0.85,
        height: radius * 0.34,
      ),
      Paint()..color = const Color(0x88000000),
    );

    // Team indicator ring underneath sprite.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + radius * 0.48),
        width: spriteSize * 0.88,
        height: radius * 0.36,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isChosen ? 2.2 : 1.5
        ..color = isChosen
            ? const Color(0xFFFBBF24)
            : (team == 0
                ? const Color(0xFF38BDF8).withValues(alpha: 0.7)
                : const Color(0xFFF43F5E).withValues(alpha: 0.7)),
    );

    // Pixel sprite.
    final spriteRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + radius * 0.04),
      width: spriteSize,
      height: spriteSize,
    );
    PixelSprites.drawUnit(
      canvas,
      spriteRect,
      archetype: archetype,
      primary: primary,
      secondary: secondary,
      accent: accent,
      flipX: flipX,
      hitFlash: hitFlash,
      castFlash: castFlash,
    );

    if (isBurning) {
      canvas.drawCircle(
        Offset(center.dx + spriteSize * 0.32, center.dy - radius * 0.15),
        radius * 0.16,
        Paint()..color = const Color(0xFFF97316).withValues(alpha: 0.85),
      );
    }

    // Bars above unit.
    final barW = radius * 1.38;
    final barH = math.max(4.0, radius * 0.16);
    final barLeft = center.dx - barW / 2;
    final barTop = center.dy - radius * 0.74;

    // HP background
    canvas.drawRect(
      Rect.fromLTWH(barLeft - 1, barTop - 1, barW + 2, barH + 5),
      Paint()..color = const Color(0xFF0A0D14),
    );
    // HP fill
    final hpColor = team == 0
        ? const Color(0xFF22C55E)
        : const Color(0xFFEF4444);
    canvas.drawRect(
      Rect.fromLTWH(barLeft, barTop, barW * hpRatio, barH),
      Paint()..color = hpColor,
    );
    // Shield overlay
    if (shieldRatio > 0) {
      final sw = (barW * shieldRatio).clamp(0.0, barW);
      canvas.drawRect(
        Rect.fromLTWH(barLeft, barTop, sw, barH),
        Paint()..color = const Color(0xFFE2E8F0).withValues(alpha: 0.85),
      );
    }
    // Mana bar
    canvas.drawRect(
      Rect.fromLTWH(barLeft, barTop + barH + 1, barW * manaRatio, 2.6),
      Paint()..color = const Color(0xFF38BDF8),
    );

    // Stars indicator.
    final starColor = switch (starLevel) {
      3 => const Color(0xFFFACC15),
      2 => const Color(0xFFCBD5E1),
      _ => const Color(0xFFB45309),
    };
    final starsText = '★' * starLevel;
    final starPainter = TextPainter(
      text: TextSpan(
        text: starsText,
        style: TextStyle(
          color: starColor,
          fontSize: math.max(8.0, radius * 0.28),
          fontWeight: FontWeight.bold,
          shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 2)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    starPainter.paint(
      canvas,
      Offset(center.dx - starPainter.width / 2, barTop - starPainter.height - 1),
    );

    // Equipped item pips next to HP bar.
    if (itemIds.isNotEmpty) {
      final pipSize = math.max(5.5, radius * 0.22);
      for (int i = 0; i < itemIds.length && i < 3; i++) {
        final item = ItemsData.byId(itemIds[i]);
        if (item == null) continue;
        final px = barLeft + i * (pipSize + 2);
        final py = center.dy + radius * 0.56;
        canvas.drawRect(
          Rect.fromLTWH(px - 0.8, py - 0.8, pipSize + 1.6, pipSize + 1.6),
          Paint()..color = const Color(0xFF000000),
        );
        canvas.drawRect(
          Rect.fromLTWH(px, py, pipSize, pipSize),
          Paint()..color = item.color,
        );
      }
    }
  }

  void _paintEffects(Canvas canvas, HexLayout layout, CombatEngine engine) {
    for (final fx in engine.effects) {
      final center = layout.centerOfFloat(fx.row, fx.col);
      final alpha = (1.0 - fx.t).clamp(0.0, 1.0);
      final r = layout.radius * fx.radiusHex * (0.4 + fx.t * 0.9);
      final paint = Paint()
        ..color = fx.color.withValues(alpha: alpha * 0.65)
        ..style = fx.type == VfxType.burst
            ? PaintingStyle.fill
            : PaintingStyle.stroke
        ..strokeWidth = 3.5;
      canvas.drawCircle(center, r, paint);
    }
  }

  void _paintProjectiles(
    Canvas canvas,
    HexLayout layout,
    CombatEngine engine,
  ) {
    for (final p in engine.projectiles) {
      final from = layout.centerOfFloat(p.fromRow, p.fromCol);
      final to = layout.centerOfFloat(p.toRow, p.toCol);
      final pos = Offset.lerp(from, to, p.progress.clamp(0.0, 1.0))!;
      final size = p.isSpell ? 6.5 : 4.2;
      canvas.drawRect(
        Rect.fromCenter(center: pos, width: size * 1.4, height: size * 1.4),
        Paint()..color = const Color(0x99000000),
      );
      canvas.drawRect(
        Rect.fromCenter(center: pos, width: size, height: size),
        Paint()..color = p.color,
      );
    }
  }

  void _paintFloatingText(
    Canvas canvas,
    HexLayout layout,
    CombatEngine engine,
  ) {
    for (final ft in engine.floatingTexts) {
      final base = layout.centerOfFloat(ft.row, ft.col);
      final yOffset = -ft.t * layout.radius * 1.0;
      final alpha = (1.0 - ft.t * ft.t).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: ft.text,
          style: TextStyle(
            color: ft.color.withValues(alpha: alpha),
            fontSize: ft.isBig ? 13 : 10.5,
            fontWeight: FontWeight.w900,
            shadows: [
              Shadow(
                color: const Color(0xFF000000).withValues(alpha: alpha),
                blurRadius: 2,
              ),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(
        canvas,
        Offset(base.dx - tp.width / 2, base.dy - layout.radius * 0.7 + yOffset),
      );
    }
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) => true;
}
