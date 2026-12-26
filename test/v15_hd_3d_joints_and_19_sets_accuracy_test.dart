import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/champion_combat_profiles.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';

(int, int) _readImageDimensions(File f) {
  final b = f.readAsBytesSync();
  // PNG
  if (b.length >= 24 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
    final w = (b[16] << 24) | (b[17] << 16) | (b[18] << 8) | b[19];
    final h = (b[20] << 24) | (b[21] << 16) | (b[22] << 8) | b[23];
    return (w, h);
  }
  // WebP (RIFF....WEBP)
  if (b.length >= 30 &&
      b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 &&
      b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) {
    final chunk = String.fromCharCodes(b.sublist(12, 16));
    if (chunk == 'VP8X') {
      final w = 1 + (b[24] | (b[25] << 8) | (b[26] << 16));
      final h = 1 + (b[27] | (b[28] << 8) | (b[29] << 16));
      return (w, h);
    }
    if (chunk == 'VP8L') {
      final bits = b[21] | (b[22] << 8) | (b[23] << 16) | (b[24] << 24);
      final w = (bits & 0x3FFF) + 1;
      final h = ((bits >> 14) & 0x3FFF) + 1;
      return (w, h);
    }
    if (chunk == 'VP8 ') {
      final w = (b[26] | (b[27] << 8)) & 0x3FFF;
      final h = (b[28] | (b[29] << 8)) & 0x3FFF;
      return (w, h);
    }
  }
  throw FormatException('Unsupported image format: ${f.path}');
}

SetDefinition _loadSet(String fileName) {
  final raw = File('assets/sets/$fileName').readAsStringSync();
  return SetDefinition.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

PlayerState _makePlayer(String id, List<UnitInstance> units) {
  return PlayerState(
    id: id,
    name: id,
    isHuman: id == 'p0',
    tacticianId: 'pengu',
    avatarColorHex: '#38BDF8',
    hp: 100,
    gold: 0,
    level: 8,
    units: units,
  );
}

void main() {
  group('v6.0.0 Smooth HD/3D 192px & Articulated Joint Sheets', () {
    test('all 1209 champions map to existing 192x192 HD portraits, 192x192 sprites & 768x768 4x4 sheets', () {
      final manifest = jsonDecode(File('assets/art_manifest.json').readAsStringSync())
          as Map<String, dynamic>;
      expect(manifest.length, 1209);

      final checkedPaths = <String>{};
      for (final entry in manifest.entries) {
        final cid = entry.key;
        final m = entry.value as Map<String, dynamic>;
        final portrait = m['portrait'] as String;
        final chibi = m['chibi'] as String;
        final sheet = m['sheet'] as String;

        expect(portrait, startsWith('assets/portraits/hd_'), reason: cid);
        expect(portrait, endsWith('.webp'), reason: cid);
        expect(chibi, startsWith('assets/sprites/m3d_'), reason: cid);
        expect(chibi, endsWith('.webp'), reason: cid);
        expect(sheet, startsWith('assets/sheets/m3d_'), reason: cid);
        expect(sheet, endsWith('.webp'), reason: cid);
        expect(m['sheetCols'], 4, reason: cid);
        expect(m['sheetRows'], 4, reason: cid);
        expect(m['frameSize'], 192, reason: cid);

        if (checkedPaths.add(portrait)) {
          final f = File(portrait);
          expect(f.existsSync(), isTrue, reason: 'Missing portrait $portrait');
          final (w, h) = _readImageDimensions(f);
          expect(w, 192, reason: portrait);
          expect(h, 192, reason: portrait);
        }
        if (checkedPaths.add(chibi)) {
          final f = File(chibi);
          expect(f.existsSync(), isTrue, reason: 'Missing sprite $chibi');
          final (w, h) = _readImageDimensions(f);
          expect(w, 192, reason: chibi);
          expect(h, 192, reason: chibi);
        }
        if (checkedPaths.add(sheet)) {
          final f = File(sheet);
          expect(f.existsSync(), isTrue, reason: 'Missing sheet $sheet');
          final (w, h) = _readImageDimensions(f);
          expect(w, 768, reason: sheet);
          expect(h, 768, reason: sheet);
        }
      }
    });
  });

  group('v6.0.0 19-Set Skill, Trait & Text Accuracy Audit', () {
    test('zero English leaks, zero truncated descriptions, zero missing-number glitches across all 19 sets', () {
      final engRe = RegExp(
        r'\b(creates|dealing|enemies|enemy|damage|seconds|shield|shields|health|attack|attacks|'
        r'closest|target|fires|launches|dashes|stuns|heals|restores|gains|summons|strikes|throws|'
        r'leaps|when they|around her|around him|to the|for the|his next|her next|slams|cleaves)\b',
        caseSensitive: false,
      );
      final missingNumRe = RegExp(r'\b(trong\s+giây|trong\s+vòng\s+giây|tối đa\s+kẻ địch)\b');
      final validTypes = AbilityType.values.map((e) => e.name).toSet();

      final files = Directory('assets/sets')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      expect(files.length, 19);

      int totalChamps = 0;
      int totalTraits = 0;
      for (final file in files) {
        final raw = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final sid = raw['id'] as String;
        final traits = raw['traits'] as List<dynamic>;
        final champs = raw['champions'] as List<dynamic>;
        totalTraits += traits.length;
        totalChamps += champs.length;

        for (final t in traits) {
          final tm = t as Map<String, dynamic>;
          final desc = (tm['description'] as String?) ?? '';
          expect(desc.trimRight().endsWith('...'), isFalse,
              reason: '$sid/${tm['id']} trait desc truncated: $desc');
          expect(desc.contains('Máu Máu'), isFalse, reason: '$sid/${tm['id']}');
          expect(desc.contains('SMPT Sức Mạnh'), isFalse, reason: '$sid/${tm['id']}');
        }
        for (final c in champs) {
          final cm = c as Map<String, dynamic>;
          final cid = cm['id'] as String;
          final ab = cm['ability'] as Map<String, dynamic>;
          final desc = (ab['description'] as String?) ?? '';
          final at = (ab['type'] as String?) ?? '';
          expect(validTypes.contains(at), isTrue, reason: '$sid/$cid invalid type $at');
          expect(engRe.hasMatch(desc), isFalse, reason: '$sid/$cid english leak: $desc');
          expect(desc.trimRight().endsWith('...'), isFalse, reason: '$sid/$cid truncated: $desc');
          expect(missingNumRe.hasMatch(desc), isFalse, reason: '$sid/$cid missing num: $desc');
          if (at == 'summonUnit') {
            final sumId = ab['summonId'] as String?;
            expect(sumId != null && sumId.isNotEmpty, isTrue,
                reason: '$sid/$cid summonUnit missing summonId');
          }
          if (at == 'shieldBuff') {
            expect(((ab['shieldPower'] as num?) ?? 0) > 0, isTrue,
                reason: '$sid/$cid shieldBuff has 0 shieldPower');
          }
        }
      }
      expect(totalChamps, 1209);
      expect(totalTraits, 569);
    });

    test('previously misclassified champions match authentic TFT Mobile skills', () {
      final s1 = _loadSet('set_01_classic.json');
      final s2 = _loadSet('set_02_elements.json');
      final s3 = _loadSet('set_03_galaxies.json');
      final s4 = _loadSet('set_04_fates.json');
      final s6 = _loadSet('set_06_hextech.json');
      final s7 = _loadSet('set_07_dragons.json');
      final s8 = _loadSet('set_08_monsters.json');
      final s15 = _loadSet('set_15_coliseum.json');
      final s16 = _loadSet('set_16_lore.json');
      final s17 = _loadSet('set_17_spacegods.json');
      final s18 = _loadSet('set_18_wilds.json');

      // Diana across S4, S7, S17 casts shield + orbiting orbs (NOT sand soldier summon!)
      for (final d in [
        s4.getChampion('s4_diana')!,
        s7.getChampion('s7_diana')!,
        s17.getChampion('s17_diana')!,
      ]) {
        expect(d.ability.type, AbilityType.shieldBuff, reason: d.id);
        expect(d.ability.shieldPower, greaterThan(0), reason: d.id);
        expect(d.ability.summonId, isNull, reason: d.id);
      }

      // Specific regressions
      expect(s1.getChampion('s1_leona')!.ability.type, isNot(AbilityType.summonUnit));
      expect(s2.getChampion('s2_ivern')!.ability.type, AbilityType.shieldBuff);
      expect(s2.getChampion('s2_ivern')!.ability.name, 'Hạt Hư Hỏng');
      expect(s3.getChampion('s3_gangplank')!.ability.type, isNot(AbilityType.summonUnit));
      expect(s3.getTrait('sniper')!.name, 'Bắn Tỉa');
      expect(s4.getChampion('s4_yuumi')!.ability.type, AbilityType.healTeam);
      expect(s6.getChampion('s6_tahm_kench')!.ability.type, isNot(AbilityType.assassinStrike));
      expect(s8.getChampion('s8_ultimate_ezreal')!.ability.type, AbilityType.laserBeam);
      expect(s15.getChampion('s15_yuumi')!.ability.type, isNot(AbilityType.healTeam));
      expect(s16.getChampion('s16_ryze')!.ability.type, isNot(AbilityType.healTeam));
      expect(s18.getChampion('s18_ivern')!.traits, ['greenfather']);
      expect(s18.getChampion('s18_kennen')!.traits, ['inferno', 'executioner']);
    });

    test('Set 4 Diana casts dianaOrbs: grants shield, damages nearby enemies, and spawns ZERO summons', () {
      final s4 = _loadSet('set_04_fates.json');
      final p0 = _makePlayer('p0', [
        UnitInstance(id: 'd1', championId: 's4_diana', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final p1 = _makePlayer('p1', [
        UnitInstance(id: 'e1', championId: 's4_garen', starLevel: 1, boardRow: 3, boardCol: 3),
        UnitInstance(id: 'e2', championId: 's4_maokai', starLevel: 1, boardRow: 3, boardCol: 4),
      ]);

      final engine = CombatEngine(set: s4, player: p0, enemyPlayer: p1, seed: 7);
      final diana = engine.units.firstWhere((u) => u.championId == 's4_diana');
      expect(diana.combatProfile.signature, SignatureSkill.dianaOrbs);

      // Fill mana so Diana casts on next step
      diana.mana = diana.maxMana;
      final enemyHpBefore = engine.units
          .where((u) => u.team == 1)
          .fold<double>(0, (sum, u) => sum + u.hp);

      for (int i = 0; i < 15; i++) {
        engine.tick(0.05);
        if (diana.castCount > 0) break;
      }

      expect(diana.castCount, greaterThanOrEqualTo(1));
      expect(diana.shield, greaterThan(0));
      expect(engine.units.where((u) => u.isSummon).isEmpty, isTrue,
          reason: 'Diana must NOT spawn sand soldiers or any summon!');
      final enemyHpAfter = engine.units
          .where((u) => u.team == 1)
          .fold<double>(0, (sum, u) => sum + u.hp);
      expect(enemyHpAfter, lessThan(enemyHpBefore));
    });
  });
}
