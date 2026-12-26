import 'package:material_ui/material_ui.dart';
import '../../data/items_data.dart';
import '../../models/item.dart';
import '../../models/player_state.dart';
import '../../models/set_definition.dart';
import '../pixel_widgets.dart';
import 'trait_icon.dart';

/// Item Shelf drawer content rendered inside the merged left TFT rail.
/// Supports tapping to equip, dragging onto units, dragging two components
/// together to combine, and opening the inline recipe breakdown panel.
class ItemsDrawer extends StatefulWidget {
  final SetDefinition set;
  final PlayerState human;
  final String? selectedItemId;
  final bool gamepadItemsActive;
  final int itemCursor;
  final VoidCallback onClose;
  final VoidCallback onOpenRecipes;
  final void Function(String itemId) onSelectItem;
  final void Function(BagItemDragData data) onItemDragStart;
  final VoidCallback onItemDragEnd;
  final void Function(int fromIndex, int toIndex) onCombineBagItems;
  final void Function(String componentId, int bagIndex) onOpenComponentRecipes;

  const ItemsDrawer({
    super.key,
    required this.set,
    required this.human,
    required this.selectedItemId,
    required this.gamepadItemsActive,
    required this.itemCursor,
    required this.onClose,
    required this.onOpenRecipes,
    required this.onSelectItem,
    required this.onItemDragStart,
    required this.onItemDragEnd,
    required this.onCombineBagItems,
    required this.onOpenComponentRecipes,
  });

  @override
  State<ItemsDrawer> createState() => _ItemsDrawerState();
}

class _ItemsDrawerState extends State<ItemsDrawer> {
  BagItemDragData? _draggingData;
  int? _hoverTargetIndex;

  Color _borderForItem(
    ItemDefinition item,
    bool isSel,
    bool isCombineReady,
    bool isHover,
  ) {
    if (isHover && isCombineReady) return PixelTheme.gold;
    if (isCombineReady) return PixelTheme.gold.withValues(alpha: 0.85);
    if (isSel) return PixelTheme.green;
    if (item.isConsumable) return item.color;
    return PixelTheme.border;
  }

  @override
  Widget build(BuildContext context) {
    final bag = widget.human.itemBag;
    ItemDefinition? previewResult;
    ItemDefinition? previewA;
    ItemDefinition? previewB;
    if (_draggingData != null &&
        _hoverTargetIndex != null &&
        _draggingData!.bagIndex != _hoverTargetIndex &&
        _hoverTargetIndex! >= 0 &&
        _hoverTargetIndex! < bag.length) {
      previewA = ItemsData.byId(_draggingData!.itemId);
      previewB = ItemsData.byId(bag[_hoverTargetIndex!]);
      previewResult = ItemsData.combineItems(
        _draggingData!.itemId,
        bag[_hoverTargetIndex!],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text(
              'KỆ ĐỒ',
              style: TextStyle(
                color: PixelTheme.gold,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
            const Spacer(),
            InkWell(
              onTap: widget.onOpenRecipes,
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(Icons.auto_fix_high, color: PixelTheme.cyan, size: 16),
              ),
            ),
            InkWell(
              onTap: widget.onClose,
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(Icons.close, color: Colors.white60, size: 16),
              ),
            ),
          ],
        ),
        if (previewResult != null && previewA != null && previewB != null) ...[
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFF1A2234),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: PixelTheme.gold, width: 1.4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PixelItemIcon(item: previewA, size: 15),
                    const Text('+',
                        style: TextStyle(color: Colors.white54, fontSize: 10)),
                    PixelItemIcon(item: previewB, size: 15),
                    const Text('→',
                        style: TextStyle(
                            color: PixelTheme.gold,
                            fontSize: 10,
                            fontWeight: FontWeight.w900)),
                    PixelItemIcon(item: previewResult, size: 18),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        ItemsData.displayNameFor(previewResult.id, widget.set),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: PixelTheme.gold,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 84),
                  child: SingleChildScrollView(
                    child: Text(
                      ItemsData.displayDescriptionFor(
                          previewResult.id, widget.set),
                      softWrap: true,
                      style: const TextStyle(
                        color: PixelTheme.textPrimary,
                        fontSize: 8.2,
                        height: 1.22,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 2),
          const Text(
            'Chạm/kéo lên tướng • Giữ: ghép',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: PixelTheme.textMuted, fontSize: 8.2),
          ),
        ],
        const SizedBox(height: 4),
        Expanded(
          child: bag.isEmpty
              ? const Center(
                  child: Text(
                    'Chưa có đồ',
                    style: TextStyle(color: PixelTheme.textMuted, fontSize: 11),
                  ),
                )
              : GridView.builder(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 5,
                    crossAxisSpacing: 5,
                  ),
                  itemCount: bag.length,
                  itemBuilder: (_, idx) {
                    final iid = bag[idx];
                    final item = ItemsData.byId(iid);
                    if (item == null) return const SizedBox.shrink();
                    final isSel = widget.selectedItemId == iid ||
                        (widget.gamepadItemsActive && widget.itemCursor == idx);
                    final isHover = _hoverTargetIndex == idx;
                    final isCombineReady = _draggingData != null &&
                        _draggingData!.bagIndex != idx &&
                        ItemsData.combineItems(_draggingData!.itemId, iid) !=
                            null;
                    final borderColor = _borderForItem(
                      item,
                      isSel,
                      isCombineReady,
                      isHover,
                    );
                    final dragPayload = BagItemDragData(idx, iid);
                    final itemName = ItemsData.displayNameFor(iid, widget.set);
                    final itemDesc =
                        ItemsData.displayDescriptionFor(iid, widget.set);

                    final tile = Container(
                      margin: const EdgeInsets.only(bottom: 2.0),
                      alignment: Alignment.center,
                      decoration: PixelTheme.raised25D(
                        base: (isHover && isCombineReady)
                            ? const Color(0xFF47370A)
                            : isSel
                                ? const Color(0xFF0E3D22)
                                : item.isConsumable
                                    ? Color.lerp(item.color, const Color(0xFF0B111E), 0.72)!
                                    : const Color(0xFF131D30),
                        borderColor: borderColor,
                        radius: 6,
                        borderWidth: (isSel || isCombineReady || item.isConsumable)
                            ? 1.9
                            : 1.0,
                        depth: (isSel || isCombineReady) ? 2.4 : 1.8,
                        glowColor: (isHover && isCombineReady) ? PixelTheme.gold : null,
                      ),
                      child: PixelItemIcon(item: item, size: 28),
                    );

                    return DragTarget<BagItemDragData>(
                      onWillAcceptWithDetails: (details) =>
                          details.data.bagIndex != idx &&
                          ItemsData.combineItems(details.data.itemId, iid) !=
                              null,
                      onMove: (details) {
                        if (details.data.bagIndex != idx &&
                            ItemsData.combineItems(details.data.itemId, iid) !=
                                null &&
                            _hoverTargetIndex != idx) {
                          setState(() => _hoverTargetIndex = idx);
                        }
                      },
                      onLeave: (_) {
                        if (_hoverTargetIndex == idx) {
                          setState(() => _hoverTargetIndex = null);
                        }
                      },
                      onAcceptWithDetails: (details) {
                        widget.onCombineBagItems(details.data.bagIndex, idx);
                        setState(() {
                          _draggingData = null;
                          _hoverTargetIndex = null;
                        });
                      },
                      builder: (_, _, _) => Draggable<BagItemDragData>(
                        data: dragPayload,
                        feedback: Material(
                          color: Colors.transparent,
                          child: Container(
                            padding: const EdgeInsets.all(5),
                            decoration: BoxDecoration(
                              color: PixelTheme.panel,
                              borderRadius: BorderRadius.circular(7),
                              border:
                                  Border.all(color: PixelTheme.gold, width: 2),
                            ),
                            child: PixelItemIcon(item: item, size: 32),
                          ),
                        ),
                        onDragStarted: () {
                          setState(() => _draggingData = dragPayload);
                          widget.onItemDragStart(dragPayload);
                        },
                        onDragEnd: (_) {
                          setState(() {
                            _draggingData = null;
                            _hoverTargetIndex = null;
                          });
                          widget.onItemDragEnd();
                        },
                        child: Tooltip(
                          message: '$itemName\n$itemDesc',
                          child: InkWell(
                            key: Key('bag_item_$idx'),
                            onTap: () => widget.onSelectItem(iid),
                            onLongPress: item.isComponent
                                ? () => widget.onOpenComponentRecipes(iid, idx)
                                : null,
                            child: tile,
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
        if (_draggingData == null && widget.selectedItemId != null)
          _buildSelectedFooter(bag),
      ],
    );
  }

  int _countCraftableRecipes(List<String> bag, String compId, int sourceIdx) {
    final seen = <String>{};
    int count = 0;
    for (int i = 0; i < bag.length; i++) {
      if (i == sourceIdx) continue;
      final partnerId = bag[i];
      if (!seen.add(partnerId)) continue;
      if (ItemsData.combineItems(compId, partnerId) != null) {
        count++;
      }
    }
    return count;
  }

  Widget _buildSelectedFooter(List<String> bag) {
    final selId = widget.selectedItemId!;
    final selIdx = bag.indexOf(selId);
    final selItem = ItemsData.byId(selId);
    if (selItem == null || selIdx < 0) return const SizedBox.shrink();

    final selName = ItemsData.displayNameFor(selId, widget.set);
    final selDesc = ItemsData.displayDescriptionFor(selId, widget.set);
    final craftableCount = selItem.isComponent
        ? _countCraftableRecipes(bag, selId, selIdx)
        : 0;

    return Container(
      key: const Key('selected_item_footer'),
      margin: const EdgeInsets.only(top: 4),
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFF172235),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: PixelTheme.green.withValues(alpha: 0.85),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              PixelItemIcon(item: selItem, size: 18),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      selName,
                      softWrap: true,
                      style: const TextStyle(
                        color: PixelTheme.green,
                        fontSize: 9.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 1.5),
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 92),
                      child: SingleChildScrollView(
                        child: Text(
                          selDesc,
                          softWrap: true,
                          style: const TextStyle(
                            color: PixelTheme.textPrimary,
                            fontSize: 7.8,
                            height: 1.24,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: () => showItemDetailDialog(
                  context,
                  selItem,
                  set: widget.set,
                ),
                borderRadius: BorderRadius.circular(4),
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(Icons.info_outline,
                      color: PixelTheme.cyan, size: 13),
                ),
              ),
              InkWell(
                onTap: () => widget.onSelectItem(selId),
                borderRadius: BorderRadius.circular(4),
                child: const Padding(
                  padding: EdgeInsets.all(2),
                  child: Icon(Icons.close, color: Colors.white54, size: 13),
                ),
              ),
            ],
          ),
          if (selItem.isComponent) ...[
            const SizedBox(height: 4),
            InkWell(
              key: const Key('btn_component_recipes'),
              onTap: () => widget.onOpenComponentRecipes(selId, selIdx),
              borderRadius: BorderRadius.circular(4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                decoration: BoxDecoration(
                  color: craftableCount > 0
                      ? const Color(0xFF2B2410)
                      : PixelTheme.bg,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(
                    color: craftableCount > 0
                        ? PixelTheme.gold
                        : PixelTheme.cyan.withValues(alpha: 0.7),
                    width: 1.0,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.auto_fix_high,
                      size: 11,
                      color: craftableCount > 0
                          ? PixelTheme.gold
                          : PixelTheme.cyan,
                    ),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        craftableCount > 0
                            ? 'Xem ghép ($craftableCount)'
                            : 'Xem công thức',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: craftableCount > 0
                              ? PixelTheme.gold
                              : PixelTheme.cyan,
                          fontSize: 8.6,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Inline recipe breakdown panel rendered inside the Item Shelf drawer when
/// the user explicitly opens recipes (via the footer button or long-pressing a
/// component). Keeps the hex board completely uncovered while still letting
/// players inspect recipes and 1-tap quick combine.
class ComponentRecipesPanel extends StatelessWidget {
  final SetDefinition set;
  final PlayerState human;
  final String componentId;
  final int? sourceBagIndex;
  final void Function(int fromIdx, int toIdx) onQuickCombine;
  final VoidCallback onBack;
  final VoidCallback onClose;

  const ComponentRecipesPanel({
    super.key,
    required this.set,
    required this.human,
    required this.componentId,
    required this.sourceBagIndex,
    required this.onQuickCombine,
    required this.onBack,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final comp = ItemsData.byId(componentId);
    if (comp == null || !comp.isComponent) return const SizedBox.shrink();

    final bag = human.itemBag;
    final partnerPool = <ItemDefinition>[
      ...ItemsData.components,
      if (bag.contains('frying_pan') || componentId == 'frying_pan')
        if (ItemsData.byId('frying_pan') != null) ItemsData.byId('frying_pan')!,
    ];

    final entries = <({ItemDefinition partner, ItemDefinition result, int? partnerBagIdx})>[];
    final seenPartnerIds = <String>{};
    for (final partner in partnerPool) {
      if (!seenPartnerIds.add(partner.id)) continue;
      final res = ItemsData.combineItems(componentId, partner.id);
      if (res == null) continue;
      int? partnerIdx;
      if (sourceBagIndex != null) {
        for (int i = 0; i < bag.length; i++) {
          if (i != sourceBagIndex && bag[i] == partner.id) {
            partnerIdx = i;
            break;
          }
        }
      }
      entries.add((partner: partner, result: res, partnerBagIdx: partnerIdx));
    }

    // Craftable recipes (partner already in bag) appear first!
    entries.sort((a, b) {
      final aReady = a.partnerBagIdx != null ? 0 : 1;
      final bReady = b.partnerBagIdx != null ? 0 : 1;
      return aReady.compareTo(bReady);
    });

    return Column(
      key: const Key('component_recipes_panel'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            InkWell(
              key: const Key('btn_recipes_back'),
              onTap: onBack,
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(Icons.arrow_back, color: PixelTheme.gold, size: 15),
              ),
            ),
            const SizedBox(width: 2),
            PixelItemIcon(item: comp, size: 16),
            const SizedBox(width: 3),
            Expanded(
              child: Text(
                comp.shortName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: PixelTheme.gold,
                  fontSize: 10.0,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            InkWell(
              onTap: onClose,
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(Icons.close, color: Colors.white60, size: 14),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          'Ghép ${entries.length} món • Chạm để ghép nhanh',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(color: PixelTheme.textMuted, fontSize: 7.6),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: ListView.separated(
            itemCount: entries.length,
            separatorBuilder: (_, _) => const SizedBox(height: 3),
            itemBuilder: (_, idx) {
              final e = entries[idx];
              final canCraft = sourceBagIndex != null && e.partnerBagIdx != null;
              final emblemTrait = e.result.isEmblem ? set.emblemTraitFor(e.result.id) : null;
              final name = ItemsData.displayNameFor(e.result.id, set);
              final desc = ItemsData.displayDescriptionFor(e.result.id, set);

              return InkWell(
                onTap: canCraft
                    ? () => onQuickCombine(sourceBagIndex!, e.partnerBagIdx!)
                    : null,
                borderRadius: BorderRadius.circular(5),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                  decoration: BoxDecoration(
                    color: canCraft
                        ? const Color(0xFF232011)
                        : PixelTheme.bg,
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: canCraft
                          ? PixelTheme.gold
                          : (emblemTrait?.color.withValues(alpha: 0.6) ??
                              PixelTheme.border),
                      width: canCraft ? 1.4 : 0.8,
                    ),
                  ),
                  child: Row(
                    children: [
                      PixelItemIcon(item: e.partner, size: 14),
                      const Text(
                        '→',
                        style: TextStyle(
                          color: PixelTheme.gold,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      PixelItemIcon(item: e.result, size: 17),
                      if (emblemTrait != null) ...[
                        const SizedBox(width: 1.5),
                        TraitIcon(trait: emblemTrait, size: 11),
                      ],
                      const SizedBox(width: 3.5),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: canCraft
                                          ? PixelTheme.gold
                                          : (emblemTrait?.color ?? PixelTheme.textPrimary),
                                      fontSize: 8.4,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                                if (canCraft) ...[
                                  const SizedBox(width: 2),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 3, vertical: 0.5),
                                    decoration: BoxDecoration(
                                      color: PixelTheme.gold,
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: const Text(
                                      'GHÉP',
                                      style: TextStyle(
                                        color: Colors.black,
                                        fontSize: 6.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 1),
                            Text(
                              desc,
                              softWrap: true,
                              style: const TextStyle(
                                color: PixelTheme.textPrimary,
                                fontSize: 7.4,
                                height: 1.24,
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
      ],
    );
  }
}
