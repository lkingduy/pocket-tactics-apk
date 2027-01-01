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

  // Authentic TFT Mobile Hextech obsidian + antique gold palette
  static const Color tftObsidian = Color(0xE60B0F17);
  static const Color tftObsidianSolid = Color(0xFF0E131D);
  static const Color tftGold = Color(0xFFC8AA6E);
  static const Color tftGoldBright = Color(0xFFF0E6D2);
  static const Color tftGoldDeep = Color(0xFF785A28);
  static const Color tftBronze = Color(0xFF4A3820);
  static const Color tftTeal = Color(0xFF1A4B56);

  /// Official TFT Mobile shop card border & metallic footer colors by tier.
  static Color tftCostColor(int cost) => switch (cost) {
        1 => const Color(0xFF7B8591),
        2 => const Color(0xFF1B8A5A),
        3 => const Color(0xFF1E6FB8),
        4 => const Color(0xFFA8209C),
        5 => const Color(0xFFD6941E),
        _ => const Color(0xFF7B8591),
      };

  static Color costColor(int cost) => switch (cost) {
        1 => const Color(0xFF94A3B8),
        2 => const Color(0xFF22C55E),
        3 => const Color(0xFF38BDF8),
        4 => const Color(0xFFC084FC),
        5 => const Color(0xFFF59E0B),
        _ => const Color(0xFF94A3B8),
      };

  /// Lightweight GPU-friendly TFT Hextech dark obsidian panel with antique gold trim.
  static BoxDecoration tftPanel({
    Color base = tftObsidian,
    Color borderColor = tftGold,
    double radius = 6,
    double borderWidth = 1.2,
    Color? glowColor,
  }) {
    return BoxDecoration(
      color: base,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor, width: borderWidth),
      boxShadow: [
        const BoxShadow(
          color: Color(0x99000000),
          offset: Offset(0, 2.5),
          blurRadius: 6,
        ),
        if (glowColor != null)
          BoxShadow(
            color: glowColor.withValues(alpha: 0.42),
            blurRadius: 8,
          ),
      ],
    );
  }

  /// Lightweight GPU-friendly circular TFT Hextech medallion decoration.
  static BoxDecoration tftCircleMedallion({
    required Color topColor,
    required Color bottomColor,
    Color borderColor = tftGold,
    double borderWidth = 2.0,
    Color? glowColor,
  }) {
    return BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        center: const Alignment(0, -0.35),
        radius: 0.95,
        colors: [topColor, bottomColor],
      ),
      border: Border.all(color: borderColor, width: borderWidth),
      boxShadow: [
        const BoxShadow(
          color: Color(0xB3000000),
          offset: Offset(0, 3),
          blurRadius: 7,
        ),
        if (glowColor != null)
          BoxShadow(
            color: glowColor.withValues(alpha: 0.45),
            blurRadius: 10,
          ),
      ],
    );
  }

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

  /// Pseudo-2.5D raised beveled surface with top highlight, extruded bottom lip, and soft drop shadow.
  static BoxDecoration raised25D({
    required Color base,
    Color? topColor,
    Color? bottomColor,
    Color? borderColor,
    Color? lipColor,
    double radius = 8,
    double borderWidth = 1.5,
    double depth = 3.5,
    Color? glowColor,
  }) {
    final top = topColor ?? Color.lerp(base, Colors.white, 0.14)!;
    final bottom = bottomColor ?? Color.lerp(base, Colors.black, 0.20)!;
    final border = borderColor ?? Color.lerp(base, Colors.white, 0.28)!;
    final lip = lipColor ?? Color.lerp(base, Colors.black, 0.56)!;
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [top, base, bottom],
        stops: const [0.0, 0.48, 1.0],
      ),
      border: Border.all(color: border, width: borderWidth),
      boxShadow: [
        if (depth > 0)
          BoxShadow(
            color: lip,
            offset: Offset(0, depth),
            blurRadius: 0,
          ),
        BoxShadow(
          color: const Color(0x88000000),
          offset: Offset(0, depth + 3.0),
          blurRadius: 7,
        ),
        if (glowColor != null)
          BoxShadow(
            color: glowColor.withValues(alpha: 0.38),
            blurRadius: 9,
          ),
      ],
    );
  }

  /// Pseudo-2.5D recessed slot/cavity carved into a panel console.
  static BoxDecoration recessed25D({
    Color base = const Color(0xFF090E18),
    Color borderColor = PixelTheme.border,
    double radius = 6,
    double borderWidth = 1.1,
  }) {
    return BoxDecoration(
      borderRadius: BorderRadius.circular(radius),
      gradient: LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(base, Colors.black, 0.35)!,
          base,
          Color.lerp(base, Colors.white, 0.05)!,
        ],
      ),
      border: Border.all(color: borderColor, width: borderWidth),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33FFFFFF),
          offset: Offset(0, 0.8),
          blurRadius: 0,
        ),
      ],
    );
  }
}

/// Optional thin specular top highlight overlay for crisp 2.5D beveled cards/dialogs.
class Bevel25DSurface extends StatelessWidget {
  final Widget child;
  final double radius;
  final Color highlightColor;

  const Bevel25DSurface({
    super.key,
    required this.child,
    this.radius = 8,
    this.highlightColor = const Color(0x40FFFFFF),
  });

  @override
  Widget build(BuildContext context) {
    return child;
  }
}

/// Smooth 192px HD Champion Portrait Widget.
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
      filterQuality: FilterQuality.medium,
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

/// Item Icon Widget rendering unique 64x64 artwork for every item (including all emblems & seasonal items).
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
    return Image.asset(
      'assets/items/${item.id}.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      errorBuilder: (_, _, _) => Image.asset(
        'assets/items/${item.iconKey}.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, _, _) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: item.color,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: item.accent, width: 0.8),
          ),
        ),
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

class PixelButton extends StatefulWidget {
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
  State<PixelButton> createState() => _PixelButtonState();
}

class _PixelButtonState extends State<PixelButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final baseColor = enabled ? widget.color : widget.color.withValues(alpha: 0.45);
    final lipDepth = enabled ? (_pressed ? 1.2 : 3.5) : 1.5;
    final pressOffset = enabled && _pressed ? 2.0 : 0.0;
    final lipColor = enabled
        ? Color.lerp(widget.color, Colors.black, 0.50)!
        : const Color(0x88000000);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled
          ? (_) {
              setState(() => _pressed = false);
              widget.onPressed?.call();
            }
          : null,
      onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 60),
        curve: Curves.easeOut,
        margin: const EdgeInsets.only(bottom: 3.5),
        transform: Matrix4.translationValues(0, pressOffset, 0),
        padding: widget.padding,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: enabled
                ? [
                    Color.lerp(baseColor, Colors.white, 0.18)!,
                    baseColor,
                    Color.lerp(baseColor, Colors.black, 0.22)!,
                  ]
                : [baseColor, baseColor],
          ),
          border: Border.all(
            color: enabled
                ? Color.lerp(widget.color, Colors.white, 0.36)!
                : PixelTheme.border,
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: lipColor,
              offset: Offset(0, lipDepth),
              blurRadius: 0,
            ),
            if (enabled)
              BoxShadow(
                color: const Color(0x66000000),
                offset: Offset(0, lipDepth + 2.5),
                blurRadius: 5,
              ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (widget.icon != null) ...[
              Icon(
                widget.icon,
                size: widget.fontSize + 2,
                color: enabled ? widget.textColor : PixelTheme.textMuted,
              ),
              const SizedBox(width: 4),
            ],
            Flexible(
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: enabled ? widget.textColor : PixelTheme.textMuted,
                  fontSize: widget.fontSize,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Displays a complete, untruncated 2.5D detail dialog for any item (component,
/// completed, emblem, crown, radiant, shadow, artifact, support, or seasonal).
void showItemDetailDialog(
  BuildContext context,
  ItemDefinition item, {
  SetDefinition? set,
  String? liveStackLabel,
}) {
  final name = set != null ? ItemsData.displayNameFor(item.id, set) : item.name;
  final desc = ItemsData.fullEffectSummaryFor(item.id, set);
  final statPills = ItemsData.statPillsFor(item.id);
  final emblemTrait =
      item.isEmblem && set != null ? set.emblemTraitFor(item.id) : null;
  final accent = emblemTrait?.color ?? item.category.color;
  final r = item.recipe;

  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 420,
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
        ),
        child: Container(
          decoration: PixelTheme.raised25D(
            base: PixelTheme.panel,
            borderColor: accent,
            borderWidth: 1.8,
            radius: 11,
            depth: 5,
            glowColor: item.isSpecialTier ? accent : null,
          ),
          padding: const EdgeInsets.all(13),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(5),
                      decoration: PixelTheme.raised25D(
                        base: const Color(0xFF131D30),
                        borderColor: accent,
                        radius: 8,
                        borderWidth: 1.4,
                        depth: 2.2,
                      ),
                      child: PixelItemIcon(item: item, size: 32),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: TextStyle(
                              color: accent,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Wrap(
                            spacing: 6,
                            runSpacing: 3,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 5, vertical: 1),
                                decoration: BoxDecoration(
                                  color: accent.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                      color: accent.withValues(alpha: 0.6)),
                                ),
                                child: Text(
                                  item.category.badge,
                                  style: TextStyle(
                                    color: accent,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              if (liveStackLabel != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: PixelTheme.gold
                                        .withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: PixelTheme.gold),
                                  ),
                                  child: Text(
                                    'Stack: $liveStackLabel',
                                    style: const TextStyle(
                                      color: PixelTheme.gold,
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              if (emblemTrait != null)
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    TraitIcon(trait: emblemTrait, size: 14),
                                    const SizedBox(width: 3),
                                    Text(
                                      emblemTrait.name,
                                      style: TextStyle(
                                        color: emblemTrait.color,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ],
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
                if (r.length == 2 &&
                    ItemsData.byId(r[0]) != null &&
                    ItemsData.byId(r[1]) != null) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: PixelTheme.recessed25D(radius: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Công thức: ',
                          style: TextStyle(
                            color: PixelTheme.textMuted,
                            fontSize: 9.8,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        PixelItemIcon(item: ItemsData.byId(r[0])!, size: 16),
                        const SizedBox(width: 3),
                        Text(
                          ItemsData.byId(r[0])!.shortName,
                          style: const TextStyle(
                              color: PixelTheme.textPrimary, fontSize: 9.8),
                        ),
                        const Text(' + ',
                            style:
                                TextStyle(color: Colors.white54, fontSize: 10)),
                        PixelItemIcon(item: ItemsData.byId(r[1])!, size: 16),
                        const SizedBox(width: 3),
                        Text(
                          ItemsData.byId(r[1])!.shortName,
                          style: const TextStyle(
                              color: PixelTheme.textPrimary, fontSize: 9.8),
                        ),
                      ],
                    ),
                  ),
                ],
                if (statPills.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      for (final pill in statPills)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1A2538),
                            borderRadius: BorderRadius.circular(5),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Text(
                            pill,
                            style: const TextStyle(
                              color: PixelTheme.textPrimary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 9),
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: PixelTheme.recessed25D(radius: 7),
                  child: Text(
                    desc,
                    softWrap: true,
                    style: const TextStyle(
                      color: PixelTheme.textPrimary,
                      fontSize: 11.2,
                      height: 1.38,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

String _shortSeasonLabel(SetDefinition s) {
  final m = RegExp(r'Mùa\s+[\d.]+').firstMatch(s.name);
  return m?.group(0) ?? 'Mùa ${s.seasonNumber}';
}

/// Interactive 10x10 Item Recipe, Season Emblems & Special Items Reference Modal.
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
      int activeTab = 0; // 0 = Ghép 10x10, 1 = Ấn Mùa Này, 2 = Đồ Đặc Biệt
      int specialFilter = 0; // 0 = Ánh Sáng, 1 = Tạo Tác, 2 = Hỗ Trợ, 3 = Theo Mùa, 4 = Tiêu Thụ
      SetDefinition? activeSet =
          set ?? (sets != null && sets.isNotEmpty ? sets.first : null);
      final screenH = MediaQuery.sizeOf(ctx).height;
      return StatefulBuilder(
        builder: (ctx, setState) {
          final sel = ItemsData.byId(selectedId)!;
          return Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 780,
                maxHeight: screenH * 0.90 < 540 ? screenH * 0.90 : 540,
              ),
              child: Container(
                decoration: PixelTheme.raised25D(
                  base: PixelTheme.panel,
                  borderColor: PixelTheme.gold,
                  borderWidth: 1.8,
                  radius: 11,
                  depth: 5,
                ),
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
                                : 'BẢNG GHÉP TRANG BỊ (185 ĐỒ • XẺNG & CHẢO)',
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
                                padding: const EdgeInsets.only(right: 6, bottom: 2),
                                child: InkWell(
                                  onTap: () => setState(() => activeSet = s),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: activeSet?.id == s.id
                                        ? PixelTheme.raised25D(
                                            base: const Color(0xFF153147),
                                            borderColor: PixelTheme.cyan,
                                            radius: 6,
                                            borderWidth: 1.3,
                                            depth: 2.0,
                                          )
                                        : PixelTheme.recessed25D(radius: 6),
                                    child: Text(
                                      _shortSeasonLabel(s),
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
                    // 3 Mode Tabs
                    Row(
                      children: [
                        for (final entry in const [
                          (0, 'Ghép 10×10', Icons.grid_view_rounded),
                          (1, 'Ấn Mùa Này', Icons.shield_rounded),
                          (2, 'Đồ Đặc Biệt', Icons.auto_awesome_rounded),
                        ])
                          Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(right: entry.$1 < 2 ? 6 : 0),
                              child: InkWell(
                                key: Key('recipe_tab_${entry.$1}'),
                                onTap: () => setState(() => activeTab = entry.$1),
                                borderRadius: BorderRadius.circular(7),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
                                  decoration: activeTab == entry.$1
                                      ? PixelTheme.raised25D(
                                          base: entry.$1 == 1
                                              ? const Color(0xFF3A2B0D)
                                              : const Color(0xFF16324A),
                                          borderColor: entry.$1 == 1
                                              ? PixelTheme.gold
                                              : PixelTheme.cyan,
                                          radius: 7,
                                          borderWidth: 1.4,
                                          depth: 2.0,
                                        )
                                      : PixelTheme.recessed25D(radius: 7),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        entry.$3,
                                        size: 13.5,
                                        color: activeTab == entry.$1
                                            ? (entry.$1 == 1
                                                ? PixelTheme.gold
                                                : PixelTheme.cyan)
                                            : PixelTheme.textMuted,
                                      ),
                                      const SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          entry.$2,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: activeTab == entry.$1
                                                ? (entry.$1 == 1
                                                    ? PixelTheme.gold
                                                    : PixelTheme.cyan)
                                                : PixelTheme.textMuted,
                                            fontSize: 10.6,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (activeTab == 0) ...[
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
                                decoration: c.id == selectedId
                                    ? PixelTheme.raised25D(
                                        base: const Color(0xFF3A3013),
                                        borderColor: PixelTheme.gold,
                                        radius: 6,
                                        borderWidth: 1.6,
                                        depth: 2.2,
                                      )
                                    : (c.id == 'spatula' || c.id == 'frying_pan')
                                        ? PixelTheme.raised25D(
                                            base: const Color(0xFF2B210B),
                                            borderColor: c.id == 'spatula'
                                                ? const Color(0xFFFACC15)
                                                : const Color(0xFFF59E0B),
                                            radius: 6,
                                            borderWidth: 1.3,
                                            depth: 1.8,
                                          )
                                        : PixelTheme.raised25D(
                                            base: PixelTheme.panelLight,
                                            borderColor: PixelTheme.border,
                                            radius: 6,
                                            borderWidth: 1.0,
                                            depth: 1.8,
                                          ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    PixelItemIcon(item: c, size: 18),
                                    const SizedBox(width: 4),
                                    Text(
                                      c.shortName,
                                      style: TextStyle(
                                        color: c.id == 'spatula'
                                            ? const Color(0xFFFEF08A)
                                            : c.id == 'frying_pan'
                                                ? const Color(0xFFFCD34D)
                                                : PixelTheme.textPrimary,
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
                        child: ListView.separated(
                          itemCount: comps.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 6),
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

                            return InkWell(
                              onTap: () => showItemDetailDialog(
                                ctx,
                                result,
                                set: activeSet,
                              ),
                              borderRadius: BorderRadius.circular(7),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 1.5),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 9, vertical: 7),
                                decoration: PixelTheme.raised25D(
                                  base: PixelTheme.panelLight,
                                  borderColor: emblemTrait != null
                                      ? emblemTrait.color.withValues(alpha: 0.78)
                                      : PixelTheme.border,
                                  radius: 7,
                                  borderWidth: 1.1,
                                  depth: 2.2,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          PixelItemIcon(item: sel, size: 18),
                                          const Text('+',
                                              style: TextStyle(
                                                  color: Colors.white54,
                                                  fontSize: 11)),
                                          PixelItemIcon(item: other, size: 18),
                                          const Text(' → ',
                                              style: TextStyle(
                                                  color: PixelTheme.gold,
                                                  fontSize: 11)),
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
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  resultName,
                                                  softWrap: true,
                                                  style: TextStyle(
                                                    color: emblemTrait?.color ??
                                                        PixelTheme.gold,
                                                    fontSize: 11.4,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ),
                                              if (result.isEmblem) ...[
                                                const SizedBox(width: 5),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 4, vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color: result.isFryingPanEmblem
                                                        ? const Color(0x44F59E0B)
                                                        : const Color(0x44FACC15),
                                                    borderRadius:
                                                        BorderRadius.circular(4),
                                                    border: Border.all(
                                                      color: result.isFryingPanEmblem
                                                          ? const Color(0xFFF59E0B)
                                                          : const Color(0xFFFACC15),
                                                      width: 0.7,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    result.isFryingPanEmblem
                                                        ? 'Ấn Chảo'
                                                        : 'Ấn Xẻng',
                                                    style: TextStyle(
                                                      color: result.isFryingPanEmblem
                                                          ? const Color(0xFFFCD34D)
                                                          : const Color(0xFFFEF08A),
                                                      fontSize: 8.2,
                                                      fontWeight: FontWeight.w900,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            resultDesc,
                                            softWrap: true,
                                            style: const TextStyle(
                                              color: PixelTheme.textPrimary,
                                              fontSize: 10.0,
                                              height: 1.3,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ] else if (activeTab == 1) ...[
                      Expanded(
                        child: _buildSeasonEmblemsTab(ctx, activeSet),
                      ),
                    ] else ...[
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final f in const [
                              (0, 'Ánh Sáng (36)'),
                              (1, 'Tạo Tác (22)'),
                              (2, 'Hỗ Trợ (12)'),
                              (3, 'Theo Mùa'),
                              (4, 'Tiêu Thụ (6)'),
                            ])
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: InkWell(
                                  onTap: () => setState(() => specialFilter = f.$1),
                                  borderRadius: BorderRadius.circular(6),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: specialFilter == f.$1
                                        ? PixelTheme.raised25D(
                                            base: const Color(0xFF282040),
                                            borderColor: PixelTheme.purple,
                                            radius: 6,
                                            borderWidth: 1.3,
                                            depth: 1.8,
                                          )
                                        : PixelTheme.recessed25D(radius: 6),
                                    child: Text(
                                      f.$2,
                                      style: TextStyle(
                                        color: specialFilter == f.$1
                                            ? Colors.white
                                            : PixelTheme.textMuted,
                                        fontSize: 10.2,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      Expanded(
                        child: _buildSpecialItemsTab(ctx, activeSet, specialFilter),
                      ),
                    ],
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

Widget _buildSeasonEmblemsTab(BuildContext ctx, SetDefinition? activeSet) {
  if (activeSet == null) {
    return const Center(
      child: Text('Chọn mùa để xem Ấn Xẻng & Ấn Chảo.',
          style: TextStyle(color: PixelTheme.textMuted, fontSize: 11.5)),
    );
  }
  final spat = ItemsData.byId('spatula')!;
  final pan = ItemsData.byId('frying_pan')!;
  final stdComps = ItemsData.standardComponentIds;
  final craftedTraitIds = <String>{};
  final spatRows = <Widget>[];
  final panRows = <Widget>[];

  for (final cid in stdComps) {
    final comp = ItemsData.byId(cid);
    if (comp == null) continue;
    final spatEm = ItemsData.byId('emblem_$cid');
    if (spatEm != null) {
      final t = activeSet.emblemTraitFor(spatEm.id);
      if (t != null) {
        craftedTraitIds.add(t.id);
        spatRows.add(_buildEmblemRecipeRow(ctx, activeSet, spat, comp, spatEm, t, false));
      }
    }
    final panEm = ItemsData.byId('emblem_pan_$cid');
    if (panEm != null) {
      final t = activeSet.emblemTraitFor(panEm.id);
      if (t != null) {
        craftedTraitIds.add(t.id);
        panRows.add(_buildEmblemRecipeRow(ctx, activeSet, pan, comp, panEm, t, true));
      }
    }
  }

  final uncraftable = activeSet.traits
      .where((t) =>
          !craftedTraitIds.contains(t.id) &&
          t.tiers.any((tier) => tier.count >= 2))
      .toList();

  return ListView(
    children: [
      const Padding(
        padding: EdgeInsets.only(bottom: 4),
        child: Text(
          'ẤN XẺNG VÀNG (8 CÔNG THỨC)',
          style: TextStyle(color: Color(0xFFFACC15), fontSize: 10.6, fontWeight: FontWeight.w900),
        ),
      ),
      ...spatRows,
      const SizedBox(height: 8),
      const Padding(
        padding: EdgeInsets.only(bottom: 4),
        child: Text(
          'ẤN CHẢO VÀNG (8 CÔNG THỨC)',
          style: TextStyle(color: Color(0xFFF59E0B), fontSize: 10.6, fontWeight: FontWeight.w900),
        ),
      ),
      ...panRows,
      if (uncraftable.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          'ẤN KHÔNG GHÉP ĐƯỢC • QUA SÁCH CHỌN ẤN (${uncraftable.length})',
          style: const TextStyle(color: PixelTheme.cyan, fontSize: 10.4, fontWeight: FontWeight.w900),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final t in uncraftable)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: PixelTheme.recessed25D(radius: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TraitIcon(trait: t, size: 13),
                    const SizedBox(width: 4),
                    Text(
                      'Ấn ${t.name}',
                      style: TextStyle(
                        color: t.color,
                        fontSize: 9.8,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    ],
  );
}

Widget _buildEmblemRecipeRow(
  BuildContext ctx,
  SetDefinition activeSet,
  ItemDefinition base,
  ItemDefinition comp,
  ItemDefinition emblem,
  TraitDefinition trait,
  bool isPan,
) {
  final accent = isPan ? const Color(0xFFF59E0B) : const Color(0xFFFACC15);
  return InkWell(
    onTap: () => showItemDetailDialog(ctx, emblem, set: activeSet),
    borderRadius: BorderRadius.circular(7),
    child: Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5.5),
      decoration: PixelTheme.raised25D(
        base: PixelTheme.panelLight,
        borderColor: trait.color.withValues(alpha: 0.72),
        radius: 7,
        borderWidth: 1.0,
        depth: 1.8,
      ),
      child: Row(
        children: [
          PixelItemIcon(item: base, size: 17),
          const Text('+', style: TextStyle(color: Colors.white54, fontSize: 10.5)),
          PixelItemIcon(item: comp, size: 17),
          Text(' → ', style: TextStyle(color: accent, fontSize: 10.5, fontWeight: FontWeight.w900)),
          PixelItemIcon(item: emblem, size: 20),
          const SizedBox(width: 4),
          TraitIcon(
            trait: trait,
            size: 16,
            showHexFrame: true,
            frameFill: const Color(0xCC0A0E17),
            frameColor: trait.color,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ItemsData.displayNameFor(emblem.id, activeSet),
                  style: TextStyle(color: trait.color, fontSize: 10.8, fontWeight: FontWeight.w900),
                ),
                Text(
                  ItemsData.displayDescriptionFor(emblem.id, activeSet),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: PixelTheme.textPrimary, fontSize: 9.4),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _buildSpecialItemsTab(
  BuildContext ctx,
  SetDefinition? activeSet,
  int filter,
) {
  final List<ItemDefinition> list = switch (filter) {
    0 => ItemsData.radiantItems,
    1 => ItemsData.artifactItems,
    2 => ItemsData.supportItems,
    3 => ItemsData.allWithExtended
        .where((i) => i.category == ItemCategory.seasonal)
        .toList(),
    _ => ItemsData.consumables,
  };
  return ListView.separated(
    itemCount: list.length,
    separatorBuilder: (_, _) => const SizedBox(height: 5),
    itemBuilder: (_, idx) {
      final item = list[idx];
      final color = item.category.color;
      return InkWell(
        onTap: () => showItemDetailDialog(ctx, item, set: activeSet),
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6.5),
          decoration: PixelTheme.raised25D(
            base: PixelTheme.panelLight,
            borderColor: color.withValues(alpha: 0.65),
            radius: 7,
            borderWidth: 1.0,
            depth: 1.8,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PixelItemIcon(item: item, size: 24),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            activeSet != null
                                ? ItemsData.displayNameFor(item.id, activeSet)
                                : item.name,
                            style: TextStyle(
                              color: color,
                              fontSize: 11.0,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        if (item.seasonalGroup != null) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0x3338BDF8),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              item.seasonalGroup!.toUpperCase(),
                              style: const TextStyle(
                                color: PixelTheme.cyan,
                                fontSize: 7.8,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      activeSet != null
                          ? ItemsData.displayDescriptionFor(item.id, activeSet)
                          : item.description,
                      style: const TextStyle(
                        color: PixelTheme.textPrimary,
                        fontSize: 9.6,
                        height: 1.28,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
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
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560, maxHeight: 340),
        child: Container(
          decoration: PixelTheme.raised25D(
            base: PixelTheme.panel,
            borderColor: PixelTheme.cyan,
            borderWidth: 1.8,
            radius: 11,
            depth: 5,
          ),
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
                        decoration: PixelTheme.raised25D(
                          base: PixelTheme.panelLight,
                          borderColor: PixelTheme.border,
                          radius: 5,
                          borderWidth: 1.1,
                          depth: 2.0,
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
