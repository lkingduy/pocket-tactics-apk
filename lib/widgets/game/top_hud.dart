import 'package:material_ui/material_ui.dart';
import '../../models/match_state.dart';
import '../../models/set_definition.dart';
import '../pixel_widgets.dart';

/// Slim TFT-style top bar (~34dp) with stage tracker, opponent name,
/// team slots counter, camera reset pill (when zoomed), and Gear menu button.
class TopHud extends StatelessWidget {
  final MatchState match;
  final SetDefinition set;
  final int usedSlots;
  final int maxSlots;
  final bool autoTimerEnabled;
  final double planningTimer;
  final bool isScouting;
  final String viewedPlayerName;
  final int heartsteelHearts;
  final int heartsteelRounds;
  final bool isCameraZoomed;
  final VoidCallback onExitScout;
  final VoidCallback onToggleSpeed;
  final VoidCallback onResetCamera;
  final VoidCallback onOpenGearMenu;

  const TopHud({
    super.key,
    required this.match,
    required this.set,
    required this.usedSlots,
    required this.maxSlots,
    required this.autoTimerEnabled,
    required this.planningTimer,
    required this.isScouting,
    required this.viewedPlayerName,
    required this.heartsteelHearts,
    required this.heartsteelRounds,
    required this.isCameraZoomed,
    required this.onExitScout,
    required this.onToggleSpeed,
    required this.onResetCamera,
    required this.onOpenGearMenu,
  });

  @override
  Widget build(BuildContext context) {
    final oppLabel = match.isCarouselRound
        ? 'Đi Chợ'
        : match.isPvERound
            ? (match.currentPvEName ?? 'Quái')
            : (match.findPlayer(match.currentOpponentId ?? '')?.name ?? 'Đối thủ');

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF0151E30), Color(0xF00B111E), Color(0xF2060911)],
        ),
        border: Border(
          top: BorderSide(color: Color(0x28FFFFFF), width: 1),
          bottom: BorderSide(color: Color(0xFF475569), width: 1.3),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x99000000),
            offset: Offset(0, 3),
            blurRadius: 6,
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: PixelTheme.raised25D(
              base: Color.lerp(set.primaryColor, const Color(0xFF0A0E17), 0.72)!,
              borderColor: set.primaryColor,
              radius: 5,
              borderWidth: 1.1,
              depth: 1.8,
            ),
            child: Text(
              set.mechanic.shortBadge,
              style: TextStyle(
                color: set.primaryColor,
                fontSize: 9,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            match.stageLabel,
            style: const TextStyle(
              color: PixelTheme.gold,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              shadows: [Shadow(color: Colors.black, offset: Offset(0, 1.5), blurRadius: 2)],
            ),
          ),
          const SizedBox(width: 6),
          // Compact TFT Stage Tracker
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int r = 1; r <= match.roundsInStage; r++)
                _stagePip(match.stage, r),
            ],
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              match.phase == MatchPhase.combat ? '⚔ $oppLabel' : oppLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: PixelTheme.textPrimary,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          if (autoTimerEnabled && match.phase == MatchPhase.planning) ...[
            const SizedBox(width: 6),
            Text(
              '${planningTimer.ceil()}s',
              style: TextStyle(
                color: planningTimer <= 7 ? PixelTheme.red : PixelTheme.cyan,
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
          if (set.mechanic == SetMechanic.headliner && heartsteelHearts > 0) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: PixelTheme.raised25D(
                base: const Color(0xFF4A1935),
                borderColor: const Color(0xFFF472B6),
                radius: 5,
                borderWidth: 1.0,
                depth: 1.6,
              ),
              child: Text(
                '♥$heartsteelHearts ($heartsteelRounds/4)',
                style: const TextStyle(
                  color: Color(0xFFF9A8D4),
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
          if (match.difficulty.name == 'nightmare' || match.difficulty.name == 'legendary') ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: PixelTheme.raised25D(
                base: match.difficulty.name == 'legendary'
                    ? const Color(0xFF0E344C)
                    : const Color(0xFF31194A),
                borderColor: match.difficulty.name == 'legendary'
                    ? const Color(0xFF38BDF8)
                    : const Color(0xFFA855F7),
                radius: 5,
                borderWidth: 1.1,
                depth: 1.6,
              ),
              child: Text(
                match.difficulty.shortLabel,
                style: TextStyle(
                  color: match.difficulty.name == 'legendary'
                      ? const Color(0xFF7DD3FC)
                      : const Color(0xFFD8B4FE),
                  fontSize: 8.2,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
          if (match.elementalHexType != null) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: PixelTheme.raised25D(
                base: const Color(0xFF472108),
                borderColor: const Color(0xFFF97316),
                radius: 5,
                borderWidth: 1.0,
                depth: 1.6,
              ),
              child: Text(
                'Ô ${match.elementalHexType!.toUpperCase()}',
                style: const TextStyle(
                  color: Color(0xFFFDBA74),
                  fontSize: 8.2,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
          if (match.activeGalaxyId != null) ...[
            const SizedBox(width: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: PixelTheme.raised25D(
                base: const Color(0xFF0E344C),
                borderColor: const Color(0xFF38BDF8),
                radius: 5,
                borderWidth: 1.0,
                depth: 1.6,
              ),
              child: const Text(
                '🌌',
                style: TextStyle(fontSize: 8.5),
              ),
            ),
          ],
          if (isScouting) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: onExitScout,
              borderRadius: BorderRadius.circular(5),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: PixelTheme.raised25D(
                  base: const Color(0xFF0E3A54),
                  borderColor: PixelTheme.cyan,
                  radius: 5,
                  borderWidth: 1.2,
                  depth: 1.8,
                ),
                child: Text(
                  'Soi: $viewedPlayerName ✕',
                  style: const TextStyle(
                    color: PixelTheme.cyan,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          ],
          const Spacer(),
          if (isCameraZoomed) ...[
            _hudIconButton(
              icon: Icons.center_focus_strong,
              label: '1×',
              color: PixelTheme.cyan,
              onTap: onResetCamera,
            ),
            const SizedBox(width: 5),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            decoration: PixelTheme.recessed25D(
              borderColor: usedSlots < maxSlots ? PixelTheme.gold : PixelTheme.green,
              borderWidth: 1.2,
              radius: 6,
            ),
            child: Text(
              '$usedSlots/$maxSlots',
              style: TextStyle(
                color: usedSlots < maxSlots ? PixelTheme.gold : PixelTheme.green,
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 5),
          _hudIconButton(
            label: '${match.combatSpeed.toInt()}×',
            color: match.combatSpeed > 1 ? PixelTheme.gold : PixelTheme.textPrimary,
            bg: match.combatSpeed > 1
                ? const Color(0xFF47370A)
                : PixelTheme.panelLight,
            onTap: onToggleSpeed,
          ),
          const SizedBox(width: 5),
          _hudIconButton(
            icon: Icons.settings,
            color: PixelTheme.textPrimary,
            bg: PixelTheme.panelLight,
            onTap: onOpenGearMenu,
          ),
        ],
      ),
    );
  }

  Widget _hudIconButton({
    IconData? icon,
    String? label,
    required Color color,
    Color? bg,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 26,
        margin: const EdgeInsets.only(bottom: 2),
        constraints: const BoxConstraints(minWidth: 32),
        padding: const EdgeInsets.symmetric(horizontal: 7),
        alignment: Alignment.center,
        decoration: PixelTheme.raised25D(
          base: bg ?? PixelTheme.panelLight,
          borderColor: color.withValues(alpha: 0.65),
          radius: 6,
          borderWidth: 1.1,
          depth: 2.0,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) Icon(icon, size: 14, color: color),
            if (icon != null && label != null) const SizedBox(width: 2),
            if (label != null)
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stagePip(int stage, int r) {
    final isCurrent = r == match.round;
    final key = '$stage-$r';
    final res = match.stageResults[key];
    final isCarousel = (stage == 1 && r == 1) || (stage >= 2 && r == 4);
    final isPvE = (stage == 1 && r >= 2) || (stage >= 2 && r == 7);

    Color bg = PixelTheme.bg;
    if (res == 'W') bg = const Color(0xFF15803D);
    if (res == 'L') bg = const Color(0xFFB91C1C);
    if (isCurrent) bg = const Color(0xFF52400B);

    final glyph = isCarousel
        ? '◎'
        : isPvE
            ? '☠'
            : (res ?? '⚔');

    return Container(
      width: 17,
      height: 17,
      margin: const EdgeInsets.fromLTRB(1, 0, 1, 1.5),
      alignment: Alignment.center,
      decoration: (isCurrent || res != null)
          ? PixelTheme.raised25D(
              base: bg,
              borderColor: isCurrent ? PixelTheme.gold : Color.lerp(bg, Colors.white, 0.3)!,
              radius: 4,
              borderWidth: isCurrent ? 1.4 : 0.9,
              depth: 1.5,
            )
          : PixelTheme.recessed25D(radius: 4, borderWidth: 0.8),
      child: Text(
        glyph,
        style: TextStyle(
          color: isCurrent
              ? PixelTheme.gold
              : res != null
                  ? Colors.white
                  : PixelTheme.textMuted,
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}
