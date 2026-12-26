import 'package:material_ui/material_ui.dart';
import '../../data/anomalies_powerups_data.dart';
import '../../data/encounters_data.dart';
import '../../data/items_data.dart';
import '../../engine/game_controller.dart';
import '../pixel_widgets.dart';

/// Modular overlays for all new TFT S2–S19 seasonal mechanics.
class SeasonalOverlays {
  static Widget _shell({
    required String title,
    required String subtitle,
    required Color accent,
    required Widget child,
    Widget? footer,
  }) {
    return Positioned.fill(
      child: Container(
        color: const Color(0xCC060911),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 330),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: PixelTheme.raised25D(
              base: PixelTheme.panel,
              borderColor: accent,
              borderWidth: 2.0,
              radius: 12,
              depth: 5.5,
              glowColor: accent,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: accent,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: PixelTheme.textMuted, fontSize: 10.2),
                ),
                const SizedBox(height: 10),
                Flexible(child: child),
                if (footer != null) ...[
                  const SizedBox(height: 8),
                  footer,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Set 9 Legends picker
  static Widget legendSelect(GameController gc) {
    final legs = gc.match.offeredLegendIds
        .map(EncountersData.legendById)
        .whereType<LegendDef>()
        .toList();
    return _shell(
      title: 'CHỌN HUYỀN THOẠI (MÙA 9)',
      subtitle: 'Huyền Thoại định hình cột Lõi đầu tiên của bạn suốt trận đấu!',
      accent: PixelTheme.gold,
      child: SingleChildScrollView(
        child: Wrap(
          spacing: 7,
          runSpacing: 7,
          alignment: WrapAlignment.center,
          children: [
            for (final l in legs)
              InkWell(
                onTap: () => gc.pickLegend(l.id),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 148,
                  margin: const EdgeInsets.only(bottom: 3),
                  padding: const EdgeInsets.all(8),
                  decoration: PixelTheme.raised25D(
                    base: PixelTheme.bg,
                    borderColor: Color(l.colorValue),
                    borderWidth: 1.6,
                    radius: 8,
                    depth: 3.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${l.name} • ${l.title}',
                        style: TextStyle(
                          color: Color(l.colorValue),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        l.description,
                        style: const TextStyle(color: PixelTheme.textPrimary, fontSize: 9.2),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Radiant / Shadow / Artifact / Seasonal Item Armory
  static Widget armorySelect(GameController gc) {
    final title = gc.match.armoryTitle ?? 'KHO VŨ KHÍ ĐẶC BIỆT';
    final ids = gc.match.armoryItemOptions;
    return _shell(
      title: title,
      subtitle: 'Chọn 1 trang bị độc quyền để thêm vào túi đồ!',
      accent: const Color(0xFFFEF08A),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final id in ids)
              Builder(builder: (_) {
                final it = ItemsData.byId(id);
                if (it == null) return const SizedBox.shrink();
                return Padding(
                  padding: const EdgeInsets.fromLTRB(5, 0, 5, 4),
                  child: InkWell(
                    onTap: () => gc.pickArmoryItem(id),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      width: 184,
                      padding: const EdgeInsets.all(9),
                      decoration: PixelTheme.raised25D(
                        base: PixelTheme.bg,
                        borderColor: it.category.color,
                        borderWidth: 1.8,
                        radius: 8,
                        depth: 3.5,
                        glowColor: it.category.color,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PixelItemIcon(item: it, size: 32),
                          const SizedBox(height: 4),
                          Text(
                            it.category.badge,
                            style: TextStyle(
                              color: it.category.color,
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            ItemsData.displayNameFor(it.id, gc.set),
                            textAlign: TextAlign.center,
                            softWrap: true,
                            style: const TextStyle(
                              color: PixelTheme.textPrimary,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 4),
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxHeight: 110),
                            child: SingleChildScrollView(
                              child: Text(
                                ItemsData.displayDescriptionFor(it.id, gc.set),
                                textAlign: TextAlign.center,
                                softWrap: true,
                                style: const TextStyle(
                                  color: PixelTheme.textMuted,
                                  fontSize: 9.2,
                                  height: 1.28,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  /// Set 11 & Opening Encounters
  static Widget encounterEvent(GameController gc) {
    final enc = EncountersData.encounterById(gc.match.pendingEncounterId);
    final accent = enc != null ? Color(enc.colorValue) : PixelTheme.cyan;
    return _shell(
      title: 'KỲ NGỘ: ${enc?.name ?? "Bí Ẩn"}',
      subtitle: 'Gặp gỡ ${enc?.championName ?? "Tướng"} • [${enc?.badge ?? "EVENT"}]',
      accent: accent,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        child: Text(
          enc?.description ?? 'Một sự kiện bất ngờ vừa diễn ra trên toàn sảnh đấu!',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: PixelTheme.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      footer: PixelButton(
        label: 'TIẾP TỤC',
        color: accent,
        textColor: Colors.black,
        icon: Icons.check_circle_outline,
        onPressed: gc.dismissEncounter,
      ),
    );
  }

  /// Set 13 Anomaly (4-6) with target unit picker & 1g reroll
  static Widget anomalySelect(GameController gc) {
    final targetId = gc.match.pendingAnomalyTargetUnitId;
    final board = gc.human.boardUnits;
    return _shell(
      title: 'DỊ THƯỜNG ARCANE (4-6)',
      subtitle: 'Chọn tướng trên bàn rồi chọn 1 hiệu ứng tiến hóa vĩnh viễn!',
      accent: const Color(0xFFC084FC),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (board.isNotEmpty)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final u in board)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: InkWell(
                        onTap: () => gc.selectAnomalyTarget(u.id),
                        borderRadius: BorderRadius.circular(6),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: targetId == u.id
                                ? const Color(0x44C084FC)
                                : PixelTheme.bg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: targetId == u.id
                                  ? const Color(0xFFC084FC)
                                  : PixelTheme.border,
                            ),
                          ),
                          child: Text(
                            '${gc.set.getChampion(u.championId)?.name ?? u.championId} ${'★' * u.starLevel}',
                            style: const TextStyle(
                              color: PixelTheme.textPrimary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final id in gc.match.pendingAnomalyOptions)
                Builder(builder: (_) {
                  final a = AnomaliesPowerUpsData.anomalyById(id);
                  if (a == null) return const SizedBox.shrink();
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: InkWell(
                        onTap: () => gc.pickAnomaly(id),
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 3),
                          padding: const EdgeInsets.all(8),
                          decoration: PixelTheme.raised25D(
                            base: PixelTheme.bg,
                            borderColor: Color(a.colorValue),
                            borderWidth: 1.7,
                            radius: 8,
                            depth: 3.0,
                          ),
                          child: Column(
                            children: [
                              Text(
                                a.name,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Color(a.colorValue),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                a.description,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: PixelTheme.textPrimary, fontSize: 9.5),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
            ],
          ),
        ],
      ),
      footer: PixelButton(
        label: 'ĐỔI DỊ THƯỜNG (1g) • Bạn có ${gc.human.gold}g',
        icon: Icons.refresh,
        onPressed: gc.rerollAnomaly,
      ),
    );
  }

  /// Set 15 Power Snax / Power Ups
  static Widget powerUpSelect(GameController gc) {
    final unit = gc.match.pendingPowerUpUnitId != null
        ? gc.human.findUnitById(gc.match.pendingPowerUpUnitId!)
        : null;
    final uname = unit != null
        ? (gc.set.getChampion(unit.championId)?.name ?? 'Tướng')
        : 'Tướng';
    return _shell(
      title: 'THỨC TỈNH POWER SNAX: $uname',
      subtitle: 'Chọn 1 tuyệt kỹ Anime (có thể tháo chuyển tự do)!',
      accent: const Color(0xFFF97316),
      child: Row(
        children: [
          for (final id in gc.match.pendingPowerUpOptions)
            Builder(builder: (_) {
              final p = AnomaliesPowerUpsData.powerUpById(id);
              if (p == null) return const SizedBox.shrink();
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 0, 4, 3),
                  child: InkWell(
                    onTap: () => gc.pickPowerUp(id),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.all(9),
                      decoration: PixelTheme.raised25D(
                        base: PixelTheme.bg,
                        borderColor: Color(p.colorValue),
                        borderWidth: 1.8,
                        radius: 8,
                        depth: 3.2,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            p.name,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Color(p.colorValue),
                              fontSize: 11.2,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            p.description,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: PixelTheme.textPrimary, fontSize: 9.6),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  /// Set 14 Hacked Egg choice
  static Widget hackChoice(GameController gc) {
    return _shell(
      title: 'BIẾN CỐ HACK: TRỨNG BÍ ẨN (MÙA 14)',
      subtitle: 'Chọn thời gian ấp trứng — càng lâu phần thưởng càng khủng!',
      accent: const Color(0xFF06B6D4),
      child: Row(
        children: [
          for (int i = 0; i < gc.match.pendingHackOptions.length; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 3),
                child: InkWell(
                  onTap: () => gc.pickHackChoice(i),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: PixelTheme.raised25D(
                      base: PixelTheme.bg,
                      borderColor: const Color(0xFF06B6D4),
                      borderWidth: 1.7,
                      radius: 8,
                      depth: 3.2,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${gc.match.pendingHackOptions[i]['label']}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: PixelTheme.gold,
                            fontSize: 11.2,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${gc.match.pendingHackOptions[i]['desc']}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: PixelTheme.textPrimary, fontSize: 9.6),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Set 17 Realm of the Gods offering (replaces Carousel!)
  static Widget godOfferingSelect(GameController gc) {
    return _shell(
      title: 'CÕI CHƯ THẦN (THAY VÒNG ĐI CHỢ)',
      subtitle: 'Chọn 1 lễ vật Thần Không Gian • Tích phiếu để nhận Thần Ân 4-4/4-7!',
      accent: const Color(0xFF60A5FA),
      child: Row(
        children: [
          for (final off in gc.match.pendingGodOfferings)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
                child: InkWell(
                  onTap: () => gc.pickGodOffering(off['godId'] as String),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: PixelTheme.raised25D(
                      base: PixelTheme.bg,
                      borderColor: Color(off['colorValue'] as int),
                      borderWidth: 2.0,
                      radius: 10,
                      depth: 3.8,
                      glowColor: Color(off['colorValue'] as int),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'THẦN ${off['name']}'.toUpperCase(),
                          style: TextStyle(
                            color: Color(off['colorValue'] as int),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          '${off['domain']}',
                          style: const TextStyle(color: PixelTheme.textMuted, fontSize: 9.5),
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Color(off['colorValue'] as int).withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            '${off['rewardLabel']}',
                            style: const TextStyle(
                              color: PixelTheme.textPrimary,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Phiếu: ${gc.human.godVotes[off['godId']] ?? 0}',
                          style: const TextStyle(color: PixelTheme.gold, fontSize: 9.5, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
