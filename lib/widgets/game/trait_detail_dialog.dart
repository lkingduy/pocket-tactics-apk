import 'package:material_ui/material_ui.dart';
import '../../data/items_data.dart';
import '../../engine/synergy_calculator.dart';
import '../../engine/trait_mechanics.dart';
import '../../models/player_state.dart';
import '../../models/set_definition.dart';
import '../pixel_widgets.dart';
import 'champion_card.dart';
import 'trait_icon.dart';

/// Shows a rich TFT-style Trait Detail popup listing:
/// - Trait icon, name, description
/// - All synergy tier breakpoints (highlighting currently active tier)
/// - ALL champions in the current set belonging to that trait, sorted by cost,
///   highlighting which ones the player currently owns (board / bench).
void showTraitDetailDialog({
  required BuildContext context,
  required SetDefinition set,
  required TraitDefinition trait,
  PlayerState? player,
  ActiveTrait? activeTrait,
  List<String> collabChampionIds = const [],
  void Function(ChampionDefinition champ)? onChampionTap,
}) {
  // Collect champions belonging to this trait (native or via player's bonusTraitId/emblem/S19 Collab)
  final ownedBoardIds = <String>{};
  final ownedBenchIds = <String>{};
  final bonusHolderIds = <String>{};
  final isDynamicCollab =
      trait.id == 'collab' && set.features.hasCollabTrait && collabChampionIds.isNotEmpty;

  if (player != null) {
    for (final u in player.boardUnits) {
      ownedBoardIds.add(u.championId);
      if (u.bonusTraitId == trait.id ||
          SynergyCalculator.effectiveTraitsOf(
            u,
            set,
            collabChampionIds: collabChampionIds,
          ).contains(trait.id)) {
        final c = set.getChampion(u.championId);
        if (c != null && !c.traits.contains(trait.id)) {
          bonusHolderIds.add(u.championId);
        }
      }
    }
    for (final u in player.benchUnits) {
      ownedBenchIds.add(u.championId);
    }
  }

  final champs = set.champions
      .where((c) =>
          c.traits.contains(trait.id) ||
          bonusHolderIds.contains(c.id) ||
          (isDynamicCollab && collabChampionIds.contains(c.id)))
      .toList()
    ..sort((a, b) {
      final byCost = a.cost.compareTo(b.cost);
      if (byCost != 0) return byCost;
      return a.name.compareTo(b.name);
    });

  final currentCount = activeTrait?.count ?? 0;

  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520, maxHeight: 420),
        child: Container(
          decoration: PixelTheme.raised25D(
            base: PixelTheme.panel,
            borderColor: trait.color,
            borderWidth: 2.0,
            radius: 12,
            depth: 5.5,
            glowColor: trait.color,
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  TraitIcon(
                    trait: trait,
                    size: 36,
                    showHexFrame: true,
                    frameFill: trait.color.withValues(alpha: 0.16),
                    frameColor: trait.color,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                trait.name,
                                style: TextStyle(
                                  color: trait.color,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            if (trait.teamWide) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: trait.color.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  'Toàn đội',
                                  style: TextStyle(
                                    color: trait.color,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (player != null)
                          Text(
                            'Đang kích hoạt: $currentCount tướng trên bàn • Tổng ${champs.length} tướng thuộc hệ',
                            style: const TextStyle(
                              color: PixelTheme.textMuted,
                              fontSize: 10.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    icon: const Icon(Icons.close, color: Colors.white70),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trait.description,
                        style: const TextStyle(
                          color: PixelTheme.textPrimary,
                          fontSize: 12,
                          height: 1.3,
                        ),
                      ),
                      if (trait.emblemComponent != null ||
                          trait.panEmblemComponent != null ||
                          trait.tiers.any((t) => t.count >= 2))
                        _buildTraitEmblemRecipeBadge(trait, set),
                      if (player != null)
                        Builder(builder: (_) {
                          final tracker = TraitMechanics.getTraitTrackerInfo(
                            player,
                            set,
                            trait,
                            activeTrait: activeTrait,
                          );
                          if (tracker == null) return const SizedBox.shrink();
                          final ratio = (tracker.targetValue != null && tracker.targetValue! > 0)
                              ? (tracker.currentValue / tracker.targetValue!).clamp(0.0, 1.0)
                              : null;
                          return Container(
                            key: const Key('trait_tracker_panel'),
                            margin: const EdgeInsets.only(top: 8),
                            padding: const EdgeInsets.all(9),
                            decoration: BoxDecoration(
                              color: Color.lerp(tracker.accentColor, const Color(0xFF0A0F18), 0.84),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: tracker.accentColor.withValues(alpha: 0.78),
                                width: 1.2,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.auto_graph_rounded, size: 14, color: tracker.accentColor),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        'CỘNG DỒN & PHẦN THƯỞNG ĐẶC BIỆT • ${tracker.title}',
                                        style: TextStyle(
                                          color: tracker.accentColor,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: tracker.accentColor.withValues(alpha: 0.22),
                                        borderRadius: BorderRadius.circular(5),
                                        border: Border.all(color: tracker.accentColor, width: 0.9),
                                      ),
                                      child: Text(
                                        tracker.badgeText,
                                        style: TextStyle(
                                          color: tracker.accentColor,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (ratio != null) ...[
                                  const SizedBox(height: 6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: LinearProgressIndicator(
                                      value: ratio,
                                      minHeight: 7,
                                      backgroundColor: const Color(0xFF0B1120),
                                      valueColor: AlwaysStoppedAnimation<Color>(tracker.accentColor),
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 5),
                                Text(
                                  tracker.statusDetail,
                                  style: const TextStyle(
                                    color: PixelTheme.textPrimary,
                                    fontSize: 11,
                                    height: 1.25,
                                  ),
                                ),
                                if (tracker.lastReward != null && tracker.lastReward!.isNotEmpty) ...[
                                  const SizedBox(height: 5),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xAA422006),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: PixelTheme.tftGold.withValues(alpha: 0.7), width: 0.8),
                                    ),
                                    child: Text(
                                      'Thưởng gần nhất: ${tracker.lastReward!}',
                                      style: const TextStyle(
                                        color: PixelTheme.tftGoldBright,
                                        fontSize: 9.8,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
                      const SizedBox(height: 8),
                      // Tiers list
                      for (final tier in trait.tiers)
                        Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: activeTrait?.activeTier?.count == tier.count
                                ? trait.color.withValues(alpha: 0.22)
                                : PixelTheme.bg,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: activeTrait?.activeTier?.count == tier.count
                                  ? trait.color
                                  : PixelTheme.border,
                              width: activeTrait?.activeTier?.count == tier.count
                                  ? 1.5
                                  : 0.8,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 24,
                                height: 22,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: currentCount >= tier.count
                                      ? _tierColor(tier.tier)
                                      : PixelTheme.panelLight,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  '${tier.count}',
                                  style: TextStyle(
                                    color: currentCount >= tier.count
                                        ? Colors.black
                                        : PixelTheme.textMuted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  tier.label,
                                  style: TextStyle(
                                    color: currentCount >= tier.count
                                        ? PixelTheme.textPrimary
                                        : PixelTheme.textMuted,
                                    fontSize: 11.5,
                                    fontWeight:
                                        activeTrait?.activeTier?.count ==
                                                tier.count
                                            ? FontWeight.w800
                                            : FontWeight.normal,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 2,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            'TƯỚNG THUỘC ${trait.name.toUpperCase()} (${champs.length})',
                            style: const TextStyle(
                              color: PixelTheme.gold,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.4,
                            ),
                          ),
                          if (player != null)
                            const Text(
                              '✔ Đã có • Mờ: Chưa có',
                              style: TextStyle(
                                color: PixelTheme.textMuted,
                                fontSize: 9.5,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Champions grid
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final champ in champs)
                            _TraitChampionTile(
                              champion: champ,
                              onBoard: ownedBoardIds.contains(champ.id),
                              onBench: ownedBenchIds.contains(champ.id),
                              hasAnyPlayerContext: player != null,
                              isEmblemBonus: bonusHolderIds.contains(champ.id),
                              onTap: () {
                                if (onChampionTap != null) {
                                  Navigator.of(ctx).pop();
                                  onChampionTap(champ);
                                } else {
                                  showChampionDetailDialog(
                                    context: context,
                                    set: set,
                                    champion: champ,
                                    readOnly: true,
                                    onTraitTap: (t) => showTraitDetailDialog(
                                      context: context,
                                      set: set,
                                      trait: t,
                                      player: player,
                                    ),
                                  );
                                }
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: PixelButton(
                  label: 'Đóng',
                  fontSize: 12,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 9),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Color _tierColor(String tier) => switch (tier) {
      'prismatic' => const Color(0xFFC084FC),
      'gold' => const Color(0xFFFACC15),
      'silver' => const Color(0xFFCBD5E1),
      'bronze' => const Color(0xFFD97706),
      _ => PixelTheme.textMuted,
    };

Widget _buildTraitEmblemRecipeBadge(TraitDefinition trait, SetDefinition set) {
  final spatCompId = trait.emblemComponent;
  final panCompId = trait.panEmblemComponent;
  final isPan = spatCompId == null && panCompId != null;
  final compId = spatCompId ?? panCompId;
  final baseId = isPan ? 'frying_pan' : 'spatula';
  final baseItem = ItemsData.byId(baseId);
  final compItem = compId != null ? ItemsData.byId(compId) : null;
  final emblemItem = compId != null
      ? ItemsData.byId(isPan ? 'emblem_pan_$compId' : 'emblem_$compId')
      : null;

  if (baseItem != null && compItem != null && emblemItem != null) {
    final badgeColor =
        isPan ? const Color(0xFFF59E0B) : const Color(0xFFFACC15);
    return Container(
      key: Key('trait_emblem_recipe_${trait.id}'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Color.lerp(badgeColor, const Color(0xFF0B1120), 0.86),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: badgeColor.withValues(alpha: 0.78), width: 1.1),
      ),
      child: Wrap(
        spacing: 5,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            'Công thức ${ItemsData.displayNameFor(emblemItem.id, set)}:',
            style: TextStyle(
              color: badgeColor,
              fontSize: 10.6,
              fontWeight: FontWeight.w900,
            ),
          ),
          PixelItemIcon(item: baseItem, size: 17),
          Text(
            baseItem.shortName,
            style: const TextStyle(
              color: PixelTheme.textPrimary,
              fontSize: 10.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          const Text('+', style: TextStyle(color: Colors.white60, fontSize: 11)),
          PixelItemIcon(item: compItem, size: 17),
          Text(
            compItem.shortName,
            style: const TextStyle(
              color: PixelTheme.textPrimary,
              fontSize: 10.4,
              fontWeight: FontWeight.w700,
            ),
          ),
          Text('→', style: TextStyle(color: badgeColor, fontSize: 11, fontWeight: FontWeight.w900)),
          PixelItemIcon(item: emblemItem, size: 19),
        ],
      ),
    );
  }

  final tome = ItemsData.byId('tome_of_traits');
  return Container(
    key: Key('trait_emblem_recipe_${trait.id}'),
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0xAA172033),
      borderRadius: BorderRadius.circular(7),
      border: Border.all(color: PixelTheme.border, width: 0.9),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (tome != null) ...[
          PixelItemIcon(item: tome, size: 16),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            'Ấn ${trait.name}: Không ghép từ Xẻng/Chảo • Nhận qua Sách Chọn Ấn',
            style: const TextStyle(
              color: PixelTheme.textMuted,
              fontSize: 10.0,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _TraitChampionTile extends StatelessWidget {
  final ChampionDefinition champion;
  final bool onBoard;
  final bool onBench;
  final bool hasAnyPlayerContext;
  final bool isEmblemBonus;
  final VoidCallback onTap;

  const _TraitChampionTile({
    required this.champion,
    required this.onBoard,
    required this.onBench,
    required this.hasAnyPlayerContext,
    required this.isEmblemBonus,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final owned = onBoard || onBench;
    final costColor = PixelTheme.costColor(champion.shopTier);
    final dimmed = hasAnyPlayerContext && !owned;
    final borderCol = onBoard
        ? PixelTheme.gold
        : owned
            ? PixelTheme.green
            : costColor;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Opacity(
        opacity: dimmed ? 0.48 : 1.0,
        child: Container(
          width: 78,
          margin: const EdgeInsets.only(bottom: 3.0),
          decoration: PixelTheme.raised25D(
            base: PixelTheme.bg,
            borderColor: borderCol,
            borderWidth: owned ? 2.2 : 1.3,
            radius: 8,
            depth: 2.8,
            glowColor: onBoard ? PixelTheme.gold : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 78,
                height: 62,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    PixelUnitIcon(champion: champion, size: 68),
                    if (owned)
                      Positioned(
                        top: 2,
                        right: 2,
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: onBoard ? PixelTheme.gold : PixelTheme.green,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.check,
                            size: 11,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    if (isEmblemBonus)
                      Positioned(
                        top: 2,
                        left: 2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 3, vertical: 1),
                          decoration: BoxDecoration(
                            color: PixelTheme.purple,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Text(
                            'ẤN',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 7.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      bottom: 2,
                      right: 2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 0.5),
                        decoration: BoxDecoration(
                          color: const Color(0xDD0A0E17),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${champion.cost}g',
                          style: TextStyle(
                            color: PixelTheme.gold,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                color: Color.lerp(costColor, Colors.black, 0.65),
                child: Text(
                  champion.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
