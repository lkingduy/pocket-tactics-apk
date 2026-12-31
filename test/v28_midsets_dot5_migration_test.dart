import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/augments_data.dart';
import 'package:pocket_tactics/data/seasonal_augments_data.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/trait_mechanics.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/services/set_repository.dart';

SetDefinition _loadSet(String path) => SetDefinition.fromJson(
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
    );

PlayerState _makePlayer(
  String id,
  List<UnitInstance> units, {
  bool isHuman = true,
}) =>
    PlayerState(
      id: id,
      name: id,
      isHuman: isHuman,
      avatarColorHex: '#38BDF8',
      units: units,
    );

void main() {
  group('v7.7.0 Mid-set (.5) migration verification', () {
    test('All 7 mid-sets (3.5–9.5) have exact counts, titles, and flagship champs', () {
      final s3 = _loadSet('assets/sets/set_03_galaxies.json');
      expect(s3.name, contains('3.5'));
      expect(s3.champions.length, 57);
      expect(s3.traits.length, 24);

      final s4 = _loadSet('assets/sets/set_04_fates.json');
      expect(s4.name, contains('4.5'));
      expect(s4.champions.length, 58);
      expect(s4.traits.length, 27);
      final neeko = s4.getChampion('s4_neeko');
      expect(neeko, isNotNull);
      expect(neeko!.cost, 3);
      expect(neeko.traits, containsAll(['fabled', 'mystic']));
      expect(neeko.ability.name, 'Pháo Hạt');
      expect(s4.getChampion('s4_ornn'), isNotNull);
      expect(s4.getChampion('s4_samira'), isNotNull);
      expect(s4.getChampion('s4_swain'), isNotNull);
      expect(s4.features.hasArtifactArmory, isTrue);

      final s5 = _loadSet('assets/sets/set_05_reckoning.json');
      expect(s5.name, contains('5.5'));
      expect(s5.champions.length, 57);
      expect(s5.traits.length, 26);
      expect(s5.getChampion('s5_gwen'), isNotNull);
      expect(s5.getChampion('s5_akshan'), isNotNull);
      expect(s5.getChampion('s5_lucian'), isNotNull);
      expect(s5.features.hasRadiantArmory, isTrue);
      expect(s5.features.hasShadowArmory, isFalse);

      final s6 = _loadSet('assets/sets/set_06_hextech.json');
      expect(s6.name, contains('6.5'));
      expect(s6.champions.length, 59);
      expect(s6.traits.length, 27);
      expect(s6.getChampion('s6_silco'), isNotNull);
      expect(s6.getChampion('s6_zeri'), isNotNull);
      expect(s6.getChampion('s6_renata_glasc'), isNotNull);
      final colossus = s6.champions.where((c) => c.traits.contains('colossus')).toList();
      expect(colossus.length, 3);
      for (final c in colossus) {
        expect(c.slots, 2);
      }

      final s7 = _loadSet('assets/sets/set_07_dragons.json');
      expect(s7.name, contains('7.5'));
      expect(s7.champions.length, 59);
      expect(s7.traits.length, 29);
      final dragons = s7.champions.where((c) => c.isDragon).toList();
      expect(dragons.length, 12);
      for (final d in dragons) {
        expect(d.slots, 2);
        expect(d.traitBonusCount, 3);
        expect(d.cost == 6 || d.cost == 7 || d.cost == 8, isTrue);
        expect(d.shopTier == 3 || d.shopTier == 4 || d.shopTier == 5, isTrue);
      }
      expect(s7.getChampion('s7_sohm'), isNotNull);
      expect(s7.getChampion('s7_terra'), isNotNull);
      expect(s7.getChampion('s7_zippy'), isNotNull);
      expect(s7.getChampion('s7_nomsy'), isNotNull);

      final s8 = _loadSet('assets/sets/set_08_monsters.json');
      expect(s8.name, contains('8.5'));
      expect(s8.champions.length, 59);
      expect(s8.traits.length, 28);
      expect(s8.getChampion('s8_ultimate_ezreal')?.ability.type, AbilityType.laserBeam);
      expect(s8.getChampion('s8_blitzcrank')?.ability.customHandlerKey, isNull);
      expect(s8.getTrait('infiniteam'), isNotNull);
      expect(s8.getTrait('riftwalker'), isNotNull);

      final s9 = _loadSet('assets/sets/set_09_runeterra.json');
      expect(s9.name, contains('9.5'));
      expect(s9.champions.length, 59);
      expect(s9.traits.length, 28);
      expect(s9.getTrait('bilgewater'), isNotNull);
      expect(s9.getTrait('ixtal'), isNotNull);
      expect(s9.getTrait('vanquisher'), isNotNull);
      expect(s9.getTrait('darkin')?.tiers.length, 2);
      expect(AugmentsData.portalById('reg_ixtal'), isNotNull);
      expect(AugmentsData.portalById('reg_bilgewater'), isNotNull);
    });

    test('New .5 augments and 1,210/1,210 art_manifest entries exist on disk', () {
      for (final id in [
        's6_debonair_vip',
        's7_lagoon_seastone',
        's8_infiniteam_portal',
        's9_bilgewater_barrage',
      ]) {
        expect(SeasonalAugmentsData.all.any((a) => a.id == id), isTrue);
      }

      final manifest = jsonDecode(File('assets/art_manifest.json').readAsStringSync())
          as Map<String, dynamic>;
      int totalChamps = 0;
      for (final path in SetRepository.bundledSetAssets) {
        final s = _loadSet(path);
        for (final c in s.champions) {
          totalChamps++;
          final ent = manifest[c.id] as Map<String, dynamic>?;
          expect(ent, isNotNull, reason: 'Missing manifest entry for ${c.id}');
          expect(File(ent!['portrait'] as String).existsSync(), isTrue,
              reason: 'Missing portrait for ${c.id}');
          expect(File(ent['chibi'] as String).existsSync(), isTrue,
              reason: 'Missing sprite for ${c.id}');
          expect(File(ent['sheet'] as String).existsSync(), isTrue,
              reason: 'Missing sheet for ${c.id}');
        }
      }
      expect(totalChamps, 1210);
    });

    test('Key .5 trait mechanics execute cleanly in CombatEngine', () {
      // Set 4.5 Fabled (Neeko + Nautilus + Cho'Gath)
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final eng4 = CombatEngine(
        set: s4,
        player: _makePlayer('p0', [
          UnitInstance(id: 'n1', championId: 's4_neeko', starLevel: 2, boardRow: 6, boardCol: 3),
          UnitInstance(id: 'n2', championId: 's4_nautilus', starLevel: 2, boardRow: 4, boardCol: 2),
          UnitInstance(id: 'n3', championId: 's4_chogath', starLevel: 2, boardRow: 4, boardCol: 4),
        ]),
        enemyPlayer: _makePlayer('p1', [
          UnitInstance(id: 'e1', championId: 's4_garen', starLevel: 2, boardRow: 4, boardCol: 3),
        ], isHuman: false),
        seed: 45,
      );
      final neeko = eng4.units.firstWhere((u) => u.championId == 's4_neeko');
      expect(neeko.ap, greaterThan(100));
      eng4.tick(1.0 / 30.0);

      // Set 8.5 Riftwalker summons Zac
      final s8 = _loadSet('assets/sets/set_08_monsters.json');
      final eng8 = CombatEngine(
        set: s8,
        player: _makePlayer('p0', [
          UnitInstance(id: 'r1', championId: 's8_pyke', starLevel: 2, boardRow: 4, boardCol: 1),
          UnitInstance(id: 'r2', championId: 's8_vex', starLevel: 2, boardRow: 6, boardCol: 3),
          UnitInstance(id: 'r3', championId: 's8_jhin', starLevel: 2, boardRow: 6, boardCol: 5),
        ]),
        enemyPlayer: _makePlayer('p1', [
          UnitInstance(id: 'e1', championId: 's8_garen', starLevel: 2, boardRow: 4, boardCol: 3),
        ], isHuman: false),
        seed: 85,
      );
      expect(eng8.units.any((u) => u.name.contains('Zac')), isTrue);
      expect(TraitMechanics.registeredMechanicKeys.contains('econ_lagoon'), isTrue);
      expect(TraitMechanics.registeredMechanicKeys.contains('bilgewater_s9'), isTrue);
      expect(TraitMechanics.registeredMechanicKeys.contains('infiniteam'), isTrue);

      // Set 9.5 Ixtal portal bonus
      final s9 = _loadSet('assets/sets/set_09_runeterra.json');
      final eng9 = CombatEngine(
        set: s9,
        player: _makePlayer('p0', [
          UnitInstance(id: 'b1', championId: 's9_graves', starLevel: 2, boardRow: 4, boardCol: 2),
          UnitInstance(id: 'b2', championId: 's9_illaoi', starLevel: 2, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'b3', championId: 's9_twisted_fate', starLevel: 2, boardRow: 6, boardCol: 4),
        ]),
        enemyPlayer: _makePlayer('p1', [
          UnitInstance(id: 'e1', championId: 's9_poppy', starLevel: 1, boardRow: 4, boardCol: 3),
        ], isHuman: false),
        activePortalId: 'reg_ixtal',
        seed: 95,
      );
      final gr = eng9.units.firstWhere((u) => u.championId == 's9_graves');
      expect(gr.ap, greaterThanOrEqualTo(112));
      for (int i = 0; i < 90; i++) {
        eng9.tick(1.0 / 30.0);
      }
    });
  });
}
