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

    test('has 24 augments across Silver, Gold, and Prismatic tiers + 4 portals', () {
      expect(AugmentsData.allAugments.length, 24);
      expect(AugmentsData.byTier(AugmentTier.silver).length, 8);
      expect(AugmentsData.byTier(AugmentTier.gold).length, 8);
      expect(AugmentsData.byTier(AugmentTier.prismatic).length, 8);
      expect(AugmentsData.hextechPortals.length, 4);
    });

    test('art_manifest maps all 110 champions to existing portrait PNGs', () {
      final manifest = jsonDecode(File('assets/art_manifest.json').readAsStringSync())
          as Map<String, dynamic>;
      expect(manifest.length, 110);
      for (final entry in manifest.entries) {
        final m = entry.value as Map<String, dynamic>;
        expect(File(m['portrait'] as String).existsSync(), isTrue,
            reason: 'Missing portrait for ${entry.key}');
        final chibi = m['chibi'] as String?;
        if (chibi != null) {
          expect(File(chibi).existsSync(), isTrue,
              reason: 'Missing chibi for ${entry.key}');
        }
      }
      expect(File('assets/ui/home_banner.png').existsSync(), isTrue);
    });
  });
}
