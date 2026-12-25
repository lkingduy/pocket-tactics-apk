import 'dart:math' as math;
import 'package:flutter/rendering.dart';
import '../data/items_data.dart';
import '../engine/carousel_engine.dart';
import '../models/carousel_state.dart';
import '../models/set_definition.dart';
import '../services/pixel_asset_cache.dart';

class CarouselPainter extends CustomPainter {
  final SetDefinition set;
  final CarouselState state;
  final double animTime;

  CarouselPainter({
    required this.set,
    required this.state,
    required this.animTime,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final clip = RRect.fromRectAndRadius(rect, const Radius.circular(10));
    canvas.save();
    canvas.clipRRect(clip);

    // 1. Pixel Carousel Arena Backdrop + depth vignette
    final bg = PixelAssetCache.instance.getCarouselArena();
    if (bg != null) {
      paintImage(
        canvas: canvas,
        rect: rect,
        image: bg,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.none,
      );
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            radius: 0.9,
            colors: const [Color(0x10050A14), Color(0x8803060C)],
          ).createShader(rect),
      );
    } else {
      canvas.drawRect(rect, Paint()..color = const Color(0xFF0A1020));
    }

    final center = Offset(size.width * 0.5, size.height * 0.51);
    final ringRx = size.width * CarouselEngine.ringRadius;
    final ringRy = size.height * CarouselEngine.ringRadius * 0.80;

    // 2. 2.5D Extruded Rotating Carousel Dais (drop shadow + thick side wall + tiered floor)
    const daisWallH = 18.0;
    final daisRect = Rect.fromCenter(center: center + const Offset(0, 6), width: ringRx * 2.28, height: ringRy * 2.28);
    // Floor cast shadow
    canvas.drawOval(
      daisRect.shift(const Offset(0, daisWallH + 10)),
      Paint()..color = const Color(0x99000000),
    );
    // 3D dais extruded side cylinder
    canvas.drawOval(
      daisRect.shift(const Offset(0, daisWallH)),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: const [Color(0xFF091224), Color(0xFF1D3354), Color(0xFF0A1426)],
        ).createShader(daisRect.shift(const Offset(0, daisWallH))),
    );
    canvas.drawRect(
      Rect.fromLTRB(daisRect.left, daisRect.center.dy, daisRect.right, daisRect.center.dy + daisWallH),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: const [Color(0xFF091224), Color(0xFF1E3A5F), Color(0xFF091224)],
        ).createShader(daisRect),
    );
    // Top dais surface + glowing rotating concentric rings
    canvas.drawOval(
      daisRect,
      Paint()
        ..shader = RadialGradient(
          colors: const [Color(0xCC1E293B), Color(0xDD0F172A), Color(0xEE0B1220)],
        ).createShader(daisRect),
    );
    canvas.drawOval(
      daisRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..color = set.primaryColor.withValues(alpha: 0.72),
    );
    canvas.drawOval(
      Rect.fromCenter(center: center + const Offset(0, 6), width: ringRx * 1.15, height: ringRy * 1.15),
      Paint()
        ..blendMode = BlendMode.plus
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0xFF38BDF8).withValues(alpha: 0.38),
    );
    // Glowing rotating spoke ticks on dais top
    for (int i = 0; i < 8; i++) {
      final a = state.rotationAngle + i * (math.pi / 4);
      final p0 = Offset(center.dx + math.cos(a) * ringRx * 0.56, center.dy + 6 + math.sin(a) * ringRy * 0.56);
      final p1 = Offset(center.dx + math.cos(a) * ringRx * 1.12, center.dy + 6 + math.sin(a) * ringRy * 1.12);
      canvas.drawLine(
        p0,
        p1,
        Paint()
          ..blendMode = BlendMode.plus
          ..strokeWidth = 1.6
          ..color = const Color(0xFF38BDF8).withValues(alpha: 0.24),
      );
    }

    // 3. Barrier rings around outer lane (colored by release order!)
    for (final actor in state.actors) {
      if (actor.released || actor.hasPicked) continue;
      final ax = (0.5 + math.cos(actor.homeAngle) * CarouselEngine.outerBarrierRadius) * size.width;
      final ay = (0.5 + math.sin(actor.homeAngle) * CarouselEngine.outerBarrierRadius * 0.88) * size.height;
      final rem = (actor.releaseAt - state.elapsed).clamp(0.0, 99.0);
      final barrierColor = actor.isHuman
          ? const Color(0xFFFACC15)
          : const Color(0xFF38BDF8);
      final barrierR = math.min(size.width, size.height) * (actor.isHuman ? 0.105 : 0.082);
      canvas.drawCircle(
        Offset(ax, ay),
        barrierR,
        Paint()..color = barrierColor.withValues(alpha: actor.isHuman ? 0.24 : 0.14),
      );
      canvas.drawCircle(
        Offset(ax, ay),
        barrierR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = actor.isHuman ? 3.2 : 1.5
          ..color = barrierColor.withValues(alpha: actor.isHuman ? 0.95 : 0.72),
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
      tp.paint(canvas, Offset(ax - tp.width / 2, ay + barrierR + 3));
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
        canvas.drawCircle(
          targetPos,
          12 * pulse,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..color = const Color(0xFFFACC15).withValues(alpha: 0.90),
        );
      }
    }

    // 5. Rotating 9 Champions + held Item icons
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
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [Color(0x00FACC15), Color(0x3CFACC15)],
            ).createShader(Rect.fromLTRB(pos.dx - unitSz, 0, pos.dx + unitSz, pos.dy + unitSz * 0.4)),
        );
      }

      // 3D raised pedestal wall + directional shadow
      final pedCenter = pos + Offset(0, unitSz * 0.36);
      canvas.drawOval(
        Rect.fromCenter(center: pedCenter + const Offset(2, 5.5), width: unitSz * 1.04, height: unitSz * 0.36),
        Paint()..color = const Color(0x88000000),
      );
      canvas.drawOval(
        Rect.fromCenter(center: pedCenter + const Offset(0, 3.5), width: unitSz * 0.96, height: unitSz * 0.34),
        Paint()..color = Color.lerp(costColor, const Color(0xFF04070D), 0.72)!,
      );
      if (isTracked) {
        final lockPulse = 0.85 + 0.15 * math.sin(animTime * 10);
        canvas.drawOval(
          Rect.fromCenter(
            center: pedCenter,
            width: unitSz * 1.28 * lockPulse,
            height: unitSz * 0.50 * lockPulse,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0
            ..color = const Color(0xFFFACC15),
        );
      }
      canvas.drawOval(
        Rect.fromCenter(center: pedCenter, width: unitSz * 0.9, height: unitSz * 0.32),
        Paint()..color = costColor.withValues(alpha: 0.35),
      );
      canvas.drawOval(
        Rect.fromCenter(center: pedCenter, width: unitSz * 0.96, height: unitSz * 0.36),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = isTracked ? 2.4 : 1.8
          ..color = isTracked ? const Color(0xFFFACC15) : costColor,
      );

      final chibi = PixelAssetCache.instance.getChibi(slot.championId);
      if (chibi != null) {
        final bob = math.sin(animTime * 4 + slot.index) * 2.0;
        final dst = Rect.fromCenter(center: pos + Offset(0, bob), width: unitSz, height: unitSz);
        canvas.drawImageRect(
          chibi,
          Rect.fromLTWH(0, 0, chibi.width.toDouble(), chibi.height.toDouble()),
          dst,
          Paint()..filterQuality = FilterQuality.none,
        );
      }

      // Held item floating cleanly above champion!
      final itemImg = PixelAssetCache.instance.getItem(slot.itemId);
      final itemSz = math.max(15.0, unitSz * 0.44);
      final itemRect = Rect.fromCenter(
        center: pos + Offset(unitSz * 0.28, -unitSz * 0.34),
        width: itemSz,
        height: itemSz,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(itemRect.inflate(2), const Radius.circular(4)),
        Paint()..color = const Color(0xDD0A0E17),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(itemRect.inflate(2), const Radius.circular(4)),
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

      // Compact name + item label
      final itemName = ItemsData.byId(slot.itemId)?.shortName ?? '';
      final lbl = TextPainter(
        text: TextSpan(
          text: '${champ?.cost ?? 1}g • $itemName',
          style: TextStyle(
            color: costColor,
            fontSize: 8.5,
            fontWeight: FontWeight.w900,
            shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      lbl.paint(canvas, Offset(pos.dx - lbl.width / 2, pos.dy + unitSz * 0.48));
    }

    // 6. All 8 moving Pixel Tacticians (human always drawn on top with spotlight!)
    final tactSz = math.min(size.width, size.height) * 0.135;
    final sortedActors = List<CarouselActor>.from(state.actors)
      ..sort((a, b) {
        if (a.isHuman != b.isHuman) return a.isHuman ? 1 : -1;
        return a.y.compareTo(b.y);
      });
    for (final a in sortedActors) {
      final pos = Offset(a.x * size.width, a.y * size.height);
      final hop = a.released && !a.hasPicked ? math.sin(a.walkCycle).abs() * 3.5 : 0.0;
      final img = PixelAssetCache.instance.getTactician(a.tacticianId);
      final drawSz = a.isHuman ? tactSz * 1.20 : tactSz * 0.94;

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
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: const [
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
            center: pos + Offset(0, drawSz * 0.36),
            width: drawSz * 1.25 * ringPulse,
            height: drawSz * 0.46 * ringPulse,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..color = const Color(0xCCFACC15),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: pos + Offset(0, drawSz * 0.36),
            width: drawSz * 0.96,
            height: drawSz * 0.35,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..color = const Color(0xFFFEF08A),
        );
      }

      canvas.drawOval(
        Rect.fromCenter(center: pos + Offset(0, drawSz * 0.36), width: drawSz * 0.72, height: drawSz * 0.24),
        Paint()..color = const Color(0x99000000),
      );
      if (img != null) {
        final dst = Rect.fromCenter(center: pos + Offset(0, -hop), width: drawSz, height: drawSz);
        canvas.save();
        if (!a.facingRight) {
          canvas.translate(dst.center.dx, dst.center.dy);
          canvas.scale(-1, 1);
          canvas.translate(-dst.center.dx, -dst.center.dy);
        }
        canvas.drawImageRect(
          img,
          Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
          dst,
          Paint()..filterQuality = FilterQuality.none,
        );
        canvas.restore();
      }

      if (a.isHuman) {
        // High-contrast "★ BẠN" badge + bouncing arrow above head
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
        final badgeRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(pos.dx, badgeCenterY),
            width: btp.width + 12,
            height: btp.height + 5,
          ),
          const Radius.circular(6),
        );
        canvas.drawRRect(badgeRect, Paint()..color = const Color(0xEE0A0E17));
        canvas.drawRRect(
          badgeRect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = const Color(0xFFFACC15),
        );
        btp.paint(canvas, Offset(pos.dx - btp.width / 2, badgeCenterY - btp.height / 2));

        // Downward pointer triangle
        final triTop = badgeRect.bottom + 1.5;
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
