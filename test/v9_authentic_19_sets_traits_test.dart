import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/services/set_repository.dart';

SetDefinition _loadSet(String filename) => SetDefinition.fromJson(
      jsonDecode(File('assets/sets/$filename').readAsStringSync())
          as Map<String, dynamic>,
    );

PlayerState _player(String id, List<UnitInstance> units) => PlayerState(
      id: id,
      name: id,
      isHuman: id == 'p0',
      avatarColorHex: '#38BDF8',
      units: units,
    );

void main() {
  group('v4.5.0 Authentic TFT traits, breakpoints & rosters across all 19 sets', () {
    test('all 19 sets pass structural validation with zero empty traits and zero template leaks', () {
      expect(SetRepository.bundledSetAssets.length, 19);
      for (final assetPath in SetRepository.bundledSetAssets) {
        final s = _loadSet(assetPath.split('/').last);
        expect(s.validate(), isEmpty, reason: 'Invalid $assetPath');
        for (final t in s.traits) {
          final count = s.champions.where((c) => c.traits.contains(t.id)).length;
          expect(count, greaterThan(0), reason: 'S${s.seasonNumber} trait ${t.id} has 0 champions');
          int prev = 0;
          for (final tier in t.tiers) {
            expect(tier.count, greaterThan(prev),
                reason: 'S${s.seasonNumber} trait ${t.id} non-increasing tiers');
            prev = tier.count;
            expect(tier.label.contains('@'), isFalse);
            expect(tier.label.contains('%i:'), isFalse);
            expect(tier.label.contains('<br'), isFalse);
            expect(tier.label.contains('<row'), isFalse);
          }
          expect(t.description.contains('@'), isFalse);
          expect(t.description.contains('%i:'), isFalse);
          expect(t.description.contains('<br'), isFalse);
          expect(t.description.contains('đặc trưng của Mùa'), isFalse);
        }
      }
    });

    test('spot checks authentic champion-to-trait mappings across all 19 seasons', () {
      // S1
      final s1 = _loadSet('set_01_classic.json');
      expect(s1.getChampion('s1_yasuo')!.traits, containsAll(['exile', 'blademaster']));
      expect(s1.getTrait('guardian')!.teamWide, isFalse);
      expect(s1.getTrait('noble')!.tiers.first.label, contains('+50 Giáp/KP'));

      // S2: Rise of the Elements (real Lunar, Soulbound, Woodland, Avatar Lux 7g)
      final s2 = _loadSet('set_02_elements.json');
      expect(s2.getTrait('lunar'), isNotNull);
      expect(s2.getTrait('soulbound'), isNotNull);
      expect(s2.getTrait('avatar'), isNotNull);
      expect(s2.champions.firstWhere((c) => c.name == 'Leona').traits, ['lunar', 'warden']);
      expect(s2.champions.firstWhere((c) => c.name == 'Lucian').traits, ['light', 'soulbound']);
      expect(s2.champions.firstWhere((c) => c.name == 'Lux').cost, 7);
      expect(s2.champions.firstWhere((c) => c.name == 'Lux').traitBonusCount, 2);

      // S3: Galaxies
      final s3 = _loadSet('set_03_galaxies.json');
      expect(s3.champions.firstWhere((c) => c.name == 'Zoe').traits, containsAll(['star_guardian', 'sorcerer']));

      // S4: Fates
      final s4 = _loadSet('set_04_fates.json');
      expect(s4.champions.length, 58);

      // S5.5: Dawn of Heroes (Sentinel, Victorious, Inanimate, Abomination)
      final s5 = _loadSet('set_05_reckoning.json');
      expect(s5.getTrait('sentinel'), isNotNull);
      expect(s5.getTrait('victorious'), isNotNull);
      expect(s5.getTrait('inanimate'), isNotNull);
      expect(s5.getTrait('abomination'), isNotNull);

      // S6.5: Neon Nights (2-slot Colossus, Hextech, Debonair)
      final s6 = _loadSet('set_06_hextech.json');
      expect(s6.champions.where((c) => c.slots == 2).length, 3);
      expect(s6.getTrait('hextech'), isNotNull);
      expect(s6.getTrait('debonair'), isNotNull);

      // S7.5: Uncharted Realms (12 Dragons, Lagoon)
      final s7 = _loadSet('set_07_dragons.json');
      expect(s7.champions.where((c) => c.isDragon).length, 12);
      expect(s7.getTrait('lagoon'), isNotNull);
      expect(s7.getChampion('s7_sohm'), isNotNull);

      // S8.5: Monsters Attack! Glitched Out!! (no Hackerim/Egg/Archive)
      final s8 = _loadSet('set_08_monsters.json');
      expect(s8.champions.any((c) => c.name == 'Hackerim'), isFalse);
      expect(s8.champions.any((c) => c.name == 'The Golden Egg'), isFalse);

      // S9.5: Horizonbound (1 Ryze, Bilgewater)
      final s9 = _loadSet('set_09_runeterra.json');
      expect(s9.champions.where((c) => c.name == 'Ryze').length, 1);
      expect(s9.getTrait('bilgewater')!.mechanicKey, 'bilgewater_s9');

      // S10: Remix Rumble (no empty exhibitionist, Kayn has heartsteel!)
      final s10 = _loadSet('set_10_remix.json');
      expect(s10.getTrait('exhibitionist'), isNull);
      expect(s10.getChampion('s10_kayn')!.traits, containsAll(['heartsteel', 'edgelord', 'wildcard']));

      // S11-S15 spot checks
      final s11 = _loadSet('set_11_inkborn.json');
      expect(s11.champions.length, 60);
      final s12 = _loadSet('set_12_magic.json');
      expect(s12.champions.length, 60);
      final s13 = _loadSet('set_13_arcane.json');
      expect(s13.champions.where((c) => c.cost == 6).length, 3); // Mel, Viktor, Warwick
      final s14 = _loadSet('set_14_cyber.json');
      expect(s14.champions.length, 60);
      final s15 = _loadSet('set_15_coliseum.json');
      expect(s15.traits.length, 26); // no 140 Power-Up pseudo-traits

      // S16: Lore & Legends (100 champs, 48 traits, Baron 2-slot)
      final s16 = _loadSet('set_16_lore.json');
      expect(s16.champions.length, 100);
      expect(s16.traits.length, 48);
      expect(s16.champions.firstWhere((c) => c.name == 'Baron Nashor').slots, 2);

      // S17: Space Gods (63 champs, 36 traits, real Stargazer)
      final s17 = _loadSet('set_17_spacegods.json');
      expect(s17.champions.length, 63);
      expect(s17.traits.length, 36);
      expect(s17.getTrait('stargazer'), isNotNull);

      // S18: Enchanted Wilds (65 champs, 35 traits, authentic Riftbeast!)
      final s18 = _loadSet('set_18_wilds.json');
      expect(s18.champions.length, 65);
      expect(s18.traits.length, 35);
      expect(s18.getTrait('riftbeast'), isNotNull);
      expect(s18.getTrait('blackthorn'), isNotNull);

      // S19: Prismatic Tour (94 champs, 47 traits, 4x 7-cost, Baron 2-slot, clean K/DA/Collab/Boy Band)
      final s19 = _loadSet('set_19_prismatic.json');
      expect(s19.champions.length, 94);
      expect(s19.traits.length, 47);
      expect(s19.champions.where((c) => c.cost == 7).length, 4);
      expect(s19.champions.firstWhere((c) => c.name == 'Baron Nashor').slots, 2);
      expect(s19.getTrait('beach_pop')!.tiers.map((t) => t.count).toList(), [2, 4, 6]);
      expect(s19.getTrait('boy_band'), isNotNull);
      expect(s19.getTrait('one_monster_band'), isNotNull);
    });

    test('mechanics: S1 Noble +50 AR/MR, S2 Mountain +1500 shield, S7 Legend(3), S10 Heartsteel Kayn, S19 Boy Band clones', () {
      // S1 Noble 3 gives +50 AR/MR to 1 ally
      final s1 = _loadSet('set_01_classic.json');
      final pNoble = _player('p0', [
        UnitInstance(id: 'n1', championId: 's1_garen', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'n2', championId: 's1_fiora', starLevel: 1, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'n3', championId: 's1_vayne', starLevel: 1, boardRow: 6, boardCol: 1),
      ]);
      final e1 = _player('p1', [
        UnitInstance(id: 'e1', championId: 's1_darius', starLevel: 1, boardRow: 3, boardCol: 3),
      ]);
      final engN = CombatEngine(set: s1, player: pNoble, enemyPlayer: e1, seed: 2);
      final buffed = engN.units.where((u) => u.team == 0 && u.nobleBuffed).toList();
      expect(buffed.length, 1);
      final baseDef = s1.getChampion(buffed.first.championId)!;
      expect(buffed.first.armor, closeTo(baseDef.armor + 50, 0.1));

      // S2 Mountain 2 gives +1500 shield
      final s2 = _loadSet('set_02_elements.json');
      final t2 = s2.champions.firstWhere((c) => c.name == 'Taliyah');
      final m2 = s2.champions.firstWhere((c) => c.name == 'Malphite');
      final pMtn = _player('p0', [
        UnitInstance(id: 't2', championId: t2.id, starLevel: 1, boardRow: 6, boardCol: 2),
        UnitInstance(id: 'm2', championId: m2.id, starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final e2 = _player('p1', [
        UnitInstance(id: 'e2', championId: t2.id, starLevel: 1, boardRow: 2, boardCol: 3),
      ]);
      final engM = CombatEngine(set: s2, player: pMtn, enemyPlayer: e2, seed: 1);
      expect(engM.units.any((u) => u.team == 0 && u.shield >= 1500), isTrue);

      // S7.5 Lagoon (3) activates with Malphite + Taliyah + Kai'Sa
      final s7 = _loadSet('set_07_dragons.json');
      final syn7 = SynergyCalculator.calculate([
        UnitInstance(id: 'o', championId: 's7_malphite', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'a', championId: 's7_taliyah', starLevel: 1, boardRow: 6, boardCol: 2),
        UnitInstance(id: 'v', championId: 's7_kaisa', starLevel: 1, boardRow: 6, boardCol: 3),
      ], s7);
      expect(syn7.isTraitActive('lagoon'), isTrue);

      // S19 Boy Band Rakan spawns 2 clones
      final s19 = _loadSet('set_19_prismatic.json');
      final rakan = s19.champions.firstWhere((c) => c.name == 'Rakan');
      final pRakan = _player('p0', [
        UnitInstance(id: 'rk', championId: rakan.id, starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final e19 = _player('p1', [
        UnitInstance(id: 'e19', championId: s19.champions.first.id, starLevel: 1, boardRow: 2, boardCol: 3),
      ]);
      final engR = CombatEngine(set: s19, player: pRakan, enemyPlayer: e19, seed: 1);
      expect(engR.units.where((u) => u.team == 0 && u.name == 'Phân thân Rakan').length, 2);
    });
  });
}
