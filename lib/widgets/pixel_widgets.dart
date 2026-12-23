import 'package:material_ui/material_ui.dart';
import '../data/items_data.dart';
import '../models/item.dart';
import '../models/set_definition.dart';
import '../services/pixel_asset_cache.dart';
import 'game/trait_icon.dart';

/// Shared color palette for the retro pixel handheld theme.
class PixelTheme {
  static const Color bg = Color(0xFF0A0E17);
  static const Color panel = Color(0xFF131B2A);
  static const Color panelLight = Color(0xFF1D283D);
  static const Color border = Color(0xFF364866);
  static const Color gold = Color(0xFFFACC15);
  static const Color cyan = Color(0xFF38BDF8);
  static const Color green = Color(0xFF22C55E);
  static const Color red = Color(0xFFEF4444);
  static const Color purple = Color(0xFFC084FC);
  static const Color textPrimary = Color(0xFFF1F5F9);
  static const Color textMuted = Color(0xFF94A3B8);

  static Color costColor(int cost) => switch (cost) {
        1 => const Color(0xFF94A3B8),
        2 => const Color(0xFF22C55E),
        3 => const Color(0xFF38BDF8),
        4 => const Color(0xFFC084FC),
        5 => const Color(0xFFF59E0B),
        _ => const Color(0xFF94A3B8),
      };

  static LinearGradient costGradient(int cost) {
    final c = costColor(cost);
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        Color.lerp(c, Colors.white, 0.25)!,
        c,
        Color.lerp(c, Colors.black, 0.35)!,
      ],
    );
  }
}

/// Commercial 16-bit Pixel Portrait Widget (sharp nearest-neighbor rendering).
class PixelUnitIcon extends StatelessWidget {
  final ChampionDefinition champion;
  final double size;
  final bool flipX;

  const PixelUnitIcon({
    super.key,
    required this.champion,
    this.size = 36,
    this.flipX = false,
  });

  @override
  Widget build(BuildContext context) {
    final path = PixelAssetCache.instance.portraitPathFor(
      champion.id,
      fallbackArchetype: champion.spriteArchetype,
    );
    Widget img = Image.asset(
      path,
      width: size,
      height: size,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.none,
      errorBuilder: (_, _, _) => Container(
        width: size,
        height: size,
        color: champion.primary,
      ),
    );
    if (flipX) {
      img = Transform.scale(scaleX: -1, child: img);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: img,
    );
  }
}

/// Crisp 16x16 Pixel Item Icon Widget.
class PixelItemIcon extends StatelessWidget {
  final ItemDefinition item;
  final double size;

  const PixelItemIcon({
    super.key,
    required this.item,
    this.size = 22,
  });

  @override
  Widget build(BuildContext context) {
    final assetName = item.isEmblem ? 'emblem_gold' : item.id;
    return Image.asset(
      'assets/items/$assetName.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.none,
      errorBuilder: (_, _, _) => Container(
        width: size,
        height: size,
        color: item.color,
      ),
    );
  }
}

/// Crisp pixel Tactician avatar widget.
class PixelTacticianIcon extends StatelessWidget {
  final String tacticianId;
  final double size;

  const PixelTacticianIcon({
    super.key,
    required this.tacticianId,
    this.size = 28,
  });

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/tacticians/$tacticianId.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.none,
      errorBuilder: (_, _, _) => Icon(Icons.pets, size: size * 0.7, color: PixelTheme.gold),
    );
  }
}

class PixelButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final Color color;
  final Color textColor;
  final IconData? icon;
  final double fontSize;
  final EdgeInsets padding;

  const PixelButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = PixelTheme.panelLight,
    this.textColor = PixelTheme.textPrimary,
    this.icon,
    this.fontSize = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Material(
      color: enabled ? color : color.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: enabled
                  ? Color.lerp(color, Colors.white, 0.34)!
                  : PixelTheme.border,
              width: 1.5,
            ),
            boxShadow: enabled
                ? [
                    BoxShadow(
                      color: const Color(0x66000000),
                      offset: const Offset(0, 2),
                      blurRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: fontSize + 2, color: textColor),
                const SizedBox(width: 4),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: enabled ? textColor : PixelTheme.textMuted,
                    fontSize: fontSize,
                    fontWeight: FontWeight.w800,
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

/// Interactive 9x9 Item Recipe Reference Modal with exact per-season Spatula emblems.
void showItemRecipesDialog(
  BuildContext context, {
  SetDefinition? set,
  List<SetDefinition>? sets,
}) {
  final comps = ItemsData.components;
  final seasonOptions = set == null && sets != null && sets.length > 1
      ? sets
      : const <SetDefinition>[];
  showDialog<void>(
    context: context,
    builder: (ctx) {
      String selectedId = comps.first.id;
      SetDefinition? activeSet =
          set ?? (sets != null && sets.isNotEmpty ? sets.first : null);
      return StatefulBuilder(
        builder: (ctx, setState) {
          final sel = ItemsData.byId(selectedId)!;
          return Dialog(
            backgroundColor: PixelTheme.panel,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: const BorderSide(color: PixelTheme.gold, width: 1.8),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700, maxHeight: 400),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_fix_high,
                            color: PixelTheme.gold, size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            activeSet != null
                                ? 'BẢNG GHÉP TRANG BỊ • ${activeSet!.name.toUpperCase()}'
                                : 'BẢNG GHÉP TRANG BỊ (36 + XẺNG VÀNG)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: PixelTheme.gold,
                              fontWeight: FontWeight.w900,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close,
                              color: Colors.white70, size: 18),
                        ),
                      ],
                    ),
                    if (seasonOptions.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final s in seasonOptions)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: InkWell(
                                  onTap: () => setState(() => activeSet = s),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: activeSet?.id == s.id
                                          ? PixelTheme.cyan
                                              .withValues(alpha: 0.25)
                                          : PixelTheme.bg,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: activeSet?.id == s.id
                                            ? PixelTheme.cyan
                                            : PixelTheme.border,
                                      ),
                                    ),
                                    child: Text(
                                      'Mùa ${s.seasonNumber}',
                                      style: TextStyle(
                                        color: activeSet?.id == s.id
                                            ? PixelTheme.cyan
                                            : PixelTheme.textMuted,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final c in comps)
                          InkWell(
                            onTap: () => setState(() => selectedId = c.id),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: c.id == selectedId
                                    ? PixelTheme.gold.withValues(alpha: 0.22)
                                    : PixelTheme.panelLight,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: c.id == selectedId
                                      ? PixelTheme.gold
                                      : PixelTheme.border,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  PixelItemIcon(item: c, size: 18),
                                  const SizedBox(width: 4),
                                  Text(
                                    c.shortName,
                                    style: const TextStyle(
                                      color: PixelTheme.textPrimary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Expanded(
                      child: GridView.builder(
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          mainAxisExtent: 48,
                          crossAxisSpacing: 8,
                          mainAxisSpacing: 6,
                        ),
                        itemCount: comps.length,
                        itemBuilder: (_, idx) {
                          final other = comps[idx];
                          final result =
                              ItemsData.combineItems(sel.id, other.id);
                          if (result == null) return const SizedBox.shrink();
                          final emblemTrait =
                              result.isEmblem && activeSet != null
                                  ? activeSet!.emblemTraitFor(result.id)
                                  : null;
                          final resultName = activeSet != null
                              ? ItemsData.displayNameFor(result.id, activeSet!)
                              : result.name;
                          final resultDesc = activeSet != null
                              ? ItemsData.displayDescriptionFor(
                                  result.id, activeSet!)
                              : result.description;

                          return Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: PixelTheme.panelLight,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: emblemTrait != null
                                    ? emblemTrait.color.withValues(alpha: 0.7)
                                    : PixelTheme.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                PixelItemIcon(item: sel, size: 18),
                                const Text('+',
                                    style: TextStyle(
                                        color: Colors.white54, fontSize: 11)),
                                PixelItemIcon(item: other, size: 18),
                                const Text(' → ',
                                    style: TextStyle(
                                        color: PixelTheme.gold, fontSize: 11)),
                                PixelItemIcon(item: result, size: 22),
                                if (emblemTrait != null) ...[
                                  const SizedBox(width: 3),
                                  TraitIcon(
                                    trait: emblemTrait,
                                    size: 16,
                                    showHexFrame: true,
                                    frameFill: const Color(0xCC0A0E17),
                                    frameColor: emblemTrait.color,
                                  ),
                                ],
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        resultName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          color: emblemTrait?.color ??
                                              PixelTheme.textPrimary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        resultDesc,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: PixelTheme.textMuted,
                                          fontSize: 9.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

void showControlsDialog(BuildContext context) {
  const rows = [
    ('D-Pad / WASD / Mũi tên', 'Di chuyển con trỏ trên Bàn cờ / Hàng chờ / Shop'),
    ('A / Enter / Space', 'Chọn tướng, đặt tướng, mua shop, gắn trang bị'),
    ('B / Esc / Backspace', 'Hủy chọn / Quay lại'),
    ('X / R', 'Đổi cửa hàng (Reroll 2g)'),
    ('Y / S', 'Xem chi tiết / Bán tướng / Dùng Máy Nhân Bản'),
    ('L1 / Q', 'Mua Kinh nghiệm (XP 4g)'),
    ('R1 / E', 'Chuyển khu vực điều khiển (hoặc tăng tốc 1x/2x khi đánh)'),
    ('Select / F', 'Bắt đầu giao tranh ngay (CHIẾN!)'),
    ('L2 / R2 / - / +', 'Thu nhỏ / Phóng to bàn cờ (0 hoặc nhấn đúp để reset)'),
    ('Start / P', 'Mở menu Tạm dừng / Lưu trận / Bảng ghép đồ'),
    ('Cảm ứng', 'Kéo-thả tướng/đồ, 2 ngón pinch-zoom & pan, chạm đúp reset zoom'),
  ];

  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: PixelTheme.panel,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: PixelTheme.cyan, width: 1.8),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 340),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.gamepad, color: PixelTheme.cyan, size: 18),
                  const SizedBox(width: 6),
                  const Text(
                    'ĐIỀU KHIỂN RETROID POCKET 4 PRO',
                    style: TextStyle(
                      color: PixelTheme.cyan,
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70, size: 18),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Expanded(
                child: ListView.separated(
                  itemCount: rows.length,
                  separatorBuilder: (_, _) =>
                      const Divider(color: PixelTheme.border, height: 8),
                  itemBuilder: (_, i) => Row(
                    children: [
                      Container(
                        width: 170,
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: PixelTheme.panelLight,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: PixelTheme.border),
                        ),
                        child: Text(
                          rows[i].$1,
                          style: const TextStyle(
                            color: PixelTheme.gold,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          rows[i].$2,
                          style: const TextStyle(
                            color: PixelTheme.textPrimary,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
