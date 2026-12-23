import 'package:material_ui/material_ui.dart';
import '../../data/items_data.dart';
import '../../engine/shop_manager.dart';
import '../../engine/synergy_calculator.dart';
import '../../models/set_definition.dart';
import '../../models/unit_instance.dart';
import '../pixel_widgets.dart';
import 'trait_icon.dart';

/// Shared TFT-style champion detail dialog opened from:
/// - clicking a unit on the board or bench (full actions)
/// - clicking a champion inside the Trait Detail popup (read-only preview)
void showChampionDetailDialog({
  required BuildContext context,
  required SetDefinition set,
  required ChampionDefinition champion,
  UnitInstance? unit,
  bool readOnly = true,
  int duplicators = 0,
  int removers = 0,
  int reforgers = 0,
  bool canSell = false,
  bool canModifyItems = false,
  VoidCallback? onDuplicate,
  VoidCallback? onRemoveItems,
  VoidCallback? onReforgeItems,
  void Function(int itemIndex)? onUnequipItem,
  VoidCallback? onUnequipAllItems,
  VoidCallback? onSell,
  void Function(TraitDefinition trait)? onTraitTap,
}) {
  final starLevel = unit?.starLevel ?? 1;
  final starMult = switch (starLevel) {
    2 => 1.75,
    3 => 3.00,
    _ => 1.0,
  };
  final costColor = PixelTheme.costColor(champion.shopTier);
  final sellPrice = unit != null ? ShopManager.sellValue(unit, set) : champion.cost;
  final traitIds = unit != null
      ? SynergyCalculator.effectiveTraitsOf(unit, set)
      : champion.traits;

  showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) => Dialog(
        backgroundColor: PixelTheme.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: costColor, width: 2.2),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 470),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: PixelTheme.bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: costColor, width: 2),
                      ),
                      child: Stack(
                        children: [
                          PixelUnitIcon(champion: champion, size: 68),
                          Positioned(
                            right: 2,
                            bottom: 2,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 5, vertical: 1),
                              decoration: BoxDecoration(
                                color: const Color(0xDD0A0E17),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: costColor, width: 1),
                              ),
                              child: Text(
                                '${champion.cost}g',
                                style: const TextStyle(
                                  color: PixelTheme.gold,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${champion.name}'
                            '${unit != null ? ' ${'★' * starLevel}' : ''}'
                            '${unit?.isChosen == true ? (set.mechanic == SetMechanic.headliner ? ' [SIÊU SAO]' : ' [TINH ANH]') : ''}',
                            style: TextStyle(
                              color: unit?.isChosen == true
                                  ? PixelTheme.gold
                                  : PixelTheme.textPrimary,
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (unit?.isChosen == true &&
                              (unit!.chosenStatType != null ||
                                  unit.headlinerEffectDesc != null)) ...[
                            const SizedBox(height: 2),
                            Text(
                              unit.headlinerEffectDesc ??
                                  'Thưởng Tinh Anh: ${ShopManager.chosenStatLabel(unit.chosenStatType)}',
                              style: const TextStyle(
                                color: PixelTheme.gold,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              for (final tid in traitIds)
                                if (set.getTrait(tid) != null)
                                  InkWell(
                                    onTap: onTraitTap == null
                                        ? null
                                        : () {
                                            Navigator.of(ctx).pop();
                                            onTraitTap(set.getTrait(tid)!);
                                          },
                                    borderRadius: BorderRadius.circular(5),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: set
                                            .getTrait(tid)!
                                            .color
                                            .withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(
                                          color: set
                                              .getTrait(tid)!
                                              .color
                                              .withValues(alpha: 0.65),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          TraitIcon(
                                            trait: set.getTrait(tid)!,
                                            size: 14,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${set.getTrait(tid)!.name}${unit?.bonusTraitId == tid ? ' (+1)' : ''}',
                                            style: TextStyle(
                                              color: set.getTrait(tid)!.color,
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
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close, color: Colors.white70),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Compact stat chips
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _statPill('HP', '${(champion.hp * starMult).round()}',
                        PixelTheme.green),
                    _statPill('SMCK', '${(champion.ad * starMult).round()}',
                        const Color(0xFFFB923C)),
                    _statPill('TĐ', champion.attackSpeed.toStringAsFixed(2),
                        PixelTheme.gold),
                    _statPill('Tầm', '${champion.range}', PixelTheme.cyan),
                    _statPill('Mana', '${champion.startMana}/${champion.maxMana}',
                        const Color(0xFF60A5FA)),
                    if (champion.isDragon)
                      _statPill('Ô', '2 ô', PixelTheme.purple),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: PixelTheme.bg,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: PixelTheme.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kỹ năng: ${champion.ability.name}',
                        style: const TextStyle(
                          color: PixelTheme.gold,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        champion.ability.description,
                        style: const TextStyle(
                          color: PixelTheme.textPrimary,
                          fontSize: 11.5,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
                if (unit != null && unit.itemIds.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  if (!readOnly && canModifyItems && onUnequipItem != null)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 4),
                      child: Text(
                        'Chạm vào trang bị để tháo miễn phí',
                        style: TextStyle(
                          color: PixelTheme.gold,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (int i = 0; i < unit.itemIds.length; i++)
                        if (ItemsData.byId(unit.itemIds[i]) != null)
                          (!readOnly && canModifyItems && onUnequipItem != null)
                              ? InputChip(
                                  backgroundColor: PixelTheme.panelLight,
                                  side: const BorderSide(
                                    color: PixelTheme.gold,
                                    width: 1.0,
                                  ),
                                  avatar: PixelItemIcon(
                                    item: ItemsData.byId(unit.itemIds[i])!,
                                    size: 20,
                                  ),
                                  label: Text(
                                    ItemsData.displayNameFor(
                                        unit.itemIds[i], set),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: PixelTheme.textPrimary,
                                    ),
                                  ),
                                  deleteIcon: const Icon(
                                    Icons.close,
                                    size: 14,
                                    color: PixelTheme.gold,
                                  ),
                                  onPressed: () {
                                    onUnequipItem(i);
                                    setModalState(() {});
                                  },
                                  onDeleted: () {
                                    onUnequipItem(i);
                                    setModalState(() {});
                                  },
                                  visualDensity: VisualDensity.compact,
                                )
                              : Chip(
                                  backgroundColor: PixelTheme.panelLight,
                                  avatar: PixelItemIcon(
                                    item: ItemsData.byId(unit.itemIds[i])!,
                                    size: 20,
                                  ),
                                  label: Text(
                                    ItemsData.displayNameFor(
                                        unit.itemIds[i], set),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: PixelTheme.textPrimary,
                                    ),
                                  ),
                                  visualDensity: VisualDensity.compact,
                                ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    if (!readOnly &&
                        canModifyItems &&
                        unit != null &&
                        unit.itemIds.isNotEmpty &&
                        onUnequipAllItems != null)
                      PixelButton(
                        label: 'Tháo hết đồ',
                        color: PixelTheme.panelLight,
                        textColor: PixelTheme.gold,
                        icon: Icons.layers_clear,
                        fontSize: 11.5,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        onPressed: () {
                          onUnequipAllItems();
                          setModalState(() {});
                        },
                      ),
                    if (!readOnly && duplicators > 0 && onDuplicate != null)
                      PixelButton(
                        label: 'Nhân Bản ($duplicators)',
                        color: PixelTheme.cyan,
                        textColor: Colors.black,
                        fontSize: 11.5,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        onPressed: () {
                          onDuplicate();
                          Navigator.of(ctx).pop();
                        },
                      ),
                    if (!readOnly &&
                        reforgers > 0 &&
                        unit != null &&
                        unit.itemIds.isNotEmpty &&
                        onReforgeItems != null)
                      PixelButton(
                        label: 'Búa Rèn ($reforgers)',
                        color: const Color(0xFFA855F7),
                        textColor: Colors.white,
                        fontSize: 11.5,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        onPressed: () {
                          onReforgeItems();
                          Navigator.of(ctx).pop();
                        },
                      ),
                    if (!readOnly &&
                        removers > 0 &&
                        unit != null &&
                        unit.itemIds.isNotEmpty &&
                        onRemoveItems != null &&
                        !canModifyItems)
                      PixelButton(
                        label: 'Gỡ Đồ ($removers)',
                        color: PixelTheme.gold,
                        textColor: Colors.black,
                        fontSize: 11.5,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        onPressed: () {
                          onRemoveItems();
                          Navigator.of(ctx).pop();
                        },
                      ),
                    if (!readOnly && canSell && onSell != null)
                      PixelButton(
                        label: 'Bán (+${sellPrice}g)',
                        color: PixelTheme.red,
                        icon: Icons.sell,
                        fontSize: 11.5,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        onPressed: () {
                          onSell();
                          Navigator.of(ctx).pop();
                        },
                      ),
                    PixelButton(
                      label: 'Đóng',
                      fontSize: 11.5,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 9),
                      onPressed: () => Navigator.of(ctx).pop(),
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

Widget _statPill(String label, String value, Color color) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(5),
      border: Border.all(color: color.withValues(alpha: 0.45)),
    ),
    child: RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: const TextStyle(
              color: PixelTheme.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
            ),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    ),
  );
}

/// TFT-style Shop Card with full-bleed pixel portrait, cost-colored frame,
/// trait icons, name & gold cost strip, and merge/chosen badges.
class ChampionShopCard extends StatelessWidget {
  final ChampionDefinition champion;
  final SetDefinition set;
  final int cost;
  final bool canAfford;
  final bool isFocused;
  final bool isChosen;
  final String? bonusTraitId;
  final int mergeStar;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const ChampionShopCard({
    super.key,
    required this.champion,
    required this.set,
    required this.cost,
    required this.canAfford,
    required this.isFocused,
    required this.isChosen,
    this.bonusTraitId,
    required this.mergeStar,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final costColor = PixelTheme.costColor(champion.shopTier);
    final borderColor = isFocused || mergeStar > 0
        ? PixelTheme.gold
        : isChosen
            ? const Color(0xFFFDE047)
            : costColor;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(7),
          color: PixelTheme.bg,
          border: Border.all(
            color: borderColor,
            width: (isFocused || mergeStar > 0 || isChosen) ? 2.4 : 1.6,
          ),
          boxShadow: mergeStar > 0
              ? [
                  BoxShadow(
                    color: PixelTheme.gold.withValues(alpha: 0.45),
                    blurRadius: 6,
                  ),
                ]
              : null,
        ),
        clipBehavior: Clip.antiAlias,
        child: Opacity(
          opacity: canAfford ? 1.0 : 0.62,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Full-bleed pixel portrait
              Positioned.fill(
                bottom: 20,
                child: PixelUnitIcon(champion: champion, size: 96),
              ),
              // 2. Dark bottom gradient scrim so trait icons & name pop
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x00000000),
                        Color(0x55080D16),
                        Color(0xE6080D16),
                      ],
                      stops: [0.22, 0.58, 0.85],
                    ),
                  ),
                ),
              ),
              // 3. Top-left badges (Merge / Chosen / Dragon 2-slot)
              if (mergeStar > 0 || isChosen || champion.isDragon)
                Positioned(
                  top: 2.5,
                  left: 2.5,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (mergeStar > 0)
                        _badge('★$mergeStar!', PixelTheme.gold, Colors.black)
                      else if (isChosen)
                        _badge(
                          set.mechanic == SetMechanic.headliner
                              ? 'SIÊU SAO'
                              : 'TINH ANH',
                          const Color(0xFFF59E0B),
                          Colors.black,
                        ),
                      if (champion.isDragon)
                        Padding(
                          padding: const EdgeInsets.only(top: 1.5),
                          child: _badge('2 Ô', PixelTheme.green, Colors.black),
                        ),
                    ],
                  ),
                ),
              // 4. Trait icon + name stack on left (authentic TFT shop layout)
              Positioned(
                left: 3,
                right: 3,
                bottom: 22,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final tid in champion.traits.take(3))
                      if (set.getTrait(tid) != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 1),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TraitIcon(
                                trait: set.getTrait(tid)!,
                                size: 12,
                                showHexFrame: true,
                                frameFill: const Color(0xCC0A0E17),
                                frameColor: bonusTraitId == tid
                                    ? PixelTheme.gold
                                    : set.getTrait(tid)!.color,
                              ),
                              const SizedBox(width: 2.5),
                              Flexible(
                                child: Text(
                                  '${set.getTrait(tid)!.name}${bonusTraitId == tid ? '+' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: bonusTraitId == tid
                                        ? PixelTheme.gold
                                        : const Color(0xFFF1F5F9),
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w800,
                                    shadows: const [
                                      Shadow(color: Colors.black, blurRadius: 3),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
              // 5. Cost-colored bottom bar with Name + Gold Coin Cost
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  height: 20,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color.lerp(costColor, Colors.black, 0.58)!,
                        Color.lerp(costColor, Colors.black, 0.72)!,
                      ],
                    ),
                    border: Border(
                      top: BorderSide(
                        color: costColor.withValues(alpha: 0.8),
                        width: 1,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          champion.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900,
                            shadows: [
                              Shadow(color: Colors.black, blurRadius: 2),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(Icons.monetization_on,
                          color: PixelTheme.gold, size: 11),
                      Text(
                        '$cost',
                        style: const TextStyle(
                          color: PixelTheme.gold,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w900,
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
    );
  }

  Widget _badge(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 7.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
