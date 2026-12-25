import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../engine/shop_manager.dart';
import '../../models/player_state.dart';
import '../../models/set_definition.dart';
import '../pixel_widgets.dart';
import 'champion_card.dart';

/// Official TFT Mobile floating top shop overlay with 5 champion cards,
/// integrated shop lock toggle, and translucent tier odds pill directly below.
class TftShopOverlay extends StatelessWidget {
  final bool expanded;
  final double screenWidth;
  final double screenHeight;
  final SetDefinition set;
  final PlayerState human;
  final List<int> odds;
  final bool gamepadShopActive;
  final int shopCursor;
  final void Function(int index) onBuySlot;
  final void Function(ChampionDefinition champ) onInspectChampion;
  final VoidCallback onToggleLock;

  const TftShopOverlay({
    super.key,
    required this.expanded,
    required this.screenWidth,
    required this.screenHeight,
    required this.set,
    required this.human,
    required this.odds,
    required this.gamepadShopActive,
    required this.shopCursor,
    required this.onBuySlot,
    required this.onInspectChampion,
    required this.onToggleLock,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = screenHeight < 430;
    final cardRowHeight = isCompact ? 82.0 : 106.0;
    // Leave safe horizontal space for LeftTftRail on left & RightPlayerRail (64dp HP + 58dp DMG btn) on right.
    final overlayWidth = math.max(260.0, math.min(620.0, screenWidth - 260.0));

    return Center(
      child: AnimatedSize(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: expanded
            ? SizedBox(
                key: const Key('tft_shop_overlay'),
                width: overlayWidth,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 5 Champion Cards row
                    Container(
                      height: cardRowHeight,
                      padding: const EdgeInsets.all(2.5),
                      decoration: BoxDecoration(
                        color: const Color(0xD9070A10),
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: human.shopLocked
                              ? PixelTheme.cyan
                              : PixelTheme.tftGoldDeep.withValues(alpha: 0.85),
                          width: human.shopLocked ? 1.5 : 1.1,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0xB3000000),
                            offset: Offset(0, 4),
                            blurRadius: 10,
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < 5; i++)
                            Expanded(
                              child: _buildSlot(i, human.shop[i]),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 3),
                    // Below-shop strip: Lock toggle + Floating translucent Tier Odds Pill (right-aligned)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // Tier Odds Pill (IgnorePointer so taps pass cleanly to board hexes underneath)
                        IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xC0090D16),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color:
                                    PixelTheme.tftGold.withValues(alpha: 0.42),
                                width: 0.9,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (int i = 0; i < 5; i++) ...[
                                  if (i > 0) const SizedBox(width: 8),
                                  _TierOddChip(
                                    tier: i + 1,
                                    percent: odds[i],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        // Compact Shop Lock button
                        GestureDetector(
                          key: const Key('btn_shop_lock'),
                          onTap: onToggleLock,
                          child: Container(
                            width: 26,
                            height: 21,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: human.shopLocked
                                  ? const Color(0xE0113B52)
                                  : const Color(0xC80B0F17),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: human.shopLocked
                                    ? PixelTheme.cyan
                                    : PixelTheme.tftGold.withValues(alpha: 0.65),
                                width: 1.0,
                              ),
                            ),
                            child: Icon(
                              human.shopLocked
                                  ? Icons.lock_rounded
                                  : Icons.lock_open_rounded,
                              size: 12.5,
                              color: human.shopLocked
                                  ? PixelTheme.cyan
                                  : PixelTheme.tftGoldBright,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildSlot(int index, ShopSlot slot) {
    final isCursor = gamepadShopActive && shopCursor == index;
    if (slot.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 1.5),
        decoration: BoxDecoration(
          color: const Color(0x9906090F),
          borderRadius: BorderRadius.circular(3.5),
          border: Border.all(
            color: isCursor
                ? PixelTheme.gold
                : PixelTheme.tftGoldDeep.withValues(alpha: 0.35),
            width: isCursor ? 2.0 : 1.0,
          ),
        ),
        child: const Center(
          child: Text(
            'ĐÃ MUA',
            style: TextStyle(
              color: Color(0x40F0E6D2),
              fontSize: 9.0,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ),
      );
    }

    final champ = set.getChampion(slot.championId!);
    if (champ == null) return const SizedBox.shrink();
    final canAfford = human.gold >= slot.cost;
    final mergeStar = ShopManager.predictedMergeStar(human, slot);

    return ChampionShopCard(
      champion: champ,
      set: set,
      cost: slot.cost,
      canAfford: canAfford,
      isFocused: isCursor,
      isChosen: slot.isChosen,
      bonusTraitId: slot.bonusTraitId,
      mergeStar: mergeStar,
      onTap: () => onBuySlot(index),
      onLongPress: () => onInspectChampion(champ),
    );
  }
}

class _TierOddChip extends StatelessWidget {
  final int tier;
  final int percent;

  const _TierOddChip({required this.tier, required this.percent});

  @override
  Widget build(BuildContext context) {
    final color = PixelTheme.tftCostColor(tier);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: const Size.square(8.5),
          painter: _TierShapePainter(tier: tier, color: color),
        ),
        const SizedBox(width: 3),
        Text(
          '$percent%',
          style: TextStyle(
            color: percent > 0 ? color : const Color(0x6694A3B8),
            fontSize: 9.2,
            fontWeight: FontWeight.w900,
            height: 1.0,
          ),
        ),
      ],
    );
  }
}

/// Draws TFT's 5 geometric tier icons:
/// 1: circle, 2: diamond, 3: triangle, 4: pentagon, 5: hexagon.
class _TierShapePainter extends CustomPainter {
  final int tier;
  final Color color;

  const _TierShapePainter({required this.tier, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width * 0.46;
    final paint = Paint()..color = color;

    if (tier <= 1) {
      canvas.drawCircle(Offset(cx, cy), r, paint);
      return;
    }

    final sides = switch (tier) {
      2 => 4,
      3 => 3,
      4 => 5,
      _ => 6,
    };
    final path = Path();
    for (int i = 0; i < sides; i++) {
      final angle = -math.pi / 2 + (2 * math.pi * i) / sides;
      final px = cx + r * math.cos(angle);
      final py = cy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TierShapePainter old) =>
      old.tier != tier || old.color != color;
}
