import 'package:material_ui/material_ui.dart';
import '../../data/items_data.dart';
import '../../models/combat_state.dart';
import '../../models/item.dart';
import '../../models/match_state.dart';
import '../../models/player_state.dart';
import '../../models/set_definition.dart';
import '../pixel_widgets.dart';

enum RightDrawerMode { none, items, damage }

/// Compact right-side TFT avatar HP strip + toggle buttons for collapsible
/// Item Shelf & Damage Meter drawers so the hex board stays large & clear.
class RightPlayerRail extends StatelessWidget {
  final SetDefinition set;
  final MatchState match;
  final PlayerState human;
  final PlayerState viewedPlayer;
  final List<DamageMeterEntry> damageEntries;
  final RightDrawerMode drawerMode;
  final String? selectedItemId;
  final bool gamepadItemsActive;
  final int itemCursor;
  final void Function(String playerId) onScout;
  final void Function(RightDrawerMode mode) onToggleDrawer;
  final void Function(String itemId) onSelectItem;
  final void Function(BagItemDragData data) onItemDragStart;
  final VoidCallback onItemDragEnd;
  final void Function(int fromIndex, int toIndex) onCombineBagItems;
  final VoidCallback onOpenRecipes;

  const RightPlayerRail({
    super.key,
    required this.set,
    required this.match,
    required this.human,
    required this.viewedPlayer,
    required this.damageEntries,
    required this.drawerMode,
    required this.selectedItemId,
    required this.gamepadItemsActive,
    required this.itemCursor,
    required this.onScout,
    required this.onToggleDrawer,
    required this.onSelectItem,
    required this.onItemDragStart,
    required this.onItemDragEnd,
    required this.onCombineBagItems,
    required this.onOpenRecipes,
  });

  @override
  Widget build(BuildContext context) {
    final itemCount = human.itemBag.length;
    final legacyConsumables =
        human.duplicators + human.removers + human.reforgers;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (drawerMode != RightDrawerMode.none) _buildDrawer(context),
        Container(
          width: 56,
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 3),
          decoration: const BoxDecoration(
            color: Color(0xBF0A0E17),
            border: Border(left: BorderSide(color: PixelTheme.border, width: 0.8)),
          ),
          child: Column(
            children: [
              // Item Bag Toggle Button
              _toggleBtn(
                icon: Icons.backpack_outlined,
                badge: itemCount > 0 ? '$itemCount' : null,
                subBadge: legacyConsumables > 0 ? '+$legacyConsumables' : null,
                active: drawerMode == RightDrawerMode.items,
                color: PixelTheme.gold,
                tooltip: 'Kệ đồ',
                onTap: () => onToggleDrawer(
                  drawerMode == RightDrawerMode.items
                      ? RightDrawerMode.none
                      : RightDrawerMode.items,
                ),
              ),
              const SizedBox(height: 3),
              // Damage Meter Toggle Button
              _toggleBtn(
                icon: Icons.bar_chart,
                active: drawerMode == RightDrawerMode.damage,
                color: PixelTheme.cyan,
                tooltip: 'Sát thương',
                onTap: () => onToggleDrawer(
                  drawerMode == RightDrawerMode.damage
                      ? RightDrawerMode.none
                      : RightDrawerMode.damage,
                ),
              ),
              const SizedBox(height: 4),
              const Divider(color: PixelTheme.border, height: 1),
              const SizedBox(height: 3),
              // Compact Player Avatar HP Strip (authentic TFT right rail!)
              Expanded(
                child: ListView.separated(
                  itemCount: match.rankedPlayers.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 3),
                  itemBuilder: (_, idx) {
                    final p = match.rankedPlayers[idx];
                    final isViewed = viewedPlayer.id == p.id;
                    final isCurrentOpp =
                        !match.isPvERound && match.currentOpponentId == p.id;
                    final hpColor = p.hp > 50
                        ? PixelTheme.green
                        : p.hp > 20
                            ? PixelTheme.gold
                            : PixelTheme.red;

                    return Tooltip(
                      message: '${p.name}: ${p.hp} HP',
                      child: InkWell(
                        onTap: () => onScout(p.id),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 2, vertical: 2),
                          decoration: BoxDecoration(
                            color: p.lastHpDelta < 0
                                ? const Color(0x66EF4444)
                                : isViewed
                                    ? PixelTheme.cyan.withValues(alpha: 0.22)
                                    : const Color(0xCC131B2A),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: p.isHuman
                                  ? PixelTheme.gold
                                  : isCurrentOpp
                                      ? PixelTheme.red
                                      : isViewed
                                          ? PixelTheme.cyan
                                          : PixelTheme.border,
                              width: (p.isHuman || isViewed || isCurrentOpp)
                                  ? 1.6
                                  : 0.8,
                            ),
                          ),
                          child: Opacity(
                            opacity: p.alive ? 1.0 : 0.35,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                PixelTacticianIcon(
                                  tacticianId: p.tacticianId,
                                  size: 20,
                                ),
                                const SizedBox(width: 2),
                                Flexible(
                                  child: Text(
                                    '${p.hp}',
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: hpColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _toggleBtn({
    required IconData icon,
    String? badge,
    String? subBadge,
    required bool active,
    required Color color,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? color.withValues(alpha: 0.24) : PixelTheme.panelLight,
        borderRadius: BorderRadius.circular(7),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(7),
          child: Container(
            height: 32,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: active ? color : PixelTheme.border,
                width: active ? 1.6 : 1.0,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(icon, size: 17, color: active ? color : PixelTheme.textPrimary),
                if (badge != null)
                  Positioned(
                    top: 1,
                    right: 3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        badge,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                if (subBadge != null)
                  Positioned(
                    bottom: 1,
                    left: 3,
                    child: Text(
                      subBadge,
                      style: const TextStyle(
                        color: PixelTheme.cyan,
                        fontSize: 7,
                        fontWeight: FontWeight.w900,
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

  Widget _buildDrawer(BuildContext context) {
    return Container(
      width: 158,
      padding: const EdgeInsets.all(6),
      decoration: const BoxDecoration(
        color: Color(0xEE101726),
        border: Border(
          left: BorderSide(color: PixelTheme.gold, width: 1.4),
        ),
      ),
      child: drawerMode == RightDrawerMode.items
          ? _ItemsDrawer(
              set: set,
              human: human,
              selectedItemId: selectedItemId,
              gamepadItemsActive: gamepadItemsActive,
              itemCursor: itemCursor,
              onClose: () => onToggleDrawer(RightDrawerMode.none),
              onOpenRecipes: onOpenRecipes,
              onSelectItem: onSelectItem,
              onItemDragStart: onItemDragStart,
              onItemDragEnd: onItemDragEnd,
              onCombineBagItems: onCombineBagItems,
            )
          : _buildDamageDrawer(),
    );
  }

  Widget _buildDamageDrawer() {
    final entries = damageEntries.where((e) => e.team == 0).toList();
    final maxDmg = entries.fold<double>(
        1, (m, e) => e.totalDamage > m ? e.totalDamage : m);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text(
              'SÁT THƯƠNG',
              style: TextStyle(
                color: PixelTheme.cyan,
                fontSize: 11,
                fontWeight: FontWeight.w900,
              ),
            ),
            const Spacer(),
            InkWell(
              onTap: () => onToggleDrawer(RightDrawerMode.none),
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(Icons.close, color: Colors.white60, size: 16),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Expanded(
          child: entries.isEmpty
              ? const Center(
                  child: Text(
                    'Chưa có dữ liệu\ngiao tranh',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: PixelTheme.textMuted, fontSize: 10.5),
                  ),
                )
              : ListView.separated(
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (_, i) {
                    final e = entries[i];
                    final pFrac = (e.physDamage / maxDmg).clamp(0.0, 1.0);
                    final mFrac = (e.magicDamage / maxDmg).clamp(0.0, 1.0);
                    final tFrac = (e.trueDamage / maxDmg).clamp(0.0, 1.0);
                    return Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: PixelTheme.bg,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(color: PixelTheme.border, width: 0.8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  e.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: PixelTheme.textPrimary,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Text(
                                '${e.totalDamage.round()}',
                                style: const TextStyle(
                                  color: PixelTheme.gold,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2.5),
                          LayoutBuilder(
                            builder: (_, bc) => SizedBox(
                              height: 6,
                              child: Row(
                                children: [
                                  if (pFrac > 0)
                                    Container(
                                      width: bc.maxWidth * pFrac,
                                      color: const Color(0xFFFB923C),
                                    ),
                                  if (mFrac > 0)
                                    Container(
                                      width: bc.maxWidth * mFrac,
                                      color: const Color(0xFF38BDF8),
                                    ),
                                  if (tFrac > 0)
                                    Container(
                                      width: bc.maxWidth * tFrac,
                                      color: Colors.white,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ItemsDrawer extends StatefulWidget {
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

  const _ItemsDrawer({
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
  });

  @override
  State<_ItemsDrawer> createState() => _ItemsDrawerState();
}

class _ItemsDrawerState extends State<_ItemsDrawer> {
  BagItemDragData? _draggingData;
  int? _hoverTargetIndex;

  Color _borderForItem(ItemDefinition item, bool isSel, bool isCombineReady, bool isHover) {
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
                Text(
                  ItemsData.displayDescriptionFor(previewResult.id, widget.set),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PixelTheme.textMuted,
                    fontSize: 8.2,
                    height: 1.15,
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          const SizedBox(height: 2),
          const Text(
            'Kéo 2 mảnh lại để ghép',
            style: TextStyle(color: PixelTheme.textMuted, fontSize: 8.5),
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
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: (isHover && isCombineReady)
                            ? PixelTheme.gold.withValues(alpha: 0.25)
                            : isSel
                                ? PixelTheme.green.withValues(alpha: 0.28)
                                : item.isConsumable
                                    ? item.color.withValues(alpha: 0.14)
                                    : PixelTheme.bg,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color: borderColor,
                          width: (isSel || isCombineReady || item.isConsumable)
                              ? 1.9
                              : 1.0,
                        ),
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
                            onTap: () => widget.onSelectItem(iid),
                            child: tile,
                          ),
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
