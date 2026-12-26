import 'package:material_ui/material_ui.dart';
import '../../data/items_data.dart';
import '../../engine/synergy_calculator.dart';
import '../../engine/trait_mechanics.dart';
import '../../models/item.dart';
import '../../models/player_state.dart';
import '../../models/set_definition.dart';
import '../pixel_widgets.dart';
import 'augment_bar.dart';
import 'item_shelf_drawer.dart';
import 'trait_icon.dart';

enum LeftRailTab { traits, items }

/// Merged TFT Mobile left rail combining active Traits, the dedicated Augment bar,
/// and the Item Shelf drawer under a compact 2-tab bar right below the top HUD.
class LeftTftRail extends StatefulWidget {
  final List<ActiveTrait> traits;
  final void Function(ActiveTrait activeTrait) onTraitTap;
  final LeftRailTab activeTab;
  final void Function(LeftRailTab tab) onSelectTab;
  final SetDefinition set;
  final PlayerState human;
  final PlayerState? viewedPlayer;
  final PlayerState? opponentPlayer;
  final bool isCombat;
  final bool isScouting;
  final Widget? charmOfferBanner;
  final String? selectedItemId;
  final bool gamepadItemsActive;
  final int itemCursor;
  final void Function(String itemId) onSelectItem;
  final void Function(BagItemDragData data) onItemDragStart;
  final VoidCallback onItemDragEnd;
  final void Function(int fromIndex, int toIndex) onCombineBagItems;
  final VoidCallback onOpenRecipes;

  const LeftTftRail({
    super.key,
    required this.traits,
    required this.onTraitTap,
    required this.activeTab,
    required this.onSelectTab,
    required this.set,
    required this.human,
    this.viewedPlayer,
    this.opponentPlayer,
    this.isCombat = false,
    this.isScouting = false,
    this.charmOfferBanner,
    required this.selectedItemId,
    required this.gamepadItemsActive,
    required this.itemCursor,
    required this.onSelectItem,
    required this.onItemDragStart,
    required this.onItemDragEnd,
    required this.onCombineBagItems,
    required this.onOpenRecipes,
  });

  @override
  State<LeftTftRail> createState() => _LeftTftRailState();
}

class _LeftTftRailState extends State<LeftTftRail> {
  String? _recipeCompId;
  int? _recipeCompIdx;

  String? get _activeRecipeCompId {
    if (widget.activeTab != LeftRailTab.items) return null;
    final cid = _recipeCompId;
    if (cid == null) return null;
    if (!(ItemsData.byId(cid)?.isComponent ?? false)) return null;
    if (!widget.human.itemBag.contains(cid)) return null;
    return cid;
  }

  int? get _activeRecipeBagIdx {
    final cid = _activeRecipeCompId;
    if (cid == null) return null;
    if (_recipeCompIdx != null &&
        _recipeCompIdx! < widget.human.itemBag.length &&
        widget.human.itemBag[_recipeCompIdx!] == cid) {
      return _recipeCompIdx;
    }
    final found = widget.human.itemBag.indexOf(cid);
    return found >= 0 ? found : null;
  }

  void _clearRecipeView() {
    if (_recipeCompId != null || _recipeCompIdx != null) {
      setState(() {
        _recipeCompId = null;
        _recipeCompIdx = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isItems = widget.activeTab == LeftRailTab.items;
    final itemCount = widget.human.itemBag.length;
    final legacyConsumables = widget.human.duplicators +
        widget.human.removers +
        widget.human.reforgers;
    final recipeCompId = _activeRecipeCompId;
    final recipeBagIdx = _activeRecipeBagIdx;
    final railWidth = isItems ? 178.0 : 106.0;

    return SizedBox(
      width: railWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Compact 2-tab header: TỘC/HỆ | KỆ ĐỒ
          Row(
            children: [
              Expanded(
                child: _buildTabButton(
                  key: const Key('tab_traits'),
                  icon: Icons.hexagon_outlined,
                  label: 'TỘC/HỆ',
                  active: !isItems,
                  color: PixelTheme.tftGoldBright,
                  onTap: () {
                    _clearRecipeView();
                    widget.onSelectTab(LeftRailTab.traits);
                  },
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: _buildTabButton(
                  key: const Key('btn_item_shelf'),
                  icon: Icons.backpack_outlined,
                  label: 'KỆ ĐỒ',
                  badge: itemCount > 0 ? '$itemCount' : null,
                  subBadge: legacyConsumables > 0 ? '+$legacyConsumables' : null,
                  active: isItems,
                  color: PixelTheme.tftGold,
                  onTap: () {
                    _clearRecipeView();
                    widget.onSelectTab(
                      isItems ? LeftRailTab.traits : LeftRailTab.items,
                    );
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          if (widget.set.features.hasAugments ||
              (widget.viewedPlayer ?? widget.human).augmentIds.isNotEmpty) ...[
            TftAugmentBar(
              key: const Key('player_augment_bar'),
              player: widget.viewedPlayer ?? widget.human,
              opponent: widget.opponentPlayer,
              isCombat: widget.isCombat,
              showEmptySlots: widget.set.features.hasAugments,
              embedded: true,
              isScouting: widget.isScouting,
            ),
            const SizedBox(height: 3),
          ],
          if (widget.charmOfferBanner != null) ...[
            widget.charmOfferBanner!,
            const SizedBox(height: 3),
          ],
          Expanded(
            child: isItems
                ? Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xF20B0F17),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: PixelTheme.tftGold,
                        width: 1.3,
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0xB3000000),
                          offset: Offset(4, 2),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                    child: recipeCompId != null
                        ? ComponentRecipesPanel(
                            set: widget.set,
                            human: widget.human,
                            componentId: recipeCompId,
                            sourceBagIndex: recipeBagIdx,
                            onQuickCombine: (fromIdx, toIdx) {
                              widget.onCombineBagItems(fromIdx, toIdx);
                              _clearRecipeView();
                            },
                            onBack: _clearRecipeView,
                            onClose: () {
                              _clearRecipeView();
                              widget.onSelectTab(LeftRailTab.traits);
                            },
                          )
                        : ItemsDrawer(
                            set: widget.set,
                            human: widget.human,
                            selectedItemId: widget.selectedItemId,
                            gamepadItemsActive: widget.gamepadItemsActive,
                            itemCursor: widget.itemCursor,
                            onClose: () {
                              _clearRecipeView();
                              widget.onSelectTab(LeftRailTab.traits);
                            },
                            onOpenRecipes: widget.onOpenRecipes,
                            onSelectItem: widget.onSelectItem,
                            onItemDragStart: widget.onItemDragStart,
                            onItemDragEnd: widget.onItemDragEnd,
                            onCombineBagItems: widget.onCombineBagItems,
                            onOpenComponentRecipes: (cid, bagIdx) {
                              setState(() {
                                _recipeCompId = cid;
                                _recipeCompIdx = bagIdx;
                              });
                            },
                          ),
                  )
                : TraitRail(
                    traits: widget.traits,
                    onTraitTap: widget.onTraitTap,
                    player: widget.viewedPlayer ?? widget.human,
                    set: widget.set,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabButton({
    Key? key,
    required IconData icon,
    required String label,
    String? badge,
    String? subBadge,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    final bgCol = active
        ? Color.lerp(color, const Color(0xFF0A0F18), 0.68)!
        : const Color(0xDD0B1019);

    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 29,
        decoration: BoxDecoration(
          color: bgCol,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: active ? color : PixelTheme.tftGoldDeep.withValues(alpha: 0.72),
            width: active ? 1.4 : 0.9,
          ),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: color.withValues(alpha: 0.28),
                    blurRadius: 6,
                  ),
                ]
              : const [
                  BoxShadow(
                    color: Color(0x66000000),
                    offset: Offset(0, 1.5),
                    blurRadius: 3,
                  ),
                ],
        ),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      icon,
                      size: 12.5,
                      color: active ? color : const Color(0xFFCBD5E1),
                    ),
                    const SizedBox(width: 2.5),
                    Text(
                      label,
                      maxLines: 1,
                      style: TextStyle(
                        color: active ? color : const Color(0xFFCBD5E1),
                        fontSize: 7.4,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (badge != null)
              Positioned(
                top: -4,
                right: -3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 0.5),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFACC15),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: const Color(0xFFFFF3B0),
                      width: 0.7,
                    ),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 7.4,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            if (subBadge != null)
              Positioned(
                top: -4,
                left: -3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 0.5),
                  decoration: BoxDecoration(
                    color: const Color(0xEE0A0E17),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: PixelTheme.cyan, width: 0.7),
                  ),
                  child: Text(
                    subBadge,
                    style: const TextStyle(
                      color: PixelTheme.cyan,
                      fontSize: 6.5,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// TFT-style left trait rail showing hexagonal icon badges, visible trait name,
/// tier breakpoints, and count. Tapping any trait opens the full Trait Detail popup.
class TraitRail extends StatelessWidget {
  final List<ActiveTrait> traits;
  final void Function(ActiveTrait activeTrait) onTraitTap;
  final PlayerState? player;
  final SetDefinition? set;

  const TraitRail({
    super.key,
    required this.traits,
    required this.onTraitTap,
    this.player,
    this.set,
  });

  static Color tierColor(String? tier) => switch (tier) {
        'prismatic' => const Color(0xFFD8B4FE),
        'gold' => const Color(0xFFE9C46A),
        'silver' => const Color(0xFFCBD5E1),
        'bronze' => const Color(0xFFD4884B),
        _ => const Color(0xFF7B8591),
      };

  static Color tierBadgeFill(String? tier) => switch (tier) {
        'prismatic' => const Color(0xFF6B21A8),
        'gold' => const Color(0xFF9C6D1F),
        'silver' => const Color(0xFF526072),
        'bronze' => const Color(0xFF7C4422),
        _ => const Color(0xFF141820),
      };

  @override
  Widget build(BuildContext context) {
    if (traits.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      width: 104,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
        itemCount: traits.length,
        separatorBuilder: (_, _) => const SizedBox(height: 3),
        itemBuilder: (_, idx) {
          final at = traits[idx];
          final active = at.isActive;
          final tc = tierColor(at.activeTier?.tier);
          final fillCol = tierBadgeFill(at.activeTier?.tier);
          final tracker = (player != null && set != null)
              ? TraitMechanics.getTraitTrackerInfo(
                  player!,
                  set!,
                  at.trait,
                  activeTrait: at,
                )
              : null;
          final showTracker =
              tracker != null && (active || tracker.currentValue > 0);

          final nextTierCount = at.trait.tiers
              .where((t) => t.count > at.count)
              .map((t) => t.count)
              .firstOrNull;
          final maxTierCount = at.trait.tiers.isNotEmpty
              ? at.trait.tiers.last.count
              : at.count;
          final targetCount = nextTierCount ?? maxTierCount;

          return Tooltip(
            message: showTracker
                ? '${at.trait.name} • ${tracker.badgeText}'
                : at.trait.name,
            child: InkWell(
              onTap: () => onTraitTap(at),
              borderRadius: BorderRadius.circular(5),
              child: SizedBox(
                height: 29,
                child: Stack(
                  alignment: Alignment.centerLeft,
                  children: [
                    // Dark translucent TFT obsidian ribbon starting under the hex crest
                    Positioned(
                      left: 12,
                      right: 0,
                      top: 1.5,
                      bottom: 1.5,
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(14, 1, 4, 1),
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0xDD11151E)
                              : const Color(0xB80B0E15),
                          borderRadius: const BorderRadius.only(
                            topRight: Radius.circular(5),
                            bottomRight: Radius.circular(5),
                          ),
                          border: Border.all(
                            color: showTracker
                                ? tracker.accentColor.withValues(alpha: 0.85)
                                : (active
                                    ? tc.withValues(alpha: 0.72)
                                    : const Color(0xFF333B48)),
                            width: active || showTracker ? 1.0 : 0.8,
                          ),
                          boxShadow: active
                              ? const [
                                  BoxShadow(
                                    color: Color(0x66000000),
                                    offset: Offset(0, 1.5),
                                    blurRadius: 3,
                                  ),
                                ]
                              : null,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              at.trait.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: active
                                    ? PixelTheme.tftGoldBright
                                    : const Color(0xFF94A3B8),
                                fontSize: 8.6,
                                fontWeight: FontWeight.w800,
                                height: 1.05,
                              ),
                            ),
                            Row(
                              children: [
                                Text(
                                  '${at.count}/$targetCount',
                                  style: TextStyle(
                                    color: active
                                        ? tc
                                        : const Color(0xFFCBD5E1),
                                    fontSize: 8.0,
                                    fontWeight: FontWeight.w900,
                                    height: 1.05,
                                  ),
                                ),
                                if (showTracker) ...[
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Align(
                                      alignment: Alignment.centerRight,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                          vertical: 0.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: tracker.accentColor
                                              .withValues(alpha: 0.22),
                                          borderRadius:
                                              BorderRadius.circular(3.5),
                                          border: Border.all(
                                            color: tracker.accentColor
                                                .withValues(alpha: 0.8),
                                            width: 0.65,
                                          ),
                                        ),
                                        child: Text(
                                          tracker.badgeText,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: tracker.accentColor,
                                            fontSize: 6.4,
                                            fontWeight: FontWeight.w900,
                                            height: 1.0,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ] else if (at.trait.tiers.length > 1) ...[
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      at.trait.tiers
                                          .map((t) => '${t.count}')
                                          .join('›'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: active
                                            ? const Color(0x99F0E6D2)
                                            : const Color(0xFF64748B),
                                        fontSize: 6.9,
                                        fontWeight: FontWeight.w700,
                                        height: 1.05,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Metallic hexagonal TFT emblem badge overlapping left edge of ribbon
                    TraitIcon(
                      trait: at.trait,
                      size: 24,
                      tint: active
                          ? const Color(0xFFFDF6E3)
                          : const Color(0xFF94A3B8),
                      showHexFrame: true,
                      frameFill: fillCol,
                      frameColor: active ? tc : const Color(0xFF475569),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Convenience helper for opening trait details from anywhere using TraitDefinition.
void openTraitById({
  required BuildContext context,
  required SetDefinition set,
  required String traitId,
  required void Function(TraitDefinition trait) onOpen,
}) {
  final t = set.getTrait(traitId);
  if (t != null) onOpen(t);
}
