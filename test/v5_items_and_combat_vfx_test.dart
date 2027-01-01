import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/champion_combat_profiles.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/models/combat_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';

SetDefinition _loadSet(String fileName) {
  final raw = File('assets/sets/$fileName').readAsStringSync();
  return SetDefinition.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

(int, int) _readPngDimensions(File file) {
  final bytes = file.readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  // PNG signature is 8 bytes, IHDR length 4 bytes, 'IHDR' 4 bytes, width @ 16, height @ 20.
  final width = data.getUint32(16, Endian.big);
  final height = data.getUint32(20, Endian.big);
  return (width, height);
}

PlayerState _makeTeam(String id, List<UnitInstance> units) => PlayerState(
      id: id,
      name: id,
      isHuman: id == 'p0',
      avatarColorHex: id == 'p0' ? '#38BDF8' : '#EF4444',
      units: units,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('TFT 32x32 pixel item icons', () {
    test('all 50 legacy TFT item PNGs are 32x32 and promoted Frying Pan items are 64x64', () {
      const hdCoreIds = {
        'frying_pan',
        'tacticians_cape',
        'tacticians_shield',
        'lesser_duplicator',
        'tome_of_traits',
        'masterwork_upgrade',
      };
      final expectedIds = <String>{
        for (final item in ItemsData.allItems)
          if (!hdCoreIds.contains(item.id))
            item.isEmblem ? 'emblem_gold' : item.id,
        'duplicator',
        'remover',
        'reforger',
        'emblem_gold',
        'spatula',
        'tacticians_crown',
      };
      expect(expectedIds.length, 50);
      for (final id in expectedIds) {
        final file = File('assets/items/$id.png');
        expect(file.existsSync(), isTrue, reason: 'Missing item icon: ${file.path}');
        final (w, h) = _readPngDimensions(file);
        expect((w, h), (32, 32), reason: 'Expected 32x32 PNG for $id, got ${w}x$h');
      }
      for (final id in hdCoreIds) {
        final file = File('assets/items/$id.png');
        expect(file.existsSync(), isTrue, reason: 'Missing HD item icon: ${file.path}');
        final (w, h) = _readPngDimensions(file);
        expect((w, h), (64, 64), reason: 'Expected 64x64 PNG for $id, got ${w}x$h');
      }
    });
  });

  group('Per-champion combat profiles (all 5 sets)', () {
    test('all 291 champions resolve valid, diverse attack & cast styles', () {
      final setFiles = [
        'set_01_classic.json',
        'set_04_fates.json',
        'set_06_hextech.json',
        'set_07_dragons.json',
        'set_10_remix.json',
      ];
      int totalChamps = 0;
      final seenAttacks = <AttackStyle>{};
      final seenCasts = <CastMotion>{};
      final seenElements = <VfxElement>{};
      final seenSignatures = <SignatureSkill>{};

      for (final f in setFiles) {
        final set = _loadSet(f);
        for (final c in set.champions) {
          totalChamps++;
          final p = ChampionCombatProfile.resolve(
            name: c.name,
            range: c.range,
            spriteArchetype: c.spriteArchetype,
            ability: c.ability,
          );
          seenAttacks.add(p.attackStyle);
          seenCasts.add(p.castMotion);
          seenElements.add(p.element);
          if (p.signature != SignatureSkill.none) {
            seenSignatures.add(p.signature);
          }
          // Coherent melee vs ranged attack styles
          if (c.range <= 1) {
            expect(p.isMeleeAttack, isTrue, reason: '${c.name} (${c.id}) range=${c.range} got ${p.attackStyle}');
          } else {
            expect(p.isMeleeAttack, isFalse, reason: '${c.name} (${c.id}) range=${c.range} got ${p.attackStyle}');
          }
        }
      }

      expect(totalChamps, 293);
      expect(seenAttacks.length, greaterThanOrEqualTo(10));
      expect(seenCasts.length, greaterThanOrEqualTo(8));
      expect(seenElements.length, greaterThanOrEqualTo(10));
      expect(seenSignatures.length, greaterThanOrEqualTo(15));
    });
  });

  group('Distinct combat VFX, projectiles, and signature skills', () {
    test('Ashe shoots arrows, Garen uses swordArc + spin, Blitzcrank hooks, Lux fires sniperLine + laserBeam, Ahri throws boomerang', () {
      final s1 = _loadSet('set_01_classic.json');

      // 1. Ashe vs Garen
      final engAG = CombatEngine(
        set: s1,
        player: _makeTeam('p0', [
          UnitInstance(id: 'u1', championId: 's1_ashe', starLevel: 2, boardRow: 6, boardCol: 1),
          UnitInstance(id: 'u2', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
        ]),
        enemyPlayer: _makeTeam('p1', [
          UnitInstance(id: 'e1', championId: 's1_darius', starLevel: 2, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'e2', championId: 's1_jinx', starLevel: 2, boardRow: 6, boardCol: 5),
        ]),
        seed: 7,
      );
      final seenProjStyles = <ProjectileStyle>{};
      final seenVfx = <VfxType>{};
      final seenTexts = <String>{};
      for (int i = 0; i < 900 && !engAG.finished; i++) {
        engAG.tick(1 / 30);
        for (final p in engAG.projectiles) {
          seenProjStyles.add(p.style);
        }
        for (final fx in engAG.effects) {
          seenVfx.add(fx.type);
        }
        for (final ft in engAG.floatingTexts) {
          seenTexts.add(ft.text);
        }
      }
      expect(engAG.finished, isTrue);
      expect(seenProjStyles.contains(ProjectileStyle.arrow), isTrue);
      expect(seenProjStyles.contains(ProjectileStyle.rocket), isTrue);
      expect(seenVfx.contains(VfxType.swordArc), isTrue);
      expect(seenVfx.contains(VfxType.heavyCrack), isTrue);
      // Confirm no ability-name text is emitted (only damage/heal/shield/status)
      expect(seenTexts.contains('Phán Quyết'), isFalse);
      expect(seenTexts.contains('Đại Băng Tiễn'), isFalse);
      expect(seenTexts.contains('Tên Lửa Xương Cá'), isFalse);

      // 2. Blitzcrank hook + Ahri boomerang + Lux laser
      final engSig = CombatEngine(
        set: s1,
        player: _makeTeam('p0', [
          UnitInstance(id: 'b', championId: 's1_blitzcrank', starLevel: 2, boardRow: 4, boardCol: 2),
          UnitInstance(id: 'a', championId: 's1_ahri', starLevel: 2, boardRow: 6, boardCol: 3),
        ]),
        enemyPlayer: _makeTeam('p1', [
          UnitInstance(id: 'l', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 4),
          UnitInstance(id: 'm', championId: 's1_vayne', starLevel: 2, boardRow: 6, boardCol: 5),
        ]),
        seed: 13,
      );
      // Give starting mana so signatures fire right away
      for (final u in engSig.units) {
        u.mana = u.maxMana;
      }
      final sigVfx = <VfxType>{};
      final sigProj = <ProjectileStyle>{};
      bool sawReturningOrb = false;
      for (int i = 0; i < 600 && !engSig.finished; i++) {
        engSig.tick(1 / 30);
        for (final fx in engSig.effects) {
          sigVfx.add(fx.type);
        }
        for (final p in engSig.projectiles) {
          sigProj.add(p.style);
          if (p.returning) sawReturningOrb = true;
        }
      }
      expect(engSig.finished, isTrue);
      expect(sigVfx.contains(VfxType.hookChain), isTrue);
      expect(sigProj.contains(ProjectileStyle.boomerang), isTrue);
      expect(sawReturningOrb, isTrue);

      // 3. Lux sniperLine + laserBeam (Set 2 has Lux; s4_lux removed in Set 4.5)
      final s2 = _loadSet('set_02_elements.json');
      final engLux = CombatEngine(
        set: s2,
        player: _makeTeam('p0', [
          UnitInstance(id: 'lx', championId: 's2_lux', starLevel: 2, boardRow: 6, boardCol: 2),
        ]),
        enemyPlayer: _makeTeam('p1', [
          UnitInstance(id: 'g1', championId: 's2_braum', starLevel: 2, boardRow: 4, boardCol: 2),
        ]),
        seed: 19,
      );
      engLux.units.first.mana = engLux.units.first.maxMana;
      final luxVfx = <VfxType>{};
      for (int i = 0; i < 120 && !engLux.finished; i++) {
        engLux.tick(1 / 30);
        for (final fx in engLux.effects) {
          luxVfx.add(fx.type);
        }
      }
      expect(luxVfx.contains(VfxType.sniperLine), isTrue);
      expect(luxVfx.contains(VfxType.laserBeam), isTrue);
    });
  });
}
