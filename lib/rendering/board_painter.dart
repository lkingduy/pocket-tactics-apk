import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import '../data/augments_data.dart';
import '../data/champion_combat_profiles.dart';
import '../data/items_data.dart';
import '../engine/combat_engine.dart';
import '../engine/hex_grid.dart';
import '../engine/shop_manager.dart';
import '../models/augment.dart';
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
  final List<TacticianTapRipple> tapRipples;
  final List<VisualEffect> planningEffects;
  final double _animTime;
  final ValueNotifier<double>? animNotifier;
  final BoardCamera? camera;
  final double leftSafe;
  final double rightSafe;
  final double topSafe;
  final double bottomSafe;
  final double benchHeight;
  final double benchBottomMargin;
  final List<String> viewedAugmentIds;
  final List<String> enemyAugmentIds;

  double get animTime => animNotifier?.value ?? _animTime;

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
    this.tapRipples = const [],
    this.planningEffects = const [],
    this._animTime = 0,
    this.animNotifier,
    this.camera,
    this.leftSafe = 0.0,
    this.rightSafe = 0.0,
    this.topSafe = 0.0,
    this.bottomSafe = 0.0,
    this.benchHeight = 48.0,
    this.benchBottomMargin = 16.0,
    this.viewedAugmentIds = const [],
    this.enemyAugmentIds = const [],
  }) : super(repaint: animNotifier);

  bool _isSpotlight(int r, int c) =>
      spotlightHexes.any((h) => h.length == 2 && h[0] == r && h[1] == c);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRect(rect);

    // Apply zoom/pan camera transform + damped combat screen shake
    canvas.save();
    camera?.applyToCanvas(canvas);
    if (isCombat && combat != null && combat!.shakeTrauma > 0.01) {
      final mag = combat!.shakeTrauma * combat!.shakeTrauma * 9.5;
      final sx = math.sin(animTime * 68.0) * mag;
      final sy = math.cos(animTime * 54.0) * mag * 0.85;
      canvas.translate(sx, sy);
    }

    // 1. Full-Bleed 2.5D Seasonal Architectural Hall Backdrop (edge-to-edge TFT Mobile feel)
    final skyTop = Color.lerp(set.primaryColor, const Color(0xFF1A1038), 0.58)!;
    final skyMid = Color.lerp(set.tileAColor, set.tileBColor, 0.45)!;
    final horizonGlow = Color.lerp(set.primaryColor, set.borderColor, 0.35)!;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            skyTop,
            Color.lerp(skyMid, const Color(0xFF141830), 0.52)!,
            Color.lerp(set.tileBColor, const Color(0xFF0A0D1C), 0.65)!,
            const Color(0xFF060914),
          ],
          stops: const [0.0, 0.28, 0.68, 1.0],
        ).createShader(rect),
    );
    // Distant soft atmospheric horizon mist band behind the 3D arena
    final mistRect = Rect.fromLTWH(0, size.height * 0.02, size.width, size.height * 0.40);
    canvas.drawRect(
      mistRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            horizonGlow.withValues(alpha: 0.0),
            horizonGlow.withValues(alpha: 0.18),
            horizonGlow.withValues(alpha: 0.0),
          ],
        ).createShader(mistRect),
    );

    final layout = HexGrid.computeLayout(
      size,
      leftSafe: leftSafe,
      rightSafe: rightSafe,
      topSafe: topSafe,
      bottomSafe: bottomSafe,
    );

    // Subtle warm/seasonal floor reflection beneath floating 2.5D arena dais
    final glowCenter = Offset(layout.boardCenterX, size.height * 0.50);
    final glowRect = Rect.fromCenter(
      center: glowCenter,
      width: math.max(220.0, size.width * 0.92),
      height: size.height * 0.78,
    );
    canvas.drawOval(
      glowRect,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            set.primaryColor.withValues(alpha: 0.16),
            const Color(0x00000000),
          ],
        ).createShader(glowRect),
    );

    // Diagonal volumetric god-rays from top-left key light
    _paintGodRays(canvas, size);

    // 2. Far-layer ambient particles (behind arena deck)
    _paintAmbientParticlesLayer(canvas, size, isNear: false);

    final highlightPlayerSide = !isCombat &&
        !isScouting &&
        (selectedUnitId != null || hoverHex != null || draggingUnit != null);

    // 3. Full-Screen Multi-Tier Sculpted 3D TFT Mobile Arena & Integrated Bench Trough
    _paintArenaDeck3D(canvas, layout, size);

    // 3b. Subtle 3D Hexcore Augment Pedestal glow near player/enemy corners
    _paintAugmentPedestal(canvas, layout, size, viewedAugmentIds, isHuman: true);
    if (enemyAugmentIds.isNotEmpty) {
      _paintAugmentPedestal(canvas, layout, size, enemyAugmentIds, isHuman: false);
    }

    // 3c. Back 2 corner 3D stone pillars & glowing crystal braziers (behind rows 0..7)
    _paintCornerPillars3D(canvas, layout, isFront: false);

    // 3d. Perspective-angled Interest Orb sockets + 3D floating golden coins along deck edges
    _paintInterestOrbs(canvas, size, layout, viewedPlayer, isLeft: true);
    if (enemyPlayer != null) {
      _paintInterestOrbs(canvas, size, layout, enemyPlayer!, isLeft: false);
    }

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

    // 4. Seamless TFT Mobile Inlaid Hex Grid (drawn back-to-front row 0 -> 7, no center divider)
    for (int r = 0; r < HexGrid.rows; r++) {
      final sc = layout.perspectiveScaleAt(r.toDouble());
      final isPlayer = HexGrid.isPlayerSide(r);
      for (int c = 0; c < HexGrid.cols; c++) {
        final isSpot = (set.mechanic == SetMechanic.headliner ||
                set.features.hasElementalHexes ||
                set.features.hasGodsRealm) &&
            _isSpotlight(r, c);
        final isHover = hoverHex?.row == r && hoverHex?.col == c && isPlayer;
        final isCursor = cursorHex?.row == r && cursorHex?.col == c;
        final inRange = rangeOrigin != null &&
            HexGrid.hexDistance(rangeOrigin.row, rangeOrigin.col, r, c) <= rangeRadius &&
            HexGrid.hexDistance(rangeOrigin.row, rangeOrigin.col, r, c) > 0;

        final liftY = isHover ? -2.2 * sc : 0.0;
        final center = layout.centerOf(r.toDouble(), c.toDouble()) + Offset(0, liftY);
        final path = layout.hexPathAt(r.toDouble(), c.toDouble(), scale: 0.94, yOffset: liftY);

        // Soft inlaid tile fill: fades gently into open arena during combat
        final Color baseTint = isPlayer
            ? Color.lerp(set.tileAColor, set.primaryColor, 0.14)!
            : Color.lerp(set.tileBColor, const Color(0xFF0E1726), 0.35)!;
        final double fillAlpha = isCombat
            ? ((r + c).isEven ? 0.08 : 0.05)
            : (isPlayer
                ? ((r + c).isEven ? 0.24 : 0.18)
                : ((r + c).isEven ? 0.13 : 0.09));
        Color tileFill = baseTint.withValues(alpha: fillAlpha);

        if (inRange) {
          tileFill = Color.lerp(tileFill, const Color(0xFF38BDF8), 0.28)!
              .withValues(alpha: 0.32);
        }
        if (highlightPlayerSide && isPlayer) {
          tileFill = Color.lerp(tileFill, set.primaryColor, 0.22)!
              .withValues(alpha: 0.34);
        }
        if (isHover) {
          tileFill = const Color(0x66FACC15);
        }
        if (isSpot) {
          final pulse = 0.5 + 0.5 * math.sin(animTime * 3.8 + c);
          tileFill = Color.lerp(const Color(0x55E879F9), const Color(0x5522D3EE), pulse)!;
        }

        canvas.drawPath(path, Paint()..color = tileFill);

        // Subtle inlaid top sheen on active/hovered/player planning tiles
        if (isHover || isSpot || (highlightPlayerSide && isPlayer)) {
          final innerPath = layout.hexPathAt(r.toDouble(), c.toDouble(), scale: 0.80, yOffset: liftY);
          canvas.drawPath(
            innerPath,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.85 * sc
              ..color = isHover
                  ? const Color(0xAAFEF9C3)
                  : isSpot
                      ? const Color(0x88FFFFFF)
                      : set.primaryColor.withValues(alpha: 0.36),
          );
        }

        final Color stroke = isSpot
            ? Color.lerp(const Color(0xFFE879F9), const Color(0xFF22D3EE),
                0.5 + 0.5 * math.sin(animTime * 4))!
            : isHover
                ? const Color(0xFFFDE047)
                : isCombat
                    ? set.borderColor.withValues(alpha: 0.14)
                    : (highlightPlayerSide && isPlayer)
                        ? set.primaryColor.withValues(alpha: 0.62)
                        : (isPlayer
                            ? Color.lerp(set.borderColor, set.primaryColor, 0.25)!
                                .withValues(alpha: 0.42)
                            : set.borderColor.withValues(alpha: 0.18));

        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (isSpot || isHover ? 2.0 : (isCombat ? 0.65 : 0.95)) * sc
            ..color = stroke,
        );

        // Soft floor glow on special/spotlight/hover tiles
        if (isSpot || isHover) {
          final beamColor = isHover ? const Color(0xFFFACC15) : stroke;
          final beamW = layout.radius * 1.35 * sc;
          final beamH = layout.radius * 1.45 * sc;
          canvas.drawRect(
            Rect.fromLTRB(center.dx - beamW * 0.5, center.dy - beamH, center.dx + beamW * 0.5, center.dy),
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  beamColor.withValues(alpha: 0.20),
                  beamColor.withValues(alpha: 0.0),
                ],
              ).createShader(
                Rect.fromLTRB(center.dx - beamW * 0.5, center.dy - beamH, center.dx + beamW * 0.5, center.dy),
              ),
          );
        }

        if (isCursor) {
          canvas.drawPath(
            layout.hexPathAt(r.toDouble(), c.toDouble(), scale: 0.98, yOffset: liftY),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.6 * sc
              ..color = const Color(0xFFFACC15),
          );
        }
      }
    }

    // Front 2 low-profile corner lanterns framing the arena deck
    _paintCornerPillars3D(canvas, layout, isFront: true);

    // 5. Ground-layer 2.5D VFX (scorch, cracks, rune circles, warning rings UNDER units!)
    if (isCombat && combat != null) {
      _paintEffects(canvas, layout, combat!.effects, groundOnly: true);
    }
    _paintEffects(canvas, layout, planningEffects, groundOnly: true);

    // 5b. Loot Orbs on arena floor!
    _paintLootOrbs(canvas, size);

    // 6. Depth-sorted Units + Air/Overlay VFX + Projectiles + Particles + Floating Text
    if (isCombat && combat != null) {
      _paintCombatUnits(canvas, layout, combat!);
      _paintEffects(canvas, layout, combat!.effects, groundOnly: false);
      _paintProjectiles(canvas, layout, combat!);
      _paintParticles(canvas, layout, combat!.particles);
      _paintFloatingText(canvas, layout, combat!);
    } else {
      _paintPlanningUnits(canvas, layout);
    }

    // 7. Planning / Star-merge / Orb-pop / Elimination air VFX
    _paintEffects(canvas, layout, planningEffects, groundOnly: false);

    // 7b. Near-layer parallax ambient particles
    _paintAmbientParticlesLayer(canvas, size, isNear: true);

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
        final dragMult = switch (draggingUnit!.starLevel) {
          2 => 1.8,
          3 => 3.24,
          4 => 5.20,
          _ => 1.0,
        };
        final dragHp = champ.hp * dragMult;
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
          maxHp: dragHp,
          currentHp: dragHp,
          shieldAmount: 0,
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

    // 10b. Subtle additive screen-edge flash for big ults
    if (isCombat && combat != null && combat!.screenFlash > 0.01) {
      final fAlpha = (combat!.screenFlash * 0.45).clamp(0.0, 0.24);
      canvas.drawRect(
        rect,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            radius: 0.95,
            colors: [
              combat!.screenFlashColor.withValues(alpha: fAlpha * 0.25),
              combat!.screenFlashColor.withValues(alpha: fAlpha),
            ],
          ).createShader(rect),
      );
    }

    canvas.restore(); // End clip (full-screen edge-to-edge arena — no outer box stroke)
  }

  void _paintInterestOrbs(
    Canvas canvas,
    Size size,
    HexLayout layout,
    PlayerState p, {
    required bool isLeft,
  }) {
    final cap = p.interestCap.clamp(5, 7);
    final lit = p.currentInterest;
    final deck = layout.boardDeckCorners(marginX: 0.94, marginY: 0.72);
    // Interpolate sockets along the left or right angled trapezoid edge (rows ~1..6.5)
    final edgeStart = isLeft ? deck[0] : deck[1];
    final edgeEnd = isLeft ? deck[3] : deck[2];
    final sBase = (layout.radius / 22.0).clamp(0.65, 1.25);

    Offset lerpPt(Offset a, Offset b, double t) =>
        Offset(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t);

    for (int i = 0; i < cap; i++) {
      // Player sockets sit on the near half going up-left; enemy sockets go top-down on the right.
      final frac = isLeft
          ? 0.88 - (i / math.max(1, cap - 1)) * 0.62
          : 0.14 + (i / math.max(1, cap - 1)) * 0.62;
      final edgePt = lerpPt(edgeStart, edgeEnd, frac);
      final sc = layout.farScale + (layout.nearScale - layout.farScale) * frac;
      final outward = (isLeft ? -1.0 : 1.0) * (16.0 * sBase * sc);
      final pos = Offset(edgePt.dx + outward, edgePt.dy);
      final isLit = i < lit;
      final r = 7.4 * sBase * sc;
      final tilt = layout.tiltY;

      // 1. Carved perspective octagonal recessed stone socket
      final socketOuter = Path();
      final socketInner = Path();
      for (int k = 0; k < 6; k++) {
        final a = (60 * k) * math.pi / 180.0;
        final ox = pos.dx + math.cos(a) * r * 1.48;
        final oy = pos.dy + math.sin(a) * r * 1.48 * tilt;
        final ix = pos.dx + math.cos(a) * r * 1.05;
        final iy = pos.dy + math.sin(a) * r * 1.05 * tilt + 1.2 * sc;
        if (k == 0) {
          socketOuter.moveTo(ox, oy);
          socketInner.moveTo(ix, iy);
        } else {
          socketOuter.lineTo(ox, oy);
          socketInner.lineTo(ix, iy);
        }
      }
      socketOuter.close();
      socketInner.close();

      // Extruded socket rim drop shadow
      canvas.save();
      canvas.translate(0, 3.0 * sc);
      canvas.drawPath(socketOuter, Paint()..color = const Color(0x88000000));
      canvas.restore();

      canvas.drawPath(
        socketOuter,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(set.tileAColor, const Color(0xFF94A3B8), 0.35)!,
              Color.lerp(set.tileBColor, const Color(0xFF1E293B), 0.65)!,
            ],
          ).createShader(socketOuter.getBounds()),
      );
      canvas.drawPath(
        socketInner,
        Paint()..color = isLit ? const Color(0xFF3A2606) : const Color(0xFF0A0F1A),
      );
      canvas.drawPath(
        socketOuter,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9 * sc
          ..color = isLit
              ? const Color(0xFFFDE047).withValues(alpha: 0.72)
              : set.primaryColor.withValues(alpha: 0.34),
      );

      // 2. When lit: floating 3D tilted golden interest coin with bobbing animation & glow
      if (isLit) {
        final bob = math.sin(animTime * 3.4 + i * 0.85) * 2.2 * sc;
        final pulse = 0.78 + 0.22 * math.sin(animTime * 4.2 + i);
        final coinCenter = Offset(pos.dx, pos.dy - (9.5 * sc) + bob);
        final coinR = r * 1.12;

        // Warm golden floor pool in socket
        canvas.drawOval(
          Rect.fromCenter(center: pos, width: r * 3.0, height: r * 2.0 * tilt),
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = RadialGradient(
              colors: [
                const Color(0xFFFACC15).withValues(alpha: 0.48 * pulse),
                const Color(0x00000000),
              ],
            ).createShader(
              Rect.fromCenter(center: pos, width: r * 3.0, height: r * 2.0 * tilt),
            ),
        );

        // Soft ambient glow halo behind floating coin
        canvas.drawCircle(
          coinCenter,
          coinR * 1.55,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = const Color(0xFFFACC15).withValues(alpha: 0.25 * pulse),
        );

        // 3D coin thickness side edge
        final squashX = 0.86 + 0.14 * math.cos(animTime * 1.6 + i * 0.6);
        final coinRect = Rect.fromCenter(
          center: coinCenter,
          width: coinR * 2.0 * squashX,
          height: coinR * 1.92,
        );
        canvas.drawOval(
          coinRect.shift(Offset(1.8 * sc, 1.4 * sc)),
          Paint()..color = const Color(0xFF78350F),
        );
        // Glossy gold coin face
        canvas.drawOval(
          coinRect,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(-0.35, -0.35),
              radius: 0.95,
              colors: [
                Color(0xFFFEF9C3),
                Color(0xFFFACC15),
                Color(0xFFD97706),
                Color(0xFF92400E),
              ],
            ).createShader(coinRect),
        );
        // Inner embossed ring on coin
        canvas.drawOval(
          coinRect.deflate(2.0 * sc),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.85 * sc
            ..color = const Color(0xCCFEF08A),
        );
        // Specular glint
        canvas.drawCircle(
          coinCenter + Offset(-coinR * 0.28 * squashX, -coinR * 0.30),
          coinR * 0.26,
          Paint()..color = const Color(0xDDFFFFFF),
        );
      }
    }
  }

  void _paintLootOrbs(Canvas canvas, Size size) {
    for (final orb in lootOrbs) {
      if (orb.collected) continue;
      final bob = math.sin(animTime * 4.2 + orb.x * 10) * 3.2;
      final floorPos = Offset(orb.x * size.width, orb.y * size.height + 10.0);
      final pos = Offset(orb.x * size.width, orb.y * size.height + bob);
      final shadowScale = (1.0 - (bob * 0.04)).clamp(0.75, 1.15);
      final auraColor = switch (orb.tier) {
        OrbTier.gray => const Color(0xFFCBD5E1),
        OrbTier.blue => const Color(0xFF38BDF8),
        OrbTier.gold => const Color(0xFFFACC15),
        OrbTier.prismatic => const Color(0xFFE879F9),
      };
      // 2.5D elliptical ground cast shadow
      canvas.drawOval(
        Rect.fromCenter(
          center: floorPos + const Offset(2.0, 1.0),
          width: 24.0 * shadowScale,
          height: 9.0 * shadowScale,
        ),
        Paint()..color = const Color(0x99000000),
      );
      // Soft vertical light beacon column
      final beamRect = Rect.fromLTRB(pos.dx - 11, pos.dy - 36, pos.dx + 11, floorPos.dy);
      canvas.drawRect(
        beamRect,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              auraColor.withValues(alpha: 0.24),
              auraColor.withValues(alpha: 0.0),
            ],
          ).createShader(beamRect),
      );
      canvas.drawCircle(
        pos,
        15 + math.sin(animTime * 5) * 2.5,
        Paint()
          ..blendMode = BlendMode.plus
          ..color = auraColor.withValues(alpha: 0.28),
      );
      final img = PixelAssetCache.instance.getOrb(orb.tier);
      if (img != null) {
        final rect = Rect.fromCenter(center: pos, width: 25, height: 25);
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          rect,
          Paint()..filterQuality = FilterQuality.none,
        );
      } else {
        canvas.drawCircle(
          pos,
          9,
          Paint()
            ..shader = RadialGradient(
              center: const Alignment(-0.35, -0.4),
              colors: [const Color(0xFFFFFFFF), auraColor],
            ).createShader(Rect.fromCircle(center: pos, radius: 9)),
        );
      }
      // 3D specular highlight glint & orbiting pixel sparkle
      canvas.drawCircle(
        pos + const Offset(-4.5, -5.0),
        2.2,
        Paint()..color = const Color(0xDDFFFFFF),
      );
      final sa = animTime * 3.8 + orb.x * 8.0;
      canvas.drawRect(
        Rect.fromCenter(
          center: pos + Offset(math.cos(sa) * 14.0, math.sin(sa) * 7.0),
          width: 3.0,
          height: 3.0,
        ),
        Paint()
          ..blendMode = BlendMode.plus
          ..color = const Color(0xFFFFFFFF).withValues(alpha: 0.85),
      );
    }
  }

  void _paintTactician(Canvas canvas, Size size, TacticianEntity t, {required bool isHuman}) {
    final lunge = t.attackAnim > 0 ? math.sin(t.attackAnim * math.pi) : 0.0;
    final lungeDir = t.facingRight ? 1.0 : -1.0;
    final pos = Offset(
      (t.x + t.recoilX) * size.width + lungeDir * lunge * 9.0,
      (t.y + t.recoilY) * size.height + (isHuman ? -lunge * 6.0 : lunge * 6.0),
    );
    if (isHuman && tapRipples.isNotEmpty) {
      for (final rip in tapRipples) {
        if (rip.done) continue;
        final p = rip.t;
        final alpha = (1.0 - p).clamp(0.0, 1.0);
        final rCenter = Offset(rip.x * size.width, rip.y * size.height);
        final r = 7.0 + p * 21.0;
        // 2.5D perspective ellipse ripple lying flat on arena floor
        canvas.drawOval(
          Rect.fromCenter(center: rCenter, width: r * 2.0, height: r * 1.24),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2 * alpha + 0.6
            ..color = rip.color.withValues(alpha: alpha * 0.9),
        );
        if (p < 0.35) {
          final ir = 4.2 * (1.0 - p / 0.35);
          canvas.drawOval(
            Rect.fromCenter(center: rCenter, width: ir * 2.0, height: ir * 1.24),
            Paint()..color = rip.color.withValues(alpha: (1.0 - p / 0.35) * 0.85),
          );
        }
      }
    }
    if (isHuman && t.animState == TacticianAnimState.walk) {
      final dest = Offset(t.targetX * size.width, t.targetY * size.height);
      final dp = 0.82 + 0.18 * math.sin(animTime * 7.0);
      canvas.drawOval(
        Rect.fromCenter(center: dest, width: 19.0 * dp, height: 11.8 * dp),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xBB22C55E),
      );
      canvas.drawOval(
        Rect.fromCenter(center: dest, width: 9.0, height: 5.5),
        Paint()..color = const Color(0x5522C55E),
      );
    }

    final hop = t.animState == TacticianAnimState.walk
        ? math.sin(t.walkCycle).abs() * 4.5
        : t.animState == TacticianAnimState.celebrate
            ? math.sin(animTime * 14).abs() * 7.0
            : t.animState == TacticianAnimState.attack
                ? lunge * 9.0
                : math.sin(animTime * 3.0) * 1.6;
    final sz = math.min(size.width, size.height) * 0.15;
    final pedCenter = pos + Offset(0, sz * 0.36);
    final ringColor = isHuman ? const Color(0xFFFACC15) : const Color(0xFFF43F5E);

    // Soft borderless ground shadow beneath Tactician feet (no circular pedestal/ring)
    canvas.drawOval(
      Rect.fromCenter(
        center: pedCenter + const Offset(1.5, 1.5),
        width: sz * 0.62 * (1.0 - hop * 0.02).clamp(0.65, 1.0),
        height: sz * 0.20 * (1.0 - hop * 0.02).clamp(0.65, 1.0),
      ),
      Paint()..color = const Color(0x30000000),
    );

    final img = PixelAssetCache.instance.getTactician(t.tacticianId);
    if (img != null && t.animState != TacticianAnimState.eliminated) {
      final scaleBoost = 1.0 + lunge * 0.16;
      final srcRect = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      final dst = Rect.fromCenter(
        center: pos + Offset(0, -hop),
        width: sz * scaleBoost,
        height: sz * scaleBoost,
      );
      final shadowAlpha = (1.0 - hop * 0.03).clamp(0.45, 1.0);
      // Actual projected sprite cast silhouette shadow
      canvas.save();
      canvas.translate(pedCenter.dx, pedCenter.dy);
      canvas.transform(Matrix4.skewX(0.48).storage);
      canvas.scale(t.facingRight ? 0.88 : -0.88, 0.30);
      canvas.drawImageRect(
        img,
        srcRect,
        Rect.fromCenter(center: Offset(0, -sz * 0.42), width: sz * scaleBoost, height: sz * scaleBoost),
        Paint()
          ..filterQuality = FilterQuality.none
          ..colorFilter = ColorFilter.mode(
            const Color(0x66000000).withValues(alpha: 0.44 * shadowAlpha),
            BlendMode.srcIn,
          ),
      );
      canvas.restore();

      canvas.save();
      if (!t.facingRight) {
        canvas.translate(dst.center.dx, dst.center.dy);
        canvas.scale(-1, 1);
        canvas.translate(-dst.center.dx, -dst.center.dy);
      }
      // Subtle 2.5D depth extrusion backing silhouette
      canvas.drawImageRect(
        img,
        srcRect,
        dst.shift(const Offset(1.6, 1.5)),
        Paint()
          ..filterQuality = FilterQuality.none
          ..colorFilter = const ColorFilter.mode(Color(0x9904070D), BlendMode.srcIn),
      );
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
      canvas.drawImageRect(img, srcRect, dst, paint);
      canvas.restore();
    }

    // 3D Beveled HP Bar & Nameplate above Tactician
    const bw = 46.0;
    const bh = 5.5;
    final bTop = pos.dy - sz * 0.56 - hop * 0.25;
    final frameRect = Rect.fromLTWH(pos.dx - bw / 2 - 1.5, bTop - 1.5, bw + 3, bh + 3);
    canvas.drawRRect(
      RRect.fromRectAndRadius(frameRect.shift(const Offset(0, 2.2)), const Radius.circular(2.5)),
      Paint()..color = const Color(0xCC020408),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(frameRect, const Radius.circular(2.5)),
      Paint()..color = const Color(0xEE0C1322),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(frameRect, const Radius.circular(2.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = isHuman ? const Color(0xAAFACC15) : const Color(0xAAF43F5E),
    );
    final hpRatio = (t.displayHp / math.max(1, t.maxHp)).clamp(0.0, 1.0);
    if (hpRatio > 0) {
      final fillRect = Rect.fromLTWH(pos.dx - bw / 2, bTop, bw * hpRatio, bh);
      canvas.drawRect(
        fillRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: isHuman
                ? const [Color(0xFF86EFAC), Color(0xFF22C55E), Color(0xFF15803D)]
                : const [Color(0xFFFCA5A5), Color(0xFFEF4444), Color(0xFF991B1B)],
          ).createShader(fillRect),
      );
    }
    final labelText = isHuman ? '${t.displayHp}' : '${t.name} • ${t.displayHp}';
    final tp = TextPainter(
      text: TextSpan(
        text: labelText,
        style: TextStyle(
          color: isHuman ? const Color(0xFFFACC15) : const Color(0xFFFCA5A5),
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pillRect = Rect.fromCenter(
      center: Offset(pos.dx, bTop - 8.5),
      width: tp.width + 8.0,
      height: tp.height + 2.5,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect.shift(const Offset(0, 1.6)), const Radius.circular(4)),
      Paint()..color = const Color(0xCC020408),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, const Radius.circular(4)),
      Paint()..color = const Color(0xE00C1322),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(pillRect, const Radius.circular(4)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = ringColor.withValues(alpha: 0.72),
    );
    tp.paint(canvas, Offset(pos.dx - tp.width / 2, pillRect.top + 1.25));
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

  void _paintGodRays(Canvas canvas, Size size) {
    final rayCol = switch (set.mechanic) {
      SetMechanic.chosen => const Color(0xFFF9A8D4),
      SetMechanic.augments => const Color(0xFF67E8F9),
      SetMechanic.dragons => const Color(0xFFFB923C),
      SetMechanic.headliner => const Color(0xFFE879F9),
      _ => set.primaryColor,
    };
    final sway = math.sin(animTime * 0.45) * 18.0;
    for (int i = 0; i < 3; i++) {
      final baseX = size.width * (0.08 + i * 0.28) + sway * (i.isEven ? 1 : -0.6);
      final w = size.width * (0.14 + (i % 2) * 0.05);
      final ray = Path()
        ..moveTo(baseX, 0)
        ..lineTo(baseX + w, 0)
        ..lineTo(baseX + w + size.height * 0.36, size.height)
        ..lineTo(baseX + size.height * 0.22, size.height)
        ..close();
      canvas.drawPath(
        ray,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              rayCol.withValues(alpha: 0.09),
              rayCol.withValues(alpha: 0.03),
              const Color(0x00000000),
            ],
          ).createShader(Rect.fromLTWH(baseX, 0, w + size.height * 0.36, size.height)),
      );
    }
  }

  /// Builds a chamfered octagonal 2.5D polygon from a 4-corner perspective quad
  /// [topLeft, topRight, bottomRight, bottomLeft] so the arena feels organic
  /// like TFT Mobile instead of a harsh sharp-cornered rectangle.
  Path _chamferedQuadPath(List<Offset> c, {double chamfer = 0.14}) {
    Offset lerpPt(Offset a, Offset b, double t) =>
        Offset(a.dx + (b.dx - a.dx) * t, a.dy + (b.dy - a.dy) * t);

    final pts = <Offset>[
      lerpPt(c[0], c[1], chamfer),
      lerpPt(c[1], c[0], chamfer),
      lerpPt(c[1], c[2], chamfer * 1.15),
      lerpPt(c[2], c[1], chamfer * 1.15),
      lerpPt(c[2], c[3], chamfer),
      lerpPt(c[3], c[2], chamfer),
      lerpPt(c[3], c[0], chamfer * 1.15),
      lerpPt(c[0], c[3], chamfer * 1.15),
    ];

    final path = Path()..moveTo(pts[0].dx, pts[0].dy);
    for (int i = 1; i < pts.length; i++) {
      final prev = pts[i - 1];
      final curr = pts[i];
      if (i.isOdd) {
        path.lineTo(curr.dx, curr.dy);
      } else {
        final ctrl = lerpPt(prev, curr, 0.5);
        path.quadraticBezierTo(ctrl.dx, ctrl.dy, curr.dx, curr.dy);
      }
    }
    // Close smoothly across the last chamfer corner (pts[7] -> pts[0])
    final closeCtrl = lerpPt(pts[7], pts[0], 0.5);
    path.quadraticBezierTo(closeCtrl.dx, closeCtrl.dy, pts[0].dx, pts[0].dy);
    path.close();
    return path;
  }

  void _paintArenaDeck3D(Canvas canvas, HexLayout layout, Size size) {
    final s = (layout.radius / 22.0).clamp(0.65, 1.25);
    final innerCorners = layout.boardDeckCorners(marginX: 0.78, marginY: 0.64);
    final outerCorners = layout.boardDeckCorners(marginX: 1.18, marginY: 0.94);

    // Palette harmonized with each season (inspired by TFT Mobile's illuminated 2.5D hall)
    final accentNeon = switch (set.mechanic) {
      SetMechanic.chosen => const Color(0xFFF472B6),
      SetMechanic.augments => const Color(0xFF38BDF8),
      SetMechanic.dragons => const Color(0xFFFB923C),
      SetMechanic.headliner => const Color(0xFFC084FC),
      SetMechanic.reckoning => const Color(0xFFFACC15),
      _ => Color.lerp(set.primaryColor, const Color(0xFF818CF8), 0.35)!,
    };
    final wallHi = Color.lerp(set.tileAColor, const Color(0xFF3B3E6B), 0.56)!;
    final wallMid = Color.lerp(set.tileBColor, const Color(0xFF20224A), 0.62)!;
    final wallLo = Color.lerp(set.tileBColor, const Color(0xFF0E1028), 0.74)!;

    // ------------------------------------------------------------------
    // LAYER A: Full-Bleed 2.5D Architectural Hall & Tiled Side Walkways
    // ------------------------------------------------------------------
    final vpX = layout.boardCenterX;
    final vpY = -size.height * 0.52;
    final walkwayLight = Color.lerp(wallHi, const Color(0xFF474978), 0.30)!;
    final walkwayDark = Color.lerp(wallMid, const Color(0xFF1A1B3B), 0.45)!;

    // Perspective floor grid extending to all 4 edges of the screen
    final floorGridPaint = Paint()..style = PaintingStyle.fill;
    const rowsG = 8;
    const colsG = 14;
    for (int r = 0; r < rowsG; r++) {
      final t0 = math.pow(r / rowsG, 1.38).toDouble();
      final t1 = math.pow((r + 1) / rowsG, 1.38).toDouble();
      final y0 = t0 * size.height;
      final y1 = t1 * size.height;
      final spread0 = 0.58 + t0 * 0.92;
      final spread1 = 0.58 + t1 * 0.92;
      for (int c = -colsG ~/ 2; c < colsG ~/ 2; c++) {
        final nx0 = c / (colsG / 2.0);
        final nx1 = (c + 1) / (colsG / 2.0);
        final quad = Path()
          ..moveTo(vpX + nx0 * size.width * 0.62 * spread0, y0)
          ..lineTo(vpX + nx1 * size.width * 0.62 * spread0, y0)
          ..lineTo(vpX + nx1 * size.width * 0.62 * spread1, y1)
          ..lineTo(vpX + nx0 * size.width * 0.62 * spread1, y1)
          ..close();
        final isAlt = (r + c).isEven;
        floorGridPaint.color = (isAlt ? walkwayLight : walkwayDark)
            .withValues(alpha: isAlt ? 0.30 : 0.24);
        canvas.drawPath(quad, floorGridPaint);
      }
    }

    // Subtle perspective walkway seam lines radiating from vanishing point
    final seamPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9 * s
      ..color = accentNeon.withValues(alpha: 0.14);
    for (int i = -4; i <= 4; i++) {
      final bx = vpX + i * size.width * 0.18;
      final tx = vpX + (bx - vpX) * (0.0 - vpY) / (size.height - vpY);
      canvas.drawLine(Offset(tx, 0), Offset(bx, size.height), seamPaint);
    }

    // Angled left, right, and top outer stone architectural walls with vertical ribbed pillars
    final leftWallTop = Offset(outerCorners[0].dx - 110 * s, 0);
    final leftWallBot = Offset(0, size.height * 0.88);
    final leftWallInnerTop = Offset(outerCorners[0].dx - 52 * s, outerCorners[0].dy - 14 * s);
    final leftWallInnerBot = Offset(outerCorners[3].dx - 56 * s, outerCorners[3].dy + 34 * s);

    final leftWallPath = Path()
      ..moveTo(0, 0)
      ..lineTo(leftWallTop.dx, 0)
      ..lineTo(leftWallInnerTop.dx, leftWallInnerTop.dy)
      ..lineTo(leftWallInnerBot.dx, leftWallInnerBot.dy)
      ..lineTo(leftWallBot.dx, leftWallBot.dy)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      leftWallPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [wallLo, wallMid, wallHi.withValues(alpha: 0.88)],
        ).createShader(Rect.fromLTWH(0, 0, math.max(100, leftWallInnerBot.dx), size.height)),
    );

    final rightWallTop = Offset(outerCorners[1].dx + 110 * s, 0);
    final rightWallInnerTop = Offset(outerCorners[1].dx + 52 * s, outerCorners[1].dy - 14 * s);
    final rightWallInnerBot = Offset(outerCorners[2].dx + 56 * s, outerCorners[2].dy + 34 * s);

    final rightWallPath = Path()
      ..moveTo(size.width, 0)
      ..lineTo(rightWallTop.dx, 0)
      ..lineTo(rightWallInnerTop.dx, rightWallInnerTop.dy)
      ..lineTo(rightWallInnerBot.dx, rightWallInnerBot.dy)
      ..lineTo(size.width, size.height * 0.88)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(
      rightWallPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerRight,
          end: Alignment.centerLeft,
          colors: [wallLo, wallMid, wallHi.withValues(alpha: 0.88)],
        ).createShader(Rect.fromLTWH(
          math.min(size.width - 10, rightWallInnerTop.dx),
          0,
          math.max(10, size.width - rightWallInnerTop.dx),
          size.height,
        )),
    );

    // Top gallery parapet wall spanning between left & right hall walls
    final backWallTopY = math.max(0.0, outerCorners[0].dy - 36 * s);
    final backWallPath = Path()
      ..moveTo(leftWallTop.dx, 0)
      ..lineTo(rightWallTop.dx, 0)
      ..lineTo(rightWallInnerTop.dx, rightWallInnerTop.dy)
      ..lineTo(leftWallInnerTop.dx, leftWallInnerTop.dy)
      ..close();
    canvas.drawPath(
      backWallPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [wallLo, wallHi.withValues(alpha: 0.92)],
        ).createShader(Rect.fromLTWH(0, backWallTopY, size.width, outerCorners[0].dy + 20)),
    );

    // Vertical architectural ribbed buttresses along the angled side walls
    final ribPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.2 * s
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(wallHi, const Color(0xFFC4B5FD), 0.22)!.withValues(alpha: 0.55);
    final ribGlow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * s
      ..color = accentNeon.withValues(alpha: 0.42);
    for (int i = 0; i < 4; i++) {
      final t = (i + 0.5) / 4.0;
      final lx = leftWallInnerTop.dx + (leftWallInnerBot.dx - leftWallInnerTop.dx) * t;
      final ly = leftWallInnerTop.dy + (leftWallInnerBot.dy - leftWallInnerTop.dy) * t;
      canvas.drawLine(Offset(lx - 18 * s, ly - 24 * s), Offset(lx - 2 * s, ly + 8 * s), ribPaint);
      canvas.drawLine(Offset(lx - 16 * s, ly - 22 * s), Offset(lx - 2 * s, ly + 7 * s), ribGlow);

      final rx = rightWallInnerTop.dx + (rightWallInnerBot.dx - rightWallInnerTop.dx) * t;
      final ry = rightWallInnerTop.dy + (rightWallInnerBot.dy - rightWallInnerTop.dy) * t;
      canvas.drawLine(Offset(rx + 18 * s, ry - 24 * s), Offset(rx + 2 * s, ry + 8 * s), ribPaint);
      canvas.drawLine(Offset(rx + 16 * s, ry - 22 * s), Offset(rx + 2 * s, ry + 7 * s), ribGlow);
    }

    // Glowing neon trim tracing the recessed hall base perimeter
    final hallTrimPath = Path()
      ..moveTo(leftWallInnerBot.dx, leftWallInnerBot.dy)
      ..lineTo(leftWallInnerTop.dx, leftWallInnerTop.dy)
      ..lineTo(rightWallInnerTop.dx, rightWallInnerTop.dy)
      ..lineTo(rightWallInnerBot.dx, rightWallInnerBot.dy);
    canvas.drawPath(
      hallTrimPath,
      Paint()
        ..blendMode = BlendMode.plus
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5.0 * s
        ..color = accentNeon.withValues(alpha: 0.22),
    );
    canvas.drawPath(
      hallTrimPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s
        ..color = Color.lerp(accentNeon, const Color(0xFFFFFFFF), 0.45)!.withValues(alpha: 0.72),
    );

    // ------------------------------------------------------------------
    // LAYER B: Multi-Tier Sculpted 2.5D Trapezoid Arena Platform
    // ------------------------------------------------------------------
    final innerArena = _chamferedQuadPath(innerCorners, chamfer: 0.08);
    final outerRim = _chamferedQuadPath(outerCorners, chamfer: 0.11);

    // Grounded contact shadow beneath the raised arena dais
    canvas.save();
    canvas.translate(0, 11.0 * s);
    canvas.drawPath(
      outerRim,
      Paint()
        ..color = const Color(0x88000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
    );
    canvas.restore();

    // Thick extruded 3D stone bevel lip (left, right, and front faces)
    final lipDrop = 10.5 * s;
    canvas.save();
    canvas.translate(0, lipDrop);
    canvas.drawPath(
      outerRim,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(wallHi, const Color(0xFF1E1B4B), 0.35)!,
            const Color(0xFF0A0D1C),
          ],
        ).createShader(outerRim.getBounds()),
    );
    canvas.restore();

    // Elevated outer carved stone terrace
    final rimBounds = outerRim.getBounds();
    final terraceHi = Color.lerp(set.tileAColor, const Color(0xFF6366F1), 0.20)!;
    final terraceLo = Color.lerp(set.tileBColor, const Color(0xFF1E1B4B), 0.42)!;
    canvas.drawPath(
      outerRim,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(terraceHi, const Color(0xFF94A3B8), 0.22)!.withValues(alpha: 0.96),
            terraceLo.withValues(alpha: 0.98),
          ],
        ).createShader(rimBounds),
    );
    // Glowing beveled outer rim contour
    canvas.drawPath(
      outerRim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * s
        ..color = Color.lerp(accentNeon, const Color(0xFFE2E8F0), 0.32)!
            .withValues(alpha: 0.62),
    );

    // Continuous unified arena battleground floor (warm stone + seasonal tint)
    final floorBounds = innerArena.getBounds();
    final floorCenterColor = Color.lerp(set.tileAColor, accentNeon, 0.22)!;
    final floorMidColor = Color.lerp(set.tileAColor, set.tileBColor, 0.48)!;
    final floorEdgeColor = Color.lerp(set.tileBColor, const Color(0xFF1E1B4B), 0.36)!;
    canvas.drawPath(
      innerArena,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.05),
          radius: 0.88,
          colors: [
            Color.lerp(floorCenterColor, const Color(0xFF334155), 0.24)!,
            Color.lerp(floorMidColor, const Color(0xFF1E293B), 0.32)!,
            floorEdgeColor,
          ],
          stops: const [0.0, 0.56, 1.0],
        ).createShader(floorBounds),
    );

    // Clip inner floor details (spotlight wash, geometric diamond inlays, centerpiece crest)
    canvas.save();
    canvas.clipPath(innerArena);

    // Subtle geometric angled floor diamond carpet (inspired by TFT Mobile's ornate floor)
    final arenaMid = layout.centerOfFloat(3.5, 3.0);
    final diamRx = floorBounds.width * 0.42;
    final diamRy = floorBounds.height * 0.44;
    final diamondOuter = Path()
      ..moveTo(arenaMid.dx, arenaMid.dy - diamRy)
      ..lineTo(arenaMid.dx + diamRx, arenaMid.dy)
      ..lineTo(arenaMid.dx, arenaMid.dy + diamRy)
      ..lineTo(arenaMid.dx - diamRx, arenaMid.dy)
      ..close();
    canvas.drawPath(
      diamondOuter,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * s
        ..color = accentNeon.withValues(alpha: 0.16),
    );
    final diamondInner = Path()
      ..moveTo(arenaMid.dx, arenaMid.dy - diamRy * 0.62)
      ..lineTo(arenaMid.dx + diamRx * 0.62, arenaMid.dy)
      ..lineTo(arenaMid.dx, arenaMid.dy + diamRy * 0.62)
      ..lineTo(arenaMid.dx - diamRx * 0.62, arenaMid.dy)
      ..close();
    canvas.drawPath(
      diamondInner,
      Paint()..color = accentNeon.withValues(alpha: 0.055),
    );
    canvas.drawPath(
      diamondInner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1 * s
        ..color = Color.lerp(accentNeon, const Color(0xFFFDE68A), 0.35)!
            .withValues(alpha: 0.18),
    );

    // Soft top-down key-light wash across center of arena
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(layout.boardCenterX, floorBounds.top + floorBounds.height * 0.40),
        width: floorBounds.width * 0.88,
        height: floorBounds.height * 0.72,
      ),
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            accentNeon.withValues(alpha: 0.13),
            const Color(0x00000000),
          ],
        ).createShader(floorBounds),
    );

    // Layered circular centerpiece medallion (purely radial, NO horizontal divider line!)
    final embRx = layout.radius * 2.45;
    final embRy = embRx * layout.tiltY;
    final pulse = 0.82 + 0.18 * math.sin(animTime * 2.0);
    final embColor = Color.lerp(accentNeon, const Color(0xFFF5D08A), 0.42)!;

    canvas.drawOval(
      Rect.fromCenter(center: arenaMid, width: embRx * 2.05, height: embRy * 2.05),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * s
        ..color = embColor.withValues(alpha: 0.19 * pulse),
    );
    canvas.drawOval(
      Rect.fromCenter(center: arenaMid, width: embRx * 1.44, height: embRy * 1.44),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * s
        ..color = embColor.withValues(alpha: 0.14),
    );
    canvas.drawOval(
      Rect.fromCenter(center: arenaMid, width: embRx * 0.54, height: embRy * 0.54),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * s
        ..color = embColor.withValues(alpha: 0.16),
    );
    for (int i = 0; i < 8; i++) {
      final a = i * (math.pi / 4) + math.pi / 8;
      canvas.drawLine(
        Offset(
          arenaMid.dx + math.cos(a) * embRx * 0.72,
          arenaMid.dy + math.sin(a) * embRy * 0.72,
        ),
        Offset(
          arenaMid.dx + math.cos(a) * embRx * 0.99,
          arenaMid.dy + math.sin(a) * embRy * 0.99,
        ),
        Paint()
          ..strokeWidth = 1.2 * s
          ..strokeCap = StrokeCap.round
          ..color = embColor.withValues(alpha: 0.14),
      );
    }
    canvas.restore();

    // Inner glowing rim tracing the arena deck perimeter
    canvas.drawPath(
      innerArena,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * s
        ..color = Color.lerp(embColor, accentNeon, 0.45)!.withValues(alpha: 0.52),
    );

    // ------------------------------------------------------------------
    // LAYER C: Integrated 3D Sculpted Bench Trough & Bottom Parapet
    // (Raised cleanly above the bottom screen edge to match raised bench UI!)
    // ------------------------------------------------------------------
    final troughBotY = size.height - benchBottomMargin;
    final troughTopY = troughBotY - benchHeight;
    final benchHalfW = math.min(
      size.width * 0.39,
      math.max(190.0, (outerCorners[2].dx - outerCorners[3].dx) * 0.50),
    );
    final bLeft = layout.boardCenterX - benchHalfW;
    final bRight = layout.boardCenterX + benchHalfW;

    // Thick front parapet wall spanning below the bench down to the bottom edge
    final parapetPath = Path()
      ..moveTo(0, troughTopY + 12 * s)
      ..lineTo(bLeft - 14 * s, troughTopY - 4 * s)
      ..lineTo(bRight + 14 * s, troughTopY - 4 * s)
      ..lineTo(size.width, troughTopY + 12 * s)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      parapetPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(wallHi, const Color(0xFF475569), 0.25)!,
            wallMid,
            const Color(0xFF070A16),
          ],
          stops: const [0.0, 0.42, 1.0],
        ).createShader(Rect.fromLTWH(0, troughTopY - 4 * s, size.width, size.height - troughTopY + 4 * s)),
    );

    // Glowing horizontal front ledge line above bottom edge
    canvas.drawLine(
      Offset(bLeft - 12 * s, troughTopY - 3 * s),
      Offset(bRight + 12 * s, troughTopY - 3 * s),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 * s
        ..color = Color.lerp(accentNeon, const Color(0xFFBAE6FD), 0.45)!.withValues(alpha: 0.65),
    );

    // Recessed glowing 3D stone trough directly behind the floating Flutter bench slots
    final troughRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(bLeft - 6, troughTopY - 3, bRight + 6, troughBotY + 3),
      const Radius.circular(8),
    );
    canvas.drawRRect(
      troughRect.shift(const Offset(0, 4)),
      Paint()..color = const Color(0xAA05070F),
    );
    canvas.drawRRect(
      troughRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(accentNeon, const Color(0xFF1E293B), 0.66)!,
            Color.lerp(wallLo, const Color(0xFF0F172A), 0.65)!,
          ],
        ).createShader(troughRect.outerRect),
    );
    canvas.drawRRect(
      troughRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Color.lerp(accentNeon, const Color(0xFFE0F2FE), 0.35)!.withValues(alpha: 0.60),
    );

    // Chunky sculpted left & right stone buttresses framing the raised bench trough
    for (final isL in [true, false]) {
      final bx = isL ? bLeft - 18 * s : bRight + 18 * s;
      final bw = 18 * s;
      final buttress = RRect.fromRectAndRadius(
        Rect.fromLTRB(bx - bw * 0.5, troughTopY - 8 * s, bx + bw * 0.5, troughBotY + 10 * s),
        Radius.circular(4 * s),
      );
      canvas.drawRRect(
        buttress,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(wallHi, const Color(0xFF94A3B8), 0.34)!,
              wallLo,
            ],
          ).createShader(buttress.outerRect),
      );
      canvas.drawRRect(
        buttress,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1 * s
          ..color = accentNeon.withValues(alpha: 0.48),
      );
    }
  }

  /// Subtle 3D Hexcore Augment Pedestal glow on the arena floor edge matching
  /// the tier colors of the player's / opponent's chosen augments.
  void _paintAugmentPedestal(
    Canvas canvas,
    HexLayout layout,
    Size size,
    List<String> augIds, {
    required bool isHuman,
  }) {
    final s = (layout.radius / 22.0).clamp(0.65, 1.2);
    final deck = layout.boardDeckCorners(marginX: 1.02, marginY: 0.80);
    final anchor = isHuman
        ? deck[3] + Offset(-16.0 * s, -4.0 * s)
        : deck[1] + Offset(14.0 * s, 10.0 * s);

    final glowCol = augIds.isEmpty
        ? set.primaryColor.withValues(alpha: 0.22)
        : (AugmentsData.byId(augIds.last)?.tier.color ?? const Color(0xFF38BDF8));

    // Recessed hexcore base plate
    final basePath = Path();
    for (int k = 0; k < 6; k++) {
      final a = (60 * k - 30) * math.pi / 180.0;
      final px = anchor.dx + math.cos(a) * 14.0 * s;
      final py = anchor.dy + math.sin(a) * 14.0 * s * layout.tiltY;
      if (k == 0) {
        basePath.moveTo(px, py);
      } else {
        basePath.lineTo(px, py);
      }
    }
    basePath.close();
    canvas.drawPath(basePath, Paint()..color = const Color(0xAA0A0F1D));
    canvas.drawPath(
      basePath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 * s
        ..color = glowCol.withValues(alpha: augIds.isEmpty ? 0.35 : 0.85),
    );

    // Tier crystals stacked vertically when augments have been selected
    for (int i = 0; i < math.min(3, augIds.length); i++) {
      final aug = AugmentsData.byId(augIds[i]);
      final tCol = switch (aug?.tier) {
        AugmentTier.prismatic => const Color(0xFFE879F9),
        AugmentTier.gold => const Color(0xFFFACC15),
        _ => const Color(0xFFCBD5E1),
      };
      final bob = math.sin(animTime * 3.0 + i * 1.4) * 1.4 * s;
      final gemPos = anchor + Offset((i - (augIds.length - 1) * 0.5) * 6.5 * s, -8.5 * s - i * 3.0 * s + bob);
      canvas.drawCircle(
        gemPos,
        5.5 * s,
        Paint()
          ..blendMode = BlendMode.plus
          ..color = tCol.withValues(alpha: 0.30),
      );
      canvas.drawCircle(gemPos, 2.8 * s, Paint()..color = tCol);
    }
  }

  void _paintCornerPillars3D(Canvas canvas, HexLayout layout, {required bool isFront}) {
    final c = layout.boardDeckCorners(marginX: 1.06, marginY: 0.88);
    final crystalColor = switch (set.mechanic) {
      SetMechanic.chosen => const Color(0xFFF472B6),
      SetMechanic.augments => const Color(0xFF38BDF8),
      SetMechanic.dragons => const Color(0xFFF97316),
      SetMechanic.headliner => const Color(0xFFC084FC),
      SetMechanic.reckoning => const Color(0xFFFACC15),
      _ => const Color(0xFFC084FC),
    };
    final crystalCore = Color.lerp(crystalColor, const Color(0xFFFFFFFF), 0.78)!;

    final targets = isFront
        ? [
            (c[3] + const Offset(-14, 2), layout.nearScale * 0.92),
            (c[2] + const Offset(14, 2), layout.nearScale * 0.92),
          ]
        : [
            (c[0] + const Offset(-12, 2), layout.farScale * 0.88),
            (c[1] + const Offset(12, 2), layout.farScale * 0.88),
          ];

    for (int idx = 0; idx < targets.length; idx++) {
      final (basePos, sc) = targets[idx];
      final flick = math.sin(animTime * 4.2 + idx * 2.1 + (isFront ? 1.0 : 0.0));

      // Glowing ambient light pool cast onto surrounding floor
      final poolRect = Rect.fromCenter(
        center: basePos,
        width: 68 * sc,
        height: 34 * sc,
      );
      canvas.drawOval(
        poolRect,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(
            colors: [
              crystalColor.withValues(alpha: 0.28 + flick * 0.04),
              const Color(0x00000000),
            ],
          ).createShader(poolRect),
      );

      // Chunky 3D sculpted stone plinth & vertical pillar base
      canvas.drawOval(
        Rect.fromCenter(center: basePos + Offset(0, 4.5 * sc), width: 22 * sc, height: 9.5 * sc),
        Paint()..color = const Color(0x77000000),
      );
      final plinthRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: basePos + Offset(0, -1.5 * sc), width: 16 * sc, height: 11 * sc),
        Radius.circular(2.5 * sc),
      );
      canvas.drawRRect(
        plinthRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF94A3B8), Color(0xFF334155), Color(0xFF0F172A)],
          ).createShader(plinthRect.outerRect),
      );
      canvas.drawRRect(
        plinthRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9 * sc
          ..color = crystalColor.withValues(alpha: 0.50),
      );

      // Faceted glowing 3D crystal brazier torch
      final hoverY = (-13.0 + flick * 1.4) * sc;
      final crystalPos = basePos + Offset(0, hoverY);
      final gem = Path()
        ..moveTo(crystalPos.dx, crystalPos.dy - 11.5 * sc)
        ..lineTo(crystalPos.dx + 6.4 * sc, crystalPos.dy - 1.5 * sc)
        ..lineTo(crystalPos.dx + 4.2 * sc, crystalPos.dy + 6.8 * sc)
        ..lineTo(crystalPos.dx - 4.2 * sc, crystalPos.dy + 6.8 * sc)
        ..lineTo(crystalPos.dx - 6.4 * sc, crystalPos.dy - 1.5 * sc)
        ..close();
      final gemFacet = Path()
        ..moveTo(crystalPos.dx, crystalPos.dy - 11.5 * sc)
        ..lineTo(crystalPos.dx + 6.4 * sc, crystalPos.dy - 1.5 * sc)
        ..lineTo(crystalPos.dx, crystalPos.dy + 1.5 * sc)
        ..close();

      canvas.drawCircle(
        crystalPos,
        14.5 * sc,
        Paint()
          ..blendMode = BlendMode.plus
          ..color = crystalColor.withValues(alpha: 0.34 + flick * 0.06),
      );
      canvas.drawPath(gem, Paint()..color = crystalColor.withValues(alpha: 0.92));
      canvas.drawPath(gemFacet, Paint()..color = crystalCore.withValues(alpha: 0.72));
      canvas.drawCircle(
        crystalPos + Offset(-1.2 * sc, -2.5 * sc),
        2.6 * sc,
        Paint()
          ..blendMode = BlendMode.plus
          ..color = crystalCore,
      );
    }
  }

  void _paintAmbientParticlesLayer(Canvas canvas, Size size, {required bool isNear}) {
    final pColor = switch (set.mechanic) {
      SetMechanic.chosen => const Color(0xFFF9A8D4),
      SetMechanic.augments => const Color(0xFF67E8F9),
      SetMechanic.dragons => const Color(0xFFFB923C),
      SetMechanic.headliner => const Color(0xFFE879F9),
      _ => set.primaryColor,
    };
    final paint = Paint()..isAntiAlias = false;
    final count = isNear ? 8 : 12;
    for (int i = 0; i < count; i++) {
      final seed = (isNear ? 131.7 : 73.13) * (i + 1);
      final speed = (isNear ? 18.0 : 8.5) + (i % 5) * (isNear ? 4.2 : 2.6);
      final x = ((seed * 19 + animTime * (i.isEven ? speed * 0.65 : -speed * 0.45)) % size.width).abs();
      final y = ((seed * 11 + animTime * (set.mechanic == SetMechanic.dragons ? -speed : speed)) %
              size.height)
          .abs();
      final alpha = (isNear ? 0.30 : 0.16) +
          (isNear ? 0.32 : 0.18) * (0.5 + 0.5 * math.sin(animTime * (isNear ? 3.2 : 2.0) + i));
      paint.color = pColor.withValues(alpha: alpha);
      final sz = isNear ? ((i % 3 == 0) ? 4.2 : 2.8) : ((i % 3 == 0) ? 2.4 : 1.6);
      canvas.drawRect(Rect.fromLTWH(x, y, sz, sz), paint);
    }
  }

  void _paintPlanningUnits(Canvas canvas, HexLayout layout) {
    final board = List<UnitInstance>.from(viewedPlayer.boardUnits)
      ..sort((a, b) => (a.boardRow ?? 0).compareTo(b.boardRow ?? 0));
    for (int i = 0; i < board.length; i++) {
      final u = board[i];
      if (u == draggingUnit) continue;
      final champ = set.getChampion(u.championId);
      if (champ == null) continue;
      final rowD = u.boardRow!.toDouble();
      final center = layout.centerOf(rowD, u.boardCol!.toDouble());
      final depthScale = layout.perspectiveScaleAt(rowD);
      final isSelected = u.id == selectedUnitId;

      if (isSelected) {
        canvas.drawPath(
          layout.hexPathAt(rowD, u.boardCol!.toDouble(), scale: 0.94),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.8 * depthScale
            ..color = const Color(0xFFFACC15),
        );
      } else if (itemEquipMode && !isScouting) {
        canvas.drawPath(
          layout.hexPathAt(rowD, u.boardCol!.toDouble(), scale: 0.90),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2 * depthScale
            ..color = const Color(0xFF34D399),
        );
      }

      if (u.isChosen) {
        final glowR = layout.radius * depthScale * (0.78 + 0.08 * math.sin(animTime * 4));
        canvas.drawOval(
          Rect.fromCenter(
            center: center,
            width: glowR * 2.1,
            height: glowR * 2.1 * layout.tiltY,
          ),
          Paint()
            ..blendMode = BlendMode.plus
            ..color = const Color(0xFFFBBF24).withValues(alpha: 0.24),
        );
      }

      // Subtle breathing idle animation during planning
      final phase = animTime * 3.2 + i * 1.1;
      final bob = math.sin(phase) * 1.8 * depthScale;
      final breatheY = 1.0 + math.sin(phase) * 0.035;
      final breatheX = 1.0 - math.sin(phase) * 0.025;
      final starMult = switch (u.starLevel) {
        2 => 1.8,
        3 => 3.24,
        4 => 5.20,
        _ => 1.0,
      };
      final planHp = champ.hp * starMult;
      _drawUnitToken(
        canvas,
        center: center + Offset(0, bob),
        shadowCenter: center,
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
        maxHp: planHp,
        currentHp: planHp,
        shieldAmount: 0,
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
      final depthScale = layout.perspectiveScaleAt(u.lastDeathRow);
      final center = layout.centerOfFloat(u.lastDeathRow, u.lastDeathCol) +
          Offset(0, t * 8.0 * depthScale);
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
        maxHp: u.maxHp,
        currentHp: 0,
        shieldAmount: 0,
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
      final depthScale = layout.perspectiveScaleAt(u.visualRow);
      final phase = animTime * 4.0 + i * 1.3;

      // Render 4 fading dash/blink afterimages behind moving unit
      if (u.afterimageTimer > 0.04) {
        final sheet = u.pveSpriteKey == null
            ? PixelAssetCache.instance.getSpriteSheet(u.championId)
            : null;
        final sprite = u.pveSpriteKey != null
            ? PixelAssetCache.instance.getPve(u.pveSpriteKey!)
            : (sheet ?? PixelAssetCache.instance.getChibi(u.championId));
        if (sprite != null) {
          final srcRect = sheet != null
              ? _sheetFrameRect(
                  sheet,
                  PixelAssetCache.instance.getArtEntry(u.championId),
                  row: u.castAnim > 0.04 ? 3 : (u.attackAnim > 0.04 ? 2 : 1),
                  col: (u.walkPhase * 1.8).floor() %
                      (PixelAssetCache.instance.getArtEntry(u.championId)?.sheetCols ?? 4),
                )
              : Rect.fromLTWH(0, 0, sprite.width.toDouble(), sprite.height.toDouble());
          final ghostCol = u.combatProfile.element.primary;
          final starScale = (u.cost >= 8 || (u.spriteArchetype == 'dragon' && !u.isPvE))
              ? 1.56
              : (u.starLevel >= 4
                  ? 1.54
                  : u.starLevel == 3
                      ? 1.44
                      : u.starLevel == 2
                          ? 1.32
                          : 1.24);
          final gSize = layout.radius * u.modelScale * depthScale * starScale * 1.12;
          for (int g = 0; g < 4; g++) {
            final frac = 0.16 + g * 0.21;
            final gr = u.dashFromRow + (u.visualRow - u.dashFromRow) * frac;
            final gc = u.dashFromCol + (u.visualCol - u.dashFromCol) * frac;
            final gPos = layout.centerOfFloat(gr, gc);
            final gAlpha = (u.afterimageTimer * (0.14 + g * 0.11)).clamp(0.0, 0.56);
            final dst = Rect.fromCenter(center: gPos, width: gSize, height: gSize);
            canvas.save();
            if (!u.facingRight) {
              canvas.translate(gPos.dx, gPos.dy);
              canvas.scale(-1, 1);
              canvas.translate(-gPos.dx, -gPos.dy);
            }
            canvas.drawImageRect(
              sprite,
              srcRect,
              dst,
              Paint()
                ..filterQuality = FilterQuality.medium
                ..blendMode = BlendMode.plus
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
          bob = -hop * 6.8;
          tilt = dir * 0.08 + math.sin(u.walkPhase) * 0.16;
          squashX = 1.0 - hop * 0.09 + (1.0 - hop) * 0.07;
          squashY = 1.0 + hop * 0.09 - (1.0 - hop) * 0.06;
        case UnitAnimState.attack:
          // Crisp 3-phase animation: wind-up (0..0.25) -> explosive strike snap (0.25..0.58) -> damped follow-through
          final p = (1.0 - u.attackAnim).clamp(0.0, 1.0);
          final double phaseVal;
          if (p < 0.25) {
            phaseVal = -(p / 0.25) * 0.42; // anticipation pull-back
          } else if (p < 0.58) {
            final sp = (p - 0.25) / 0.33;
            phaseVal = -0.42 + (1.42) * math.sin(sp * math.pi * 0.5);
          } else {
            final rp = (p - 0.58) / 0.42;
            phaseVal = math.cos(rp * math.pi * 0.5) * (1.0 - rp * 0.25);
          }
          final side = u.attackSide;
          switch (u.combatProfile.attackStyle) {
            case AttackStyle.swordSlash:
              tilt = dir * phaseVal * 0.36 * side;
              extraOffsetX = dir * phaseVal * 5.0;
              squashX = 1.0 + phaseVal * 0.18;
              squashY = 1.0 - phaseVal * 0.10;
            case AttackStyle.heavySlam:
              bob = p < 0.42 ? -(p / 0.42) * 12.0 : -(1.0 - ((p - 0.42) / 0.58)) * 3.0;
              tilt = dir * (p < 0.38 ? -0.28 : phaseVal * 0.40);
              squashX = 1.0 + (p >= 0.42 ? 0.24 * math.max(0.0, phaseVal) : -0.10);
              squashY = 1.0 + (p < 0.42 ? 0.16 : -0.18 * math.max(0.0, phaseVal));
            case AttackStyle.twinDagger:
              tilt = dir * phaseVal * 0.38;
              extraOffsetX = dir * phaseVal * 6.5;
              squashX = 1.0 + phaseVal * 0.20;
              squashY = 1.0 - phaseVal * 0.13;
            case AttackStyle.spearThrust:
              tilt = dir * phaseVal * 0.18;
              extraOffsetX = dir * phaseVal * 8.5;
              squashX = 1.0 + phaseVal * 0.25;
              squashY = 1.0 - phaseVal * 0.12;
            case AttackStyle.brawlerPunch:
              tilt = dir * phaseVal * 0.26 * side;
              extraOffsetX = dir * phaseVal * 6.5;
              squashX = 1.0 + phaseVal * 0.18;
              squashY = 1.0 - phaseVal * 0.08;
            case AttackStyle.beastClaw:
              bob = -math.max(0.0, phaseVal) * 6.0;
              tilt = dir * phaseVal * 0.34;
              extraOffsetX = dir * phaseVal * 5.0;
              squashX = 1.0 + phaseVal * 0.20;
              squashY = 1.0 - phaseVal * 0.11;
            case AttackStyle.bowArrow:
              tilt = -dir * math.sin(p * math.pi) * 0.18;
              extraOffsetX = -dir * (p < 0.4 ? p * 8.0 : (1 - p) * 4.0);
              squashX = 1.0 - math.sin(p * math.pi) * 0.12;
              squashY = 1.0 + math.sin(p * math.pi) * 0.10;
            case AttackStyle.gunBullet:
              final kick = p < 0.25 ? p / 0.25 : (1.0 - p) / 0.75;
              tilt = -dir * kick * 0.22;
              extraOffsetX = -dir * kick * 5.0;
              squashX = 1.0 - kick * 0.10;
              squashY = 1.0 + kick * 0.08;
            case AttackStyle.thrownBlade:
              tilt = dir * phaseVal * 0.30 * side;
              squashX = 1.0 + phaseVal * 0.12;
              squashY = 1.0 - phaseVal * 0.07;
            case AttackStyle.magicOrb:
              bob = -math.sin(p * math.pi) * 6.0;
              squashX = 1.0 - math.sin(p * math.pi) * 0.06;
              squashY = 1.0 + math.sin(p * math.pi) * 0.14;
            case AttackStyle.musicWave:
              bob = -math.sin(p * math.pi) * 5.5;
              tilt = math.sin(p * math.pi * 2) * 0.14;
              squashX = 1.0 + math.sin(p * math.pi) * 0.10;
              squashY = 1.0 + math.sin(p * math.pi) * 0.08;
            case AttackStyle.dragonBreath:
              bob = -math.sin(p * math.pi) * 7.5;
              tilt = dir * phaseVal * 0.24;
              squashX = 1.0 + math.sin(p * math.pi) * 0.18;
              squashY = 1.0 + math.sin(p * math.pi) * 0.12;
          }
        case UnitAnimState.cast:
          final castP = math.sin(u.castAnim * math.pi);
          switch (u.combatProfile.castMotion) {
            case CastMotion.spin:
              final c = math.cos(u.spinAngle);
              spinScaleX = c.abs().clamp(0.18, 1.0) * (c < 0 ? -1.0 : 1.0);
              tilt = math.sin(u.spinAngle) * 0.12;
              bob = -3.5 - math.sin(u.spinAngle * 2).abs() * 3.5;
            case CastMotion.leapSlam:
              final ascending = u.castAnim > 0.42;
              squashX = ascending ? 0.86 : 1.28;
              squashY = ascending ? 1.24 : 0.76;
              tilt = dir * (ascending ? -0.18 : 0.30);
            case CastMotion.blinkBackstab:
              tilt = dir * castP * 0.38;
              squashX = 1.0 + castP * 0.24;
              squashY = 1.0 - castP * 0.15;
            case CastMotion.dashThrough:
              tilt = dir * castP * 0.34;
              extraOffsetX = dir * castP * 7.0;
              squashX = 1.0 + castP * 0.22;
              squashY = 1.0 - castP * 0.12;
            case CastMotion.channelBeam:
              extraOffsetX = math.sin(animTime * 54) * 1.8 * castP;
              tilt = -dir * castP * 0.10;
              squashX = 1.0 + castP * 0.16;
              squashY = 1.0 + castP * 0.16;
            case CastMotion.channelVolley:
              extraOffsetX = -dir * (0.5 + 0.5 * math.sin(animTime * 38)) * 3.2;
              tilt = -dir * 0.14 * castP;
              squashX = 1.0 + castP * 0.10;
              squashY = 1.0 + castP * 0.10;
            case CastMotion.channelSky:
              squashX = 1.0 + castP * 0.18;
              squashY = 1.0 + castP * 0.22;
            case CastMotion.fortifyRoar:
              squashX = 1.0 + castP * 0.24;
              squashY = 1.0 + castP * 0.24;
              bob = -castP * 5.0;
            case CastMotion.sanctuaryPulse:
              squashX = 1.0 + castP * 0.14;
              squashY = 1.0 + castP * 0.18;
          }
        case UnitAnimState.hit:
          tilt = -dir * u.hitFlash * 0.22;
          squashX = 1.0 + u.hitFlash * 0.14;
          squashY = 1.0 - u.hitFlash * 0.13;
        case UnitAnimState.death:
          break;
        case UnitAnimState.idle:
          bob = math.sin(phase) * 1.8;
          squashY = 1.0 + math.sin(phase) * 0.045;
          squashX = 1.0 - math.sin(phase) * 0.035;
      }

      final totalJump = u.hopHeight + u.knockupHeight + u.castJumpHeight;
      final shadowPos = layout.centerOfFloat(u.visualRow, u.visualCol) +
          Offset(u.lungeOffsetX + u.recoilOffsetX, u.lungeOffsetY + u.recoilOffsetY);
      final center = shadowPos + Offset(extraOffsetX, bob - totalJump);
      final pop = 1.0 + u.impactScalePulse;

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
        maxHp: u.maxHp,
        currentHp: u.hp,
        shieldAmount: u.shield,
        liveUnit: u,
        hexLayout: layout,
        itemIds: u.itemIds,
        thiefTempItems: u.thiefTempItems,
        flipX: !u.facingRight,
        hitFlash: u.hitFlash,
        hitTintColor: u.hitTintColor,
        castFlash: u.castFlash,
        castAnim: u.castAnim,
        attackAnim: u.attackAnim,
        squashX: squashX * spinScaleX * pop,
        squashY: squashY * pop,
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

  static Rect _sheetFrameRect(
    ui.Image sheet,
    ArtEntry? entry, {
    required int row,
    required int col,
  }) {
    final cols = entry?.sheetCols ?? 4;
    final rows = entry?.sheetRows ?? 4;
    final fw = sheet.width / cols;
    final fh = sheet.height / rows;
    final r = row.clamp(0, rows - 1);
    final c = col.clamp(0, cols - 1);
    return Rect.fromLTWH(c * fw, r * fh, fw, fh);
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
    double maxHp = 1000,
    double currentHp = 1000,
    double shieldAmount = 0,
    CombatUnit? liveUnit,
    HexLayout? hexLayout,
    required List<String> itemIds,
    List<String> thiefTempItems = const [],
    bool flipX = false,
    double hitFlash = 0,
    Color hitTintColor = const Color(0xFFFFFFFF),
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
    final starScale = isDragon
        ? 1.56
        : (starLevel >= 4
            ? 1.54
            : starLevel == 3
                ? 1.44
                : starLevel == 2
                    ? 1.32
                    : 1.24);
    final pulse = 1.0 + attackAnim * 0.07 + castAnim * 0.09;
    final drawSize = radius * starScale * pulse;
    final isDead = animState == UnitAnimState.death;
    final alpha = isDead ? (1.0 - deathProgress).clamp(0.0, 1.0) : 1.0;

    // Soft borderless ground shadow beneath unit (no circular pedestal/foot ring)
    if (!isDead) {
      final sc = shadowCenter ?? center;
      final shadowScale = (1.0 - jumpHeight * 0.014).clamp(0.48, 1.0);
      final shadowAlpha = (1.0 - jumpHeight * 0.016).clamp(0.32, 1.0);

      // Subtle borderless contact shadow directly under feet
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(sc.dx, sc.dy + radius * 0.45),
          width: radius * 0.88 * shadowScale,
          height: radius * 0.24 * shadowScale,
        ),
        Paint()..color = const Color(0x40000000).withValues(alpha: 0.34 * shadowAlpha),
      );

      // On-unit 2-hex aura items (Ionic Spark purple / Evenshroud blue)
      if (liveUnit != null) {
        if (liveUnit.hasIonicSpark) {
          final ip = 0.5 + 0.5 * math.sin(animTime * 4.5);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(sc.dx, sc.dy + radius * 0.35),
              width: radius * (3.6 + ip * 0.25),
              height: radius * (1.8 + ip * 0.14),
            ),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = const Color(0xFFA855F7).withValues(alpha: 0.22 + ip * 0.14),
          );
        }
        if (liveUnit.hasEvenshroud) {
          final ep = 0.5 + 0.5 * math.sin(animTime * 3.8 + 1.4);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset(sc.dx, sc.dy + radius * 0.35),
              width: radius * (3.4 + ep * 0.25),
              height: radius * (1.7 + ep * 0.14),
            ),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.4
              ..color = const Color(0xFF60A5FA).withValues(alpha: 0.20 + ep * 0.14),
          );
        }
        // Titan's Resolve max-stack sparkles
        if (liveUnit.hasTitans && liveUnit.titanStacks >= 25) {
          for (int k = 0; k < 4; k++) {
            final a = animTime * 5.2 + k * (math.pi / 2);
            final sx = sc.dx + math.cos(a) * radius * 0.78;
            final sy = sc.dy + radius * 0.26 + math.sin(a) * radius * 0.24;
            canvas.drawCircle(
              Offset(sx, sy),
              2.6,
              Paint()..blendMode = BlendMode.plus..color = const Color(0xFFFEF08A),
            );
          }
        }
      }

      // Subtle floating diamond sparkles for 4★ and 3★ prestige units (no oval foot halo)
      if (starLevel >= 4) {
        for (int s = 0; s < 6; s++) {
          final a = animTime * 3.4 + s * (math.pi / 3);
          final sx = sc.dx + math.cos(a) * radius * 0.80;
          final sy = sc.dy + radius * 0.30 + math.sin(a) * radius * 0.22;
          canvas.save();
          canvas.translate(sx, sy);
          canvas.rotate(math.pi / 4);
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: 4.4, height: 4.4),
            Paint()
              ..blendMode = BlendMode.plus
              ..color = (s.isEven ? const Color(0xFF38BDF8) : const Color(0xFFE0F2FE))
                  .withValues(alpha: 0.85),
          );
          canvas.restore();
        }
      } else if (starLevel >= 3) {
        for (int s = 0; s < 4; s++) {
          final a = animTime * 2.6 + s * (math.pi / 2);
          final sx = sc.dx + math.cos(a) * radius * 0.70;
          final sy = sc.dy + radius * 0.32 + math.sin(a) * radius * 0.20;
          canvas.drawRect(
            Rect.fromCenter(center: Offset(sx, sy), width: 3.2, height: 3.2),
            Paint()
              ..blendMode = BlendMode.plus
              ..color = const Color(0xFFFEF08A).withValues(alpha: 0.82),
          );
        }
      }

      // Bramble Vest thorn spikes
      if (liveUnit != null && liveUnit.hasBramble) {
        for (int k = 0; k < 6; k++) {
          final a = k * (math.pi / 3) + animTime * 0.8;
          final inner = Offset(sc.dx + math.cos(a) * radius * 0.54, sc.dy + radius * 0.42 + math.sin(a) * radius * 0.16);
          final outer = Offset(sc.dx + math.cos(a) * radius * 0.72, sc.dy + radius * 0.42 + math.sin(a) * radius * 0.22);
          canvas.drawLine(
            inner,
            outer,
            Paint()..strokeWidth = 2.0..color = const Color(0xFFEF4444),
          );
        }
      }
    }

    // Expanding additive cast aura ring under feet
    if (!isDead && castAnim > 0.06) {
      final sc = shadowCenter ?? center;
      final auraR = radius * (0.78 + (1.0 - castAnim) * 0.98);
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(sc.dx, sc.dy + radius * 0.42),
          width: auraR * 2.15,
          height: auraR * 0.78,
        ),
        Paint()
          ..blendMode = BlendMode.plus
          ..color = accent.withValues(alpha: castAnim * 0.22),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(sc.dx, sc.dy + radius * 0.42),
          width: auraR * 2.15,
          height: auraR * 0.78,
        ),
        Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2 * castAnim
          ..color = accent.withValues(alpha: castAnim * 0.92),
      );
    }

    final sheet = pveSpriteKey == null
        ? PixelAssetCache.instance.getSpriteSheet(championId)
        : null;
    final ui.Image? sprite = pveSpriteKey != null
        ? PixelAssetCache.instance.getPve(pveSpriteKey)
        : (sheet ?? PixelAssetCache.instance.getChibi(championId));

    final Rect srcRect;
    if (sheet != null && sprite == sheet) {
      final entry = PixelAssetCache.instance.getArtEntry(championId);
      final cols = entry?.sheetCols ?? 4;
      final rows = entry?.sheetRows ?? 4;
      final int animRow;
      final int animCol;
      if (castAnim > 0.04 || (liveUnit != null && liveUnit.spinTimer > 0.02)) {
        animRow = 3;
        animCol = castAnim > 0.04
            ? ((1.0 - castAnim.clamp(0.0, 1.0)) * cols).floor().clamp(0, cols - 1)
            : ((animTime * 8.0) % cols).floor().clamp(0, cols - 1);
      } else if (attackAnim > 0.04) {
        animRow = 2;
        animCol = ((1.0 - attackAnim.clamp(0.0, 1.0)) * cols).floor().clamp(0, cols - 1);
      } else if (animState == UnitAnimState.walk) {
        animRow = 1;
        final wp = liveUnit?.walkPhase ?? (animTime * 4.5);
        animCol = (wp * 1.8).floor().abs() % cols;
      } else {
        animRow = 0;
        final phaseOff = (championId.hashCode.abs() % 13) * 0.43;
        animCol = ((animTime * 3.0 + phaseOff) % cols).floor().clamp(0, cols - 1);
      }
      srcRect = _sheetFrameRect(sheet, entry, row: animRow.clamp(0, rows - 1), col: animCol);
    } else if (sprite != null) {
      srcRect = Rect.fromLTWH(0, 0, sprite.width.toDouble(), sprite.height.toDouble());
    } else {
      srcRect = Rect.zero;
    }

    // Real skewed sprite silhouette ground cast shadow (articulates limbs in sync!)
    if (!isDead && sprite != null) {
      final sc = shadowCenter ?? center;
      final shadowAlpha = (1.0 - jumpHeight * 0.018).clamp(0.28, 1.0);
      final shadowScale = (1.0 - jumpHeight * 0.012).clamp(0.55, 1.0);
      final groundPivot = Offset(sc.dx, sc.dy + radius * 0.44);
      canvas.save();
      canvas.translate(groundPivot.dx, groundPivot.dy);
      canvas.transform(Matrix4.skewX(0.46).storage);
      canvas.scale((flipX ? -0.92 : 0.92) * shadowScale, 0.30 * shadowScale);
      canvas.drawImageRect(
        sprite,
        srcRect,
        Rect.fromCenter(
          center: Offset(0, -drawSize * 0.46),
          width: drawSize * 1.18,
          height: drawSize * 1.18,
        ),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.mode(
            const Color(0x52000000).withValues(alpha: 0.40 * shadowAlpha),
            BlendMode.srcIn,
          ),
      );
      canvas.restore();
    }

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
        width: drawSize * 1.22,
        height: drawSize * 1.22,
      );
      final paint = Paint()..filterQuality = FilterQuality.medium;
      if (isDead) {
        paint.color = Color.fromRGBO(255, 255, 255, alpha * 0.85);
      } else if (isStealthed) {
        paint.color = const Color(0x66FFFFFF);
      }
      if (hitFlash > 0.14) {
        paint.colorFilter = ColorFilter.mode(
          hitTintColor.withValues(alpha: (hitFlash * 0.72).clamp(0.0, 1.0)),
          BlendMode.srcATop,
        );
      } else if (castFlash > 0.12) {
        paint.colorFilter = ColorFilter.mode(
          accent.withValues(alpha: (castFlash * 0.56).clamp(0.0, 0.88)),
          BlendMode.srcATop,
        );
      }
      canvas.drawImageRect(sprite, srcRect, dst, paint);
      if (!isDead && !isStealthed && hitFlash <= 0.14 && starLevel >= 3) {
        // Gentle top-left star prestige rim sheen for 3★/4★ HD 3D models
        final rimColor = starLevel >= 4
            ? const Color(0xFF38BDF8)
            : const Color(0xFFFDE047);
        canvas.drawImageRect(
          sprite,
          srcRect,
          dst.shift(const Offset(-0.8, -0.8)),
          Paint()
            ..filterQuality = FilterQuality.medium
            ..blendMode = BlendMode.plus
            ..colorFilter = ColorFilter.mode(
              rimColor.withValues(alpha: starLevel >= 4 ? 0.18 : 0.12),
              BlendMode.srcIn,
            ),
        );
      }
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

    // Translucent hexagonal energy shield dome around shielded unit!
    if (shieldRatio > 0.01) {
      final sr = radius * 0.74;
      final sp = Path();
      for (int k = 0; k < 6; k++) {
        final a = k * (math.pi / 3) - math.pi / 2;
        final pt = Offset(center.dx + math.cos(a) * sr, center.dy + math.sin(a) * sr * 0.92);
        if (k == 0) {
          sp.moveTo(pt.dx, pt.dy);
        } else {
          sp.lineTo(pt.dx, pt.dy);
        }
      }
      sp.close();
      final shimmer = 0.65 + 0.35 * math.sin(animTime * 6.0);
      canvas.drawPath(
        sp,
        Paint()..color = const Color(0xFF7DD3FC).withValues(alpha: 0.14 * shimmer),
      );
      canvas.drawPath(
        sp,
        Paint()
          ..blendMode = BlendMode.plus
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = const Color(0xFFE0F2FE).withValues(alpha: 0.60 * shimmer),
      );
    }

    // Special item live VFX overlays on champion!
    if (liveUnit != null) {
      // Sunfire Cape: orbiting fire embers + fiery arc to burned target
      if (liveUnit.hasSunfire) {
        for (int f = 0; f < 3; f++) {
          final a = animTime * 3.8 + f * (2 * math.pi / 3);
          final fx = center.dx + math.cos(a) * radius * 0.68;
          final fy = center.dy + math.sin(a) * radius * 0.30;
          canvas.drawCircle(Offset(fx, fy), 4.0, Paint()..blendMode = BlendMode.plus..color = const Color(0xCCF97316));
          canvas.drawCircle(Offset(fx, fy), 2.0, Paint()..blendMode = BlendMode.plus..color = const Color(0xFFFEF08A));
        }
        if (liveUnit.sunfireArcTimer > 0 &&
            hexLayout != null &&
            liveUnit.sunfireTargetRow != null &&
            liveUnit.sunfireTargetCol != null) {
          final targetPos = hexLayout.centerOfFloat(
            liveUnit.sunfireTargetRow!,
            liveUnit.sunfireTargetCol!,
          );
          final arcAlpha = (liveUnit.sunfireArcTimer / 0.45).clamp(0.0, 1.0);
          canvas.drawLine(
            center,
            targetPos,
            Paint()
              ..blendMode = BlendMode.plus
              ..strokeWidth = 4.5 * arcAlpha
              ..color = const Color(0xFFF97316).withValues(alpha: arcAlpha * 0.85)
              ..strokeCap = StrokeCap.round,
          );
          canvas.drawLine(
            center,
            targetPos,
            Paint()
              ..blendMode = BlendMode.plus
              ..strokeWidth = 1.8 * arcAlpha
              ..color = const Color(0xFFFEF08A).withValues(alpha: arcAlpha),
          );
        }
      }
      // Guinsoo's Rageblade: spinning orange speed trails scaling with stacks
      if (liveUnit.hasGuinsoo && liveUnit.guinsooStacks > 0) {
        final streaks = (liveUnit.guinsooStacks ~/ 4).clamp(1, 5);
        final speed = 5.0 + liveUnit.guinsooStacks * 0.25;
        for (int s = 0; s < streaks; s++) {
          final a = animTime * speed + s * (2 * math.pi / streaks);
          final rect = Rect.fromCenter(center: center, width: radius * 1.48, height: radius * 0.92);
          canvas.drawArc(
            rect,
            a,
            0.75,
            false,
            Paint()
              ..blendMode = BlendMode.plus
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.0
              ..color = const Color(0xFFFB923C).withValues(alpha: 0.72),
          );
        }
      }
      // Quicksilver emerald CC-immune bubble
      if (liveUnit.hasQuicksilver && liveUnit.ccImmuneTimer > 0) {
        canvas.drawCircle(
          center,
          radius * 0.68,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xFF34D399).withValues(alpha: 0.62),
        );
      }
      // Edge of Night stealth smoke puffs
      if (isStealthed) {
        for (int k = 0; k < 3; k++) {
          final a = animTime * 2.2 + k * 2.1;
          final px = center.dx + math.cos(a) * radius * 0.36;
          final py = center.dy + math.sin(a) * radius * 0.22;
          canvas.drawCircle(
            Offset(px, py),
            radius * 0.32,
            Paint()..color = const Color(0x444C1D95),
          );
        }
      }
      // Bramble Vest shockwave pulse
      if (liveUnit.bramblePulseAnim > 0) {
        final bp = (1.0 - liveUnit.bramblePulseAnim / 0.45).clamp(0.0, 1.0);
        canvas.drawCircle(
          center,
          radius * (0.6 + bp * 1.15),
          Paint()
            ..blendMode = BlendMode.plus
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2 * (1.0 - bp)
            ..color = const Color(0xFFEF4444).withValues(alpha: 1.0 - bp),
        );
      }
      // Trigger burst rings for BT / Sterak / Protector's Vow / Crownguard
      final triggers = <(double, Color)>[
        (liveUnit.btTriggerAnim, const Color(0xFFEF4444)),
        (liveUnit.sterakTriggerAnim, const Color(0xFFF59E0B)),
        (liveUnit.vowTriggerAnim, const Color(0xFF38BDF8)),
        (liveUnit.crownguardTriggerAnim, const Color(0xFFFACC15)),
      ];
      for (final (anim, col) in triggers) {
        if (anim > 0) {
          final p = (1.0 - anim / 0.65).clamp(0.0, 1.0);
          canvas.drawCircle(
            center,
            radius * (0.55 + p * 1.25),
            Paint()
              ..blendMode = BlendMode.plus
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3.6 * (1.0 - p)
              ..color = col.withValues(alpha: (1.0 - p) * 0.95),
          );
        }
      }
    }

    // Status / CC Visual Overlays!
    if (isFrozen) {
      final fr = drawSize * 0.44;
      final ice = Path()
        ..moveTo(center.dx, center.dy - fr * 1.1)
        ..lineTo(center.dx + fr * 0.9, center.dy - fr * 0.3)
        ..lineTo(center.dx + fr * 0.75, center.dy + fr * 0.9)
        ..lineTo(center.dx - fr * 0.75, center.dy + fr * 0.9)
        ..lineTo(center.dx - fr * 0.9, center.dy - fr * 0.3)
        ..close();
      canvas.drawPath(ice, Paint()..color = const Color(0x6638BDF8));
      canvas.drawPath(
        ice,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFFE0F2FE),
      );
      canvas.drawLine(
        Offset(center.dx - fr * 0.35, center.dy - fr * 0.5),
        Offset(center.dx + fr * 0.25, center.dy + fr * 0.2),
        Paint()..strokeWidth = 2.0..color = const Color(0xAAFFFFFF),
      );
    }
    if (isBurning) {
      final flick = math.sin(animTime * 18.0) * 2.5;
      final fx = center.dx + radius * 0.40;
      final fy = center.dy - radius * 0.14 + flick;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(fx, fy), width: 9, height: 13),
        Paint()..blendMode = BlendMode.plus..color = const Color(0xCCEF4444),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(fx, fy + 1.5), width: 6, height: 9),
        Paint()..blendMode = BlendMode.plus..color = const Color(0xFFF97316),
      );
      canvas.drawOval(
        Rect.fromCenter(center: Offset(fx, fy + 3), width: 3.5, height: 5),
        Paint()..blendMode = BlendMode.plus..color = const Color(0xFFFEF08A),
      );
    }
    if (isSundered || isShredded) {
      final bx = center.dx - radius * 0.44;
      final by = center.dy - radius * 0.25;
      canvas.save();
      canvas.translate(bx, by);
      canvas.rotate(math.pi / 4);
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 7.5, height: 7.5),
        Paint()..color = isSundered ? const Color(0xFFEF4444) : const Color(0xFF38BDF8),
      );
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: 3.2, height: 3.2),
        Paint()..color = const Color(0xFFFFFFFF),
      );
      canvas.restore();
    }

    // 3D Beveled TFT-style HP / Shield / Mana bar positioned completely ABOVE the sprite head!
    final spriteHalfH = (drawSize * 1.18) * 0.5;
    final barW = radius * 1.56;
    final barH = math.max(5.5, radius * 0.20);
    final barLeft = center.dx - barW / 2;
    final barTop = (center.dy + radius * 0.02) - spriteHalfH - barH - 8.0;

    final effectiveMax = math.max(100.0, math.max(maxHp, currentHp + shieldAmount));
    final drawHpFrac = (currentHp / effectiveMax).clamp(0.0, 1.0);
    final ghostHp = liveUnit != null ? liveUnit.displayHp : currentHp;
    final drawGhostFrac = (ghostHp / effectiveMax).clamp(drawHpFrac, 1.0);
    final drawShieldFrac = (shieldAmount / effectiveMax).clamp(0.0, 1.0 - drawHpFrac);

    final casingRect = Rect.fromLTWH(barLeft - 1.6, barTop - 1.6, barW + 3.2, barH + 6.6);
    // Drop shadow + extruded 2.5D dark bottom lip under casing
    canvas.drawRRect(
      RRect.fromRectAndRadius(casingRect.shift(const Offset(0.0, 2.5)), const Radius.circular(2.5)),
      Paint()..color = const Color(0xC8020408),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(casingRect, const Radius.circular(2.5)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF0151E2E), Color(0xF0060911)],
        ).createShader(casingRect),
    );
    // Crisp metallic top bevel & side rim
    canvas.drawRRect(
      RRect.fromRectAndRadius(casingRect, const Radius.circular(2.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.85
        ..color = pveSpriteKey != null
            ? const Color(0x99F59E0B)
            : (starLevel >= 4
                ? const Color(0xCC38BDF8)
                : starLevel >= 3
                    ? const Color(0xBBFACC15)
                    : const Color(0x44CBD5E1)),
    );
    canvas.drawLine(
      Offset(barLeft - 1.0, barTop - 1.2),
      Offset(barLeft + barW + 1.0, barTop - 1.2),
      Paint()..color = const Color(0x55FFFFFF)..strokeWidth = 0.9,
    );

    // Delayed white/gold damage ghost bar
    if (drawGhostFrac > drawHpFrac + 0.005) {
      canvas.drawRect(
        Rect.fromLTWH(barLeft + barW * drawHpFrac, barTop, barW * (drawGhostFrac - drawHpFrac), barH),
        Paint()..color = const Color(0xE6FEF08A),
      );
    }
    // 3D glossy cylindrical HP fill
    if (drawHpFrac > 0) {
      final hpRect = Rect.fromLTWH(barLeft, barTop, barW * drawHpFrac, barH);
      canvas.drawRect(
        hpRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: pveSpriteKey != null
                ? const [Color(0xFFFCD34D), Color(0xFFEA580C), Color(0xFF7C2D12)]
                : team == 0
                    ? const [Color(0xFF86EFAC), Color(0xFF22C55E), Color(0xFF14532D)]
                    : const [Color(0xFFFCA5A5), Color(0xFFEF4444), Color(0xFF7F1D1D)],
            stops: const [0.0, 0.45, 1.0],
          ).createShader(hpRect),
      );
      canvas.drawLine(
        Offset(hpRect.left, hpRect.top + 0.9),
        Offset(hpRect.right, hpRect.top + 0.9),
        Paint()..color = const Color(0x66FFFFFF)..strokeWidth = 0.9,
      );
    }
    if (drawShieldFrac > 0) {
      final shRect = Rect.fromLTWH(barLeft + barW * drawHpFrac, barTop, barW * drawShieldFrac, barH);
      canvas.drawRect(
        shRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFFFFF), Color(0xFFCBD5E1), Color(0xFF64748B)],
          ).createShader(shRect),
      );
    }

    // Dense TFT-style HP divider ticks: 250 HP thin, 1000 HP thick (scaled for huge HP pools)
    final minorStep = effectiveMax > 12000 ? 500.0 : 250.0;
    final majorStep = effectiveMax > 12000 ? 2000.0 : 1000.0;
    for (double hp = minorStep; hp < effectiveMax; hp += minorStep) {
      final tx = barLeft + barW * (hp / effectiveMax);
      final isMajor = ((hp % majorStep).abs() < 0.01) || ((majorStep - (hp % majorStep)).abs() < 0.01);
      canvas.drawLine(
        Offset(tx, barTop),
        Offset(tx, isMajor ? barTop + barH : barTop + barH * 0.65),
        Paint()
          ..color = isMajor ? const Color(0xDD000000) : const Color(0x88000000)
          ..strokeWidth = isMajor ? 1.65 : 0.85,
      );
    }

    // 3D glowing mana tube
    if (manaRatio > 0) {
      final manaRect = Rect.fromLTWH(barLeft, barTop + barH + 1.2, barW * manaRatio, 3.0);
      canvas.drawRect(
        manaRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFBAE6FD), Color(0xFF38BDF8), Color(0xFF0369A1)],
          ).createShader(manaRect),
      );
    }

    // 3D Metallic Star Medallion Crest (4★ cyan diamond, 3★ gold, 2★ silver, 1★ bronze, PvE amber)
    final starColor = pveSpriteKey != null
        ? const Color(0xFFF59E0B)
        : switch (starLevel) {
            >= 4 => const Color(0xFF38BDF8),
            3 => const Color(0xFFFACC15),
            2 => const Color(0xFFE2E8F0),
            _ => const Color(0xFFD97706),
          };
    final starPainter = TextPainter(
      text: TextSpan(
        text: '★' * starLevel,
        style: TextStyle(
          color: starColor,
          fontSize: math.max(8.5, radius * 0.28),
          fontWeight: FontWeight.w900,
          shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 2.0)],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final crestRect = Rect.fromCenter(
      center: Offset(center.dx, barTop - starPainter.height * 0.5 - 3.5),
      width: starPainter.width + 8.0,
      height: starPainter.height + 2.0,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(crestRect.shift(const Offset(0, 1.5)), const Radius.circular(3.5)),
      Paint()..color = const Color(0xCC020408),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(crestRect, const Radius.circular(3.5)),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xE61B263B), Color(0xE6090D16)],
        ).createShader(crestRect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(crestRect, const Radius.circular(3.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = starColor.withValues(alpha: 0.78),
    );
    starPainter.paint(canvas, Offset(center.dx - starPainter.width / 2, crestRect.top + 1.0));

    // Stun spinning stars cleanly ABOVE the star medallion crest
    if (isStunned) {
      final orbitY = crestRect.top - 5.5;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(center.dx, orbitY), width: radius * 0.88, height: 7),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = const Color(0x66FDE047),
      );
      for (int i = 0; i < 3; i++) {
        final a = animTime * 7.5 + i * (2 * math.pi / 3);
        final sx = center.dx + math.cos(a) * radius * 0.44;
        final sy = orbitY + math.sin(a) * 3.5;
        canvas.drawRect(
          Rect.fromCenter(center: Offset(sx, sy), width: 6, height: 2.2),
          Paint()..blendMode = BlendMode.plus..color = const Color(0xFFFDE047),
        );
        canvas.drawRect(
          Rect.fromCenter(center: Offset(sx, sy), width: 2.2, height: 6),
          Paint()..blendMode = BlendMode.plus..color = const Color(0xFFFFFFFF),
        );
      }
    }

    // 3D Framed Equipped 16x16 pixel item sockets + mini live stack badges!
    final allIcons = [...itemIds.take(3), ...thiefTempItems.take(2)];
    if (allIcons.isNotEmpty) {
      final pipSize = math.max(9.0, radius * 0.30);
      final totalW = allIcons.length * (pipSize + 2.0);
      final startX = center.dx - totalW / 2;
      final py = center.dy + radius * 0.52;
      for (int i = 0; i < allIcons.length; i++) {
        final iid = allIcons[i];
        final isTemp = i >= itemIds.take(3).length;
        final rect = Rect.fromLTWH(startX + i * (pipSize + 2.0), py, pipSize, pipSize);
        final sock = rect.inflate(1.2);
        final isMaxTitan = iid == 'titans_resolve' && liveUnit != null && liveUnit.titanStacks >= 25;
        // 2.5D extruded socket drop lip + metallic bezel
        canvas.drawRRect(
          RRect.fromRectAndRadius(sock.shift(const Offset(0, 1.8)), const Radius.circular(2.5)),
          Paint()..color = const Color(0xDD020408),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(sock, const Radius.circular(2.5)),
          Paint()..color = isMaxTitan ? const Color(0xFFFACC15) : const Color(0xFF1E293B),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(sock, const Radius.circular(2.5)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.85
            ..color = isMaxTitan ? const Color(0xFFFEF08A) : const Color(0xFF64748B),
        );
        canvas.drawLine(
          Offset(sock.left + 1, sock.top + 0.5),
          Offset(sock.right - 1, sock.top + 0.5),
          Paint()..color = const Color(0x55FFFFFF)..strokeWidth = 0.7,
        );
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
        if (liveUnit != null) {
          String? badge;
          if (iid == 'titans_resolve' && liveUnit.titanStacks > 0) {
            badge = '${liveUnit.titanStacks}';
          } else if (iid == 'guinsoo' && liveUnit.guinsooStacks > 0) {
            badge = '${liveUnit.guinsooStacks}';
          } else if (iid == 'archangels' && liveUnit.archangelStacks > 0) {
            badge = '${liveUnit.archangelStacks}';
          } else if (iid == 'gargoyle' && liveUnit.gargoyleTargetCount > 0) {
            badge = '${liveUnit.gargoyleTargetCount}';
          } else if (iid == 'quicksilver' && liveUnit.qssStacks > 0) {
            badge = '${liveUnit.qssStacks}';
          } else if (iid == 'statikk_shiv') {
            badge = '${liveUnit.statikkCounter}';
          }
          if (badge != null) {
            final btp = TextPainter(
              text: TextSpan(
                text: badge,
                style: TextStyle(
                  color: isMaxTitan ? const Color(0xFFFACC15) : const Color(0xFFFFFFFF),
                  fontSize: 7.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              textDirection: TextDirection.ltr,
            )..layout();
            final pill = Rect.fromLTWH(
              rect.right - btp.width - 1.5,
              rect.bottom - btp.height + 1.5,
              btp.width + 2.5,
              btp.height,
            );
            canvas.drawRRect(
              RRect.fromRectAndRadius(pill, const Radius.circular(2)),
              Paint()..color = const Color(0xE60A0E17),
            );
            btp.paint(canvas, Offset(pill.left + 1.2, pill.top));
          }
        }
      }
    }
  }

  Path _crescentPath(Offset center, double radius, double startAngle, double sweepAngle, double maxThickness) {
    final path = Path();
    const steps = 14;
    for (int i = 0; i <= steps; i++) {
      final frac = i / steps;
      final a = startAngle + sweepAngle * frac;
      final pt = Offset(center.dx + math.cos(a) * radius, center.dy + math.sin(a) * radius);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    for (int i = steps; i >= 0; i--) {
      final frac = i / steps;
      final a = startAngle + sweepAngle * frac;
      final thick = math.sin(frac * math.pi) * maxThickness;
      final ir = math.max(1.0, radius - thick);
      path.lineTo(center.dx + math.cos(a) * ir, center.dy + math.sin(a) * ir);
    }
    path.close();
    return path;
  }

  static bool _isGroundVfx(VfxType t) =>
      t == VfxType.groundScorch ||
      t == VfxType.heavyCrack ||
      t == VfxType.knockupCrack ||
      t == VfxType.runeCircle ||
      t == VfxType.iceNova;

  void _paintEffects(
    Canvas canvas,
    HexLayout layout,
    List<VisualEffect> list, {
    bool? groundOnly,
  }) {
    for (final fx in list) {
      if (groundOnly != null && _isGroundVfx(fx.type) != groundOnly) continue;
      final sc = layout.perspectiveScaleAt(fx.row);
      final center = layout.centerOfFloat(fx.row, fx.col);
      final t = fx.t;
      final alpha = (1.0 - t * t).clamp(0.0, 1.0);
      final r = layout.radius * sc * fx.radiusHex * (0.42 + t * 0.92);
      final sec = fx.secondaryColor ?? const Color(0xFFFFFFFF);

      switch (fx.type) {
        case VfxType.spinSlash:
          final startA = t * math.pi * 5.2;
          // Subtle floor light pool
          canvas.drawOval(
            Rect.fromCenter(center: center + const Offset(0, 6), width: r * 2.1, height: r * 2.1 * layout.tiltY),
            Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.16),
          );
          for (int k = 0; k < 3; k++) {
            final a0 = startA + k * (2 * math.pi / 3);
            final cPath = _crescentPath(center, r, a0, math.pi * 0.56, r * 0.30);
            canvas.drawPath(cPath, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.85));
            canvas.drawPath(
              _crescentPath(center, r * 0.95, a0 + 0.08, math.pi * 0.42, r * 0.12),
              Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: alpha),
            );
          }

        case VfxType.laserBeam:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          final w = (1.0 - t * 0.52);
          final dx = to.dx - from.dx;
          final dy = to.dy - from.dy;
          final len = math.max(1.0, math.sqrt(dx * dx + dy * dy));
          final nx = -dy / len;
          final ny = dx / len;
          // 2.5D projected floor glow streak beneath beam
          canvas.drawLine(
            from + Offset(0, 12 * sc),
            to + Offset(0, 12 * sc),
            Paint()
              ..blendMode = BlendMode.plus
              ..color = fx.color.withValues(alpha: alpha * 0.18)
              ..strokeWidth = 34 * w * sc
              ..strokeCap = StrokeCap.round,
          );
          // Origin charge orb + endpoint flare
          canvas.drawCircle(from, 16 * w * sc, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.65));
          canvas.drawCircle(from, 8 * w * sc, Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: alpha));
          canvas.drawCircle(to, 18 * w * sc, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.55));
          // 3-layer additive beam
          canvas.drawLine(from, to, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.36)..strokeWidth = 28 * w..strokeCap = StrokeCap.round);
          canvas.drawLine(from, to, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.92)..strokeWidth = 13 * w..strokeCap = StrokeCap.round);
          canvas.drawLine(from, to, Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: alpha)..strokeWidth = 4.6 * w..strokeCap = StrokeCap.round);
          // 2 helical energy ribbons spiraling around the beam
          for (int h = 0; h < 2; h++) {
            final ribbon = Path();
            const segs = 16;
            for (int i = 0; i <= segs; i++) {
              final f = i / segs;
              final base = Offset.lerp(from, to, f)!;
              final wave = math.sin(f * math.pi * 5 - animTime * 34 + h * math.pi) * 10 * w;
              final pt = Offset(base.dx + nx * wave, base.dy + ny * wave);
              if (i == 0) {
                ribbon.moveTo(pt.dx, pt.dy);
              } else {
                ribbon.lineTo(pt.dx, pt.dy);
              }
            }
            canvas.drawPath(
              ribbon,
              Paint()
                ..blendMode = BlendMode.plus
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.4 * w
                ..color = (h == 0 ? sec : fx.color).withValues(alpha: alpha * 0.85),
            );
          }

        case VfxType.meteor:
          final targetR = layout.radius * fx.radiusHex;
          // Pulsing ground warning ring
          canvas.drawOval(
            Rect.fromCenter(center: center, width: targetR * 2.0, height: targetR * 1.15),
            Paint()..color = fx.color.withValues(alpha: alpha * 0.16),
          );
          canvas.drawOval(
            Rect.fromCenter(center: center, width: targetR * 2.0, height: targetR * 1.15),
            Paint()..style = PaintingStyle.stroke..strokeWidth = 2.6..color = fx.color.withValues(alpha: alpha * 0.9),
          );
          if (t < 0.62) {
            final fallFrac = (t / 0.62).clamp(0.0, 1.0);
            final fallY = center.dy - (1.0 - fallFrac * fallFrac) * 170;
            // Shrinking inner lock ring
            canvas.drawOval(
              Rect.fromCenter(center: center, width: targetR * (2.0 - fallFrac * 1.4), height: targetR * 1.15 * (2.0 - fallFrac * 1.4) * 0.6),
              Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 2.0..color = sec.withValues(alpha: 0.8),
            );
            // Layered comet trail
            canvas.drawLine(Offset(center.dx - 16, fallY - 56), Offset(center.dx, fallY), Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: 0.42)..strokeWidth = 20..strokeCap = StrokeCap.round);
            canvas.drawLine(Offset(center.dx - 8, fallY - 36), Offset(center.dx, fallY), Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: 0.78)..strokeWidth = 9..strokeCap = StrokeCap.round);
            // Meteor orb core
            canvas.drawCircle(Offset(center.dx, fallY), 19, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: 0.65));
            canvas.drawCircle(Offset(center.dx, fallY), 11, Paint()..color = sec);
            canvas.drawCircle(Offset(center.dx, fallY), 6, Paint()..color = const Color(0xFFFFFFFF));
          } else {
            final impT = ((t - 0.62) / 0.38).clamp(0.0, 1.0);
            final blastR = targetR * (0.65 + impT * 0.95);
            canvas.drawCircle(center, blastR, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: (1 - impT) * 0.55));
            canvas.drawCircle(center, blastR * 0.55, Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: (1 - impT) * 0.85));
            canvas.drawOval(
              Rect.fromCenter(center: center, width: blastR * 2.2, height: blastR * 1.25),
              Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 5.0 * (1 - impT)..color = const Color(0xFFFFFFFF).withValues(alpha: (1 - impT)),
            );
          }

        case VfxType.lightningArc:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row - 2, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          final mainBolt = Path()..moveTo(from.dx, from.dy);
          const segs = 7;
          Offset? forkPt;
          for (int i = 1; i < segs; i++) {
            final pt = Offset.lerp(from, to, i / segs)!;
            final jx = math.sin(i * 19 + animTime * 48) * 12;
            final jy = math.cos(i * 13 + animTime * 36) * 5;
            final p = Offset(pt.dx + jx, pt.dy + jy);
            mainBolt.lineTo(p.dx, p.dy);
            if (i == 3) forkPt = p;
          }
          mainBolt.lineTo(to.dx, to.dy);
          // Additive glow halo + vivid bolt + crisp white core
          canvas.drawPath(mainBolt, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 10.0 * alpha..color = fx.color.withValues(alpha: alpha * 0.45)..strokeJoin = StrokeJoin.round);
          canvas.drawPath(mainBolt, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 4.2 * alpha..color = fx.color.withValues(alpha: alpha)..strokeJoin = StrokeJoin.round);
          canvas.drawPath(mainBolt, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 1.8 * alpha..color = sec.withValues(alpha: alpha));
          // Forked sub-branches
          if (forkPt != null) {
            for (int f = -1; f <= 1; f += 2) {
              final end = Offset(forkPt.dx + f * 22, forkPt.dy + 18);
              final mid = Offset((forkPt.dx + end.dx) * 0.5 + f * 6, (forkPt.dy + end.dy) * 0.5 - 4);
              final branch = Path()..moveTo(forkPt.dx, forkPt.dy)..lineTo(mid.dx, mid.dy)..lineTo(end.dx, end.dy);
              canvas.drawPath(branch, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 2.0 * alpha..color = fx.color.withValues(alpha: alpha * 0.85));
            }
          }
          canvas.drawCircle(to, 10 * alpha, Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: alpha * 0.85));

        case VfxType.iceNova:
          canvas.drawPath(
            layout.hexPath(center, scale: fx.radiusHex * (0.45 + t * 0.85)),
            Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.24),
          );
          canvas.drawPath(
            layout.hexPath(center, scale: fx.radiusHex * (0.45 + t * 0.85)),
            Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 3.6 * alpha..color = sec.withValues(alpha: alpha),
          );
          for (int k = 0; k < 6; k++) {
            final a = k * (math.pi / 3) + 0.18;
            final base = center + Offset(math.cos(a) * r * 0.45, math.sin(a) * r * 0.32);
            final tip = center + Offset(math.cos(a) * r * 1.08, math.sin(a) * r * 0.78);
            final perp = Offset(-math.sin(a) * 4.5, math.cos(a) * 3.5);
            final shard = Path()
              ..moveTo(tip.dx, tip.dy)
              ..lineTo(base.dx + perp.dx, base.dy + perp.dy)
              ..lineTo(base.dx - perp.dx, base.dy - perp.dy)
              ..close();
            canvas.drawPath(shard, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.88));
            canvas.drawPath(shard, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.2..color = sec.withValues(alpha: alpha));
          }

        case VfxType.knockupCrack:
          for (int k = 0; k < 6; k++) {
            final ang = k * (math.pi / 3);
            canvas.drawLine(
              center,
              center + Offset(math.cos(ang) * r, math.sin(ang) * r * 0.7),
              Paint()..blendMode = BlendMode.plus..strokeWidth = 3.2 * alpha..color = fx.color.withValues(alpha: alpha),
            );
          }

        case VfxType.dashTrail:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          canvas.drawLine(from, to, Paint()..blendMode = BlendMode.plus..strokeWidth = 10.0 * alpha..color = fx.color.withValues(alpha: alpha * 0.55)..strokeCap = StrokeCap.round);
          canvas.drawLine(from, to, Paint()..blendMode = BlendMode.plus..strokeWidth = 3.2 * alpha..color = sec.withValues(alpha: alpha * 0.92)..strokeCap = StrokeCap.round);

        case VfxType.starMerge:
          canvas.drawRect(
            Rect.fromLTWH(center.dx - 20 * (1 - t * 0.4), center.dy - 110, 40 * (1 - t * 0.4), 130),
            Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.45),
          );
          canvas.drawRect(
            Rect.fromLTWH(center.dx - 7 * (1 - t * 0.4), center.dy - 110, 14 * (1 - t * 0.4), 130),
            Paint()..blendMode = BlendMode.plus..color = const Color(0xFFFFFFFF).withValues(alpha: alpha * 0.8),
          );
          for (int k = 0; k < 8; k++) {
            final ang = k * (math.pi / 4) + t * 2.5;
            final px = center.dx + math.cos(ang) * r;
            final py = center.dy + math.sin(ang) * r * 0.6;
            canvas.drawRect(Rect.fromCenter(center: Offset(px, py), width: 6, height: 6), Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha));
          }

        // --- HIGH-CRAFT STYLE-SPECIFIC ATTACK & SIGNATURE VFX ---
        case VfxType.swordArc:
          final slashR = layout.radius * fx.radiusHex * (0.72 + t * 0.45);
          final outer = _crescentPath(center, slashR, fx.angle - math.pi * 0.52, math.pi * 1.04, slashR * 0.34 * (1.0 - t * 0.35));
          final inner = _crescentPath(center, slashR * 0.94, fx.angle - math.pi * 0.42, math.pi * 0.84, slashR * 0.14 * (1.0 - t * 0.35));
          canvas.drawPath(outer, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.88));
          canvas.drawPath(inner, Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: alpha));

        case VfxType.heavyCrack:
          final cr = layout.radius * fx.radiusHex * (0.55 + t * 0.62);
          canvas.drawOval(
            Rect.fromCenter(center: center, width: cr * 2.1, height: cr * 1.22),
            Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.24),
          );
          canvas.drawOval(
            Rect.fromCenter(center: center, width: cr * 2.1, height: cr * 1.22),
            Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 3.8 * alpha..color = fx.color.withValues(alpha: alpha * 0.92),
          );
          for (int k = 0; k < 8; k++) {
            final a = k * (2 * math.pi / 8) + fx.angle;
            final p1 = center + Offset(math.cos(a) * cr * 0.28, math.sin(a) * cr * 0.16);
            final pMid = center + Offset(math.cos(a + 0.10) * cr * 0.65, math.sin(a + 0.10) * cr * 0.38);
            final p2 = center + Offset(math.cos(a - 0.06) * cr * 1.12, math.sin(a - 0.06) * cr * 0.70);
            canvas.drawLine(p1, pMid, Paint()..strokeWidth = 3.0 * alpha..color = sec.withValues(alpha: alpha));
            canvas.drawLine(pMid, p2, Paint()..strokeWidth = 1.8 * alpha..color = fx.color.withValues(alpha: alpha));
          }

        case VfxType.daggerCross:
          final len = layout.radius * fx.radiusHex * (0.60 + t * 0.55);
          for (int d = -1; d <= 1; d += 2) {
            final a = fx.angle + d * 0.78;
            final tip = Offset(math.cos(a) * len, math.sin(a) * len);
            final perp = Offset(-math.sin(a) * 5.2 * alpha, math.cos(a) * 5.2 * alpha);
            final diamond = Path()
              ..moveTo(center.dx - tip.dx, center.dy - tip.dy)
              ..lineTo(center.dx + perp.dx, center.dy + perp.dy)
              ..lineTo(center.dx + tip.dx, center.dy + tip.dy)
              ..lineTo(center.dx - perp.dx, center.dy - perp.dy)
              ..close();
            canvas.drawPath(diamond, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha));
            canvas.drawLine(center - tip * 0.8, center + tip * 0.8, Paint()..blendMode = BlendMode.plus..strokeWidth = 2.0 * alpha..color = sec.withValues(alpha: alpha));
          }

        case VfxType.spearPierce:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          canvas.drawLine(from, to, Paint()..blendMode = BlendMode.plus..strokeWidth = 9.0 * alpha..color = fx.color.withValues(alpha: alpha * 0.55)..strokeCap = StrokeCap.round);
          canvas.drawLine(from, to, Paint()..blendMode = BlendMode.plus..strokeWidth = 3.2 * alpha..color = sec.withValues(alpha: alpha));
          canvas.drawCircle(to, 11 * (1.0 - t * 0.4), Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 2.4 * alpha..color = sec.withValues(alpha: alpha));

        case VfxType.punchShock:
          final pr = layout.radius * fx.radiusHex * (0.35 + t * 1.05);
          canvas.drawCircle(center, pr, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.22));
          canvas.drawCircle(center, pr, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 4.6 * alpha..color = fx.color.withValues(alpha: alpha));
          canvas.drawCircle(center, pr * 0.65, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 2.2 * alpha..color = sec.withValues(alpha: alpha));
          for (int k = 0; k < 6; k++) {
            final a = fx.angle + (k - 2.5) * 0.34;
            canvas.drawLine(
              center + Offset(math.cos(a) * pr * 0.48, math.sin(a) * pr * 0.48),
              center + Offset(math.cos(a) * pr * 1.24, math.sin(a) * pr * 1.24),
              Paint()..blendMode = BlendMode.plus..strokeWidth = 2.4 * alpha..color = sec.withValues(alpha: alpha),
            );
          }

        case VfxType.clawRake:
          final len = layout.radius * fx.radiusHex * 1.08;
          final dir = Offset(math.cos(fx.angle), math.sin(fx.angle));
          final perp = Offset(-dir.dy, dir.dx);
          for (int s = -1; s <= 1; s++) {
            final off = perp * (s * 7.0);
            final pA = center - dir * (len * 0.56) + off;
            final pB = center + dir * (len * 0.68) + off;
            final mid = Offset.lerp(pA, pB, 0.5)!;
            final w = perp * (4.2 * alpha);
            final slash = Path()
              ..moveTo(pA.dx, pA.dy)
              ..lineTo(mid.dx + w.dx, mid.dy + w.dy)
              ..lineTo(pB.dx, pB.dy)
              ..lineTo(mid.dx - w.dx, mid.dy - w.dy)
              ..close();
            canvas.drawPath(slash, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha));
            canvas.drawLine(pA, pB, Paint()..blendMode = BlendMode.plus..strokeWidth = 1.4 * alpha..color = sec.withValues(alpha: alpha));
          }

        case VfxType.muzzleFlash:
          final sz = layout.radius * fx.radiusHex * (1.28 - t * 0.5);
          canvas.drawCircle(center, sz * 0.85, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.55));
          canvas.drawRect(Rect.fromCenter(center: center, width: sz * 1.7, height: sz * 0.55), Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha));
          canvas.drawRect(Rect.fromCenter(center: center, width: sz * 0.6, height: sz * 1.6), Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha));
          canvas.drawCircle(center, sz * 0.35, Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: alpha));

        case VfxType.hookChain:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          final reach = t < 0.45 ? (t / 0.45) : (1.0 - (t - 0.45) / 0.55).clamp(0.0, 1.0);
          final tip = Offset.lerp(from, to, reach)!;
          canvas.drawLine(from, tip, Paint()..blendMode = BlendMode.plus..strokeWidth = 5.0..color = fx.color.withValues(alpha: 0.45));
          canvas.drawLine(from, tip, Paint()..strokeWidth = 2.6..color = fx.color.withValues(alpha: 0.95));
          const links = 8;
          for (int i = 1; i < links; i++) {
            final pt = Offset.lerp(from, tip, i / links)!;
            canvas.drawRect(Rect.fromCenter(center: pt, width: 5.5, height: 5.5), Paint()..color = sec);
          }
          canvas.drawCircle(tip, 8, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: 0.65));
          canvas.drawRect(Rect.fromCenter(center: tip, width: 11, height: 11), Paint()..color = fx.color);
          canvas.drawRect(Rect.fromCenter(center: tip, width: 5, height: 5), Paint()..color = sec);

        case VfxType.sniperLine:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          canvas.drawLine(from, to, Paint()..blendMode = BlendMode.plus..strokeWidth = 5.0..color = fx.color.withValues(alpha: 0.35));
          canvas.drawLine(from, to, Paint()..blendMode = BlendMode.plus..strokeWidth = 2.0..color = sec.withValues(alpha: 0.8 + 0.2 * math.sin(animTime * 42)));
          canvas.drawCircle(to, 13 * (1.0 - t * 0.35), Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 2.2..color = fx.color);
          canvas.drawLine(to + const Offset(-16, 0), to + const Offset(16, 0), Paint()..strokeWidth = 1.6..color = sec);
          canvas.drawLine(to + const Offset(0, -16), to + const Offset(0, 16), Paint()..strokeWidth = 1.6..color = sec);

        case VfxType.coneBarrage:
        case VfxType.dragonCone:
          final isDragon = fx.type == VfxType.dragonCone;
          final coneLen = layout.radius * fx.radiusHex * (isDragon ? (0.68 + t * 0.48) : 0.98);
          final halfSpread = isDragon ? 0.64 : 0.52;
          final path = Path()
            ..moveTo(center.dx, center.dy)
            ..lineTo(center.dx + math.cos(fx.angle - halfSpread) * coneLen, center.dy + math.sin(fx.angle - halfSpread) * coneLen)
            ..arcTo(
              Rect.fromCircle(center: center, radius: coneLen),
              fx.angle - halfSpread,
              halfSpread * 2,
              false,
            )
            ..close();
          canvas.drawPath(
            path,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = RadialGradient(
                colors: [
                  sec.withValues(alpha: alpha * (isDragon ? 0.85 : 0.65)),
                  fx.color.withValues(alpha: alpha * (isDragon ? 0.60 : 0.42)),
                  fx.color.withValues(alpha: 0.0),
                ],
              ).createShader(Rect.fromCircle(center: center, radius: coneLen)),
          );
          for (int k = 0; k < 8; k++) {
            final frac = ((t * 1.5 + k * 0.13) % 1.0);
            final a = fx.angle + (k - 3.5) * (halfSpread * 0.28);
            final sp = center + Offset(math.cos(a) * coneLen * frac, math.sin(a) * coneLen * frac);
            canvas.drawCircle(sp, isDragon ? 5.0 : 3.5, Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: alpha));
          }

        case VfxType.tornadoWave:
          final from = layout.centerOfFloat(fx.fromRow ?? fx.row, fx.fromCol ?? fx.col);
          final to = layout.centerOfFloat(fx.toRow ?? fx.row, fx.toCol ?? fx.col);
          final cur = Offset.lerp(from, to, t)!;
          for (int ring = 0; ring < 4; ring++) {
            final ry = cur.dy - ring * 9.5;
            final rw = layout.radius * (0.38 + ring * 0.26);
            final wobble = math.sin(animTime * 30 + ring * 1.7) * 6.0;
            canvas.drawOval(
              Rect.fromCenter(center: Offset(cur.dx + wobble, ry), width: rw * 2.1, height: rw * 0.56),
              Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 4.2 - ring * 0.4..color = (ring.isEven ? fx.color : sec).withValues(alpha: alpha * 0.9),
            );
          }

        case VfxType.executeMark:
          final er = layout.radius * fx.radiusHex * (1.0 - t * 0.28);
          canvas.drawCircle(center, er * 0.9, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.26));
          final pGlow = Paint()..blendMode = BlendMode.plus..strokeWidth = 9.0 * alpha..color = fx.color.withValues(alpha: alpha * 0.55)..strokeCap = StrokeCap.round;
          final pCore = Paint()..blendMode = BlendMode.plus..strokeWidth = 2.8 * alpha..color = sec.withValues(alpha: alpha);
          canvas.drawLine(center + Offset(-er, -er), center + Offset(er, er), pGlow);
          canvas.drawLine(center + Offset(er, -er), center + Offset(-er, er), pGlow);
          canvas.drawLine(center + Offset(-er, -er), center + Offset(er, er), pCore);
          canvas.drawLine(center + Offset(er, -er), center + Offset(-er, er), pCore);

        case VfxType.shadowClone:
          final sc = layout.radius * fx.radiusHex * 0.95;
          canvas.drawOval(
            Rect.fromCenter(center: center + Offset(0, sc * 0.45), width: sc * 1.5, height: sc * 0.48),
            Paint()..color = sec.withValues(alpha: alpha * 0.8),
          );
          canvas.drawRect(Rect.fromCenter(center: center, width: sc * 0.72, height: sc * 1.18), Paint()..color = sec.withValues(alpha: alpha * 0.68));
          canvas.drawRect(Rect.fromCenter(center: center - Offset(0, sc * 0.5), width: sc * 0.52, height: sc * 0.52), Paint()..color = fx.color.withValues(alpha: alpha * 0.65));

        case VfxType.timeDome:
          final tr = layout.radius * fx.radiusHex;
          canvas.drawCircle(
            center,
            tr,
            Paint()
              ..blendMode = BlendMode.plus
              ..shader = RadialGradient(
                colors: [sec.withValues(alpha: alpha * 0.08), fx.color.withValues(alpha: alpha * 0.28)],
              ).createShader(Rect.fromCircle(center: center, radius: tr)),
          );
          canvas.drawCircle(center, tr, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 3.5..color = fx.color.withValues(alpha: alpha));
          final hAng = t * math.pi * 4.5;
          canvas.drawLine(center, center + Offset(math.cos(hAng) * tr * 0.80, math.sin(hAng) * tr * 0.80), Paint()..blendMode = BlendMode.plus..strokeWidth = 3.0..color = sec.withValues(alpha: alpha));
          canvas.drawLine(center, center + Offset(math.cos(hAng * 0.25) * tr * 0.50, math.sin(hAng * 0.25) * tr * 0.50), Paint()..blendMode = BlendMode.plus..strokeWidth = 3.6..color = fx.color.withValues(alpha: alpha));

        case VfxType.skyPillar:
          final pw = layout.radius * 0.88 * (1.0 - t * 0.45);
          canvas.drawRect(
            Rect.fromLTWH(center.dx - pw * 1.35, center.dy - 240, pw * 2.7, 256),
            Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.34),
          );
          canvas.drawRect(
            Rect.fromLTWH(center.dx - pw * 0.72, center.dy - 240, pw * 1.44, 256),
            Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.70),
          );
          canvas.drawRect(
            Rect.fromLTWH(center.dx - pw * 0.32, center.dy - 240, pw * 0.64, 256),
            Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: alpha),
          );
          canvas.drawOval(
            Rect.fromCenter(center: center + const Offset(0, 8), width: pw * 3.2, height: pw * 1.05),
            Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 3.4 * alpha..color = sec.withValues(alpha: alpha),
          );

        case VfxType.runeCircle:
          final rr = layout.radius * fx.radiusHex * (0.76 + t * 0.36);
          canvas.save();
          canvas.translate(center.dx, center.dy + layout.radius * 0.35);
          canvas.scale(1.0, 0.48);
          canvas.rotate(t * math.pi * 1.8);
          canvas.drawCircle(Offset.zero, rr, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.18));
          canvas.drawCircle(Offset.zero, rr, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 3.4..color = fx.color.withValues(alpha: alpha));
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: rr * 1.38, height: rr * 1.38), Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 2.2..color = sec.withValues(alpha: alpha * 0.9));
          canvas.restore();

        case VfxType.musicPulse:
          final mr = layout.radius * fx.radiusHex * (0.4 + t * 0.85);
          canvas.drawCircle(center, mr, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 4.0 * alpha..color = fx.color.withValues(alpha: alpha));
          canvas.drawCircle(center, mr * 0.72, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 2.0 * alpha..color = sec.withValues(alpha: alpha * 0.8));
          for (int k = 0; k < 4; k++) {
            final a = k * (math.pi / 2) + t * 2.6;
            final np = center + Offset(math.cos(a) * mr, math.sin(a) * mr * 0.7 - t * 18);
            canvas.drawRect(Rect.fromCenter(center: np, width: 6, height: 8), Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: alpha));
            canvas.drawRect(Rect.fromLTWH(np.dx + 2, np.dy - 7, 2.2, 8), Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha));
          }

        case VfxType.hexShield:
          canvas.drawPath(
            layout.hexPath(center, scale: fx.radiusHex * (0.85 + t * 0.28)),
            Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.28),
          );
          canvas.drawPath(
            layout.hexPath(center, scale: fx.radiusHex * (0.85 + t * 0.28)),
            Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 3.6..color = sec.withValues(alpha: alpha),
          );

        case VfxType.groundScorch:
          final sr = layout.radius * fx.radiusHex * (0.58 + t * 0.55);
          canvas.drawOval(
            Rect.fromCenter(center: center + const Offset(0, 6), width: sr * 2.2, height: sr * 1.2),
            Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.52),
          );
          canvas.drawOval(
            Rect.fromCenter(center: center + const Offset(0, 6), width: sr * 1.4, height: sr * 0.75),
            Paint()..blendMode = BlendMode.plus..color = sec.withValues(alpha: alpha * 0.48),
          );

        case VfxType.orbPop:
        case VfxType.eliminationBoom:
        case VfxType.goldSpark:
          canvas.drawCircle(center, r * 1.1, Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha * 0.26));
          canvas.drawCircle(center, r, Paint()..blendMode = BlendMode.plus..style = PaintingStyle.stroke..strokeWidth = 4.0 * alpha..color = fx.color.withValues(alpha: alpha));
          for (int k = 0; k < 8; k++) {
            final ang = k * (math.pi / 4) + t * 1.4;
            canvas.drawRect(
              Rect.fromCenter(center: center + Offset(math.cos(ang) * r, math.sin(ang) * r), width: 6, height: 6),
              Paint()..blendMode = BlendMode.plus..color = fx.color.withValues(alpha: alpha),
            );
          }

        default:
          canvas.drawCircle(
            center,
            r,
            Paint()
              ..blendMode = BlendMode.plus
              ..color = fx.color.withValues(alpha: alpha * 0.72)
              ..style = fx.type == VfxType.burst ? PaintingStyle.fill : PaintingStyle.stroke
              ..strokeWidth = 3.8 * alpha,
          );
      }
    }
  }

  void _paintProjectiles(Canvas canvas, HexLayout layout, CombatEngine engine) {
    for (final p in engine.projectiles) {
      final from = layout.centerOfFloat(p.fromRow, p.fromCol);
      final to = layout.centerOfFloat(p.toRow, p.toCol);
      final prog = p.progress.clamp(0.0, 1.0);
      final curRow = p.fromRow + (p.toRow - p.fromRow) * prog;
      final depthSc = layout.perspectiveScaleAt(curRow);
      final groundPos = Offset.lerp(from, to, prog)!;
      final lift = math.sin(prog * math.pi) * p.arcHeight * depthSc;
      final pos = groundPos - Offset(0, lift);
      final core = p.element.core;
      final sc = p.scale * depthSc;

      // Ground shadow under elevated parabolic projectiles!
      if (p.arcHeight > 6.0) {
        final sFade = (1.0 - lift / 120.0).clamp(0.35, 1.0);
        canvas.drawOval(
          Rect.fromCenter(
            center: groundPos + Offset(3.0 * depthSc, 6.0 * depthSc),
            width: 14 * sc * sFade,
            height: 6 * sc * sFade * layout.tiltY,
          ),
          Paint()..color = Color(0x66000000).withValues(alpha: 0.42 * sFade),
        );
      }

      // 5-segment tapered additive glowing comet trail along the curved arc
      const trailSegs = 5;
      for (int i = 0; i < trailSegs; i++) {
        final t0 = (prog - 0.24 * (1 - i / trailSegs)).clamp(0.0, 1.0);
        final t1 = (prog - 0.24 * (1 - (i + 1) / trailSegs)).clamp(0.0, 1.0);
        final frac = (i + 1) / trailSegs;
        final g0 = Offset.lerp(from, to, t0)! - Offset(0, math.sin(t0 * math.pi) * p.arcHeight);
        final g1 = Offset.lerp(from, to, t1)! - Offset(0, math.sin(t1 * math.pi) * p.arcHeight);
        canvas.drawLine(
          g0,
          g1,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = p.color.withValues(alpha: frac * (p.isSpell ? 0.65 : 0.45))
            ..strokeWidth = (p.isSpell ? 8.0 : 4.2) * sc * frac
            ..strokeCap = StrokeCap.round,
        );
        canvas.drawLine(
          g0,
          g1,
          Paint()
            ..blendMode = BlendMode.plus
            ..color = core.withValues(alpha: frac * 0.72)
            ..strokeWidth = (p.isSpell ? 3.0 : 1.6) * sc * frac
            ..strokeCap = StrokeCap.round,
        );
      }

      // Tangent angle along arc so arrows/rockets pitch naturally!
      final nextT = (prog + 0.04).clamp(0.0, 1.0);
      final nextPos = Offset.lerp(from, to, nextT)! - Offset(0, math.sin(nextT * math.pi) * p.arcHeight);
      final ang = math.atan2(nextPos.dy - pos.dy, nextPos.dx - pos.dx);

      // Soft outer radial glow around head
      canvas.drawCircle(
        pos,
        (p.isSpell ? 12.0 : 7.5) * sc,
        Paint()..blendMode = BlendMode.plus..color = p.color.withValues(alpha: 0.34),
      );

      canvas.save();
      canvas.translate(pos.dx, pos.dy);

      switch (p.style) {
        case ProjectileStyle.arrow:
          canvas.rotate(ang);
          canvas.drawRect(Rect.fromLTWH(-11 * sc, -1.5 * sc, 20 * sc, 3.0 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromLTWH(5 * sc, -3.6 * sc, 6 * sc, 7.2 * sc), Paint()..color = core);
          canvas.drawRect(Rect.fromLTWH(-13 * sc, -3.4 * sc, 4.5 * sc, 6.8 * sc), Paint()..color = core.withValues(alpha: 0.9));

        case ProjectileStyle.bullet:
          canvas.rotate(ang);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 12 * sc, height: 4.0 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromCenter(center: Offset(2.5 * sc, 0), width: 5.5 * sc, height: 2.6 * sc), Paint()..color = const Color(0xFFFFFFFF));

        case ProjectileStyle.rocket:
          canvas.rotate(ang);
          canvas.drawRect(Rect.fromCenter(center: Offset(-12 * sc, 0), width: 7 * sc, height: 7 * sc), Paint()..color = const Color(0xBB94A3B8));
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 15 * sc, height: 7.2 * sc), Paint()..color = const Color(0xFF334155));
          canvas.drawRect(Rect.fromLTWH(4 * sc, -4.0 * sc, 6 * sc, 8.0 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromLTWH(-10 * sc, -2.8 * sc, 5 * sc, 5.6 * sc), Paint()..blendMode = BlendMode.plus..color = const Color(0xFFFEF08A));

        case ProjectileStyle.card:
          canvas.rotate(p.spinPhase);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 11 * sc, height: 14 * sc), Paint()..color = const Color(0xFF0F172A));
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 9 * sc, height: 12 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 4.5 * sc, height: 4.5 * sc), Paint()..color = const Color(0xFFFFFFFF));

        case ProjectileStyle.blade:
          canvas.rotate(p.spinPhase * 1.45);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 15 * sc, height: 3.6 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 3.6 * sc, height: 15 * sc), Paint()..color = core);

        case ProjectileStyle.spear:
          canvas.rotate(ang);
          canvas.drawRect(Rect.fromLTWH(-13 * sc, -1.8 * sc, 22 * sc, 3.6 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromLTWH(6 * sc, -4.2 * sc, 8 * sc, 8.4 * sc), Paint()..color = core);

        case ProjectileStyle.musicNote:
          canvas.drawRect(Rect.fromCenter(center: Offset(-2 * sc, 2 * sc), width: 7 * sc, height: 5 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromLTWH(0, -9 * sc, 2.5 * sc, 12 * sc), Paint()..color = core);
          canvas.drawRect(Rect.fromLTWH(0, -9 * sc, 7 * sc, 3.0 * sc), Paint()..color = p.color);

        case ProjectileStyle.fireball:
          final pulse = 1.0 + 0.16 * math.sin(p.spinPhase * 2);
          canvas.drawCircle(Offset.zero, 7.5 * sc * pulse, Paint()..blendMode = BlendMode.plus..color = p.element.secondary);
          canvas.drawCircle(Offset.zero, 5.2 * sc, Paint()..blendMode = BlendMode.plus..color = p.color);
          canvas.drawCircle(Offset.zero, 2.8 * sc, Paint()..color = const Color(0xFFFEF08A));

        case ProjectileStyle.boomerang:
          canvas.rotate(p.spinPhase * 1.7);
          canvas.drawCircle(Offset.zero, 8.5 * sc, Paint()..blendMode = BlendMode.plus..color = p.color.withValues(alpha: 0.55));
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 12 * sc, height: 12 * sc), Paint()..color = p.color);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 6.5 * sc, height: 6.5 * sc), Paint()..color = const Color(0xFFFFFFFF));

        case ProjectileStyle.orb:
          final sz = (p.isSpell ? 9.2 : 6.0) * sc;
          canvas.drawCircle(Offset.zero, sz * 0.95, Paint()..blendMode = BlendMode.plus..color = p.color.withValues(alpha: 0.48));
          canvas.drawCircle(Offset.zero, sz * 0.58, Paint()..color = p.color);
          canvas.drawCircle(Offset.zero, sz * 0.30, Paint()..color = core);
      }

      canvas.restore();
    }
  }

  void _paintParticles(Canvas canvas, HexLayout layout, List<CombatParticle> particles) {
    for (final p in particles) {
      final t = p.t;
      final alpha = (1.0 - t * t).clamp(0.0, 1.0);
      if (alpha <= 0.02) continue;
      final depthSc = layout.perspectiveScaleAt(p.row);
      final sz = (p.size + (p.endSize - p.size) * t) * depthSc;
      if (sz <= 0.3) continue;
      final base = layout.centerOfFloat(p.row, p.col);
      final zPx = p.z * depthSc;
      final pos = Offset(base.dx, base.dy - zPx);
      if (p.bounceOnGround && p.z > 2.5 && sz > 2.0) {
        canvas.drawOval(
          Rect.fromCenter(
            center: base + Offset(2.0 * depthSc, 2.0 * depthSc),
            width: sz * 1.1,
            height: sz * 0.45,
          ),
          Paint()..color = const Color(0xFF000000).withValues(alpha: 0.28 * alpha),
        );
      }
      final paint = Paint()
        ..color = p.color.withValues(alpha: (p.color.a * alpha).clamp(0.0, 1.0))
        ..blendMode = p.additive ? BlendMode.plus : BlendMode.srcOver;

      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      if (p.rotation != 0) canvas.rotate(p.rotation);

      switch (p.shape) {
        case ParticleShape.spark:
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: sz * 1.9, height: sz * 0.55), paint);
          if (p.coreColor != null) {
            canvas.drawRect(
              Rect.fromCenter(center: Offset.zero, width: sz * 0.9, height: sz * 0.3),
              Paint()..color = p.coreColor!.withValues(alpha: alpha)..blendMode = BlendMode.plus,
            );
          }
        case ParticleShape.diamond:
          canvas.rotate(math.pi / 4);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: sz, height: sz), paint);
        case ParticleShape.ring:
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6;
          canvas.drawCircle(Offset.zero, sz, paint);
        case ParticleShape.flame:
          canvas.drawCircle(Offset.zero, sz * 0.72, paint);
          if (p.coreColor != null) {
            canvas.drawCircle(
              Offset.zero,
              sz * 0.38,
              Paint()..color = p.coreColor!.withValues(alpha: alpha)..blendMode = BlendMode.plus,
            );
          }
        case ParticleShape.shard:
          final shard = Path()
            ..moveTo(sz, 0)
            ..lineTo(-sz * 0.55, sz * 0.5)
            ..lineTo(-sz * 0.8, 0)
            ..lineTo(-sz * 0.55, -sz * 0.5)
            ..close();
          canvas.drawPath(shard, paint);
        case ParticleShape.smoke:
          canvas.drawCircle(Offset.zero, sz * 0.8, paint);
        case ParticleShape.star:
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: sz * 1.6, height: sz * 0.45), paint);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: sz * 0.45, height: sz * 1.6), paint);
        case ParticleShape.plus:
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: sz * 1.4, height: sz * 0.42), paint);
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: sz * 0.42, height: sz * 1.4), paint);
      }

      canvas.restore();
    }
  }

  void _paintFloatingText(Canvas canvas, HexLayout layout, CombatEngine engine) {
    for (final ft in engine.floatingTexts) {
      final t = ft.t;
      final base = layout.centerOfFloat(ft.row, ft.col);
      // Elastic pop-in scale for crits & impactful numbers!
      final popScale = t < 0.16
          ? (ft.isCrit ? 1.65 - (t / 0.16) * 0.55 : 1.32 - (t / 0.16) * 0.32)
          : (ft.isCrit ? 1.10 : 1.0);
      final fontSize = (ft.isCrit ? 15.5 : (ft.isBig ? 14.0 : (ft.isHeal ? 12.0 : 11.0))) * popScale;
      final yOffset = -t * layout.radius * (ft.isCrit ? 1.55 : 1.25);
      final xOffset = ft.driftX * t;
      final alpha = (1.0 - t * t * t).clamp(0.0, 1.0);
      final drawPos = Offset(base.dx + xOffset, base.dy - layout.radius * 0.72 + yOffset);

      final strokeTp = TextPainter(
        text: TextSpan(
          text: ft.text,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = ft.isCrit ? 3.8 : 2.6
              ..color = const Color(0xFF000000).withValues(alpha: alpha),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final fillTp = TextPainter(
        text: TextSpan(
          text: ft.text,
          style: TextStyle(
            color: ft.color.withValues(alpha: alpha),
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final topLeft = Offset(drawPos.dx - fillTp.width / 2, drawPos.dy - fillTp.height / 2);
      strokeTp.paint(canvas, topLeft);
      fillTp.paint(canvas, topLeft);
    }
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) => true;
}
