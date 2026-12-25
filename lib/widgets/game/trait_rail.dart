import 'package:material_ui/material_ui.dart';
import '../../engine/synergy_calculator.dart';
import '../../models/set_definition.dart';
import '../pixel_widgets.dart';
import 'trait_icon.dart';

/// TFT-style left trait rail showing hexagonal icon badges, visible trait name,
/// tier breakpoints, and count. Tapping any trait opens the full Trait Detail popup.
class TraitRail extends StatelessWidget {
  final List<ActiveTrait> traits;
  final void Function(ActiveTrait activeTrait) onTraitTap;

  const TraitRail({
    super.key,
    required this.traits,
    required this.onTraitTap,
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

          final nextTierCount = at.trait.tiers
              .where((t) => t.count > at.count)
              .map((t) => t.count)
              .firstOrNull;
          final maxTierCount = at.trait.tiers.isNotEmpty
              ? at.trait.tiers.last.count
              : at.count;
          final targetCount = nextTierCount ?? maxTierCount;

          return Tooltip(
            message: at.trait.name,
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
                        padding: const EdgeInsets.fromLTRB(14, 1, 5, 1),
                        decoration: BoxDecoration(
                          color: active
                              ? const Color(0xDD11151E)
                              : const Color(0xB80B0E15),
                          borderRadius: const BorderRadius.only(
                            topRight: Radius.circular(5),
                            bottomRight: Radius.circular(5),
                          ),
                          border: Border.all(
                            color: active
                                ? tc.withValues(alpha: 0.72)
                                : const Color(0xFF333B48),
                            width: active ? 1.0 : 0.8,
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
                                fontSize: 8.8,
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
                                    fontSize: 8.2,
                                    fontWeight: FontWeight.w900,
                                    height: 1.05,
                                  ),
                                ),
                                if (at.trait.tiers.length > 1) ...[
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
