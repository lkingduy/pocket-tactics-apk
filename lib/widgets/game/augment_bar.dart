import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../data/augments_data.dart';
import '../../models/augment.dart';
import '../../models/player_state.dart';
import '../pixel_widgets.dart';

/// Displays up to 3 hexagonal TFT Mobile Augment medallions for a player
/// (Silver, Gold, Prismatic) with distinct effect-type icons and compact label chips.
/// Tapping any slot opens [showAugmentsInspectorDialog].
class TftAugmentBar extends StatelessWidget {
  final PlayerState player;
  final PlayerState? opponent;
  final bool isCombat;
  final bool showEmptySlots;
  final bool compact;
  final bool alignRight;
  final bool embedded;
  final bool miniHeader;
  final bool isScouting;

  const TftAugmentBar({
    super.key,
    required this.player,
    this.opponent,
    this.isCombat = false,
    this.showEmptySlots = true,
    this.compact = false,
    this.alignRight = false,
    this.embedded = false,
    this.miniHeader = false,
    this.isScouting = false,
  });

  static IconData iconForEffect(AugmentEffectType type) => switch (type) {
        AugmentEffectType.goldNow => Icons.monetization_on_rounded,
        AugmentEffectType.bonusInterestCap => Icons.savings_rounded,
        AugmentEffectType.freeRerollsPerRound => Icons.refresh_rounded,
        AugmentEffectType.xpNow => Icons.school_rounded,
        AugmentEffectType.extraMaxUnits => Icons.groups_rounded,
        AugmentEffectType.bonusComponents => Icons.inventory_2_rounded,
        AugmentEffectType.bonusEmblem => Icons.shield_rounded,
        AugmentEffectType.bonusArtifact => Icons.auto_fix_high_rounded,
        AugmentEffectType.bonusRadiant => Icons.wb_sunny_rounded,
        AugmentEffectType.bonusSupport => Icons.volunteer_activism_rounded,
        AugmentEffectType.bonusShadow => Icons.dark_mode_rounded,
        AugmentEffectType.bonusFryingPan => Icons.outdoor_grill_rounded,
        AugmentEffectType.bonusDuplicator => Icons.content_copy_rounded,
        AugmentEffectType.bonusPowerSnax => Icons.local_fire_department_rounded,
        AugmentEffectType.bonusSeasonalItem => Icons.card_giftcard_rounded,
        AugmentEffectType.heroBuff => Icons.star_rounded,
        AugmentEffectType.combatStats => Icons.bolt_rounded,
        AugmentEffectType.hpRegenPlayer => Icons.favorite_rounded,
        AugmentEffectType.prismaticQuest => Icons.diamond_rounded,
        AugmentEffectType.hackedDual => Icons.memory_rounded,
      };

  static Color tierPrimaryColor(AugmentTier tier) => switch (tier) {
        AugmentTier.silver => const Color(0xFFCBD5E1),
        AugmentTier.gold => const Color(0xFFFACC15),
        AugmentTier.prismatic => const Color(0xFFE879F9),
      };

  static Color tierFillColor(AugmentTier tier) => switch (tier) {
        AugmentTier.silver => const Color(0xFF283548),
        AugmentTier.gold => const Color(0xFF4A3408),
        AugmentTier.prismatic => const Color(0xFF3A1652),
      };

  @override
  Widget build(BuildContext context) {
    final chosen = player.augmentIds
        .map(AugmentsData.byId)
        .whereType<AugmentDefinition>()
        .take(3)
        .toList();

    if (chosen.isEmpty && !showEmptySlots) {
      return const SizedBox.shrink();
    }

    final slotCount = showEmptySlots ? 3 : chosen.length;
    final hexSize = miniHeader ? 16.0 : (embedded ? 20.0 : (compact ? 24.0 : 28.0));

    final borderCol = chosen.isNotEmpty
        ? tierPrimaryColor(chosen.last.tier).withValues(alpha: 0.65)
        : PixelTheme.tftGoldDeep.withValues(alpha: 0.55);

    if (miniHeader) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showAugmentsInspectorDialog(
          context,
          player: opponent ?? player,
          opponent: opponent != null ? player : null,
          isCombat: isCombat,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
          decoration: BoxDecoration(
            color: const Color(0xEE1A0E14),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: chosen.isNotEmpty
                  ? tierPrimaryColor(chosen.last.tier).withValues(alpha: 0.72)
                  : const Color(0xFF7F1D1D),
              width: 0.9,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'ĐỊCH ${chosen.length}',
                style: const TextStyle(
                  color: Color(0xFFFCA5A5),
                  fontSize: 6.8,
                  fontWeight: FontWeight.w900,
                  height: 1.0,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < slotCount; i++) ...[
                    _AugmentHexMedallion(augment: chosen[i], size: hexSize),
                    if (i < slotCount - 1) const SizedBox(width: 2),
                  ],
                ],
              ),
            ],
          ),
        ),
      );
    }

    if (embedded) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => showAugmentsInspectorDialog(
          context,
          player: player,
          opponent: opponent,
          isCombat: isCombat,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
          decoration: BoxDecoration(
            color: const Color(0xE00A0F1A),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: borderCol, width: 1.0),
          ),
          child: Row(
            children: [
              for (int i = 0; i < slotCount; i++) ...[
                if (i < chosen.length)
                  _AugmentHexMedallion(augment: chosen[i], size: hexSize)
                else
                  _EmptyAugmentHex(size: hexSize),
                if (i < slotCount - 1) const SizedBox(width: 2.5),
              ],
              const Spacer(),
              Text(
                isScouting ? 'Soi ${chosen.length}' : '${chosen.length}/3',
                style: TextStyle(
                  color: isScouting
                      ? PixelTheme.cyan
                      : (chosen.isNotEmpty
                          ? tierPrimaryColor(chosen.last.tier)
                          : PixelTheme.textMuted),
                  fontSize: 8.2,
                  fontWeight: FontWeight.w900,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => showAugmentsInspectorDialog(
        context,
        player: player,
        opponent: opponent,
        isCombat: isCombat,
      ),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xCC0A0F1A),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: borderCol, width: 1.0),
          boxShadow: const [
            BoxShadow(
              color: Color(0x88000000),
              offset: Offset(0, 2),
              blurRadius: 5,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (alignRight && chosen.isNotEmpty) ...[
              _buildCountLabel(chosen.length, isEnemy: true),
              const SizedBox(width: 4),
            ],
            for (int i = 0; i < slotCount; i++) ...[
              if (i < chosen.length)
                _AugmentHexMedallion(
                  augment: chosen[i],
                  size: hexSize,
                  showNameChip: !compact && chosen.length <= 2 && i == chosen.length - 1,
                )
              else
                _EmptyAugmentHex(size: hexSize),
              if (i < slotCount - 1) const SizedBox(width: 3),
            ],
            if (!alignRight && chosen.isNotEmpty) ...[
              const SizedBox(width: 4),
              _buildCountLabel(chosen.length, isEnemy: false),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildCountLabel(int count, {required bool isEnemy}) {
    return Text(
      isEnemy ? 'Địch $count' : 'Lõi $count/3',
      style: TextStyle(
        color: isEnemy ? const Color(0xFFFCA5A5) : PixelTheme.tftGoldBright,
        fontSize: 8.0,
        fontWeight: FontWeight.w900,
        height: 1.0,
      ),
    );
  }
}

class _AugmentHexMedallion extends StatelessWidget {
  final AugmentDefinition augment;
  final double size;
  final bool showNameChip;

  const _AugmentHexMedallion({
    required this.augment,
    required this.size,
    this.showNameChip = false,
  });

  @override
  Widget build(BuildContext context) {
    final isPrismatic = augment.tier == AugmentTier.prismatic;
    final col = TftAugmentBar.tierPrimaryColor(augment.tier);
    final fill = TftAugmentBar.tierFillColor(augment.tier);
    final hex = Tooltip(
      message: '${augment.name} (${augment.tier.displayName}): ${augment.description}',
      child: SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _HexBorderPainter(
            fillColor: fill,
            borderColor: col,
            isPrismatic: isPrismatic,
          ),
          child: Center(
            child: Icon(
              TftAugmentBar.iconForEffect(augment.effectType),
              size: size * 0.50,
              color: isPrismatic ? const Color(0xFFFDF4FF) : col,
            ),
          ),
        ),
      ),
    );

    if (!showNameChip) return hex;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        hex,
        const SizedBox(width: 4),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 82),
          child: Text(
            augment.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: col,
              fontSize: 8.2,
              fontWeight: FontWeight.w800,
              height: 1.05,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyAugmentHex extends StatelessWidget {
  final double size;

  const _EmptyAugmentHex({required this.size});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HexBorderPainter(
          fillColor: const Color(0x99111827),
          borderColor: const Color(0xFF475569),
          isPrismatic: false,
        ),
        child: Center(
          child: Icon(
            Icons.hexagon_outlined,
            size: size * 0.40,
            color: const Color(0xFF475569),
          ),
        ),
      ),
    );
  }
}

class _HexBorderPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;
  final bool isPrismatic;

  _HexBorderPainter({
    required this.fillColor,
    required this.borderColor,
    required this.isPrismatic,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = math.min(cx, cy) - 1.2;
    final path = Path();
    for (int i = 0; i < 6; i++) {
      final a = (60 * i - 30) * math.pi / 180.0;
      final px = cx + r * math.cos(a);
      final py = cy + r * math.sin(a);
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();

    canvas.drawPath(path, Paint()..color = fillColor);
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    if (isPrismatic) {
      strokePaint.shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFE879F9),
          Color(0xFF38BDF8),
          Color(0xFFFDE047),
        ],
      ).createShader(Offset.zero & size);
    } else {
      strokePaint.color = borderColor;
    }
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _HexBorderPainter old) =>
      old.fillColor != fillColor ||
      old.borderColor != borderColor ||
      old.isPrismatic != isPrismatic;
}

/// Opens a polished TFT Mobile Augment Inspector dialog showing all chosen
/// augments of [player] (and [opponent] during combat) with tier badges & full descriptions.
void showAugmentsInspectorDialog(
  BuildContext context, {
  required PlayerState player,
  PlayerState? opponent,
  bool isCombat = false,
}) {
  final playerAugs = player.augmentIds
      .map(AugmentsData.byId)
      .whereType<AugmentDefinition>()
      .toList();
  final oppAugs = (opponent != null && opponent.id != player.id)
      ? opponent.augmentIds
          .map(AugmentsData.byId)
          .whereType<AugmentDefinition>()
          .toList()
      : <AugmentDefinition>[];

  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 380),
        child: Container(
          decoration: PixelTheme.raised25D(
            base: PixelTheme.panel,
            borderColor: PixelTheme.tftGold,
            borderWidth: 2.0,
            radius: 12,
            depth: 5.0,
            glowColor: const Color(0xFF38BDF8),
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.auto_awesome, color: PixelTheme.tftGoldBright, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'LÕI CÔNG NGHỆ • ${player.name}',
                      style: const TextStyle(
                        color: PixelTheme.tftGoldBright,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (playerAugs.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            'Chưa chọn Lõi Công Nghệ nào. Lõi xuất hiện tại vòng 2-1, 3-2 và 4-2.',
                            style: TextStyle(color: PixelTheme.textMuted, fontSize: 12),
                          ),
                        )
                      else
                        for (final aug in playerAugs) _AugmentDetailTile(augment: aug),
                      if (isCombat && oppAugs.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Divider(color: PixelTheme.border.withValues(alpha: 0.7), height: 1),
                        const SizedBox(height: 8),
                        Text(
                          'LÕI ĐỐI THỦ • ${opponent!.name}',
                          style: const TextStyle(
                            color: Color(0xFFFCA5A5),
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 6),
                        for (final aug in oppAugs) _AugmentDetailTile(augment: aug),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: PixelButton(
                  label: 'Đóng',
                  fontSize: 11.5,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _AugmentDetailTile extends StatelessWidget {
  final AugmentDefinition augment;

  const _AugmentDetailTile({required this.augment});

  @override
  Widget build(BuildContext context) {
    final col = TftAugmentBar.tierPrimaryColor(augment.tier);
    final fill = TftAugmentBar.tierFillColor(augment.tier);
    return Container(
      margin: const EdgeInsets.only(bottom: 7),
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: Color.lerp(fill, const Color(0xFF0A0E17), 0.50),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: col.withValues(alpha: 0.75), width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _AugmentHexMedallion(augment: augment, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        augment.name,
                        style: TextStyle(
                          color: col,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: col.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: col, width: 0.7),
                      ),
                      child: Text(
                        augment.tier.displayName.toUpperCase(),
                        style: TextStyle(
                          color: col,
                          fontSize: 8.0,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  augment.description,
                  style: const TextStyle(
                    color: PixelTheme.textPrimary,
                    fontSize: 11,
                    height: 1.28,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
