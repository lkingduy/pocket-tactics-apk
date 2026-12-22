import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/augments_data.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/models/augment.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/services/set_repository.dart';

void main() {
  group('Season JSON packs', () {
    test('all 5 bundled sets load, validate, and have 22 unique champions', () {
      for (final assetPath in SetRepository.bundledSetAssets) {
        final file = File(assetPath);
        expect(file.existsSync(), isTrue, reason: 'Missing $assetPath');
        final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final setDef = SetDefinition.fromJson(decoded);
        expect(setDef.validate(), isEmpty, reason: 'Validation failed for $assetPath');
        expect(setDef.champions.length, 22, reason: '${setDef.id} champion count');
        expect(setDef.traits.length, greaterThanOrEqualTo(8));
      }
    });

    test('Set 7 dragons occupy 2 slots and grant +3 origin trait', () {
      final raw = File('assets/sets/set_07_dragons.json').readAsStringSync();
      final set7 = SetDefinition.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final dragons = set7.champions.where((c) => c.isDragon).toList();
      expect(dragons.length, greaterThanOrEqualTo(4));
      for (final d in dragons) {
        expect(d.slots, 2);
        expect(d.traitBonusCount, 3);
      }
    });
  });

  group('Items & Augments', () {
    test('has 8 base components and all 36 unique combined items', () {
      expect(ItemsData.components.length, 8);
      expect(ItemsData.combinedItems.length, 36);

      final seenResults = <String>{};
      final comps = ItemsData.componentIds;
      for (int i = 0; i < comps.length; i++) {
        for (int j = i; j < comps.length; j++) {
          final ab = ItemsData.combineItems(comps[i], comps[j]);
          final ba = ItemsData.combineItems(comps[j], comps[i]);
          expect(ab, isNotNull, reason: 'Missing combo ${comps[i]} + ${comps[j]}');
          expect(ba?.id, ab!.id, reason: 'Combo must be order-independent');
          seenResults.add(ab.id);
        }
      }
      expect(seenResults.length, 36);
    });

    test('has 18 augments across Silver, Gold, and Prismatic tiers', () {
      expect(AugmentsData.allAugments.length, 18);
      expect(AugmentsData.byTier(AugmentTier.silver).length, 6);
      expect(AugmentsData.byTier(AugmentTier.gold).length, 6);
      expect(AugmentsData.byTier(AugmentTier.prismatic).length, 6);
    });
  });
}
