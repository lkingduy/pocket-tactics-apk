import 'package:flutter/painting.dart';
import 'set_definition.dart';

class ItemDefinition {
  final String id;
  final String name;
  final String shortName;
  final String description;
  final bool isComponent;
  final String colorHex;
  final String accentHex;
  final String iconKey;
  final List<String> recipe; // 2 component IDs if combined
  final StatBonus stats;
  final String? passiveKey; // e.g. burn, giantSlayer, shieldStart, manaStart, spellCrit, revive

  const ItemDefinition({
    required this.id,
    required this.name,
    required this.shortName,
    required this.description,
    required this.isComponent,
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
