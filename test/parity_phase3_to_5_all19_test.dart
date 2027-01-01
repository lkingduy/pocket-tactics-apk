import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';

List<SetDefinition> _loadAllSets() {
  final files = Directory('assets/sets')
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  return files
      .map((f) =>
          SetDefinition.fromJson(jsonDecode(f.readAsStringSync()) as Map<String, dynamic>))
      .toList();
}

SetDefinition _loadSet(String filename) {
  final raw = jsonDecode(File('assets/sets/$filename').readAsStringSync())
      as Map<String, dynamic>;
  return SetDefinition.fromJson(raw);
}

PlayerState _makePlayer(String id, List<UnitInstance> units, {bool isHuman = true}) =>
    PlayerState(
      id: id,
      name: id,
      isHuman: isHuman,
      avatarColorHex: '#38BDF8',
      units: units,
    );

void main() {
  group('Phase 3 — Set 4.5 Authentic Samira, Daredevil, Disarm & Traits', () {
    test('Samira Inferno Trigger: zero shield, unstoppable + 100% dodge, physical barrage', () {
      final s4 = _loadSet('set_04_fates.json');
      final samDef = s4.getChampion('s4_samira')!;
      expect(samDef.ability.customHandlerKey, equals('samira_inferno_trigger'));
      expect(samDef.ability.dealsDamage, isTrue);

      final p0 = _makePlayer('p0', [
        UnitInstance(id: 'sam', championId: 's4_samira', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final p1 = _makePlayer('p1', [
        UnitInstance(id: 'e1', championId: 's4_garen', starLevel: 2, boardRow: 4, boardCol: 4),
        UnitInstance(id: 'e2', championId: 's4_wukong', starLevel: 2, boardRow: 3, boardCol: 4),
      ], isHuman: false);

      final eng = CombatEngine(set: s4, player: p0, enemyPlayer: p1, seed: 7);
      final sam = eng.units.firstWhere((u) => u.sourceUnitId == 'sam');
      sam.mana = sam.maxMana;
      sam.shield = 0;
      eng.tick(1 / 30);

      expect(sam.shield, equals(0.0), reason: 'Inferno Trigger must NEVER grant shield');
      expect(sam.ccImmuneTimer, greaterThan(1.5), reason: 'Samira is unstoppable during Inferno Trigger');
      expect(sam.tempDodgeTimer, greaterThan(1.5), reason: 'Samira has 100% dodge during Inferno Trigger');
      expect(sam.physDamageDealt, greaterThan(0.0));
    });

    test('Daredevil spec triggers exact 10% maxHP shield & style rank on every 2nd attack', () {
      final s4 = _loadSet('set_04_fates.json');
      final dare = s4.getTrait('daredevil')!;
      expect(dare.mechanicSpec?.tierParams, isNotEmpty);
      expect(dare.mechanicSpec!.tierParams.first['shieldMaxHpPct'], closeTo(0.10, 0.001));
      expect(dare.description, contains('10%'));
      expect(dare.description, contains('65%'));

      final p0 = _makePlayer('p0', [
        UnitInstance(id: 'sam', championId: 's4_samira', starLevel: 1, boardRow: 5, boardCol: 3),
      ]);
      final p1 = _makePlayer('p1', [
        UnitInstance(id: 'tk', championId: 's4_tahm_kench', starLevel: 3, boardRow: 4, boardCol: 3),
      ], isHuman: false);
      final eng = CombatEngine(set: s4, player: p0, enemyPlayer: p1, seed: 3);
      final sam = eng.units.firstWhere((u) => u.sourceUnitId == 'sam');
      sam.maxMana = 9999; // isolate auto-attacks
      sam.mana = 0;
      sam.attackSpeed = 1.5;
      for (int i = 0; i < 180 && (sam.traitCounters['daredevil_style'] ?? 0) < 1; i++) {
        eng.tick(1 / 30);
      }
      expect(sam.attackCount, greaterThanOrEqualTo(2));
      expect(sam.traitCounters['daredevil_style'] ?? 0, greaterThanOrEqualTo(1));
      expect(sam.shield, greaterThan(0.0), reason: 'Daredevil grants 10% maxHP shield on 2nd attack');
    });

    test('Irelia applies authentic CcType.disarm blocking basic attacks', () {
      final s4 = _loadSet('set_04_fates.json');
      expect(s4.getChampion('s4_irelia')!.ability.ccType, equals(CcType.disarm));

      final p0 = _makePlayer('p0', [
        UnitInstance(id: 'ir', championId: 's4_irelia', starLevel: 2, boardRow: 4, boardCol: 2),
      ]);
      final p1 = _makePlayer('p1', [
        UnitInstance(id: 'foe', championId: 's4_tahm_kench', starLevel: 3, boardRow: 4, boardCol: 3),
      ], isHuman: false);
      final eng = CombatEngine(set: s4, player: p0, enemyPlayer: p1, seed: 11);
      final ir = eng.units.firstWhere((u) => u.sourceUnitId == 'ir');
      final foe = eng.units.firstWhere((u) => u.sourceUnitId == 'foe');
      ir.mana = ir.maxMana;
      for (int i = 0; i < 30 && foe.disarmTimer == 0; i++) {
        eng.tick(1 / 30);
      }
      expect(foe.disarmTimer, greaterThan(0.0));
      final hitsBefore = foe.attackCount;
      for (int i = 0; i < 20; i++) {
        eng.tick(1 / 30);
      }
      expect(foe.attackCount, equals(hitsBefore), reason: 'Disarmed unit must not basic attack');
    });

    test('Set 4.5 Adept & Duelist execute from mechanicSpec.tierParams and Exile checks adjacency', () {
      final s4 = _loadSet('set_04_fates.json');
      expect(s4.getTrait('adept')!.mechanicSpec!.tierParams.length, equals(3));
      expect(s4.getTrait('duelist')!.mechanicSpec!.tierParams.length, equals(4));

      // Adept (2): chills enemy for 2.0s at combat start
      final pAdept = _makePlayer('p0', [
        UnitInstance(id: 'a1', championId: 's4_irelia', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'a2', championId: 's4_shen', starLevel: 1, boardRow: 4, boardCol: 4),
      ]);
      final pFoe = _makePlayer('p1', [
        UnitInstance(id: 'f1', championId: 's4_garen', starLevel: 1, boardRow: 4, boardCol: 3),
      ], isHuman: false);
      final engAdept = CombatEngine(set: s4, player: pAdept, enemyPlayer: pFoe, seed: 5);
      final foe = engAdept.units.firstWhere((u) => u.sourceUnitId == 'f1');
      expect(foe.chillTimer, closeTo(2.0, 0.05));

      // Duelist (2): duelistAsPerStack == 0.10
      final pDuel = _makePlayer('p0', [
        UnitInstance(id: 'd1', championId: 's4_yasuo', starLevel: 1, boardRow: 4, boardCol: 0),
        UnitInstance(id: 'd2', championId: 's4_fiora', starLevel: 1, boardRow: 4, boardCol: 4),
      ]);
      final engDuel = CombatEngine(set: s4, player: pDuel, enemyPlayer: pFoe, seed: 6);
      final yasuo = engDuel.units.firstWhere((u) => u.sourceUnitId == 'd1');
      expect(yasuo.duelistAsPerStack, closeTo(0.10, 0.001));
      expect(yasuo.shield, closeTo(yasuo.maxHp * 0.50, 1.0), reason: 'Isolated Exile Yasuo gains 50% maxHP shield');

      // Adjacent ally blocks Exile shield
      final pGrouped = _makePlayer('p0', [
        UnitInstance(id: 'd1', championId: 's4_yasuo', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'd2', championId: 's4_fiora', starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final engGrouped = CombatEngine(set: s4, player: pGrouped, enemyPlayer: pFoe, seed: 6);
      final yasuoGrouped = engGrouped.units.firstWhere((u) => u.sourceUnitId == 'd1');
      expect(yasuoGrouped.shield, equals(0.0), reason: 'Adjacent ally must block Exile shield');
    });
  });

  group('Phase 4 & 5 — All 19 Sets SSOT Cleanliness & Runtime Smoke', () {
    test('Zero placeholder tokens across all 1,210 champions & 569 traits and semantic fixes hold', () {
      final sets = _loadAllSets();
      expect(sets.length, equals(19));

      int totalChamps = 0;
      int totalTraits = 0;
      for (final s in sets) {
        for (final t in s.traits) {
          totalTraits++;
          expect(t.description.contains('None'), isFalse, reason: 'S${s.seasonNumber}:${t.id}');
          expect(t.description.contains('null'), isFalse, reason: 'S${s.seasonNumber}:${t.id}');
          expect(t.description.contains('Mốc ('), isFalse, reason: 'S${s.seasonNumber}:${t.id}');
          for (final tr in t.tiers) {
            expect(tr.label.contains('Mốc ('), isFalse, reason: 'S${s.seasonNumber}:${t.id} label');
          }
        }
        for (final c in s.champions) {
          totalChamps++;
          final d = c.ability.description;
          expect(d.contains('(MáuSMPT)'), isFalse, reason: '${c.id} placeholder');
          expect(d.contains('(MáuSMCK)'), isFalse, reason: '${c.id} placeholder');
          expect(d.contains('null'), isFalse, reason: '${c.id} null');
        }
      }
      expect(totalChamps, equals(1210));
      expect(totalTraits, equals(569));

      // Verify specific Phase 4 champion fixes
      final s6 = sets.firstWhere((s) => s.seasonNumber == 6);
      expect(s6.getChampion('s6_zac')!.ability.effects.any((e) => e.type == AbilityEffectType.pull), isTrue);
      expect(s6.getChampion('s6_quinn')!.ability.ccType, equals(CcType.disarm));

      final s8 = sets.firstWhere((s) => s.seasonNumber == 8);
      expect(s8.getChampion('s8_sivir')!.ability.sunder, isFalse);
      expect(s8.getChampion('s8_gnar')!.ability.shred, isFalse);
      expect(s8.getChampion('s8_camille')!.ability.ccType, equals(CcType.disarm));

      final s9 = sets.firstWhere((s) => s.seasonNumber == 9);
      expect(s9.getChampion('s9_nautilus')!.ability.effects.any((e) => e.type == AbilityEffectType.pull), isTrue);
      expect(s9.getChampion('s9_kassadin')!.ability.ccType, equals(CcType.disarm));

      final s14 = sets.firstWhere((s) => s.seasonNumber == 14);
      expect(s14.getChampion('s14_drmundo')!.ability.effects.any((e) => e.type == AbilityEffectType.selfHeal), isTrue);
      expect(s14.getChampion('s14_zac')!.ability.effects.any((e) => e.type == AbilityEffectType.selfHeal), isTrue);

      final s16 = sets.firstWhere((s) => s.seasonNumber == 16);
      expect(s16.getChampion('s16_garen')!.ability.effects.any((e) => e.type == AbilityEffectType.selfHeal), isTrue);
      expect(s16.getChampion('s16_drmundo')!.ability.effects.any((e) => e.type == AbilityEffectType.selfHeal), isTrue);

      final s19 = sets.firstWhere((s) => s.seasonNumber == 19);
      expect(s19.getChampion('s19_ekko')!.ability.effects.any((e) => e.type == AbilityEffectType.selfHeal), isTrue);
    });

    test('All 19 sets run live 4v4 CombatEngine battles to completion with zero NaN/Infinity', () {
      final sets = _loadAllSets();
      for (final s in sets) {
        final champs = s.champions;
        final p0 = _makePlayer('p0', [
          for (int i = 0; i < 4; i++)
            UnitInstance(
              id: 'a$i',
              championId: champs[i].id,
              starLevel: 2,
              boardRow: i < 2 ? 4 : 6,
              boardCol: 1 + i * 2,
            ),
        ]);
        final p1 = _makePlayer('p1', [
          for (int i = 0; i < 4; i++)
            UnitInstance(
              id: 'b$i',
              championId: champs[(champs.length - 1 - i) % champs.length].id,
              starLevel: 2,
              boardRow: i < 2 ? 4 : 6,
              boardCol: 1 + i * 2,
            ),
        ], isHuman: false);

        final eng = CombatEngine(set: s, player: p0, enemyPlayer: p1, seed: s.seasonNumber * 13);
        eng.runToCompletion();
        expect(eng.finished, isTrue, reason: 'Set ${s.seasonNumber} combat must terminate');
        for (final u in eng.units) {
          expect(u.hp.isFinite, isTrue, reason: 'S${s.seasonNumber}:${u.championId} hp finite');
          expect(u.maxHp.isFinite, isTrue, reason: 'S${s.seasonNumber}:${u.championId} maxHp finite');
          expect(u.shield.isFinite, isTrue, reason: 'S${s.seasonNumber}:${u.championId} shield finite');
          expect(u.ad.isFinite, isTrue, reason: 'S${s.seasonNumber}:${u.championId} ad finite');
          expect(u.ap.isFinite, isTrue, reason: 'S${s.seasonNumber}:${u.championId} ap finite');
        }
      }
    });
  });
}
