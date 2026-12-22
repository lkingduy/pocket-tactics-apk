import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import '../data/items_data.dart';
import '../engine/combat_engine.dart';
import '../engine/hex_grid.dart';
import '../models/combat_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../services/pixel_asset_cache.dart';
import 'pixel_sprites.dart';

class BoardPainter extends CustomPainter {
  final SetDefinition set;
  final PlayerState viewedPlayer;
  final CombatEngine? combat;
  final bool isCombat;
  final bool isScouting;
  final String? selectedUnitId;
  final bool itemEquipMode;
  final HexCoord? cursorHex;
  final HexCoord? hoverHex;
  final List<List<int>> spotlightHexes;
  final double animTime;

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
    this.spotlightHexes = const [],
    this.animTime = 0,
  });

  bool _isSpotlight(int r, int c) =>
      spotlightHexes.any((h) => h.length == 2 && h[0] == r && h[1] == c);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final clip = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    canvas.save();
    canvas.clipRRect(clip);

    // 1. Commercial 16-bit Pixel Art Arena Backdrop!
    final arenaImg = PixelAssetCache.instance.getArena(set.id);
    if (arenaImg != null) {
      paintImage(
        canvas: canvas,
        rect: rect,
        image: arenaImg,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.none,
      );
      // Light center readability scrim so hex units pop razor-sharp
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            radius: 0.9,
            colors: [
              const Color(0x28060A12),
              const Color(0x66060A12),
            ],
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

    // 2. Ambient animated pixel particles per season (sakura / sparks / embers / lights)
    _paintAmbientParticles(canvas, size);

    final layout = HexGrid.computeLayout(size);
    final highlightPlayerSide = !isCombat &&
        !isScouting &&
        (selectedUnitId != null || hoverHex != null);

    // 3. Translucent beveled pixel hex grid!
    for (int r = 0; r < HexGrid.rows; r++) {
      for (int c = 0; c < HexGrid.cols; c++) {
        final center = layout.centerOf(r.toDouble(), c.toDouble());
        final path = layout.hexPath(center, scale: 0.93);
        final isPlayer = HexGrid.isPlayerSide(r);
        final isSpot = set.mechanic == SetMechanic.headliner && _isSpotlight(r, c);

        Color fill = isPlayer
            ? set.tileAColor.withValues(alpha: (r + c).isEven ? 0.34 : 0.24)
            : const Color(0xFF080D16).withValues(alpha: (r + c).isEven ? 0.38 : 0.28);

        if (highlightPlayerSide && isPlayer) {
          fill = Color.lerp(fill, set.primaryColor, 0.25)!;
        }
        if (hoverHex?.row == r && hoverHex?.col == c && isPlayer) {
          fill = const Color(0x66FACC15);
        }

        // Set 10 glowing Spotlight Hex pulse!
        if (isSpot) {
          final pulse = 0.5 + 0.5 * math.sin(animTime * 3.8 + c);
          fill = Color.lerp(const Color(0x55E879F9), const Color(0x6622D3EE), pulse)!;
        }

        canvas.drawPath(path, Paint()..color = fill);

        // Bevel outline
        final stroke = isSpot
            ? Color.lerp(const Color(0xFFE879F9), const Color(0xFF22D3EE),
                0.5 + 0.5 * math.sin(animTime * 4))!
            : (r == HexGrid.playerMinRow)
                ? set.primaryColor.withValues(alpha: 0.55)
                : set.borderColor.withValues(alpha: isPlayer ? 0.55 : 0.3);

        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSpot ? 2.4 : 1.15
            ..color = stroke,
        );

        if (isSpot) {
          final spotStar = TextPainter(
            text: const TextSpan(
              text: '♪',
              style: TextStyle(color: Color(0xCCFFFFFF), fontSize: 10),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          spotStar.paint(
            canvas,
            Offset(center.dx - spotStar.width / 2, center.dy - spotStar.height / 2),
          );
        }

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

    // 4. Units, VFX, projectiles, floating text
    if (isCombat && combat != null) {
      _paintCombatUnits(canvas, layout, combat!);
      _paintEffects(canvas, layout, combat!);
      _paintProjectiles(canvas, layout, combat!);
      _paintFloatingText(canvas, layout, combat!);
    } else {
      _paintPlanningUnits(canvas, layout);
    }

    // Crisp outer pixel border
    canvas.restore();
    canvas.drawRRect(
      clip,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = set.primaryColor.withValues(alpha: 0.6),
    );
  }

  void _paintAmbientParticles(Canvas canvas, Size size) {
    final pColor = switch (set.mechanic) {
      SetMechanic.chosen => const Color(0xFFF9A8D4), // sakura petals
      SetMechanic.augments => const Color(0xFF67E8F9), // hextech sparks
      SetMechanic.dragons => const Color(0xFFFB923C), // magma embers
      SetMechanic.headliner => const Color(0xFFE879F9), // stage lights
      _ => const Color(0xFFFDE047), // torch embers
    };
    final paint = Paint()..isAntiAlias = false;
    for (int i = 0; i < 16; i++) {
      final seed = i * 73.13;
      final speed = 10.0 + (i % 5) * 4.5;
      final x = ((seed * 19 + animTime * (i.isEven ? 12 : -8)) % size.width).abs();
      final y = ((seed * 11 + animTime * (set.mechanic == SetMechanic.dragons ? -speed : speed)) %
              size.height)
          .abs();
      final alpha = 0.25 + 0.35 * (0.5 + 0.5 * math.sin(animTime * 2.5 + i));
      paint.color = pColor.withValues(alpha: alpha);
      final sz = (i % 3 == 0) ? 3.5 : 2.2;
      canvas.drawRect(Rect.fromLTWH(x, y, sz, sz), paint);
    }
  }

  void _paintPlanningUnits(Canvas canvas, HexLayout layout) {
    final board = viewedPlayer.boardUnits;
    for (int i = 0; i < board.length; i++) {
      final u = board[i];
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

      final bob = math.sin(animTime * 3.2 + i * 1.1) * 1.8;
      _drawUnitToken(
        canvas,
        center: center + Offset(0, bob),
        championId: champ.id,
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
    for (int i = 0; i < sorted.length; i++) {
      final u = sorted[i];
      final bob = math.sin(animTime * 4.5 + i * 1.3) * 1.5;
      final center = layout.centerOfFloat(u.visualRow, u.visualCol) +
          Offset(u.lungeOffsetX, u.lungeOffsetY + bob - u.hopHeight);
      _drawUnitToken(
        canvas,
        center: center,
        championId: u.championId,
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
        flipX: !u.facingRight,
        hitFlash: u.hitFlash,
        castFlash: u.castFlash,
        attackAnim: u.attackAnim,
        isBurning: u.burnTimer > 0,
        onSpotlight: u.onSpotlight,
      );
    }
  }

  void _drawUnitToken(
    Canvas canvas, {
    required Offset center,
    required String championId,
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
    bool flipX = false,
    double hitFlash = 0,
    double castFlash = 0,
    double attackAnim = 0,
    bool isBurning = false,
    bool onSpotlight = false,
  }) {
    final starScale = isDragon ? 1.56 : (starLevel == 3 ? 1.44 : starLevel == 2 ? 1.32 : 1.24);
    final pulse = 1.0 + attackAnim * 0.14;
    final drawSize = radius * starScale * pulse;

    // Ground drop shadow
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + radius * 0.46),
        width: radius * 1.15,
        height: radius * 0.34,
      ),
      Paint()..color = const Color(0x99000000),
    );

    // Team pedestal ring
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx, center.dy + radius * 0.46),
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

    // Priority 1: Full-body transparent commercial chibi sprite!
    final ui.Image? chibi = PixelAssetCache.instance.getChibi(championId);
    final ui.Image? portrait = PixelAssetCache.instance.getPortrait(championId);

    if (chibi != null) {
      final dst = Rect.fromCenter(
        center: Offset(center.dx, center.dy + radius * 0.02),
        width: drawSize * 1.18,
        height: drawSize * 1.18,
      );
      canvas.save();
      if (flipX) {
        canvas.translate(dst.center.dx, dst.center.dy);
        canvas.scale(-1, 1);
        canvas.translate(-dst.center.dx, -dst.center.dy);
      }
      final paint = Paint()..filterQuality = FilterQuality.none;
      if (hitFlash > 0.15) {
        paint.colorFilter = ColorFilter.mode(
          const Color(0xAAFFFFFF).withValues(alpha: hitFlash * 0.65),
          BlendMode.srcATop,
        );
      } else if (castFlash > 0.15) {
        paint.colorFilter = ColorFilter.mode(
          const Color(0x88FDE047).withValues(alpha: castFlash * 0.55),
          BlendMode.srcATop,
        );
      }
      canvas.drawImageRect(
        chibi,
        Rect.fromLTWH(0, 0, chibi.width.toDouble(), chibi.height.toDouble()),
        dst,
        paint,
      );
      canvas.restore();
    } else if (portrait != null) {
      // Priority 2: Gorgeous framed hexagonal Tactics-RPG Portrait Token!
      final tokenR = radius * (isDragon ? 0.72 : 0.62) * pulse;
      final tokenPath = _octagonPath(center + Offset(0, -radius * 0.02), tokenR);
      canvas.save();
      canvas.clipPath(tokenPath);
      final dst = Rect.fromCenter(
        center: center + Offset(0, -radius * 0.02),
        width: tokenR * 2.1,
        height: tokenR * 2.1,
      );
      final paint = Paint()..filterQuality = FilterQuality.none;
      if (hitFlash > 0.15) {
        paint.colorFilter = ColorFilter.mode(
          const Color(0xAAFFFFFF).withValues(alpha: hitFlash * 0.6),
          BlendMode.srcATop,
        );
      }
      canvas.drawImageRect(
        portrait,
        Rect.fromLTWH(0, 0, portrait.width.toDouble(), portrait.height.toDouble()),
        dst,
        paint,
      );
      canvas.restore();

      // Metallic rim frame around portrait medallion
      final rimColor = switch (starLevel) {
        3 => const Color(0xFFFACC15),
        2 => const Color(0xFFE2E8F0),
        _ => team == 0 ? primary : const Color(0xFFF43F5E),
      };
      canvas.drawPath(
        tokenPath,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isChosen ? 2.8 : 2.0
          ..color = isChosen ? const Color(0xFFFBBF24) : rimColor,
      );
    } else {
      // Fallback for custom JSON sets without bundled art
      PixelSprites.drawUnit(
        canvas,
        Rect.fromCenter(center: center, width: drawSize, height: drawSize),
        archetype: archetype,
        primary: primary,
        secondary: secondary,
        accent: accent,
        flipX: flipX,
        hitFlash: hitFlash,
        castFlash: castFlash,
      );
    }

    if (isBurning) {
      canvas.drawCircle(
        Offset(center.dx + radius * 0.42, center.dy - radius * 0.18),
        radius * 0.16,
        Paint()..color = const Color(0xFFF97316).withValues(alpha: 0.9),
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
    final hpColor = team == 0
        ? const Color(0xFF22C55E)
        : const Color(0xFFEF4444);
    canvas.drawRect(
      Rect.fromLTWH(barLeft, barTop, barW * hpRatio, barH),
      Paint()..color = hpColor,
    );
    if (shieldRatio > 0) {
      final sw = (barW * shieldRatio).clamp(0.0, barW);
      canvas.drawRect(
        Rect.fromLTWH(barLeft, barTop, sw, barH),
        Paint()..color = const Color(0xFFF1F5F9).withValues(alpha: 0.88),
      );
    }
    // Bar tick marks
    for (int t = 1; t < 4; t++) {
      final tx = barLeft + barW * (t / 4.0);
      canvas.drawLine(
        Offset(tx, barTop),
        Offset(tx, barTop + barH),
        Paint()
          ..color = const Color(0x55000000)
          ..strokeWidth = 0.8,
      );
    }
    // Mana bar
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
    starPainter.paint(
      canvas,
      Offset(center.dx - starPainter.width / 2, barTop - starPainter.height - 1),
    );

    // Equipped 16x16 pixel item icons!
    if (itemIds.isNotEmpty) {
      final pipSize = math.max(9.0, radius * 0.32);
      final totalW = itemIds.take(3).length * (pipSize + 1.5);
      final startX = center.dx - totalW / 2;
      final py = center.dy + radius * 0.50;
      for (int i = 0; i < itemIds.length && i < 3; i++) {
        final iid = itemIds[i];
        final px = startX + i * (pipSize + 1.5);
        final rect = Rect.fromLTWH(px, py, pipSize, pipSize);
        canvas.drawRect(
          rect.inflate(1),
          Paint()..color = const Color(0xDD000000),
        );
        final ui.Image? itemImg = PixelAssetCache.instance.getItem(iid);
        if (itemImg != null) {
          canvas.drawImageRect(
            itemImg,
            Rect.fromLTWH(0, 0, itemImg.width.toDouble(), itemImg.height.toDouble()),
            rect,
            Paint()..filterQuality = FilterQuality.none,
          );
        } else {
          final item = ItemsData.byId(iid);
          if (item != null) {
            canvas.drawRect(rect, Paint()..color = item.color);
          }
        }
      }
    }
  }

  Path _octagonPath(Offset center, double r) {
    final path = Path();
    for (int i = 0; i < 8; i++) {
      final angle = (45 * i - 22.5) * math.pi / 180.0;
      final x = center.dx + r * math.cos(angle);
      final y = center.dy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  void _paintEffects(Canvas canvas, HexLayout layout, CombatEngine engine) {
    for (final fx in engine.effects) {
      final center = layout.centerOfFloat(fx.row, fx.col);
      final alpha = (1.0 - fx.t).clamp(0.0, 1.0);
      final r = layout.radius * fx.radiusHex * (0.4 + fx.t * 0.95);
      final paint = Paint()
        ..color = fx.color.withValues(alpha: alpha * 0.68)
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
      final prevPos = Offset.lerp(from, to, (p.progress - 0.14).clamp(0.0, 1.0))!;
      // Glowing trail line
      canvas.drawLine(
        prevPos,
        pos,
        Paint()
          ..color = p.color.withValues(alpha: 0.55)
          ..strokeWidth = p.isSpell ? 4.0 : 2.2,
      );
      final sz = p.isSpell ? 7.5 : 4.8;
      canvas.drawRect(
        Rect.fromCenter(center: pos, width: sz * 1.4, height: sz * 1.4),
        Paint()..color = const Color(0xBB000000),
      );
      canvas.drawRect(
        Rect.fromCenter(center: pos, width: sz, height: sz),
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
      final yOffset = -ft.t * layout.radius * 1.15;
      final alpha = (1.0 - ft.t * ft.t).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: ft.text,
          style: TextStyle(
            color: ft.color.withValues(alpha: alpha),
            fontSize: ft.isBig ? 14 : 11,
            fontWeight: FontWeight.w900,
            shadows: [
              Shadow(
                color: const Color(0xFF000000).withValues(alpha: alpha),
                blurRadius: 3,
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
