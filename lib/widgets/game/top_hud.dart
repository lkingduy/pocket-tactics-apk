import 'package:material_ui/material_ui.dart';
import '../../engine/trait_mechanics.dart';
import '../../models/match_state.dart';
import '../../models/set_definition.dart';
import '../pixel_widgets.dart';

/// Ultra-slim authentic TFT Mobile top bar with stage tracker, cyan timer bar,
/// gold & shop collapse/expand pill, integrated zoom controls, team slots,
/// combat speed toggle, and circular gear settings button.
class TopHud extends StatelessWidget {
  final MatchState match;
  final SetDefinition set;
  final int usedSlots;
  final int maxSlots;
  final int gold;
  final int interest;
  final bool shopExpanded;
  final double cameraScale;
  final bool autoTimerEnabled;
  final double planningTimer;
  final bool isScouting;
  final String viewedPlayerName;
  final int heartsteelHearts;
  final int heartsteelRounds;
  final TraitTrackerInfo? activeTraitTracker;
  final VoidCallback? onTapTraitTracker;
  final bool isCameraZoomed;
  final VoidCallback onExitScout;
  final VoidCallback onToggleSpeed;
  final VoidCallback onToggleShop;
  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onResetCamera;
  final VoidCallback onOpenGearMenu;

  const TopHud({
    super.key,
    required this.match,
    required this.set,
    required this.usedSlots,
    required this.maxSlots,
    required this.gold,
    required this.interest,
    required this.shopExpanded,
    required this.cameraScale,
    required this.autoTimerEnabled,
    required this.planningTimer,
    required this.isScouting,
    required this.viewedPlayerName,
    required this.heartsteelHearts,
    required this.heartsteelRounds,
    this.activeTraitTracker,
    this.onTapTraitTracker,
    required this.isCameraZoomed,
    required this.onExitScout,
    required this.onToggleSpeed,
    required this.onToggleShop,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onResetCamera,
    required this.onOpenGearMenu,
  });

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    final isCompact = screenH < 430;
    final barHeight = isCompact ? 30.0 : 34.0;

    final oppLabel = match.isCarouselRound
        ? 'Đi Chợ'
        : match.isPvERound
            ? (match.currentPvEName ?? 'Quái')
            : (match.findPlayer(match.currentOpponentId ?? '')?.name ??
                'Đối thủ');

    final timerRatio = autoTimerEnabled && match.phase == MatchPhase.planning
        ? (planningTimer / 30.0).clamp(0.0, 1.0)
        : 1.0;

    return Container(
      height: barHeight,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: const BoxDecoration(
        color: Color(0xE80A0E16),
        border: Border(
          bottom: BorderSide(color: PixelTheme.tftGoldDeep, width: 1.1),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x99000000),
            offset: Offset(0, 2),
            blurRadius: 5,
          ),
        ],
      ),
      child: Row(
        children: [
          // --- LEFT SECTION: Mechanic badge + seasonal badges + integrated Zoom ---
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
            decoration: BoxDecoration(
              color: Color.lerp(set.primaryColor, const Color(0xFF0A0E17), 0.78),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: set.primaryColor.withValues(alpha: 0.78),
                width: 0.9,
              ),
            ),
            child: Text(
              set.mechanic.shortBadge,
              style: TextStyle(
                color: set.primaryColor,
                fontSize: 8.5,
                fontWeight: FontWeight.w900,
                height: 1.0,
              ),
            ),
          ),
          if (match.difficulty.name == 'nightmare' ||
              match.difficulty.name == 'legendary') ...[
            const SizedBox(width: 4),
            _microPill(
              text: match.difficulty.shortLabel,
              color: match.difficulty.name == 'legendary'
                  ? const Color(0xFF7DD3FC)
                  : const Color(0xFFD8B4FE),
              bg: match.difficulty.name == 'legendary'
                  ? const Color(0xFF0E344C)
                  : const Color(0xFF31194A),
            ),
          ],
          if (activeTraitTracker != null) ...[
            const SizedBox(width: 4),
            GestureDetector(
              key: const Key('hud_trait_tracker_pill'),
              onTap: onTapTraitTracker,
              child: _microPill(
                text: activeTraitTracker!.badgeText,
                color: activeTraitTracker!.accentColor,
                bg: Color.lerp(
                  activeTraitTracker!.accentColor,
                  const Color(0xFF0A0F18),
                  0.78,
                )!,
              ),
            ),
          ] else if (set.mechanic == SetMechanic.headliner &&
              heartsteelHearts > 0) ...[
            const SizedBox(width: 4),
            _microPill(
              text: '♥$heartsteelHearts ($heartsteelRounds/4)',
              color: const Color(0xFFF9A8D4),
              bg: const Color(0xFF4A1935),
            ),
          ],
          if (match.elementalHexType != null) ...[
            const SizedBox(width: 4),
            _microPill(
              text: 'Ô ${match.elementalHexType!.toUpperCase()}',
              color: const Color(0xFFFDBA74),
              bg: const Color(0xFF472108),
            ),
          ],
          if (match.activeGalaxyId != null) ...[
            const SizedBox(width: 4),
            _microPill(
              text: '🌌',
              color: const Color(0xFF38BDF8),
              bg: const Color(0xFF0E344C),
            ),
          ],
          const SizedBox(width: 5),
          // Integrated compact Zoom controls
          Container(
            height: 22,
            decoration: BoxDecoration(
              color: const Color(0xCC111827),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: PixelTheme.tftGold.withValues(alpha: 0.42),
                width: 0.85,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _zoomBtn(Icons.remove, onZoomOut),
                if (isCameraZoomed)
                  GestureDetector(
                    onTap: onResetCamera,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 3),
                      child: Text(
                        '${cameraScale.toStringAsFixed(1)}×',
                        style: const TextStyle(
                          color: PixelTheme.cyan,
                          fontSize: 8.8,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                _zoomBtn(Icons.add, onZoomIn),
              ],
            ),
          ),

          // --- CENTER SECTION: Stage label + pips + cyan progress/opp bar + Gold/Shop Toggle ---
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      match.stageLabel,
                      style: const TextStyle(
                        color: PixelTheme.tftGoldBright,
                        fontSize: 13.0,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.3,
                        shadows: [
                          Shadow(
                            color: Colors.black,
                            offset: Offset(0, 1),
                            blurRadius: 2,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 5),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int r = 1; r <= match.roundsInStage; r++)
                          _stagePip(match.stage, r),
                      ],
                    ),
                    const SizedBox(width: 6),
                    // TFT Cyan Timer / Opponent Status Bar
                    Container(
                      width: isCompact ? 116 : 150,
                      height: isCompact ? 15 : 17,
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A0F18),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: PixelTheme.tftGold.withValues(alpha: 0.50),
                          width: 0.9,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          if (autoTimerEnabled &&
                              match.phase == MatchPhase.planning)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: FractionallySizedBox(
                                widthFactor: timerRatio,
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: planningTimer <= 7
                                          ? const [
                                              Color(0xFFB91C1C),
                                              Color(0xFFEF4444),
                                            ]
                                          : const [
                                              Color(0xFF0284C7),
                                              Color(0xFF38BDF8),
                                            ],
                                    ),
                                  ),
                                ),
                              ),
                            )
                          else
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                color: match.phase == MatchPhase.combat
                                    ? const Color(0x55EF4444)
                                    : const Color(0x3338BDF8),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              autoTimerEnabled &&
                                      match.phase == MatchPhase.planning
                                  ? '${planningTimer.ceil()}s • $oppLabel'
                                  : (match.phase == MatchPhase.combat
                                      ? '⚔ $oppLabel'
                                      : oppLabel),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8.8,
                                fontWeight: FontWeight.w800,
                                shadows: [
                                  Shadow(color: Colors.black, blurRadius: 2),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    // Gold & Shop Expand/Collapse Pill (like TFT Mobile's "5 v")
                    GestureDetector(
                      key: const Key('btn_toggle_shop'),
                      onTap: onToggleShop,
                      child: Container(
                        height: isCompact ? 22 : 24,
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        decoration: BoxDecoration(
                          color: shopExpanded
                              ? const Color(0xE01A2436)
                              : const Color(0xE02A2212),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: PixelTheme.tftGold,
                            width: 1.1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.monetization_on,
                              color: Color(0xFFFACC15),
                              size: 12.5,
                            ),
                            const SizedBox(width: 2.5),
                            Text(
                              '$gold',
                              style: const TextStyle(
                                color: PixelTheme.tftGoldBright,
                                fontSize: 11.0,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            if (interest > 0) ...[
                              const SizedBox(width: 2.5),
                              Text(
                                '+$interest',
                                style: const TextStyle(
                                  color: Color(0xFF4ADE80),
                                  fontSize: 8.8,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                            const SizedBox(width: 2),
                            Icon(
                              shopExpanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 15,
                              color: PixelTheme.tftGold,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // --- RIGHT SECTION: Scout exit + Team Slots + Speed + Circular Settings ---
          if (isScouting) ...[
            GestureDetector(
              onTap: onExitScout,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                decoration: BoxDecoration(
                  color: const Color(0xFF0E3A54),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: PixelTheme.cyan, width: 1.0),
                ),
                child: Text(
                  'Soi: $viewedPlayerName ✕',
                  style: const TextStyle(
                    color: PixelTheme.cyan,
                    fontSize: 9.2,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
          ],
          Container(
            height: 22,
            padding: const EdgeInsets.symmetric(horizontal: 6.5),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xCC0D131F),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: usedSlots < maxSlots
                    ? PixelTheme.gold
                    : PixelTheme.green.withValues(alpha: 0.85),
                width: 1.0,
              ),
            ),
            child: Text(
              '$usedSlots/$maxSlots',
              style: TextStyle(
                color: usedSlots < maxSlots ? PixelTheme.gold : PixelTheme.green,
                fontSize: 10.2,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onToggleSpeed,
            child: Container(
              height: 22,
              constraints: const BoxConstraints(minWidth: 28),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: match.combatSpeed > 1
                    ? const Color(0xFF4A3812)
                    : const Color(0xCC161F30),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: match.combatSpeed > 1
                      ? const Color(0xFFFACC15)
                      : PixelTheme.tftGold.withValues(alpha: 0.55),
                  width: 1.0,
                ),
              ),
              child: Text(
                '${match.combatSpeed.toInt()}×',
                style: TextStyle(
                  color: match.combatSpeed > 1
                      ? const Color(0xFFFACC15)
                      : PixelTheme.tftGoldBright,
                  fontSize: 9.8,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onOpenGearMenu,
            child: Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xCC182030),
                border: Border.all(color: PixelTheme.tftGold, width: 1.0),
              ),
              child: const Icon(
                Icons.settings_rounded,
                size: 13.5,
                color: PixelTheme.tftGoldBright,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _zoomBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 20,
        height: 22,
        child: Icon(icon, size: 12.5, color: PixelTheme.tftGoldBright),
      ),
    );
  }

  Widget _microPill({
    required String text,
    required Color color,
    required Color bg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withValues(alpha: 0.7), width: 0.8),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 8.0,
          fontWeight: FontWeight.w900,
          height: 1.0,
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

    Color bg = const Color(0xAA0C111B);
    if (res == 'W') bg = const Color(0xFF15803D);
    if (res == 'L') bg = const Color(0xFFB91C1C);
    if (isCurrent) bg = const Color(0xFF5A4514);

    final glyph = isCarousel
        ? '◎'
        : isPvE
            ? '☠'
            : (res ?? '•');

    return Container(
      width: 13.5,
      height: 13.5,
      margin: const EdgeInsets.symmetric(horizontal: 0.8),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          color: isCurrent
              ? PixelTheme.tftGoldBright
              : (res != null
                  ? Colors.white.withValues(alpha: 0.35)
                  : PixelTheme.tftGoldDeep.withValues(alpha: 0.5)),
          width: isCurrent ? 1.1 : 0.7,
        ),
      ),
      child: Text(
        glyph,
        style: TextStyle(
          color: isCurrent
              ? PixelTheme.tftGoldBright
              : res != null
                  ? Colors.white
                  : PixelTheme.textMuted,
          fontSize: 7.4,
          fontWeight: FontWeight.w900,
          height: 1.0,
        ),
      ),
    );
  }
}

