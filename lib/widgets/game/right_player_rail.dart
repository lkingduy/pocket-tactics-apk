import 'package:material_ui/material_ui.dart';
import '../../data/items_data.dart';
import '../../models/combat_state.dart';
import '../../models/item.dart';
import '../../models/match_state.dart';
import '../../models/player_state.dart';
import '../../models/set_definition.dart';
import '../pixel_widgets.dart';
import 'trait_icon.dart';

enum RightDrawerMode { none, items, damage }

/// Compact right-side TFT avatar HP strip + toggle buttons for collapsible
/// Item Shelf & Damage Meter drawers so the hex board stays large & clear.
class RightPlayerRail extends StatefulWidget {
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
  State<RightPlayerRail> createState() => _RightPlayerRailState();
}

class _RightPlayerRailState extends State<RightPlayerRail> {
  String? _recipeCompId;
  int? _recipeCompIdx;

  String? get _activeRecipeCompId {
    if (widget.drawerMode != RightDrawerMode.items) return null;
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
    final human = widget.human;
    final match = widget.match;
    final viewedPlayer = widget.viewedPlayer;
    final drawerMode = widget.drawerMode;
    final itemCount = human.itemBag.length;
    final legacyConsumables =
        human.duplicators + human.removers + human.reforgers;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (drawerMode != RightDrawerMode.none) _buildDrawer(context),
        // Floating large touch buttons placed to the left of the HP strip
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 6, right: 6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _floatingActionBtn(
                  key: const Key('btn_item_shelf'),
                  icon: Icons.backpack_outlined,
                  label: 'KỆ ĐỒ',
                  badge: itemCount > 0 ? '$itemCount' : null,
                  subBadge: legacyConsumables > 0 ? '+$legacyConsumables' : null,
                  active: drawerMode == RightDrawerMode.items,
                  color: PixelTheme.gold,
                  onTap: () {
                    _clearRecipeView();
                    widget.onToggleDrawer(
                      drawerMode == RightDrawerMode.items
                          ? RightDrawerMode.none
                          : RightDrawerMode.items,
                    );
                  },
                ),
                const SizedBox(height: 8),
                _floatingActionBtn(
                  key: const Key('btn_damage_meter'),
                  icon: Icons.bar_chart_rounded,
                  label: 'SÁT THƯƠNG',
                  active: drawerMode == RightDrawerMode.damage,
                  color: PixelTheme.cyan,
                  onTap: () {
                    _clearRecipeView();
                    widget.onToggleDrawer(
                      drawerMode == RightDrawerMode.damage
                          ? RightDrawerMode.none
                          : RightDrawerMode.damage,
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        // Compact Player Avatar HP Strip (gets full vertical height!)
        Container(
          width: 56,
          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [Color(0xCF0D1422), Color(0xDF070A12)],
            ),
            border: Border(left: BorderSide(color: Color(0xFF475569), width: 1.0)),
          ),
          child: ListView.separated(
            itemCount: match.rankedPlayers.length,
            separatorBuilder: (_, _) => const SizedBox(height: 3.5),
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
              final borderCol = p.isHuman
                  ? PixelTheme.gold
                  : isCurrentOpp
                      ? PixelTheme.red
                      : isViewed
                          ? PixelTheme.cyan
                          : PixelTheme.border;
              final baseCol = p.lastHpDelta < 0
                  ? const Color(0xFF5A1616)
                  : isViewed
                      ? const Color(0xFF10344A)
                      : const Color(0xE0162033);

              return Tooltip(
                message: '${p.name}: ${p.hp} HP',
                child: InkWell(
                  onTap: () => widget.onScout(p.id),
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 1.5),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 2, vertical: 2),
                    decoration: PixelTheme.raised25D(
                      base: baseCol,
                      borderColor: borderCol,
                      radius: 6,
                      borderWidth: (p.isHuman || isViewed || isCurrentOpp) ? 1.6 : 0.9,
                      depth: (p.isHuman || isViewed || isCurrentOpp) ? 2.2 : 1.5,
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
    );
  }

  Widget _floatingActionBtn({
    Key? key,
    required IconData icon,
    required String label,
    String? badge,
    String? subBadge,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    final baseCol = active
        ? Color.lerp(color, const Color(0xFF0E1624), 0.62)!
        : const Color(0xE8131E32);
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        width: 68,
        height: 48,
        margin: const EdgeInsets.only(bottom: 3),
        decoration: PixelTheme.raised25D(
          base: baseCol,
          borderColor: active ? color : color.withValues(alpha: 0.62),
          radius: 10,
          borderWidth: active ? 2.0 : 1.3,
          depth: active ? 2.0 : 3.5,
          glowColor: active ? color : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned(
              top: 1.5,
              left: 10,
              right: 10,
              child: IgnorePointer(
                child: Container(
                  height: 1.2,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(1),
                    color: const Color(0x48FFFFFF),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: active ? color : PixelTheme.textPrimary,
                  ),
                  const SizedBox(height: 1),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: active ? color : PixelTheme.textPrimary,
                      fontSize: 8.6,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.1,
                    ),
                  ),
                ],
              ),
            ),
            if (badge != null)
              Positioned(
                top: 2,
                right: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                  decoration: PixelTheme.raised25D(
                    base: color,
                    borderColor: Color.lerp(color, Colors.white, 0.45)!,
                    radius: 7,
                    borderWidth: 0.8,
                    depth: 1.5,
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            if (subBadge != null)
              Positioned(
                top: 2,
                left: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: PixelTheme.recessed25D(
                    base: const Color(0xCC0A0E17),
                    borderColor: PixelTheme.cyan,
                    radius: 5,
                    borderWidth: 0.7,
                  ),
                  child: Text(
                    subBadge,
                    style: const TextStyle(
                      color: PixelTheme.cyan,
                      fontSize: 7.2,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final isDamage = widget.drawerMode == RightDrawerMode.damage;
    final match = widget.match;
    final opponentName = match.isPvERound
        ? (match.currentPvEName ?? 'Quái PvE')
        : (match.findPlayer(match.currentOpponentId ?? '')?.name ?? 'Đối phương');
    final recipeCompId = _activeRecipeCompId;
    final recipeBagIdx = _activeRecipeBagIdx;

    return Container(
      width: isDamage ? 224 : 176,
      padding: const EdgeInsets.all(6),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF5162034), Color(0xF50B101C)],
        ),
        border: Border(
          left: BorderSide(color: PixelTheme.gold, width: 1.6),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0xAA000000),
            offset: Offset(-4, 0),
            blurRadius: 10,
          ),
        ],
      ),
      child: widget.drawerMode == RightDrawerMode.items
          ? (recipeCompId != null
              ? _ComponentRecipesPanel(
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
                    widget.onToggleDrawer(RightDrawerMode.none);
                  },
                )
              : _ItemsDrawer(
                  set: widget.set,
                  human: widget.human,
                  selectedItemId: widget.selectedItemId,
                  gamepadItemsActive: widget.gamepadItemsActive,
                  itemCursor: widget.itemCursor,
                  onClose: () {
                    _clearRecipeView();
                    widget.onToggleDrawer(RightDrawerMode.none);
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
                ))
          : _DamageDrawer(
              damageEntries: widget.damageEntries,
              opponentName: opponentName,
              onClose: () => widget.onToggleDrawer(RightDrawerMode.none),
            ),
    );
  }
}

class _DamageDrawer extends StatefulWidget {
  final List<DamageMeterEntry> damageEntries;
  final String opponentName;
  final VoidCallback onClose;

  const _DamageDrawer({
    required this.damageEntries,
    required this.opponentName,
    required this.onClose,
  });

  @override
  State<_DamageDrawer> createState() => _DamageDrawerState();
}

class _DamageDrawerState extends State<_DamageDrawer> {
  // 'both', 'player', 'enemy'
  String _teamFilter = 'both';
  // 'damage', 'blocked', 'healed'
  String _metric = 'damage';

  double _valueOf(DamageMeterEntry e) => switch (_metric) {
        'blocked' => e.blocked,
        'healed' => e.healed,
        _ => e.totalDamage,
      };

  Color _starColor(int star) => switch (star) {
        4 => PixelTheme.cyan,
        3 => PixelTheme.gold,
        2 => const Color(0xFFE2E8F0),
        _ => const Color(0xFFD97706),
      };

  @override
  Widget build(BuildContext context) {
    final pEntries = widget.damageEntries.where((e) => e.team == 0).toList()
      ..sort((a, b) => _valueOf(b).compareTo(_valueOf(a)));
    final eEntries = widget.damageEntries.where((e) => e.team == 1).toList()
      ..sort((a, b) => _valueOf(b).compareTo(_valueOf(a)));

    final pTotal = pEntries.fold<double>(0, (s, e) => s + _valueOf(e));
    final eTotal = eEntries.fold<double>(0, (s, e) => s + _valueOf(e));
    final sumTotal = (pTotal + eTotal) <= 0 ? 1.0 : (pTotal + eTotal);

    final visible = switch (_teamFilter) {
      'player' => pEntries,
      'enemy' => eEntries,
      _ => [...pEntries, ...eEntries],
    };
    final maxVal = visible.fold<double>(1, (m, e) => _valueOf(e) > m ? _valueOf(e) : m);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Row(
          children: [
            const Icon(Icons.bar_chart_rounded, color: PixelTheme.cyan, size: 15),
            const SizedBox(width: 4),
            const Text(
              'SÁT THƯƠNG',
              style: TextStyle(
                color: PixelTheme.cyan,
                fontSize: 10.8,
                fontWeight: FontWeight.w900,
              ),
            ),
            const Spacer(),
            InkWell(
              onTap: widget.onClose,
              borderRadius: BorderRadius.circular(4),
              child: const Padding(
                padding: EdgeInsets.all(3),
                child: Icon(Icons.close, color: Colors.white70, size: 16),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        // Tug-of-war team total comparison bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
          decoration: BoxDecoration(
            color: PixelTheme.bg,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: PixelTheme.border, width: 0.9),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Text(
                    'Bạn ${pTotal.round()}',
                    style: const TextStyle(
                      color: Color(0xFF38BDF8),
                      fontSize: 9.2,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    child: Text(
                      '${eTotal.round()} ${widget.opponentName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        color: Color(0xFFF87171),
                        fontSize: 9.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: SizedBox(
                  height: 6,
                  child: Row(
                    children: [
                      Expanded(
                        flex: ((pTotal / sumTotal) * 100).round().clamp(1, 99),
                        child: Container(color: const Color(0xFF38BDF8)),
                      ),
                      Expanded(
                        flex: ((eTotal / sumTotal) * 100).round().clamp(1, 99),
                        child: Container(color: const Color(0xFFEF4444)),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        // Team Filter tabs
        Row(
          children: [
            _filterChip(
              key: const Key('dmg_tab_both'),
              label: 'Cả 2',
              active: _teamFilter == 'both',
              color: PixelTheme.gold,
              onTap: () => setState(() => _teamFilter = 'both'),
            ),
            const SizedBox(width: 3),
            _filterChip(
              key: const Key('dmg_tab_player'),
              label: 'Đội mình',
              active: _teamFilter == 'player',
              color: PixelTheme.cyan,
              onTap: () => setState(() => _teamFilter = 'player'),
            ),
            const SizedBox(width: 3),
            _filterChip(
              key: const Key('dmg_tab_enemy'),
              label: 'Đối phương',
              active: _teamFilter == 'enemy',
              color: PixelTheme.red,
              onTap: () => setState(() => _teamFilter = 'enemy'),
            ),
          ],
        ),
        const SizedBox(height: 3),
        // Metric switcher chips
        Row(
          children: [
            _filterChip(
              label: 'ST',
              active: _metric == 'damage',
              color: const Color(0xFFFB923C),
              onTap: () => setState(() => _metric = 'damage'),
            ),
            const SizedBox(width: 3),
            _filterChip(
              label: 'Chặn',
              active: _metric == 'blocked',
              color: const Color(0xFF94A3B8),
              onTap: () => setState(() => _metric = 'blocked'),
            ),
            const SizedBox(width: 3),
            _filterChip(
              label: 'Hồi',
              active: _metric == 'healed',
              color: PixelTheme.green,
              onTap: () => setState(() => _metric = 'healed'),
            ),
          ],
        ),
        const SizedBox(height: 4),
        // Entry list
        Expanded(
          child: visible.isEmpty
              ? const Center(
                  child: Text(
                    'Chưa có dữ liệu\ngiao tranh',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: PixelTheme.textMuted, fontSize: 10.5),
                  ),
                )
              : ListView(
                  children: [
                    if (_teamFilter == 'both' || _teamFilter == 'player') ...[
                      if (_teamFilter == 'both')
                        _sectionHeader('ĐỘI BẠN', const Color(0xFF38BDF8), pEntries.length),
                      for (final e in pEntries) ...[
                        _entryRow(e, maxVal, isEnemy: false),
                        const SizedBox(height: 3),
                      ],
                    ],
                    if (_teamFilter == 'both' && eEntries.isNotEmpty)
                      const SizedBox(height: 4),
                    if (_teamFilter == 'both' || _teamFilter == 'enemy') ...[
                      if (_teamFilter == 'both')
                        _sectionHeader(
                          'ĐỐI PHƯƠNG • ${widget.opponentName}',
                          const Color(0xFFF87171),
                          eEntries.length,
                        ),
                      for (final e in eEntries) ...[
                        _entryRow(e, maxVal, isEnemy: true),
                        const SizedBox(height: 3),
                      ],
                    ],
                  ],
                ),
        ),
        if (_metric == 'damage') ...[
          const SizedBox(height: 3),
          const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(color: Color(0xFFFB923C), label: 'VL'),
              SizedBox(width: 7),
              _LegendDot(color: Color(0xFF38BDF8), label: 'Phép'),
              SizedBox(width: 7),
              _LegendDot(color: Colors.white, label: 'Chuẩn'),
            ],
          ),
        ],
      ],
    );
  }

  Widget _filterChip({
    Key? key,
    required String label,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        key: key,
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Container(
          margin: const EdgeInsets.only(bottom: 1.5),
          padding: const EdgeInsets.symmetric(vertical: 3),
          alignment: Alignment.center,
          decoration: active
              ? PixelTheme.raised25D(
                  base: Color.lerp(color, const Color(0xFF0A0E17), 0.65)!,
                  borderColor: color,
                  radius: 5,
                  borderWidth: 1.3,
                  depth: 1.8,
                )
              : PixelTheme.recessed25D(radius: 5, borderWidth: 0.8),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: active ? color : PixelTheme.textMuted,
              fontSize: 8.6,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionHeader(String title, Color color, int count) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 2, top: 1),
      child: Row(
        children: [
          Container(width: 3, height: 10, color: color),
          const SizedBox(width: 4),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 8.8,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              color: color.withValues(alpha: 0.8),
              fontSize: 8.5,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _entryRow(DamageMeterEntry e, double maxVal, {required bool isEnemy}) {
    final val = _valueOf(e);
    final accentBorder = isEnemy
        ? const Color(0x66EF4444)
        : const Color(0x6638BDF8);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
      decoration: BoxDecoration(
        color: isEnemy ? const Color(0xFF1A1116) : PixelTheme.bg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: accentBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                '★' * e.starLevel,
                style: TextStyle(
                  color: _starColor(e.starLevel),
                  fontSize: 7.8,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  e.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: PixelTheme.textPrimary,
                    fontSize: 9.2,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Text(
                '${val.round()}',
                style: TextStyle(
                  color: isEnemy ? const Color(0xFFFCA5A5) : PixelTheme.gold,
                  fontSize: 9.2,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          LayoutBuilder(
            builder: (_, bc) => Container(
              height: 5.5,
              color: const Color(0xFF0A0E17),
              child: _metric == 'damage'
                  ? Row(
                      children: [
                        if (e.physDamage > 0)
                          Container(
                            width: bc.maxWidth * (e.physDamage / maxVal).clamp(0.0, 1.0),
                            color: const Color(0xFFFB923C),
                          ),
                        if (e.magicDamage > 0)
                          Container(
                            width: bc.maxWidth * (e.magicDamage / maxVal).clamp(0.0, 1.0),
                            color: const Color(0xFF38BDF8),
                          ),
                        if (e.trueDamage > 0)
                          Container(
                            width: bc.maxWidth * (e.trueDamage / maxVal).clamp(0.0, 1.0),
                            color: Colors.white,
                          ),
                      ],
                    )
                  : Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: bc.maxWidth * (val / maxVal).clamp(0.0, 1.0),
                        color: _metric == 'blocked'
                            ? const Color(0xFF94A3B8)
                            : PixelTheme.green,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(1.5)),
        ),
        const SizedBox(width: 2.5),
        Text(
          label,
          style: const TextStyle(
            color: PixelTheme.textMuted,
            fontSize: 8.2,
            fontWeight: FontWeight.w700,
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
  final void Function(String componentId, int bagIndex) onOpenComponentRecipes;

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
    required this.onOpenComponentRecipes,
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
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PixelTheme.green,
                        fontSize: 9.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      selDesc,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: PixelTheme.textMuted,
                        fontSize: 7.5,
                      ),
                    ),
                  ],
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
/// players inspect recipes and 1-tap quick combine!
class _ComponentRecipesPanel extends StatelessWidget {
  final SetDefinition set;
  final PlayerState human;
  final String componentId;
  final int? sourceBagIndex;
  final void Function(int fromIdx, int toIdx) onQuickCombine;
  final VoidCallback onBack;
  final VoidCallback onClose;

  const _ComponentRecipesPanel({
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
                            Text(
                              desc,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: PixelTheme.textMuted,
                                fontSize: 7.1,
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
