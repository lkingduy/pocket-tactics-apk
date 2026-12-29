import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../data/augments_data.dart';
import '../data/items_data.dart';
import '../models/match_history.dart';
import '../models/set_definition.dart';
import '../services/match_history_store.dart';
import '../widgets/game/trait_icon.dart';
import '../widgets/pixel_widgets.dart';

/// Offline TFT-style Match History overview screen.
/// Retains up to 20 most recent matches per season with expandable 8-player lobbies.
class MatchHistoryScreen extends StatefulWidget {
  final List<SetDefinition> sets;
  final String? initialSetId;

  const MatchHistoryScreen({
    super.key,
    required this.sets,
    this.initialSetId,
  });

  @override
  State<MatchHistoryScreen> createState() => _MatchHistoryScreenState();
}

class _MatchHistoryScreenState extends State<MatchHistoryScreen> {
  late String _selectedSetId;
  Map<String, int> _counts = {};
  List<MatchHistoryEntry> _entries = [];
  String? _expandedMatchId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _selectedSetId = widget.initialSetId ??
        (widget.sets.isNotEmpty ? widget.sets.first.id : 'set_01_classic');
    _loadAll();
  }

  @override
  void didUpdateWidget(covariant MatchHistoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSetId != null &&
        widget.initialSetId != oldWidget.initialSetId) {
      _selectSet(widget.initialSetId!);
    }
  }

  Future<void> _loadAll() async {
    final counts = <String, int>{};
    for (final s in widget.sets) {
      counts[s.id] = await MatchHistoryStore.countForSet(s.id);
    }
    final entries = await MatchHistoryStore.loadForSet(_selectedSetId);
    if (!mounted) return;
    setState(() {
      _counts = counts;
      _entries = entries;
      _loading = false;
    });
  }

  Future<void> _selectSet(String setId) async {
    if (_selectedSetId == setId) return;
    setState(() {
      _selectedSetId = setId;
      _expandedMatchId = null;
      _loading = true;
    });
    final entries = await MatchHistoryStore.loadForSet(setId);
    final count = entries.length;
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _counts[setId] = count;
      _loading = false;
    });
  }

  SetDefinition? get _selectedSet =>
      widget.sets.where((s) => s.id == _selectedSetId).firstOrNull ??
      (widget.sets.isNotEmpty ? widget.sets.first : null);

  Color _placementColor(int placement) => switch (placement) {
        1 => const Color(0xFFFACC15),
        2 || 3 || 4 => const Color(0xFF38BDF8),
        _ => const Color(0xFF64748B),
      };

  Color _traitTierColor(String tier) => switch (tier) {
        'prismatic' => const Color(0xFFE879F9),
        'gold' => const Color(0xFFFACC15),
        'silver' => const Color(0xFFCBD5E1),
        _ => const Color(0xFFB4693E),
      };

  @override
  Widget build(BuildContext context) {
    final setDef = _selectedSet;
    final avgPlace = _entries.isEmpty
        ? 0.0
        : _entries.fold<int>(0, (s, e) => s + e.placement) / _entries.length;
    final top4Count = _entries.where((e) => e.placement <= 4).length;
    final winCount = _entries.where((e) => e.placement == 1).length;
    final top4Pct = _entries.isEmpty ? 0 : ((top4Count * 100) / _entries.length).round();

    return Scaffold(
      backgroundColor: PixelTheme.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Top App Bar
              Row(
                children: [
                  PixelButton(
                    label: 'Quay lại',
                    icon: Icons.arrow_back_rounded,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    fontSize: 10.5,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'LỊCH SỬ ĐẤU',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: PixelTheme.gold,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFF131D30),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: PixelTheme.border),
                    ),
                    child: Text(
                      '${_entries.length}/${MatchHistoryStore.maxEntriesPerSeason} trận',
                      style: const TextStyle(
                        color: PixelTheme.cyan,
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),

              // 2. 19-Season Horizontal Filter Strip
              if (widget.sets.isNotEmpty)
                SizedBox(
                  height: 30,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.sets.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 5),
                    itemBuilder: (_, idx) {
                      final s = widget.sets[idx];
                      final isSel = s.id == _selectedSetId;
                      final cnt = _counts[s.id] ?? 0;
                      return InkWell(
                        onTap: () => _selectSet(s.id),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: isSel
                              ? PixelTheme.raised25D(
                                  base: Color.lerp(s.primaryColor, const Color(0xFF0A0E17), 0.72)!,
                                  borderColor: s.primaryColor,
                                  borderWidth: 1.6,
                                  radius: 6,
                                  depth: 2.0,
                                )
                              : PixelTheme.recessed25D(radius: 6, borderWidth: 0.9),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: s.primaryColor,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'M${s.seasonNumber}',
                                style: TextStyle(
                                  color: isSel ? PixelTheme.textPrimary : PixelTheme.textMuted,
                                  fontSize: 9.8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              if (cnt > 0) ...[
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                                  decoration: BoxDecoration(
                                    color: PixelTheme.cyan.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '$cnt',
                                    style: const TextStyle(
                                      color: PixelTheme.cyan,
                                      fontSize: 8.2,
                                      fontWeight: FontWeight.w900,
                                      fontFeatures: [FontFeature.tabularFigures()],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              const SizedBox(height: 6),

              // 3. Season Summary Strip
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: PixelTheme.raised25D(
                  base: PixelTheme.panel,
                  borderColor: (setDef?.primaryColor ?? PixelTheme.gold).withValues(alpha: 0.7),
                  borderWidth: 1.4,
                  radius: 8,
                  depth: 2.2,
                ),
                child: Row(
                  children: [
                    // Selected Season Badge & Mechanic
                    Expanded(
                      flex: 5,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: (setDef?.primaryColor ?? PixelTheme.gold)
                                  .withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: setDef?.primaryColor ?? PixelTheme.gold,
                                width: 1.3,
                              ),
                            ),
                            child: Text(
                              setDef?.mechanic.shortBadge ?? 'TFT',
                              style: TextStyle(
                                color: setDef?.primaryColor ?? PixelTheme.gold,
                                fontSize: 10,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  setDef?.name ?? _selectedSetId,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: PixelTheme.textPrimary,
                                    fontSize: 10.6,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  '${setDef?.champions.length ?? 0} tướng • ${setDef?.traits.length ?? 0} tộc/hệ',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: PixelTheme.textMuted,
                                    fontSize: 8.8,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Summary metrics
                    _summaryMetric(
                      'Trận',
                      '${_entries.length}/20',
                      PixelTheme.textPrimary,
                    ),
                    const SizedBox(width: 10),
                    _summaryMetric(
                      'Hạng TB',
                      _entries.isEmpty ? '-' : avgPlace.toStringAsFixed(2),
                      PixelTheme.cyan,
                    ),
                    const SizedBox(width: 10),
                    _summaryMetric(
                      'Top 4',
                      '$top4Pct%',
                      PixelTheme.green,
                    ),
                    const SizedBox(width: 10),
                    _summaryMetric(
                      'Top 1',
                      '$winCount',
                      PixelTheme.gold,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),

              // 4. Match History List / Empty State
              Expanded(
                child: _loading
                    ? const Center(
                        child: CircularProgressIndicator(color: PixelTheme.gold),
                      )
                    : _entries.isEmpty
                        ? Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),
                              decoration: PixelTheme.recessed25D(radius: 10),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.history_toggle_off_rounded,
                                    color: PixelTheme.textMuted,
                                    size: 36,
                                  ),
                                  const SizedBox(height: 8),
                                  const Text(
                                    'Chưa có trận đấu nào ở mùa này',
                                    style: TextStyle(
                                      color: PixelTheme.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  const Text(
                                    'Hoàn thành trận xếp hạng để lưu tối đa 20 trận gần nhất.',
                                    style: TextStyle(
                                      color: PixelTheme.textMuted,
                                      fontSize: 10.5,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  PixelButton(
                                    label: 'Quay lại chọn mùa',
                                    icon: Icons.play_arrow_rounded,
                                    color: PixelTheme.gold,
                                    textColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 7,
                                    ),
                                    fontSize: 11,
                                    onPressed: () => Navigator.of(context).pop(),
                                  ),
                                ],
                              ),
                            ),
                          )
                        : ListView.separated(
                            itemCount: _entries.length,
                            separatorBuilder: (_, _) => const SizedBox(height: 6),
                            itemBuilder: (_, idx) {
                              final entry = _entries[idx];
                              final expanded = _expandedMatchId == entry.matchId;
                              return _buildMatchRow(entry, setDef, expanded);
                            },
                          ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summaryMetric(String label, String value, Color color) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: PixelTheme.textMuted,
            fontSize: 8.4,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 11.2,
            fontWeight: FontWeight.w900,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildMatchRow(
    MatchHistoryEntry entry,
    SetDefinition? setDef,
    bool expanded,
  ) {
    final accent = _placementColor(entry.placement);
    final sortedTraits = List<MatchTraitSnapshot>.from(entry.activeTraits)
      ..sort((a, b) {
        final byTier = b.tierIndex.compareTo(a.tierIndex);
        if (byTier != 0) return byTier;
        return b.count.compareTo(a.count);
      });

    return Container(
      decoration: PixelTheme.raised25D(
        base: PixelTheme.panel,
        borderColor: expanded ? accent : PixelTheme.border,
        borderWidth: expanded ? 1.5 : 1.0,
        radius: 8,
        depth: 2.0,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () {
              setState(() {
                _expandedMatchId = expanded ? null : entry.matchId;
              });
            },
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 4px left placement accent bar
                  Container(width: 4, color: accent),
                  // Left summary column
                  Container(
                    width: 102,
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                    color: const Color(0xFF0E1524),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Row(
                          children: [
                            Text(
                              '#${entry.placement}',
                              style: TextStyle(
                                color: accent,
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                entry.placement <= 4 ? 'TOP 4' : 'HẠNG ${entry.placement}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 9.0,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1),
                          decoration: BoxDecoration(
                            color: entry.difficultyTier.color.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(3.5),
                            border: Border.all(
                              color: entry.difficultyTier.borderColor.withValues(alpha: 0.72),
                              width: 0.7,
                            ),
                          ),
                          child: Text(
                            entry.difficultyLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: entry.difficultyTier.color,
                              fontSize: 8.2,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${entry.stageReached} • ${entry.formattedDuration}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: PixelTheme.textMuted,
                            fontSize: 8.2,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // Center Final Board
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            for (final u in entry.finalBoard)
                              _buildBoardUnitTile(
                                u,
                                setDef,
                                onTap: () => _showHistoryUnitDialog(
                                  u,
                                  setDef,
                                  'Bạn',
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Right Traits + Augments + expand chevron
                  Container(
                    width: 152,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                    color: const Color(0xFF0C1320),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (sortedTraits.isNotEmpty)
                                Wrap(
                                  spacing: 3,
                                  runSpacing: 2,
                                  children: [
                                    for (final t in sortedTraits.take(4))
                                      _buildMiniTraitChip(t, setDef),
                                  ],
                                ),
                              if (entry.augments.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Wrap(
                                  spacing: 3,
                                  runSpacing: 2,
                                  children: [
                                    for (final aid in entry.augments.take(3))
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 4,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF172338),
                                          borderRadius: BorderRadius.circular(3),
                                          border: Border.all(
                                            color: PixelTheme.border,
                                            width: 0.7,
                                          ),
                                        ),
                                        child: Text(
                                          AugmentsData.byId(aid)?.name ?? aid,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: PixelTheme.textMuted,
                                            fontSize: 7.4,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        Icon(
                          expanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          color: PixelTheme.textMuted,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Expandable 8-player lobby details
          if (expanded) _buildExpandedLobby(entry, setDef),
        ],
      ),
    );
  }

  Widget _buildBoardUnitTile(
    MatchUnitSnapshot u,
    SetDefinition? setDef, {
    bool compact = false,
    Key? tileKey,
    VoidCallback? onTap,
  }) {
    final champ = setDef?.getChampion(u.championId);
    final costCol = champ != null
        ? PixelTheme.costColor(champ.shopTier)
        : PixelTheme.border;
    final starCol = u.starLevel >= 4
        ? PixelTheme.cyan
        : (u.starLevel == 3
            ? PixelTheme.gold
            : (u.starLevel == 2
                ? const Color(0xFFE2E8F0)
                : const Color(0xFFD97706)));
    final tileW = compact ? 32.0 : 36.0;
    final boxSize = compact ? 26.0 : 32.0;
    final iconSize = compact ? 24.0 : 30.0;
    final itemSize = compact ? 9.0 : 10.5;
    final starFont = compact ? 6.6 : 7.2;

    final tile = SizedBox(
      key: tileKey,
      width: tileW,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '★' * u.starLevel.clamp(1, 4),
            maxLines: 1,
            style: TextStyle(
              color: starCol,
              fontSize: starFont,
              height: 0.95,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 1),
          SizedBox(
            width: tileW,
            height: boxSize + (u.itemIds.isNotEmpty ? 3.5 : 0.0),
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Container(
                  width: boxSize,
                  height: boxSize,
                  decoration: BoxDecoration(
                    color: PixelTheme.bg,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: u.isChosen ? PixelTheme.gold : costCol,
                      width: u.isChosen ? 1.5 : 1.0,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: champ != null
                      ? PixelUnitIcon(champion: champ, size: iconSize)
                      : Center(
                          child: Text(
                            u.championId.split('_').last.isNotEmpty
                                ? u.championId
                                    .split('_')
                                    .last
                                    .substring(0, 1)
                                    .toUpperCase()
                                : '?',
                            style: TextStyle(
                              color: PixelTheme.textMuted,
                              fontSize: compact ? 8.5 : 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                ),
                if (u.itemIds.isNotEmpty)
                  Positioned(
                    bottom: 0,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final iid in u.itemIds.take(3))
                          if (ItemsData.byId(iid) case final itemDef?)
                            Container(
                              width: itemSize,
                              height: itemSize,
                              margin: const EdgeInsets.symmetric(horizontal: 0.3),
                              decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(2),
                                border: Border.all(
                                  color: Colors.white54,
                                  width: 0.5,
                                ),
                              ),
                              child: PixelItemIcon(
                                item: itemDef,
                                size: itemSize - 1.0,
                              ),
                            )
                          else
                            Container(
                              width: itemSize,
                              height: itemSize,
                              margin: const EdgeInsets.symmetric(horizontal: 0.3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF334155),
                                borderRadius: BorderRadius.circular(2),
                                border: Border.all(
                                  color: Colors.white54,
                                  width: 0.5,
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  '?',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: compact ? 5.5 : 6.5,
                                    fontWeight: FontWeight.w900,
                                    height: 1.0,
                                  ),
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );

    return Padding(
      padding: EdgeInsets.only(right: compact ? 3 : 4),
      child: onTap != null
          ? InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(4),
              child: tile,
            )
          : tile,
    );
  }

  void _showHistoryUnitDialog(
    MatchUnitSnapshot u,
    SetDefinition? setDef,
    String ownerName,
  ) {
    final champ = setDef?.getChampion(u.championId);
    final starCol = u.starLevel >= 4
        ? PixelTheme.cyan
        : (u.starLevel == 3
            ? PixelTheme.gold
            : (u.starLevel == 2
                ? const Color(0xFFE2E8F0)
                : const Color(0xFFD97706)));
    final costCol = champ != null
        ? PixelTheme.costColor(champ.shopTier)
        : PixelTheme.border;
    final traitNames = champ == null
        ? const <String>[]
        : champ.traits
            .map((tid) => setDef?.getTrait(tid)?.name ?? tid)
            .toList();

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PixelTheme.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: u.isChosen ? PixelTheme.gold : costCol, width: 1.5),
        ),
        contentPadding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
        titlePadding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
        title: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: PixelTheme.bg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: u.isChosen ? PixelTheme.gold : costCol,
                  width: 1.6,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: champ != null
                  ? PixelUnitIcon(champion: champ, size: 40)
                  : const Center(
                      child: Icon(Icons.person, color: PixelTheme.textMuted),
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          champ?.name ?? u.championId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: PixelTheme.textPrimary,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '★' * u.starLevel.clamp(1, 4),
                        style: TextStyle(
                          color: starCol,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      Text(
                        'Người chơi: $ownerName',
                        style: const TextStyle(
                          color: PixelTheme.textMuted,
                          fontSize: 9.8,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (champ != null)
                        Text(
                          '${champ.cost}g',
                          style: TextStyle(
                            color: costCol,
                            fontSize: 9.8,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      if (u.isChosen)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                          decoration: BoxDecoration(
                            color: PixelTheme.gold.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(3),
                            border: Border.all(color: PixelTheme.gold, width: 0.7),
                          ),
                          child: const Text(
                            'Tinh Anh',
                            style: TextStyle(
                              color: PixelTheme.gold,
                              fontSize: 8.2,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340, maxHeight: 240),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (traitNames.isNotEmpty) ...[
                  Text(
                    'Tộc/Hệ: ${traitNames.join(' • ')}',
                    style: const TextStyle(
                      color: PixelTheme.cyan,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const Text(
                  'TRANG BỊ',
                  style: TextStyle(
                    color: PixelTheme.textMuted,
                    fontSize: 9,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 4),
                if (u.itemIds.isEmpty)
                  const Text(
                    'Không có trang bị',
                    style: TextStyle(
                      color: PixelTheme.textMuted,
                      fontSize: 10.5,
                      fontStyle: FontStyle.italic,
                    ),
                  )
                else
                  for (final iid in u.itemIds) ...[
                    Builder(
                      builder: (_) {
                        final def = ItemsData.byId(iid);
                        final displayName = setDef != null
                            ? ItemsData.displayNameFor(iid, setDef)
                            : (def?.name ?? iid);
                        final displayDesc = setDef != null
                            ? ItemsData.displayDescriptionFor(iid, setDef)
                            : (def?.description ?? '');
                        return Container(
                          margin: const EdgeInsets.only(bottom: 5),
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0E1524),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: PixelTheme.border, width: 0.8),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: Colors.black,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(color: Colors.white38, width: 0.7),
                                ),
                                child: def != null
                                    ? PixelItemIcon(item: def, size: 24)
                                    : const Center(
                                        child: Text(
                                          '?',
                                          style: TextStyle(color: Colors.white70),
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      displayName,
                                      style: const TextStyle(
                                        color: PixelTheme.gold,
                                        fontSize: 10.6,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    if (displayDesc.isNotEmpty)
                                      Text(
                                        displayDesc,
                                        style: const TextStyle(
                                          color: PixelTheme.textMuted,
                                          fontSize: 9.2,
                                          height: 1.25,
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
                  ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(
              'Đóng',
              style: TextStyle(
                color: PixelTheme.gold,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildMiniTraitChip(MatchTraitSnapshot t, SetDefinition? setDef) {
    final tr = setDef?.getTrait(t.traitId);
    final col = _traitTierColor(t.tier);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5),
      decoration: BoxDecoration(
        color: col.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: col.withValues(alpha: 0.65), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tr != null) TraitIcon(trait: tr, size: 10, tint: col),
          const SizedBox(width: 2),
          Text(
            '${t.count}',
            style: TextStyle(
              color: col,
              fontSize: 8.2,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExpandedLobby(MatchHistoryEntry entry, SetDefinition? setDef) {
    final sortedLobby = List<MatchPlayerSummary>.from(entry.lobbySummary)
      ..sort((a, b) => a.placement.compareTo(b.placement));
    final humanDamageUnits = entry.finalBoard
        .where((u) => u.totalDamage > 0)
        .toList()
      ..sort((a, b) => b.totalDamage.compareTo(a.totalDamage));
    final maxDmg = humanDamageUnits.isEmpty
        ? 1.0
        : max(1.0, humanDamageUnits.first.totalDamage);

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
      decoration: const BoxDecoration(
        color: Color(0xFF0A101B),
        border: Border(top: BorderSide(color: PixelTheme.border, width: 0.9)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'CHI TIẾT SẢNH ĐẤU (8 NGƯỜI CHƠI)',
            style: TextStyle(
              color: PixelTheme.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          for (final p in sortedLobby)
            Container(
              key: Key('lobby_player_${p.playerId}'),
              margin: const EdgeInsets.only(bottom: 4),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: p.isHuman
                    ? const Color(0x28FACC15)
                    : const Color(0xFF101829),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: p.isHuman
                      ? PixelTheme.gold
                      : PixelTheme.border.withValues(alpha: 0.5),
                  width: p.isHuman ? 1.1 : 0.7,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          '#${p.placement}',
                          style: TextStyle(
                            color: _placementColor(p.placement),
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      PixelTacticianIcon(tacticianId: p.tacticianId, size: 18),
                      const SizedBox(width: 5),
                      SizedBox(
                        width: 82,
                        child: Text(
                          p.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.isHuman
                                ? PixelTheme.gold
                                : PixelTheme.textPrimary,
                            fontSize: 9.8,
                            fontWeight:
                                p.isHuman ? FontWeight.w900 : FontWeight.w700,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 34,
                        child: Text(
                          'Lv.${p.level}',
                          style: const TextStyle(
                            color: PixelTheme.cyan,
                            fontSize: 8.8,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 44,
                        child: Text(
                          '${p.hpRemaining} HP',
                          style: const TextStyle(
                            color: PixelTheme.textMuted,
                            fontSize: 8.6,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final u in p.boardUnits)
                                _buildBoardUnitTile(
                                  u,
                                  setDef,
                                  compact: true,
                                  tileKey: Key(
                                    'history_unit_${p.playerId}_${u.championId}',
                                  ),
                                  onTap: () => _showHistoryUnitDialog(
                                    u,
                                    setDef,
                                    p.name,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (p.activeTraits.isNotEmpty || p.augmentIds.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final t in (List<MatchTraitSnapshot>.from(
                                p.activeTraits,
                              )..sort((a, b) {
                                final byTier =
                                    b.tierIndex.compareTo(a.tierIndex);
                                if (byTier != 0) return byTier;
                                return b.count.compareTo(a.count);
                              }))
                              .take(6))
                            Padding(
                              padding: const EdgeInsets.only(right: 3),
                              child: _buildMiniTraitChip(t, setDef),
                            ),
                          for (final aid in p.augmentIds.take(3))
                            Container(
                              margin: const EdgeInsets.only(right: 3),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF172338),
                                borderRadius: BorderRadius.circular(3),
                                border: Border.all(
                                  color: PixelTheme.border,
                                  width: 0.7,
                                ),
                              ),
                              child: Text(
                                AugmentsData.byId(aid)?.name ?? aid,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: PixelTheme.textMuted,
                                  fontSize: 7.4,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          if (humanDamageUnits.isNotEmpty) ...[
            const SizedBox(height: 5),
            const Text(
              'TỔNG SÁT THƯƠNG ĐỘI BẠN',
              style: TextStyle(
                color: PixelTheme.textMuted,
                fontSize: 8.6,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 3),
            Wrap(
              spacing: 8,
              runSpacing: 3,
              children: [
                for (final u in humanDamageUnits.take(4))
                  SizedBox(
                    width: 175,
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${setDef?.getChampion(u.championId)?.name ?? u.championId} (${u.totalDamage.round()})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: PixelTheme.textPrimary,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(height: 1.5),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(2),
                                child: LinearProgressIndicator(
                                  value: (u.totalDamage / maxDmg).clamp(0.0, 1.0),
                                  minHeight: 4.5,
                                  backgroundColor: const Color(0xFF1E293B),
                                  valueColor: const AlwaysStoppedAnimation<Color>(
                                    Color(0xFFFB923C),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
