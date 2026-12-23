import 'package:flutter/painting.dart';
import 'set_definition.dart';

enum ItemCategory {
  component,
  combined,
  emblem,
  crown,
  radiant,
  shadow,
  artifact,
  support,
  seasonal;

  String get badge => switch (this) {
        ItemCategory.component => 'MẢNH',
        ItemCategory.combined => 'LỚN',
        ItemCategory.emblem => 'ẤN',
        ItemCategory.crown => 'VƯƠNG MIỆN',
        ItemCategory.radiant => 'ÁNH SÁNG',
        ItemCategory.shadow => 'HẮC ÁM',
        ItemCategory.artifact => 'TẠO TÁC',
        ItemCategory.support => 'HỖ TRỢ',
        ItemCategory.seasonal => 'MÙA RIÊNG',
      };

  Color get color => switch (this) {
        ItemCategory.radiant => const Color(0xFFFEF08A),
        ItemCategory.shadow => const Color(0xFFA855F7),
        ItemCategory.artifact => const Color(0xFFF97316),
        ItemCategory.support => const Color(0xFF34D399),
        ItemCategory.seasonal => const Color(0xFF38BDF8),
        ItemCategory.crown => const Color(0xFFFACC15),
        ItemCategory.emblem => const Color(0xFFFBBF24),
        _ => const Color(0xFFCBD5E1),
      };
}

class ItemDefinition {
  final String id;
  final String name;
  final String shortName;
  final String description;
  final bool isComponent;
  final bool isEmblem;
  final bool isCrown;
  final bool isConsumable;
  final bool isFryingPanEmblem;
  final String? emblemComponent; // e.g. 'sword' -> resolves season trait dynamically
  final String colorHex;
  final String accentHex;
  final String iconKey;
  final List<String> recipe; // 2 component IDs if combined
  final StatBonus stats;
  final String? passiveKey;
  final ItemCategory? explicitCategory;
  final int? seasonNumber; // Non-null if exclusive to a specific TFT season
  final String? seasonalGroup; // e.g. 'shimmerscale', 'inkshadow', 'chembaron', 'exotech'

  const ItemDefinition({
    required this.id,
    required this.name,
    required this.shortName,
    required this.description,
    required this.isComponent,
    this.isEmblem = false,
    this.isCrown = false,
    this.isConsumable = false,
    this.isFryingPanEmblem = false,
    this.emblemComponent,
    required this.colorHex,
    required this.accentHex,
    required this.iconKey,
    this.recipe = const [],
    required this.stats,
    this.passiveKey,
    this.explicitCategory,
    this.seasonNumber,
    this.seasonalGroup,
  });

  ItemCategory get category {
    if (explicitCategory != null) return explicitCategory!;
    if (isCrown) return ItemCategory.crown;
    if (isEmblem) return ItemCategory.emblem;
    if (isComponent) return ItemCategory.component;
    return ItemCategory.combined;
  }

  bool get isSpecialTier =>
      category == ItemCategory.radiant ||
      category == ItemCategory.shadow ||
      category == ItemCategory.artifact ||
      category == ItemCategory.support ||
      category == ItemCategory.seasonal;

  Color get color => parseHexColor(colorHex);
  Color get accent => parseHexColor(accentHex);
}

/// Drag payload carrying exact item bag index and item ID so duplicate
/// components (e.g. sword + sword) can be combined without self-matching.
class BagItemDragData {
  final int bagIndex;
  final String itemId;

  const BagItemDragData(this.bagIndex, this.itemId);
}
