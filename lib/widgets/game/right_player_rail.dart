import 'package:material_ui/material_ui.dart';
import '../../models/combat_state.dart';
import '../../models/match_state.dart';
import '../../models/player_state.dart';
import '../pixel_widgets.dart';

import 'augment_bar.dart';

enum RightDrawerMode { none, damage }

/// Compact right-side TFT avatar HP strip + toggle button for the collapsible
/// Damage Meter drawer so the hex board stays large & clear.
class RightPlayerRail extends StatelessWidget {
  final MatchState match;
  final PlayerState viewedPlayer;
  final PlayerState? enemyPlayer;
  final bool isCombat;
  final List<DamageMeterEntry> damageEntries;
  final RightDrawerMode drawerMode;
  final void Function(String playerId) onScout;
  final void Function(RightDrawerMode mode) onToggleDrawer;

  const RightPlayerRail({
    super.key,
    required this.match,
    required this.viewedPlayer,
    this.enemyPlayer,
    this.isCombat = false,
    required this.damageEntries,
    required this.drawerMode,
    required this.onScout,
    required this.onToggleDrawer,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.sizeOf(context).height < 430;
    final hpBottomClearance = isCompact ? 116.0 : 128.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (drawerMode == RightDrawerMode.damage) _buildDamageDrawer(),
        // Floating TFT Hextech Damage Meter button to the left of the HP strip
        Align(
          alignment: Alignment.topCenter,
          child: Padding(
            padding: const EdgeInsets.only(top: 4, right: 4),
            child: _floatingActionBtn(
              key: const Key('btn_damage_meter'),
              icon: Icons.bar_chart_rounded,
              label: 'SÁT THƯƠNG',
              active: drawerMode == RightDrawerMode.damage,
              color: PixelTheme.cyan,
              onTap: () => onToggleDrawer(
                drawerMode == RightDrawerMode.damage
                    ? RightDrawerMode.none
                    : RightDrawerMode.damage,
              ),
            ),
          ),
        ),
        // 64dp Player Avatar HP Strip (with dedicated top slot for enemy Augments during combat)
        Container(
          width: 64,
          decoration: const BoxDecoration(
            color: Color(0xCC090D15),
            border: Border(
              left: BorderSide(color: PixelTheme.tftGoldDeep, width: 0.9),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isCombat &&
                  enemyPlayer != null &&
                  enemyPlayer!.augmentIds.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(3, 4, 3, 2),
                  child: TftAugmentBar(
                    key: const Key('enemy_augment_bar'),
                    player: enemyPlayer!,
                    opponent: viewedPlayer,
                    isCombat: true,
                    showEmptySlots: false,
                    compact: true,
                    miniHeader: true,
                  ),
                ),
              Expanded(
                child: ListView.separated(
                  padding: EdgeInsets.fromLTRB(3, 4, 3, hpBottomClearance),
                  itemCount: match.rankedPlayers.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 3.5),
            itemBuilder: (_, idx) {
              final p = match.rankedPlayers[idx];
              final isViewed = viewedPlayer.id == p.id;
              final isCurrentOpp =
                  !match.isPvERound && match.currentOpponentId == p.id;
              final hpColor = p.hp > 50
                  ? const Color(0xFF4ADE80)
                  : p.hp > 20
                      ? const Color(0xFFFACC15)
                      : const Color(0xFFF87171);
              final borderCol = p.isHuman
                  ? PixelTheme.tftGoldBright
                  : isCurrentOpp
                      ? PixelTheme.red
                      : isViewed
                          ? PixelTheme.cyan
                          : const Color(0xFF3E4656);
              final baseCol = p.lastHpDelta < 0
                  ? const Color(0xFF4F1414)
                  : isViewed
                      ? const Color(0xFF10344A)
                      : const Color(0xE6111621);
              final hpMax = p.hp > 100 ? p.hp.toDouble() : 100.0;
              final hpRatio = (p.hp / hpMax).clamp(0.0, 1.0);

              return Tooltip(
                message: '${p.name}: ${p.hp} HP',
                child: InkWell(
                  onTap: () => onScout(p.id),
                  borderRadius: BorderRadius.circular(5),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(3, 2.5, 4, 2.5),
                    decoration: BoxDecoration(
                      color: baseCol,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: borderCol,
                        width: (p.isHuman || isViewed || isCurrentOpp)
                            ? 1.4
                            : 0.85,
                      ),
                    ),
                    child: Opacity(
                      opacity: p.alive ? 1.0 : 0.35,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            children: [
                              PixelTacticianIcon(
                                tacticianId: p.tacticianId,
                                size: 18,
                              ),
                              const SizedBox(width: 3),
                              Expanded(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    '${p.hp}',
                                    maxLines: 1,
                                    softWrap: false,
                                    style: TextStyle(
                                      color: hpColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      height: 1.0,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: Container(
                              height: 2.5,
                              color: const Color(0x99020408),
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: hpRatio,
                                child: Container(color: hpColor),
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

  Widget _floatingActionBtn({
    Key? key,
    required IconData icon,
    required String label,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    final bgCol = active
        ? Color.lerp(color, const Color(0xFF0A0F18), 0.68)!
        : const Color(0xE00C131F);
    return GestureDetector(
      key: key,
      onTap: onTap,
      child: Container(
        width: 58,
        height: 44,
        decoration: PixelTheme.tftPanel(
          base: bgCol,
          borderColor: active ? color : color.withValues(alpha: 0.65),
          radius: 8,
          borderWidth: active ? 1.6 : 1.1,
          glowColor: active ? color : null,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: active ? color : PixelTheme.tftGoldBright,
              ),
              const SizedBox(height: 1),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: active ? color : PixelTheme.tftGoldBright,
                  fontSize: 7.4,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.05,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDamageDrawer() {
    final opponentName = match.isPvERound
        ? (match.currentPvEName ?? 'Quái PvE')
        : (match.findPlayer(match.currentOpponentId ?? '')?.name ?? 'Đối phương');

    return Container(
      width: 224,
      padding: const EdgeInsets.all(6),
      decoration: const BoxDecoration(
        color: Color(0xF20B0F17),
        border: Border(
          left: BorderSide(color: PixelTheme.tftGold, width: 1.4),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0xB3000000),
            offset: Offset(-4, 0),
            blurRadius: 10,
          ),
        ],
      ),
      child: _DamageDrawer(
        damageEntries: damageEntries,
        opponentName: opponentName,
        onClose: () => onToggleDrawer(RightDrawerMode.none),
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
