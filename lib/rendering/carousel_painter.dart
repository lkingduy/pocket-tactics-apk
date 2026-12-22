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

    // 1. Pixel Carousel Arena Backdrop
    final bg = PixelAssetCache.instance.getCarouselArena();
    if (bg != null) {
      paintImage(
        canvas: canvas,
        rect: rect,
        image: bg,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.none,
      );
    } else {
      canvas.drawRect(rect, Paint()..color = const Color(0xFF0A1020));
    }

    final center = Offset(size.width * 0.5, size.height * 0.5);
    final ringRx = size.width * CarouselEngine.ringRadius;
    final ringRy = size.height * CarouselEngine.ringRadius * 0.92;

    // 2. Glowing rotating track indicator
    canvas.drawOval(
      Rect.fromCenter(center: center, width: ringRx * 2.1, height: ringRy * 2.1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = const Color(0x6638BDF8),
    );

    // 3. Barrier rings around outer lane (colored by release order!)
    for (final actor in state.actors) {
      if (actor.released || actor.hasPicked) continue;
      final ax = (0.5 + math.cos(actor.homeAngle) * CarouselEngine.outerBarrierRadius) * size.width;
      final ay = (0.5 + math.sin(actor.homeAngle) * CarouselEngine.outerBarrierRadius * 0.90) * size.height;
      final rem = (actor.releaseAt - state.elapsed).clamp(0.0, 99.0);
      final barrierColor = actor.isHuman
          ? const Color(0xFFFACC15)
          : const Color(0xFF38BDF8);
      final barrierR = math.min(size.width, size.height) * 0.085;
      canvas.drawCircle(
        Offset(ax, ay),
        barrierR,
        Paint()..color = barrierColor.withValues(alpha: 0.16),
      );
      canvas.drawCircle(
        Offset(ax, ay),
        barrierR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = actor.isHuman ? 2.6 : 1.6
          ..color = barrierColor.withValues(alpha: 0.85),
      );
      final tp = TextPainter(
        text: TextSpan(
          text: '${rem.ceil()}s',
          style: TextStyle(
            color: barrierColor,
            fontSize: 10,
            fontWeight: FontWeight.w900,
            shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(ax - tp.width / 2, ay - barrierR - 12));
    }

    // 4. Human destination ring
    final h = state.humanActor;
    if (h != null && h.released && !h.hasPicked) {
      final dest = Offset(h.targetX * size.width, h.targetY * size.height);
      final pulse = 0.7 + 0.3 * math.sin(animTime * 8);
      canvas.drawCircle(
        dest,
        9 * pulse,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.0
          ..color = const Color(0xFF22C55E).withValues(alpha: 0.85),
      );
    }

    // 5. Rotating 9 Champions + held Item icons
    final unitSz = math.min(size.width, size.height) * 0.125;
    for (final slot in state.slots) {
      if (slot.isTaken) continue;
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

      // Glowing pedestal circle
      canvas.drawOval(
        Rect.fromCenter(center: pos + Offset(0, unitSz * 0.36), width: unitSz * 0.9, height: unitSz * 0.32),
        Paint()..color = costColor.withValues(alpha: 0.35),
      );
      canvas.drawOval(
        Rect.fromCenter(center: pos + Offset(0, unitSz * 0.36), width: unitSz * 0.96, height: unitSz * 0.36),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = costColor,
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

    // 6. All 8 moving Pixel Tacticians!
    final tactSz = math.min(size.width, size.height) * 0.13;
    final sortedActors = List<CarouselActor>.from(state.actors)
      ..sort((a, b) => a.y.compareTo(b.y));
    for (final a in sortedActors) {
      final pos = Offset(a.x * size.width, a.y * size.height);
      final hop = a.released && !a.hasPicked ? math.sin(a.walkCycle).abs() * 3.5 : 0.0;
      final img = PixelAssetCache.instance.getTactician(a.tacticianId);
      canvas.drawOval(
        Rect.fromCenter(center: pos + Offset(0, tactSz * 0.36), width: tactSz * 0.72, height: tactSz * 0.24),
        Paint()..color = const Color(0x99000000),
      );
      if (a.isHuman) {
        canvas.drawOval(
          Rect.fromCenter(center: pos + Offset(0, tactSz * 0.36), width: tactSz * 0.88, height: tactSz * 0.32),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0
            ..color = const Color(0xFFFACC15),
        );
      }
      if (img != null) {
        final dst = Rect.fromCenter(center: pos + Offset(0, -hop), width: tactSz, height: tactSz);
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

      // Name & HP badge
      final nameTp = TextPainter(
        text: TextSpan(
          text: '${a.isHuman ? '★' : ''}${a.name} (${a.hp})',
          style: TextStyle(
            color: a.isHuman ? const Color(0xFFFACC15) : const Color(0xFFF1F5F9),
            fontSize: 8.5,
            fontWeight: FontWeight.w900,
            shadows: const [Shadow(color: Color(0xFF000000), blurRadius: 3)],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      nameTp.paint(canvas, Offset(pos.dx - nameTp.width / 2, pos.dy - tactSz * 0.62));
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
