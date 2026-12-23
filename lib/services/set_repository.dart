import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/set_definition.dart';

class SetRepository {
  static const String _customSetsKey = 'pocket_tactics_custom_sets_v1';

  static const List<String> bundledSetAssets = [
    'assets/sets/set_01_classic.json',
    'assets/sets/set_02_elements.json',
    'assets/sets/set_03_galaxies.json',
    'assets/sets/set_04_fates.json',
    'assets/sets/set_05_reckoning.json',
    'assets/sets/set_06_hextech.json',
    'assets/sets/set_07_dragons.json',
    'assets/sets/set_08_monsters.json',
    'assets/sets/set_09_runeterra.json',
    'assets/sets/set_10_remix.json',
    'assets/sets/set_11_inkborn.json',
    'assets/sets/set_12_magic.json',
    'assets/sets/set_13_arcane.json',
    'assets/sets/set_14_cyber.json',
    'assets/sets/set_15_coliseum.json',
    'assets/sets/set_16_lore.json',
    'assets/sets/set_17_spacegods.json',
    'assets/sets/set_18_wilds.json',
    'assets/sets/set_19_prismatic.json',
  ];

  static Future<List<SetDefinition>> loadAllSets({AssetBundle? bundle}) async {
    final assetBundle = bundle ?? rootBundle;
    final results = <SetDefinition>[];
    for (final path in bundledSetAssets) {
      final raw = await assetBundle.loadString(path);
      final map = jsonDecode(raw) as Map<String, dynamic>;
      results.add(SetDefinition.fromJson(map, isCustom: false));
    }

    final custom = await loadCustomSets();
    results.addAll(custom);
    return results;
  }

  static Future<List<SetDefinition>> loadCustomSets() async {
    final prefs = await SharedPreferences.getInstance();
    final rawList = prefs.getStringList(_customSetsKey) ?? const [];
    final sets = <SetDefinition>[];
    for (final raw in rawList) {
      try {
        final map = jsonDecode(raw) as Map<String, dynamic>;
        sets.add(SetDefinition.fromJson(map, isCustom: true));
      } catch (_) {
        // Ignore corrupted custom entries gracefully.
      }
    }
    return sets;
  }

  /// Validates and persists a custom season JSON string.
  /// Returns null on success, or a Vietnamese error message on failure.
  static Future<String?> saveCustomSetJson(String rawJson) async {
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map<String, dynamic>) {
        return 'JSON phải là một đối tượng (object) hợp lệ.';
      }
      final setDef = SetDefinition.fromJson(decoded, isCustom: true);
      final errors = setDef.validate();
      if (errors.isNotEmpty) {
        return errors.first;
      }

      final prefs = await SharedPreferences.getInstance();
      final existing = List<String>.from(
        prefs.getStringList(_customSetsKey) ?? const [],
      );
      existing.removeWhere((item) {
        try {
          final m = jsonDecode(item) as Map<String, dynamic>;
          return m['id'] == setDef.id;
        } catch (_) {
          return false;
        }
      });
      existing.add(jsonEncode(decoded));
      await prefs.setStringList(_customSetsKey, existing);
      return null;
    } catch (e) {
      return 'Lỗi đọc JSON: $e';
    }
  }

  static Future<void> deleteCustomSet(String setId) async {
    final prefs = await SharedPreferences.getInstance();
    final existing = List<String>.from(
      prefs.getStringList(_customSetsKey) ?? const [],
    );
    existing.removeWhere((item) {
      try {
        final m = jsonDecode(item) as Map<String, dynamic>;
        return m['id'] == setId;
      } catch (_) {
        return false;
      }
    });
    await prefs.setStringList(_customSetsKey, existing);
  }
}
