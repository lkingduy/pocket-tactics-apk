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
      width: 118,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 3),
        itemCount: traits.length,
        separatorBuilder: (_, _) => const SizedBox(height: 3.5),
        itemBuilder: (_, idx) {
          final at = traits[idx];
          final active = at.isActive;
          final tc = tierColor(at.activeTier?.tier);

          return Tooltip(
            message: at.trait.name,
            child: InkWell(
              onTap: () => onTraitTap(at),
              borderRadius: BorderRadius.circular(7),
              child: Container(
                height: 34,
                margin: const EdgeInsets.only(bottom: 2.0),
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: active
                    ? PixelTheme.raised25D(
                        base: const Color(0xEB182336),
                        borderColor: tc,
                        radius: 7,
                        borderWidth: 1.5,
                        depth: 2.4,
                        glowColor: tc,
                      )
                    : PixelTheme.raised25D(
                        base: const Color(0xD20C1220),
                        borderColor: PixelTheme.border.withValues(alpha: 0.78),
                        radius: 7,
                        borderWidth: 0.9,
                        depth: 1.6,
                      ),
                child: Row(
                  children: [
                    TraitIcon(
                      trait: at.trait,
                      size: 20,
                      showHexFrame: true,
                      frameFill: active
                          ? tc.withValues(alpha: 0.25)
                          : const Color(0xCC0A0E17),
                      frameColor:
                          active ? tc : at.trait.color.withValues(alpha: 0.65),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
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
                                  ? PixelTheme.textPrimary
                                  : PixelTheme.textMuted,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              height: 1.05,
                            ),
                          ),
                          const SizedBox(height: 1),
                          RichText(
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            text: TextSpan(
                              children: [
                                for (int t = 0; t < at.trait.tiers.length; t++) ...[
                                  if (t > 0)
                                    const TextSpan(
                                      text: ' › ',
                                      style: TextStyle(
                                        color: Color(0xFF475569),
                                        fontSize: 7.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  TextSpan(
                                    text: '${at.trait.tiers[t].count}',
                                    style: TextStyle(
                                      color: at.activeTier?.count ==
                                              at.trait.tiers[t].count
                                          ? tc
                                          : at.count >= at.trait.tiers[t].count
                                              ? PixelTheme.textPrimary
                                              : const Color(0xFF64748B),
                                      fontSize: 7.8,
                                      fontWeight: at.activeTier?.count ==
                                              at.trait.tiers[t].count
                                          ? FontWeight.w900
                                          : FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 2),
                    Container(
                      constraints: const BoxConstraints(minWidth: 17),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 3, vertical: 1.5),
                      alignment: Alignment.center,
                      decoration: PixelTheme.recessed25D(
                        base: active ? Color.lerp(tc, Colors.black, 0.72)! : const Color(0xAA070B12),
                        borderColor: active ? tc.withValues(alpha: 0.7) : PixelTheme.border.withValues(alpha: 0.5),
                        radius: 4,
                        borderWidth: 0.9,
                      ),
                      child: Text(
                        '${at.count}',
                        style: TextStyle(
                          color: active ? tc : PixelTheme.textPrimary,
                          fontSize: 10.2,
                          fontWeight: FontWeight.w900,
                          height: 1.0,
                        ),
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
