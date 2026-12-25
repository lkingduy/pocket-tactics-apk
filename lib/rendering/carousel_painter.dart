import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import '../data/items_data.dart';
import '../engine/carousel_engine.dart';
import '../models/carousel_state.dart';
import '../models/set_definition.dart';
import '../services/pixel_asset_cache.dart';

class CarouselPainter extends CustomPainter {
  final SetDefinition set;
  final CarouselState state;
  final double _animTime;
  final ValueNotifier<double>? animNotifier;

  double get animTime => animNotifier?.value ?? _animTime;

  CarouselPainter({
    required this.set,
    required this.state,
    this._animTime = 0,
    this.animNotifier,
  }) : super(repaint: animNotifier);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final clip = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    canvas.save();
    canvas.clipRRect(clip);

    // 1. Cohesive 2.5D Procedural Seasonal Backdrop (no flat 2D arena underneath!)
    final horizonColor = Color.lerp(set.tileAColor, set.primaryColor, 0.24)!;
    final midColor = Color.lerp(set.tileBColor, const Color(0xFF0A1222), 0.58)!;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(horizonColor, const Color(0xFF091326), 0.48)!,
            midColor,
            const Color(0xFF050811),
          ],
          stops: const [0.0, 0.46, 1.0],
        ).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(0, -0.05),
          radius: 0.92,
          colors: [
            set.primaryColor.withValues(alpha: 0.14),
            const Color(0x9902050B),
          ],
        ).createShader(rect),
    );

    final center = Offset(size.width * 0.5, size.height * 0.51);
    final ringRx = size.width * CarouselEngine.ringRadius;
    final ringRy = size.height * CarouselEngine.ringRadius * 0.80;

    // 2. 2-Tier 2.5D Extruded Rotating Stone & Brass Carousel Turntable Dais
    const daisWallH = 22.0;
    const baseWallH = 11.0;
    final daisCenter = center + const Offset(0, 6);
    final daisRect = Rect.fromCenter(center: daisCenter, width: ringRx * 2.28, height: ringRy * 2.28);
    final plinthRect = Rect.fromCenter(center: daisCenter + const Offset(0, daisWallH + 2), width: ringRx * 2.48, height: ringRy * 2.48);

    // Deep floor cast shadow
    canvas.drawOval(
      plinthRect.shift(const Offset(5, baseWallH + 10)),
      Paint()..color = const Color(0x99000000),
    );
    // Lower wider stone plinth cylinder
    final plinthWallPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: const [Color(0xFF070C16), Color(0xFF1E293B), Color(0xFF060A12)],
      ).createShader(plinthRect);
    canvas.drawOval(plinthRect.shift(const Offset(0, baseWallH)), plinthWallPaint);
    canvas.drawRect(
      Rect.fromLTRB(plinthRect.left, plinthRect.center.dy, plinthRect.right, plinthRect.center.dy + baseWallH),
      plinthWallPaint,
    );
    canvas.drawOval(
      plinthRect,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF1E293B), Color(0xFF0B1220)],
        ).createShader(plinthRect),
    );

    // Upper 3D dais extruded side cylinder with brass trim
    final daisWallPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: const [Color(0xFF0A1426), Color(0xFF284670), Color(0xFF091224)],
        stops: const [0.0, 0.36, 1.0],
      ).createShader(daisRect.shift(const Offset(0, daisWallH)));
    canvas.drawOval(daisRect.shift(const Offset(0, daisWallH)), daisWallPaint);
    canvas.drawRect(
      Rect.fromLTRB(daisRect.left, daisRect.center.dy, daisRect.right, daisRect.center.dy + daisWallH),
      daisWallPaint,
    );
    // Rotating beveled rim teeth/cogs along front side wall
    for (int i = 0; i < 16; i++) {
      final a = state.rotationAngle + i * (math.pi / 8);
      if (math.sin(a) < 0) continue; // only front-facing half
      final tx = daisCenter.dx + math.cos(a) * ringRx * 1.13;
      final ty = daisCenter.dy + math.sin(a) * ringRy * 1.13;
      canvas.drawRect(
        Rect.fromLTWH(tx - 3.5, ty + 4.0, 7.0, daisWallH - 7.5),
        Paint()..color = const Color(0xAA0C1320),
      );
      canvas.drawRect(
        Rect.fromCenter(center: Offset(tx, ty + daisWallH * 0.52), width: 3.0, height: 3.0),
        Paint()
          ..blendMode = BlendMode.plus
          ..color = set.primaryColor.withValues(alpha: 0.65),
      );
    }

    // Top dais surface + glowing rotating concentric rings
    canvas.drawOval(
      daisRect,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-0.22, -0.32),
          colors: [Color(0xEE283850), Color(0xEE111B2D), Color(0xF5090E18)],
        ).createShader(daisRect),
    );
    // Top-left specular rim arc
    canvas.drawArc(
      daisRect.deflate(1.2),
      math.pi * 1.02,
      math.pi * 0.78,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = const Color(0x77FFFFFF),
    );
    canvas.drawOval(
      daisRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = set.primaryColor.withValues(alpha: 0.78),
    );
    canvas.drawOval(
      Rect.fromCenter(center: daisCenter, width: ringRx * 1.15, height: ringRy * 1.15),
      Paint()
        ..blendMode = BlendMode.plus
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.42),
    );
    // Glowing rotating spoke ticks on dais top
    for (int i = 0; i < 8; i++) {
      final a = state.rotationAngle + i * (math.pi / 4);
      final p0 = Offset(daisCenter.dx + math.cos(a) * ringRx * 0.56, daisCenter.dy + math.sin(a) * ringRy * 0.56);
      final p1 = Offset(daisCenter.dx + math.cos(a) * ringRx * 1.12, daisCenter.dy + math.sin(a) * ringRy * 1.12);
      canvas.drawLine(
        p0,
        p1,
        Paint()
          ..blendMode = BlendMode.plus
          ..strokeWidth = 2.0
          ..color = const Color(0xFF38BDF8).withValues(alpha: 0.28),
      );
    }

    // 3. 2.5D Cylindrical Energy Barrier Domes around outer lane (colored by release order!)
    for (final actor in state.actors) {
      if (actor.released || actor.hasPicked) continue;
      final ax = (0.5 + math.cos(actor.homeAngle) * CarouselEngine.outerBarrierRadius) * size.width;
      final ay = (0.5 + math.sin(actor.homeAngle) * CarouselEngine.outerBarrierRadius * 0.88) * size.height;
      final rem = (actor.releaseAt - state.elapsed).clamp(0.0, 99.0);
      final barrierColor = actor.isHuman
          ? const Color(0xFFFACC15)
          : const Color(0xFF38BDF8);
      final barrierR = math.min(size.width, size.height) * (actor.isHuman ? 0.105 : 0.082);
      final baseRy = barrierR * 0.52;
      final wallH = barrierR * 0.85;
      final baseRect = Rect.fromCenter(center: Offset(ax, ay + barrierR * 0.18), width: barrierR * 2.0, height: baseRy * 2.0);
      final topRect = baseRect.shift(Offset(0, -wallH));

      // Translucent vertical energy cylinder wall
      canvas.drawRect(
        Rect.fromLTRB(baseRect.left, topRect.center.dy, baseRect.right, baseRect.center.dy),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [
              barrierColor.withValues(alpha: actor.isHuman ? 0.28 : 0.15),
              barrierColor.withValues(alpha: 0.02),
            ],
          ).createShader(Rect.fromLTRB(baseRect.left, topRect.center.dy, baseRect.right, baseRect.center.dy)),
      );
      canvas.drawOval(baseRect, Paint()..color = barrierColor.withValues(alpha: actor.isHuman ? 0.20 : 0.11));
      canvas.drawOval(
        baseRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = actor.isHuman ? 3.0 : 1.6
          ..color = barrierColor.withValues(alpha: actor.isHuman ? 0.95 : 0.72),
      );
      canvas.drawOval(
        topRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = actor.isHuman ? 1.8 : 1.0
          ..color = barrierColor.withValues(alpha: actor.isHuman ? 0.65 : 0.35),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: actor.isHuman ? 'MỞ ${rem.ceil()}s' : '${rem.ceil()}s',
          style: TextStyle(
            color: barrierColor,
            fontSize: actor.isHuman ? 12 : 9.5,
            fontWeight: FontWeight.w900,
            shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 4)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(ax - tp.width / 2, baseRect.bottom + 3));
    }

    // 4. Human dashed path & destination / tracked slot indicator
    final h = state.humanActor;
    if (h != null && !h.hasPicked) {
      final hPos = Offset(h.x * size.width, h.y * size.height);
      Offset? targetPos;
      if (state.humanTrackedSlotIndex != null) {
        final ts = state.slots
            .where((s) => s.index == state.humanTrackedSlotIndex && !s.isTaken)
            .firstOrNull;
        if (ts != null) {
          final (sx, sy) = ts.positionAt(state.rotationAngle, radius: CarouselEngine.ringRadius);
          targetPos = Offset(sx * size.width, sy * size.height);
        }
      } else if (h.released) {
        final dist = math.sqrt((h.targetX - h.x) * (h.targetX - h.x) + (h.targetY - h.y) * (h.targetY - h.y));
        if (dist > 0.015) {
          targetPos = Offset(h.targetX * size.width, h.targetY * size.height);
        }
      }

      if (targetPos != null) {
        final diff = targetPos - hPos;
        final totalLen = diff.distance;
        if (totalLen > 10) {
          final dir = diff / totalLen;
          final dashPaint = Paint()
            ..color = const Color(0xDDFACC15)
            ..strokeWidth = 2.4
            ..strokeCap = StrokeCap.round;
          for (double d = 8; d < totalLen - 8; d += 12) {
            final p0 = hPos + dir * d;
            final p1 = hPos + dir * math.min(d + 6, totalLen - 8);
            canvas.drawLine(p0, p1, dashPaint);
          }
        }
        final pulse = 0.78 + 0.22 * math.sin(animTime * 8);
        canvas.drawOval(
          Rect.fromCenter(center: targetPos, width: 26 * pulse, height: 15 * pulse),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..color = const Color(0xFFFACC15).withValues(alpha: 0.90),
        );
      }
    }

    // 5. Rotating 9 Champions + 3D pedestals, cast shadows, depth backing & held Item plaques
    final unitSz = math.min(size.width, size.height) * 0.125;
    final visibleSlots = state.slots.where((s) => !s.isTaken).toList()
      ..sort((a, b) {
        final (_, ay) = a.positionAt(state.rotationAngle, radius: CarouselEngine.ringRadius);
        final (_, by) = b.positionAt(state.rotationAngle, radius: CarouselEngine.ringRadius);
        return ay.compareTo(by);
      });
    for (final slot in visibleSlots) {
      final isTracked = state.humanTrackedSlotIndex == slot.index;
      final (sx, sy) = slot.positionAt(state.rotationAngle, radius: CarouselEngine.ringRadius);
      final pos = Offset(sx * size.width, sy * size.height);
      final champ = set.getChampion(slot.championId);
      final costColor = switch (champ?.shopTier ?? 1) {
        2 => const Color(0xFF22C55E),
        3 => const Color(0xFF38BDF8),
        4 => const Color(0xFFC084FC),
        5 => const Color(0xFFF59E0B),
        _ => const Color(0xFF94A3B8),
      };

      // Volumetric spotlight beam shining down on the tracked champion
      if (isTracked) {
        final beam = Path()
          ..moveTo(pos.dx - unitSz * 0.24, 0)
          ..lineTo(pos.dx + unitSz * 0.24, 0)
          ..lineTo(pos.dx + unitSz * 0.72, pos.dy + unitSz * 0.40)
          ..lineTo(pos.dx - unitSz * 0.72, pos.dy + unitSz * 0.40)
          ..close();
        canvas.drawPath(
          beam,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00FACC15), Color(0x40FACC15)],
            ).createShader(Rect.fromLTRB(pos.dx - unitSz, 0, pos.dx + unitSz, pos.dy + unitSz * 0.4)),
        );
      }

      // 3D cylindrical metallic pedestal + directional shadow
      final pedCenter = pos + Offset(0, unitSz * 0.36);
      final pedW = unitSz * 0.98;
      final pedH = unitSz * 0.35;
      final pedWall = math.max(4.5, unitSz * 0.13);
      final wallDark = Color.lerp(costColor, const Color(0xFF04070D), 0.72)!;
      final wallMid = Color.lerp(costColor, const Color(0xFF0F172A), 0.25)!;

      canvas.drawOval(
        Rect.fromCenter(center: pedCenter + Offset(3.5, pedWall + 4.5), width: pedW * 1.12, height: pedH * 1.12),
        Paint()..color = const Color(0x88000000),
      );
      final pWallRect = Rect.fromLTRB(pedCenter.dx - pedW * 0.5, pedCenter.dy, pedCenter.dx + pedW * 0.5, pedCenter.dy + pedWall);
      final pWallPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [wallDark, wallMid, wallDark],
          stops: const [0.0, 0.38, 1.0],
        ).createShader(pWallRect);
      canvas.drawRect(pWallRect, pWallPaint);
      canvas.drawOval(Rect.fromCenter(center: pedCenter + Offset(0, pedWall), width: pedW, height: pedH), pWallPaint);

      if (isTracked) {
        final lockPulse = 0.85 + 0.15 * math.sin(animTime * 10);
        canvas.drawOval(
          Rect.fromCenter(
            center: pedCenter,
            width: unitSz * 1.32 * lockPulse,
            height: unitSz * 0.52 * lockPulse,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0
            ..color = const Color(0xFFFACC15),
        );
      }
      final pTopRect = Rect.fromCenter(center: pedCenter, width: pedW, height: pedH);
      canvas.drawOval(
        pTopRect,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.25, -0.35),
            colors: [
              Color.lerp(costColor, const Color(0xFFFFFFFF), 0.3)!.withValues(alpha: 0.52),
              Color.lerp(costColor, const Color(0xFF0A0F1A), 0.65)!.withValues(alpha: 0.94),
            ],
          ).createShader(pTopRect),
      );
      canvas.drawOval(
        pTopRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isTracked ? 2.4 : 1.8
          ..color = isTracked ? const Color(0xFFFACC15) : costColor,
      );
      canvas.drawArc(
        pTopRect.deflate(0.8),
        math.pi * 1.05,
        math.pi * 0.72,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = const Color(0x66FFFFFF),
      );

      final chibi = PixelAssetCache.instance.getChibi(slot.championId);
      if (chibi != null) {
        final bob = math.sin(animTime * 4 + slot.index) * 2.2;
        final srcRect = Rect.fromLTWH(0, 0, chibi.width.toDouble(), chibi.height.toDouble());
        final dst = Rect.fromCenter(center: pos + Offset(0, bob), width: unitSz, height: unitSz);
        // Projected ground silhouette cast shadow
        canvas.save();
        canvas.translate(pedCenter.dx, pedCenter.dy);
        canvas.transform(Matrix4.skewX(0.46).storage);
        canvas.scale(0.88, 0.30);
        canvas.drawImageRect(
          chibi,
          srcRect,
          Rect.fromCenter(center: Offset(0, -unitSz * 0.44), width: unitSz, height: unitSz),
          Paint()
            ..filterQuality = FilterQuality.none
            ..colorFilter = const ColorFilter.mode(Color(0x66000000), BlendMode.srcIn),
        );
        canvas.restore();
        // 2.5D depth backing silhouette
        canvas.drawImageRect(
          chibi,
          srcRect,
          dst.shift(const Offset(1.6, 1.5)),
          Paint()
            ..filterQuality = FilterQuality.none
            ..colorFilter = const ColorFilter.mode(Color(0x9904070D), BlendMode.srcIn),
        );
        canvas.drawImageRect(chibi, srcRect, dst, Paint()..filterQuality = FilterQuality.none);
      }

      // 3D beveled held item plaque floating cleanly above champion!
      final itemImg = PixelAssetCache.instance.getItem(slot.itemId);
      final itemSz = math.max(15.0, unitSz * 0.44);
      final itemRect = Rect.fromCenter(
        center: pos + Offset(unitSz * 0.28, -unitSz * 0.34),
        width: itemSz,
        height: itemSz,
      );
      final plaqueRect = itemRect.inflate(2.4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(plaqueRect.shift(const Offset(0, 2.2)), const Radius.circular(4.5)),
        Paint()..color = const Color(0xCC020408),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(plaqueRect, const Radius.circular(4.5)),
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xEE1E293B), Color(0xEE090E18)],
          ).createShader(plaqueRect),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(plaqueRect, const Radius.circular(4.5)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = slot.itemId == 'spatula' || slot.itemId == 'tacticians_crown'
              ? const Color(0xFFFACC15)
              : const Color(0xFF94A3B8),
      );
      if (itemImg != null) {
        canvas.drawImageRect(
          itemImg,
          Rect.fromLTWH(0, 0, itemImg.width.toDouble(), itemImg.height.toDouble()),
          itemRect,
          Paint()..filterQuality = FilterQuality.none,
        );
      }

      // 3D beveled cost + item label pill
      final itemName = ItemsData.byId(slot.itemId)?.shortName ?? '';
      final lbl = TextPainter(
        text: TextSpan(
          text: '${champ?.cost ?? 1}g • $itemName',
          style: TextStyle(
            color: costColor,
            fontSize: 8.5,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final lblRect = Rect.fromCenter(
        center: Offset(pos.dx, pedCenter.dy + pedWall + lbl.height * 0.5 + 3.5),
        width: lbl.width + 7.0,
        height: lbl.height + 2.5,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(lblRect.shift(const Offset(0, 1.5)), const Radius.circular(3.5)),
        Paint()..color = const Color(0xCC020408),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(lblRect, const Radius.circular(3.5)),
        Paint()..color = const Color(0xE00A0E17),
      );
      lbl.paint(canvas, Offset(pos.dx - lbl.width / 2, lblRect.top + 1.25));
    }

    // 6. All 8 moving 2.5D Pixel Tacticians (human always drawn on top with spotlight!)
    final tactSz = math.min(size.width, size.height) * 0.135;
    final sortedActors = List<CarouselActor>.from(state.actors)
      ..sort((a, b) {
        if (a.isHuman != b.isHuman) return a.isHuman ? 1 : -1;
        return a.y.compareTo(b.y);
      });
    for (final a in sortedActors) {
      final pos = Offset(a.x * size.width, a.y * size.height);
      final hop = a.released && !a.hasPicked ? math.sin(a.walkCycle).abs() * 3.8 : 0.0;
      final img = PixelAssetCache.instance.getTactician(a.tacticianId);
      final drawSz = a.isHuman ? tactSz * 1.20 : tactSz * 0.94;
      final pedCenter = pos + Offset(0, drawSz * 0.36);

      if (a.isHuman) {
        // Golden spotlight beam shining down on the player's tactician!
        final beamRect = Rect.fromLTRB(
          pos.dx - drawSz * 0.65,
          0,
          pos.dx + drawSz * 0.65,
          pos.dy + drawSz * 0.42,
        );
        canvas.drawRect(
          beamRect,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x00FACC15),
                Color(0x28FACC15),
                Color(0x44FACC15),
              ],
            ).createShader(beamRect),
        );
        // Double pulsing golden aura rings under feet
        final ringPulse = 0.85 + 0.20 * math.sin(animTime * 6.0);
        canvas.drawOval(
          Rect.fromCenter(
            center: pedCenter,
            width: drawSz * 1.25 * ringPulse,
            height: drawSz * 0.46 * ringPulse,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..color = const Color(0xCCFACC15),
        );
      }

      // 3D cylindrical pedestal under each tactician
      final pedColor = a.isHuman ? const Color(0xFFFACC15) : const Color(0xFF64748B);
      final pedDark = Color.lerp(pedColor, const Color(0xFF04070D), 0.72)!;
      final pw = drawSz * 0.82;
      final ph = drawSz * 0.28;
      final pWall = a.isHuman ? 5.0 : 3.5;
      canvas.drawOval(
        Rect.fromCenter(center: pedCenter + Offset(2.5, pWall + 2.5), width: pw * 1.12, height: ph * 1.1),
        Paint()..color = const Color(0x99000000),
      );
      final twRect = Rect.fromLTRB(pedCenter.dx - pw * 0.5, pedCenter.dy, pedCenter.dx + pw * 0.5, pedCenter.dy + pWall);
      final twPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [pedDark, pedColor, pedDark],
          stops: const [0.0, 0.4, 1.0],
        ).createShader(twRect);
      canvas.drawRect(twRect, twPaint);
      canvas.drawOval(Rect.fromCenter(center: pedCenter + Offset(0, pWall), width: pw, height: ph), twPaint);
      canvas.drawOval(
        Rect.fromCenter(center: pedCenter, width: pw, height: ph),
        Paint()..color = const Color(0xDD0F172A),
      );
      canvas.drawOval(
        Rect.fromCenter(center: pedCenter, width: pw, height: ph),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = a.isHuman ? 2.4 : 1.3
          ..color = pedColor,
      );

      if (img != null) {
        final srcRect = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
        final dst = Rect.fromCenter(center: pos + Offset(0, -hop), width: drawSz, height: drawSz);
        // Projected cast silhouette shadow
        canvas.save();
        canvas.translate(pedCenter.dx, pedCenter.dy);
        canvas.transform(Matrix4.skewX(0.46).storage);
        canvas.scale(a.facingRight ? 0.86 : -0.86, 0.28);
        canvas.drawImageRect(
          img,
          srcRect,
          Rect.fromCenter(center: Offset(0, -drawSz * 0.44), width: drawSz, height: drawSz),
          Paint()
            ..filterQuality = FilterQuality.none
            ..colorFilter = const ColorFilter.mode(Color(0x66000000), BlendMode.srcIn),
        );
        canvas.restore();

        canvas.save();
        if (!a.facingRight) {
          canvas.translate(dst.center.dx, dst.center.dy);
          canvas.scale(-1, 1);
          canvas.translate(-dst.center.dx, -dst.center.dy);
        }
        // 2.5D depth backing
        canvas.drawImageRect(
          img,
          srcRect,
          dst.shift(const Offset(1.5, 1.4)),
          Paint()
            ..filterQuality = FilterQuality.none
            ..colorFilter = const ColorFilter.mode(Color(0x9904070D), BlendMode.srcIn),
        );
        canvas.drawImageRect(img, srcRect, dst, Paint()..filterQuality = FilterQuality.none);
        canvas.restore();
      }

      if (a.isHuman) {
        // High-contrast 3D beveled "★ BẠN Ở ĐÂY" badge + bouncing arrow above head
        final arrowBob = math.sin(animTime * 7.0) * 3.5;
        final badgeCenterY = pos.dy - drawSz * 0.78 + arrowBob;
        const badgeText = '★ BẠN Ở ĐÂY';
        final btp = TextPainter(
          text: const TextSpan(
            text: badgeText,
            style: TextStyle(
              color: Color(0xFFFACC15),
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.3,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final badgeRect = Rect.fromCenter(
          center: Offset(pos.dx, badgeCenterY),
          width: btp.width + 12,
          height: btp.height + 5,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(badgeRect.shift(const Offset(0, 2.5)), const Radius.circular(6)),
          Paint()..color = const Color(0xFF78350F),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(badgeRect, const Radius.circular(6)),
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xF51E293B), Color(0xF50A0E17)],
            ).createShader(badgeRect),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(badgeRect, const Radius.circular(6)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = const Color(0xFFFACC15),
        );
        btp.paint(canvas, Offset(pos.dx - btp.width / 2, badgeCenterY - btp.height / 2));

        // Downward pointer triangle
        final triTop = badgeRect.bottom + 2.5;
        final tri = Path()
          ..moveTo(pos.dx - 6, triTop)
          ..lineTo(pos.dx + 6, triTop)
          ..lineTo(pos.dx, triTop + 7)
          ..close();
        canvas.drawPath(tri, Paint()..color = const Color(0xFFFACC15));
      } else {
        // Compact opponent name & HP badge
        final nameTp = TextPainter(
          text: TextSpan(
            text: '${a.name} (${a.hp})',
            style: const TextStyle(
              color: Color(0xCCF1F5F9),
              fontSize: 8.2,
              fontWeight: FontWeight.w800,
              shadows: [Shadow(color: Color(0xFF000000), blurRadius: 3)],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        nameTp.paint(canvas, Offset(pos.dx - nameTp.width / 2, pos.dy - drawSz * 0.60));
      }
    }

    canvas.restore();
    canvas.drawRRect(
      clip,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFFFACC15).withValues(alpha: 0.75),
    );
  }

  @override
  bool shouldRepaint(covariant CarouselPainter oldDelegate) => true;
}
