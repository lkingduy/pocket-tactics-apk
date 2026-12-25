import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../pixel_widgets.dart';

/// Official TFT Mobile circular bottom-left Buy XP medallion with a live
/// cyan XP progress arc around the antique gold rim and integrated Lv badge.
class TftBuyXpMedallion extends StatefulWidget {
  final int level;
  final int xp;
  final int xpNeeded;
  final bool isMaxLevel;
  final bool enabled;
  final double size;
  final VoidCallback? onTap;

  const TftBuyXpMedallion({
    super.key,
    required this.level,
    required this.xp,
    required this.xpNeeded,
    required this.isMaxLevel,
    required this.enabled,
    this.size = 76,
    this.onTap,
  });

  @override
  State<TftBuyXpMedallion> createState() => _TftBuyXpMedallionState();
}

class _TftBuyXpMedallionState extends State<TftBuyXpMedallion> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null && !widget.isMaxLevel;
    final progress = widget.isMaxLevel
        ? 1.0
        : (widget.xpNeeded > 0 ? (widget.xp / widget.xpNeeded).clamp(0.0, 1.0) : 0.0);
    final sz = widget.size;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: active ? (_) => setState(() => _pressed = true) : null,
      onTapUp: active
          ? (_) {
              setState(() => _pressed = false);
              widget.onTap?.call();
            }
          : null,
      onTapCancel: active ? () => setState(() => _pressed = false) : null,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 70),
        scale: _pressed ? 0.93 : 1.0,
        child: SizedBox(
          width: sz + 8,
          height: sz + 10,
          child: Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              // Circular medallion with XP arc painted around the rim
              Opacity(
                opacity: widget.isMaxLevel || active ? 1.0 : 0.58,
                child: SizedBox(
                  width: sz,
                  height: sz,
                  child: CustomPaint(
                    painter: _XpArcPainter(progress: progress),
                    child: Container(
                      margin: const EdgeInsets.all(3.5),
                      decoration: PixelTheme.tftCircleMedallion(
                        topColor: active
                            ? const Color(0xFF1F3B5C)
                            : const Color(0xFF161D29),
                        bottomColor: const Color(0xFF0B111C),
                        borderColor: PixelTheme.tftGold,
                        borderWidth: 1.5,
                        glowColor: active ? PixelTheme.cyan : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.upgrade_rounded,
                            size: sz * 0.28,
                            color: PixelTheme.tftGoldBright,
                          ),
                          Text(
                            widget.isMaxLevel ? 'MAX LV' : 'Mua KN',
                            maxLines: 1,
                            style: TextStyle(
                              color: PixelTheme.tftGoldBright,
                              fontSize: sz * 0.145,
                              fontWeight: FontWeight.w900,
                              height: 1.05,
                            ),
                          ),
                          if (!widget.isMaxLevel)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.monetization_on,
                                  size: sz * 0.16,
                                  color: const Color(0xFFFACC15),
                                ),
                                const SizedBox(width: 1.5),
                                Text(
                                  '4',
                                  style: TextStyle(
                                    color: PixelTheme.tftGoldBright,
                                    fontSize: sz * 0.16,
                                    fontWeight: FontWeight.w900,
                                    height: 1.05,
                                  ),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // Lv.X pill integrated at top rim
              Positioned(
                top: 0,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(
                    color: const Color(0xF00A1422),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: PixelTheme.cyan,
                      width: 1.0,
                    ),
                  ),
                  child: Text(
                    'Lv.${widget.level}',
                    style: const TextStyle(
                      color: PixelTheme.cyan,
                      fontSize: 9.2,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _XpArcPainter extends CustomPainter {
  final double progress;
  const _XpArcPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 2.0;

    // Dark recessed track ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..color = const Color(0xCC0D131D),
    );
    // Outer antique gold hairline
    canvas.drawCircle(
      center,
      radius + 1.4,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = PixelTheme.tftGoldDeep,
    );
    // Cyan XP progress sweep arc starting from top (-pi/2)
    if (progress > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.0
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF38BDF8),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _XpArcPainter old) => old.progress != progress;
}

/// Iconic circular TFT Mobile bottom-right Reroll ("Đổi lại") gold-bronze medallion.
class TftRerollMedallion extends StatefulWidget {
  final int freeRerolls;
  final bool enabled;
  final double size;
  final VoidCallback? onTap;

  const TftRerollMedallion({
    super.key,
    required this.freeRerolls,
    required this.enabled,
    this.size = 76,
    this.onTap,
  });

  @override
  State<TftRerollMedallion> createState() => _TftRerollMedallionState();
}

class _TftRerollMedallionState extends State<TftRerollMedallion> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = widget.enabled && widget.onTap != null;
    final hasFree = widget.freeRerolls > 0;
    final sz = widget.size;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: active ? (_) => setState(() => _pressed = true) : null,
      onTapUp: active
          ? (_) {
              setState(() => _pressed = false);
              widget.onTap?.call();
            }
          : null,
      onTapCancel: active ? () => setState(() => _pressed = false) : null,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 70),
        scale: _pressed ? 0.93 : 1.0,
        child: Opacity(
          opacity: active ? 1.0 : 0.56,
          child: Container(
            width: sz,
            height: sz,
            padding: const EdgeInsets.all(2.8),
            decoration: PixelTheme.tftCircleMedallion(
              topColor: hasFree
                  ? const Color(0xFF2FA36B)
                  : const Color(0xFF8C7444),
              bottomColor: hasFree
                  ? const Color(0xFF0E3323)
                  : const Color(0xFF231C10),
              borderColor: hasFree
                  ? const Color(0xFF86EFAC)
                  : const Color(0xFFECD59A),
              borderWidth: 2.2,
              glowColor: hasFree ? PixelTheme.green : PixelTheme.tftGold,
            ),
            child: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: hasFree
                      ? const Color(0xAA4ADE80)
                      : PixelTheme.tftGoldDeep,
                  width: 1.1,
                ),
                gradient: RadialGradient(
                  center: const Alignment(0, -0.3),
                  radius: 0.9,
                  colors: hasFree
                      ? const [Color(0xFF236E4B), Color(0xFF123826)]
                      : const [Color(0xFF6B5630), Color(0xFF2A2112)],
                ),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.refresh_rounded,
                    size: sz * 0.24,
                    color: PixelTheme.tftGoldBright.withValues(alpha: 0.85),
                  ),
                  Text(
                    'Đổi lại',
                    maxLines: 1,
                    style: TextStyle(
                      color: PixelTheme.tftGoldBright,
                      fontSize: sz * 0.155,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 2),
                      ],
                    ),
                  ),
                  const SizedBox(height: 1),
                  hasFree
                      ? Text(
                          'FREE (${widget.freeRerolls})',
                          style: TextStyle(
                            color: const Color(0xFF86EFAC),
                            fontSize: sz * 0.135,
                            fontWeight: FontWeight.w900,
                            height: 1.0,
                          ),
                        )
                      : Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.monetization_on,
                              size: sz * 0.16,
                              color: PixelTheme.tftGoldBright,
                            ),
                            const SizedBox(width: 1.5),
                            Text(
                              '2',
                              style: TextStyle(
                                color: PixelTheme.tftGoldBright,
                                fontSize: sz * 0.165,
                                fontWeight: FontWeight.w900,
                                height: 1.0,
                              ),
                            ),
                          ],
                        ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Circular TFT Hextech combat trigger medallion positioned at the bottom-right corner.
class TftCombatActionButton extends StatefulWidget {
  final bool inCombat;
  final double size;
  final VoidCallback? onTap;

  const TftCombatActionButton({
    super.key,
    required this.inCombat,
    this.size = 76,
    this.onTap,
  });

  @override
  State<TftCombatActionButton> createState() => _TftCombatActionButtonState();
}

class _TftCombatActionButtonState extends State<TftCombatActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final active = !widget.inCombat && widget.onTap != null;
    final sz = widget.size;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: active ? (_) => setState(() => _pressed = true) : null,
      onTapUp: active
          ? (_) {
              setState(() => _pressed = false);
              widget.onTap?.call();
            }
          : null,
      onTapCancel: active ? () => setState(() => _pressed = false) : null,
      child: AnimatedScale(
        duration: const Duration(milliseconds: 70),
        scale: _pressed ? 0.93 : 1.0,
        child: Container(
          width: sz,
          height: sz,
          padding: const EdgeInsets.all(2.8),
          decoration: PixelTheme.tftCircleMedallion(
            topColor: widget.inCombat
                ? const Color(0xFF333B48)
                : const Color(0xFF28B579),
            bottomColor: widget.inCombat
                ? const Color(0xFF141820)
                : const Color(0xFF0D4A31),
            borderColor: widget.inCombat
                ? PixelTheme.tftGoldDeep
                : const Color(0xFF86EFAC),
            borderWidth: widget.inCombat ? 1.8 : 2.2,
            glowColor: active ? PixelTheme.green : null,
          ),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: widget.inCombat
                    ? const Color(0x885C4B2C)
                    : const Color(0xAA4ADE80),
                width: 1.1,
              ),
              gradient: RadialGradient(
                center: const Alignment(0, -0.3),
                radius: 0.9,
                colors: widget.inCombat
                    ? const [Color(0xFF252B36), Color(0xFF10141C)]
                    : const [Color(0xFF1F8A5B), Color(0xFF0E3E2A)],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      widget.inCombat
                          ? Icons.hourglass_top_rounded
                          : Icons.sports_mma_rounded,
                      size: sz * 0.30,
                      color: widget.inCombat
                          ? const Color(0xFF94A3B8)
                          : Colors.white,
                    ),
                    const SizedBox(height: 1.5),
                    Text(
                      widget.inCombat ? 'ĐANG ĐÁNH' : 'CHIẾN!',
                      maxLines: 1,
                      style: TextStyle(
                        color: widget.inCombat
                            ? const Color(0xFF94A3B8)
                            : Colors.white,
                        fontSize: widget.inCombat ? sz * 0.13 : sz * 0.175,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.2,
                        height: 1.05,
                        shadows: const [
                          Shadow(color: Colors.black87, blurRadius: 2),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Dual curved semicircular corner Sell Zone displayed while dragging a unit,
/// matching TFT Mobile's "🗑 X vàng" quarter-circle arcs in both bottom corners.
class TftCurvedSellZone extends StatelessWidget {
  final bool isLeft;
  final int sellValue;
  final bool isHovered;
  final double size;
  final void Function(Object data) onAcceptData;

  const TftCurvedSellZone({
    super.key,
    required this.isLeft,
    required this.sellValue,
    required this.isHovered,
    this.size = 112,
    required this.onAcceptData,
  });

  @override
  Widget build(BuildContext context) {
    return DragTarget<Object>(
      onAcceptWithDetails: (details) => onAcceptData(details.data),
      builder: (_, candidates, _) {
        final active = isHovered || candidates.isNotEmpty;
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _CurvedSellArcPainter(isLeft: isLeft, active: active),
            child: Align(
              alignment:
                  isLeft ? const Alignment(-0.36, 0.42) : const Alignment(0.36, 0.42),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.delete_outline_rounded,
                    size: active ? 26 : 22,
                    color: active
                        ? const Color(0xFFFCA5A5)
                        : PixelTheme.tftGoldBright,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '+$sellValue vàng',
                    style: TextStyle(
                      color: active
                          ? const Color(0xFFFECACA)
                          : PixelTheme.tftGoldBright,
                      fontSize: 10.2,
                      fontWeight: FontWeight.w900,
                      shadows: const [
                        Shadow(color: Colors.black, blurRadius: 3),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CurvedSellArcPainter extends CustomPainter {
  final bool isLeft;
  final bool active;

  const _CurvedSellArcPainter({required this.isLeft, required this.active});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(isLeft ? 0 : size.width, size.height);
    final radius = size.width * 0.94;

    final startAngle = isLeft ? -math.pi / 2 : -math.pi;
    const sweepAngle = math.pi / 2;

    final wedge = Path()
      ..moveTo(center.dx, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
      )
      ..close();

    // Dark obsidian / glowing crimson wedge fill
    canvas.drawPath(
      wedge,
      Paint()
        ..color = active
            ? const Color(0xE87F1D1D)
            : const Color(0xD80A0D14),
    );

    // Outer antique gold or crimson glowing arc rim
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = active ? 3.2 : 2.2
        ..color = active ? const Color(0xFFFCA5A5) : PixelTheme.tftGold,
    );

    // Inner subtle hairline arc for Hextech depth
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius - 5.5),
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = (active ? const Color(0xFFEF4444) : PixelTheme.tftGoldDeep)
            .withValues(alpha: 0.75),
    );
  }

  @override
  bool shouldRepaint(covariant _CurvedSellArcPainter old) =>
      old.isLeft != isLeft || old.active != active;
}
