import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/augments_data.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/models/augment.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/services/set_repository.dart';

void main() {
  group('Season JSON packs (Full TFT Rosters)', () {
    test('all 19 bundled sets load, validate, and original 5 match exact TFT champion counts', () {
      const expectedCounts = {
        'set_01_classic': 57,
        'set_04_fates': 58,
        'set_06_hextech': 59,
        'set_07_dragons': 59,
        'set_10_remix': 60,
      };
      expect(SetRepository.bundledSetAssets.length, 19);
      for (final assetPath in SetRepository.bundledSetAssets) {
        final file = File(assetPath);
        expect(file.existsSync(), isTrue, reason: 'Missing $assetPath');
        final decoded = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final setDef = SetDefinition.fromJson(decoded);
        expect(setDef.validate(), isEmpty, reason: 'Validation failed for $assetPath');
        if (expectedCounts.containsKey(setDef.id)) {
          expect(setDef.champions.length, expectedCounts[setDef.id],
              reason: '${setDef.id} champion count');
        } else {
          expect(setDef.champions.length, greaterThanOrEqualTo(50));
        }
        expect(setDef.traits.length, greaterThanOrEqualTo(20));
      }
    });

    test('Set 7.5 dragons cost 6/7/8g, occupy 2 slots, roll at shopTier 3/4/5, and grant +3 origin trait', () {
      final raw = File('assets/sets/set_07_dragons.json').readAsStringSync();
      final set7 = SetDefinition.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final dragons = set7.champions.where((c) => c.isDragon).toList();
      expect(dragons.length, 12);
      for (final d in dragons) {
        expect(d.slots, 2);
        expect(d.traitBonusCount, 3);
        expect(d.cost == 6 || d.cost == 7 || d.cost == 8, isTrue);
        expect(d.shopTier == 3 || d.shopTier == 4 || d.shopTier == 5, isTrue);
      }
    });
  });

  group('Items & Augments', () {
    test('has 10 base components (8 + Spatula + Frying Pan), 36 combined items, 3 Crowns, and 16 Emblems', () {
      expect(ItemsData.standardComponents.length, 8);
      expect(ItemsData.components.length, 10);
      expect(ItemsData.combinedItems.length, 36);
      expect(ItemsData.crowns.length, 3);
      expect(ItemsData.emblems.length, 16);
      expect(ItemsData.combineItems('spatula', 'spatula')?.id, 'tacticians_crown');
      expect(ItemsData.combineItems('spatula', 'frying_pan')?.id, 'tacticians_cape');
      expect(ItemsData.combineItems('frying_pan', 'frying_pan')?.id, 'tacticians_shield');

      final passiveKeys = <String>{};
      for (final item in ItemsData.combinedItems) {
        expect(item.passiveKey, isNotNull, reason: '${item.id} missing passiveKey');
        passiveKeys.add(item.passiveKey!);
      }
      expect(passiveKeys.length, 36, reason: 'All 36 combined items must have distinct passiveKeys');

      final comps = ItemsData.componentIds;
      for (int i = 0; i < comps.length; i++) {
        for (int j = i; j < comps.length; j++) {
          final ab = ItemsData.combineItems(comps[i], comps[j]);
          final ba = ItemsData.combineItems(comps[j], comps[i]);
          expect(ab, isNotNull, reason: 'Missing combo ${comps[i]} + ${comps[j]}');
          expect(ba?.id, ab!.id, reason: 'Combo must be order-independent');
        }
      }
    });

    test('has 26 augments across Silver, Gold, and Prismatic tiers + 4 portals', () {
      expect(AugmentsData.allAugments.length, 26);
      expect(AugmentsData.byTier(AugmentTier.silver).length, 8);
      expect(AugmentsData.byTier(AugmentTier.gold).length, 9);
      expect(AugmentsData.byTier(AugmentTier.prismatic).length, 9);
      expect(AugmentsData.hextechPortals.length, 4);
    });

    test('art_manifest maps all 1209 champions to existing portraits AND non-null chibi sprites', () {
      final manifest = jsonDecode(File('assets/art_manifest.json').readAsStringSync())
          as Map<String, dynamic>;
      expect(manifest.length, 1210);
      for (final entry in manifest.entries) {
        final m = entry.value as Map<String, dynamic>;
        expect(File(m['portrait'] as String).existsSync(), isTrue,
            reason: 'Missing portrait for ${entry.key}');
        final chibi = m['chibi'] as String?;
        expect(chibi, isNotNull, reason: 'Null chibi for ${entry.key}');
        expect(File(chibi!).existsSync(), isTrue,
            reason: 'Missing chibi for ${entry.key}');
      }
      expect(File('assets/arenas/carousel_arena.png').existsSync(), isTrue);
      expect(File('assets/ui/home_banner.png').existsSync(), isTrue);
    });
  });
}
