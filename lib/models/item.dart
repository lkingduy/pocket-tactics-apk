import 'package:flutter/painting.dart';
import 'set_definition.dart';

class ItemDefinition {
  final String id;
  final String name;
  final String shortName;
  final String description;
  final bool isComponent;
  final bool isEmblem;
  final bool isCrown;
  final bool isConsumable;
  final String? emblemComponent; // e.g. 'sword' -> resolves season trait dynamically
  final String colorHex;
  final String accentHex;
  final String iconKey;
  final List<String> recipe; // 2 component IDs if combined
  final StatBonus stats;
  final String? passiveKey;

  const ItemDefinition({
    required this.id,
    required this.name,
    required this.shortName,
    required this.description,
    required this.isComponent,
    this.isEmblem = false,
    this.isCrown = false,
    this.isConsumable = false,
    this.emblemComponent,
    required this.colorHex,
    required this.accentHex,
    required this.iconKey,
    this.recipe = const [],
    required this.stats,
    this.passiveKey,
  });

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
