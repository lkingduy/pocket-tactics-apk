import 'package:material_ui/material_ui.dart';
import '../../engine/synergy_calculator.dart';
import '../../models/set_definition.dart';
import '../pixel_widgets.dart';
import 'trait_icon.dart';

/// Compact TFT-style left trait rail showing hexagonal icon badges + count.
/// Tapping any trait opens the full Trait Detail popup with champion list.
class TraitRail extends StatelessWidget {
  final List<ActiveTrait> traits;
  final void Function(ActiveTrait activeTrait) onTraitTap;

  const TraitRail({
    super.key,
    required this.traits,
    required this.onTraitTap,
  });

  static Color tierColor(String? tier) => switch (tier) {
        'prismatic' => const Color(0xFFC084FC),
        'gold' => const Color(0xFFFACC15),
        'silver' => const Color(0xFFCBD5E1),
        'bronze' => const Color(0xFFD97706),
        _ => PixelTheme.textMuted,
      };

  @override
  Widget build(BuildContext context) {
    if (traits.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      width: 58,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
        itemCount: traits.length,
        separatorBuilder: (_, _) => const SizedBox(height: 4),
        itemBuilder: (_, idx) {
          final at = traits[idx];
          final active = at.isActive;
          final tc = tierColor(at.activeTier?.tier);
          final nextTier = at.trait.tiers
              .where((t) => t.count > at.count)
              .map((t) => t.count)
              .firstOrNull;

          return Tooltip(
            message: at.trait.name,
            child: InkWell(
              onTap: () => onTraitTap(at),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: active
                      ? const Color(0xDD131B2A)
                      : const Color(0xB80A0E17),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: active ? tc : PixelTheme.border.withValues(alpha: 0.75),
                    width: active ? 1.6 : 0.9,
                  ),
                  boxShadow: active
                      ? [
                          BoxShadow(
                            color: tc.withValues(alpha: 0.25),
                            blurRadius: 4,
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    TraitIcon(
                      trait: at.trait,
                      size: 22,
                      showHexFrame: true,
                      frameFill: active
                          ? tc.withValues(alpha: 0.25)
                          : const Color(0xCC0A0E17),
                      frameColor: active ? tc : at.trait.color.withValues(alpha: 0.65),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            '${at.count}',
                            style: TextStyle(
                              color: active ? tc : PixelTheme.textPrimary,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              height: 1.0,
                            ),
                          ),
                          if (nextTier != null)
                            Text(
                              '/$nextTier',
                              style: const TextStyle(
                                color: PixelTheme.textMuted,
                                fontSize: 7.5,
                                fontWeight: FontWeight.bold,
                                height: 1.05,
                              ),
                            )
                          else if (active)
                            Text(
                              'MAX',
                              style: TextStyle(
                                color: tc,
                                fontSize: 6.8,
                                fontWeight: FontWeight.w900,
                                height: 1.05,
                              ),
                            ),
                        ],
                      ),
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
