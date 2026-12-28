import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../data/augments_data.dart';
import '../data/items_data.dart';
import '../models/match_history.dart';
import '../models/rank_models.dart';
import '../models/set_definition.dart';
import '../services/match_history_store.dart';
import '../services/season_rank_store.dart';
import '../widgets/game/trait_icon.dart';
import '../widgets/pixel_widgets.dart';

/// Offline TFT-style Match History & Per-Season Rank overview screen.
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
  Map<String, SeasonRankState> _ranks = {};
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
    final ranks = await SeasonRankStore.loadAll();
    final counts = <String, int>{};
    for (final s in widget.sets) {
      counts[s.id] = await MatchHistoryStore.countForSet(s.id);
    }
    final entries = await MatchHistoryStore.loadForSet(_selectedSetId);
    if (!mounted) return;
    setState(() {
      _ranks = ranks;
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
    final rankState = _ranks[_selectedSetId] ?? SeasonRankState.initial(_selectedSetId);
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
                      'LỊCH SỬ ĐẤU • XẾP HẠNG',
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
                      final sr = _ranks[s.id] ?? SeasonRankState.initial(s.id);
                      final cnt = _counts[s.id] ?? 0;
                      return InkWell(
                        onTap: () => _selectSet(s.id),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: isSel
                              ? PixelTheme.raised25D(
                                  base: Color.lerp(sr.tier.color, const Color(0xFF0A0E17), 0.72)!,
                                  borderColor: sr.tier.borderColor,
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
                                  color: sr.tier.color,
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
                  borderColor: rankState.tier.borderColor.withValues(alpha: 0.7),
                  borderWidth: 1.4,
                  radius: 8,
                  depth: 2.2,
                ),
                child: Row(
                  children: [
                    // Rank Badge + LP bar
                    Expanded(
                      flex: 5,
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: rankState.tier.color.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: rankState.tier.borderColor,
                                width: 1.3,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.military_tech_rounded,
                                  color: rankState.tier.color,
                                  size: 16,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  rankState.shortLabel,
                                  style: TextStyle(
                                    color: rankState.tier.color,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (rankState.demotionShieldActive) ...[
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.shield_rounded,
                                    color: Color(0xFFFDE047),
                                    size: 12,
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${setDef?.name ?? _selectedSetId} • ${rankState.lp}/${rankState.tier.maxLp} LP',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: PixelTheme.textPrimary,
                                    fontSize: 9.8,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: [FontFeature.tabularFigures()],
                                  ),
                                ),
                                const SizedBox(height: 3),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: LinearProgressIndicator(
                                    value: rankState.progressRatio,
                                    minHeight: 6,
                                    backgroundColor: const Color(0xFF0A0E17),
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      rankState.tier.color,
                                    ),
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
    final lpText = entry.lpDelta >= 0 ? '+${entry.lpDelta} LP' : '${entry.lpDelta} LP';
    final lpColor = entry.lpDelta >= 0
        ? const Color(0xFF34D399)
        : const Color(0xFFF87171);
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
                  // 4px left rank accent bar
                  Container(width: 4, color: accent),
                  // Left summary column
                  Container(
                    width: 96,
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
                                lpText,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: lpColor,
                                  fontSize: 10.2,
                                  fontWeight: FontWeight.w900,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 1),
                        Text(
                          entry.rankAfter.displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: entry.rankAfter.tier.color,
                            fontSize: 8.6,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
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
                        if (entry.promotedTier ||
                            entry.promotedDivision ||
                            entry.demotionShieldTriggered) ...[
                          const SizedBox(height: 2),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 0.5),
                            decoration: BoxDecoration(
                              color: entry.demotionShieldTriggered
                                  ? const Color(0x33FDE047)
                                  : const Color(0x3334D399),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              entry.promotedTier
                                  ? 'THĂNG BẬC'
                                  : (entry.promotedDivision ? 'THĂNG CẤP' : 'KHIÊN'),
                              style: TextStyle(
                                color: entry.demotionShieldTriggered
                                    ? const Color(0xFFFDE047)
                                    : const Color(0xFF34D399),
                                fontSize: 7.4,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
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
                              _buildBoardUnitTile(u, setDef),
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

  Widget _buildBoardUnitTile(MatchUnitSnapshot u, SetDefinition? setDef) {
    final champ = setDef?.getChampion(u.championId);
    final costCol = champ != null
        ? PixelTheme.costColor(champ.shopTier)
        : PixelTheme.border;
    final starCol = u.starLevel >= 4
        ? PixelTheme.cyan
        : (u.starLevel == 3
            ? PixelTheme.gold
            : (u.starLevel == 2 ? const Color(0xFFE2E8F0) : const Color(0xFFD97706)));

    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: SizedBox(
        width: 36,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '★' * u.starLevel.clamp(1, 4),
              maxLines: 1,
              style: TextStyle(
                color: starCol,
                fontSize: 7.2,
                height: 0.95,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 1),
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: PixelTheme.bg,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: u.isChosen ? PixelTheme.gold : costCol,
                      width: u.isChosen ? 1.6 : 1.1,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: champ != null
                      ? PixelUnitIcon(champion: champ, size: 30)
                      : Center(
                          child: Text(
                            u.championId.split('_').last.isNotEmpty
                                ? u.championId.split('_').last.substring(0, 1).toUpperCase()
                                : '?',
                            style: const TextStyle(
                              color: PixelTheme.textMuted,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                ),
                if (u.itemIds.isNotEmpty)
                  Positioned(
                    bottom: -2,
                    left: 0,
                    right: 0,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (final iid in u.itemIds.take(3))
                          if (ItemsData.byId(iid) case final itemDef?)
                            Container(
                              width: 10.5,
                              height: 10.5,
                              decoration: BoxDecoration(
                                color: Colors.black,
                                borderRadius: BorderRadius.circular(2),
                                border: Border.all(
                                  color: Colors.white54,
                                  width: 0.5,
                                ),
                              ),
                              child: PixelItemIcon(item: itemDef, size: 9.5),
                            ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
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
              margin: const EdgeInsets.only(bottom: 3),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: p.isHuman
                    ? const Color(0x28FACC15)
                    : const Color(0xFF101829),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: p.isHuman ? PixelTheme.gold : PixelTheme.border.withValues(alpha: 0.5),
                  width: p.isHuman ? 1.1 : 0.7,
                ),
              ),
              child: Row(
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
                        color: p.isHuman ? PixelTheme.gold : PixelTheme.textPrimary,
                        fontSize: 9.8,
                        fontWeight: p.isHuman ? FontWeight.w900 : FontWeight.w700,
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
                            Padding(
                              padding: const EdgeInsets.only(right: 2.5),
                              child: setDef?.getChampion(u.championId) != null
                                  ? Container(
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(3),
                                        border: Border.all(
                                          color: PixelTheme.costColor(
                                            setDef!.getChampion(u.championId)!.shopTier,
                                          ),
                                          width: 0.9,
                                        ),
                                      ),
                                      child: PixelUnitIcon(
                                        champion: setDef.getChampion(u.championId)!,
                                        size: 20,
                                      ),
                                    )
                                  : const SizedBox.shrink(),
                            ),
                        ],
                      ),
                    ),
                  ),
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
