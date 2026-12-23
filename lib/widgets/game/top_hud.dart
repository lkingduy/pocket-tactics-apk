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
        color: Color(0xD90A0E17),
        border: Border(bottom: BorderSide(color: PixelTheme.border, width: 1)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: set.primaryColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: set.primaryColor, width: 1.1),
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
              decoration: BoxDecoration(
                color: const Color(0x44EC4899),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFFF472B6)),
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
              decoration: BoxDecoration(
                color: match.difficulty.name == 'legendary'
                    ? const Color(0x3338BDF8)
                    : const Color(0x33A855F7),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(
                  color: match.difficulty.name == 'legendary'
                      ? const Color(0xFF38BDF8)
                      : const Color(0xFFA855F7),
                  width: 1.1,
                ),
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
              decoration: BoxDecoration(
                color: const Color(0x33F97316),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFFF97316)),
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
              decoration: BoxDecoration(
                color: const Color(0x3338BDF8),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFF38BDF8)),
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
                decoration: BoxDecoration(
                  color: PixelTheme.cyan.withValues(alpha: 0.24),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: PixelTheme.cyan),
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
            decoration: BoxDecoration(
              color: PixelTheme.bg,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: usedSlots < maxSlots ? PixelTheme.gold : PixelTheme.green,
                width: 1.2,
              ),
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
                ? PixelTheme.gold.withValues(alpha: 0.2)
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
    return Material(
      color: bg ?? PixelTheme.panelLight,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          height: 28,
          constraints: const BoxConstraints(minWidth: 32),
          padding: const EdgeInsets.symmetric(horizontal: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: color.withValues(alpha: 0.55), width: 1.1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) Icon(icon, size: 15, color: color),
              if (icon != null && label != null) const SizedBox(width: 2),
              if (label != null)
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
            ],
          ),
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
    if (isCurrent) bg = PixelTheme.gold.withValues(alpha: 0.28);

    final glyph = isCarousel
        ? '◎'
        : isPvE
            ? '☠'
            : (res ?? '⚔');

    return Container(
      width: 17,
      height: 17,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isCurrent ? PixelTheme.gold : PixelTheme.border,
          width: isCurrent ? 1.6 : 0.8,
        ),
      ),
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
