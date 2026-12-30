import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/champion_combat_profiles.dart';
import 'package:pocket_tactics/engine/ability_pipeline.dart';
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
  group('v7.3.0 Stage 3: Full 19-Set Data Integrity & Parity', () {
    test('All 569 traits across 19 sets have non-empty registered mechanicKeys', () {
      final sets = SetRepository.bundledSetAssets.map(_loadSet).toList();
      expect(sets.length, 19);
      int totalTraits = 0;
      for (final s in sets) {
        for (final t in s.traits) {
          totalTraits++;
          expect(
            t.mechanicKey,
            allOf(isNotNull, isNotEmpty),
            reason: '${s.id}/${t.id} missing mechanicKey',
          );
          expect(
            TraitMechanics.registeredMechanicKeys.contains(t.mechanicKey),
            isTrue,
            reason: '${s.id}/${t.id} unregistered mechanicKey: ${t.mechanicKey}',
          );
          if (s.seasonNumber == 5 && t.id == 'ironclad') {
            expect(t.mechanicKey, 'ironclad_s5');
          }
        }
      }
      expect(totalTraits, 569);
    });

    test('All 1,209 champions have valid starScaling, registered customHandlerKeys, and zero handler+effect overlaps', () {
      final sets = SetRepository.bundledSetAssets.map(_loadSet).toList();
      int totalChamps = 0;
      for (final s in sets) {
        for (final c in s.champions) {
          totalChamps++;
          expect(
            c.ability.starScaling,
            isNotEmpty,
            reason: '${c.id} missing starScaling',
          );
          final ck = c.ability.customHandlerKey;
          if (ck != null && ck.isNotEmpty) {
            expect(
              AbilityEffectPipeline.registeredCustomHandlers.contains(ck),
              isTrue,
              reason: '${c.id} unknown customHandlerKey: $ck',
            );
          }
          final effs = c.ability.effects.map((e) => e.type.name).toSet();
          if (ck == 'veigar_perm_ap' || ck == 'chogath_feast_hp') {
            expect(effs.contains('permanentStack'), isFalse,
                reason: '${c.id} overlaps $ck + permanentStack');
          }
          if (ck == 'leesin_kick' || ck == 'ksante_knockout') {
            expect(effs.contains('push'), isFalse,
                reason: '${c.id} overlaps $ck + push');
          }
          if (ck == 'blitzcrank_hook' || ck == 'thresh_lantern_pull') {
            expect(effs.contains('pull'), isFalse,
                reason: '${c.id} overlaps $ck + pull');
          }
          if (ck == 'zed_clone') {
            expect(effs.contains('clone'), isFalse,
                reason: '${c.id} overlaps $ck + clone');
          }
          if (ck == 'kassadin_mana_steal') {
            expect(effs.contains('manaDrain'), isFalse,
                reason: '${c.id} overlaps $ck + manaDrain');
          }
          if (ck == 'elise_spider_form' || ck == 'nidalee_cougar_form') {
            expect(effs.contains('transform'), isFalse,
                reason: '${c.id} overlaps $ck + transform');
          }
          if (ck == 'warwick_hunt' ||
              ck == 'briar_frenzy_leap' ||
              ck == 'reksai_burrow' ||
              ck == 'viego_possess') {
            expect(effs.contains('selfHeal'), isFalse,
                reason: '${c.id} overlaps $ck + selfHeal');
          }
        }
      }
      expect(totalChamps, 1209);
    });

    test('Engine safety: permanentStack requires kill, revive does not re-arm, non-hook Blitzcranks & S14/S18 Veigar cleaned', () {
      // 1. permanentStack requires kill (s10_yasuo vs tank -> 0, vs weak -> >0)
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final engTank = CombatEngine(
        set: s10,
        player: _makePlayer('p0', [
          UnitInstance(id: 'ys', championId: 's10_yasuo', starLevel: 2, boardRow: 4, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(
              id: 'tk',
              championId: 's10_blitzcrank',
              starLevel: 3,
              boardRow: 4,
              boardCol: 3,
              itemIds: const ['warmogs', 'bramble_vest'],
            ),
          ],
          isHuman: false,
        ),
        seed: 1,
      );
      final ysTank = engTank.units.firstWhere((u) => u.sourceUnitId == 'ys');
      ysTank.mana = ysTank.maxMana;
      engTank.tick(1.0 / 30.0);
      expect(engTank.permanentUnitStacks['ys']?['ad'] ?? 0, 0);

      // 2. revive does NOT re-arm once reviverUsed == true
      final s15 = _loadSet('assets/sets/set_15_coliseum.json');
      final engRev = CombatEngine(
        set: s15,
        player: _makePlayer('p0', [
          UnitInstance(id: 'ks', championId: 's15_ksante', starLevel: 2, boardRow: 4, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(id: 'e1', championId: 's15_sett', starLevel: 2, boardRow: 4, boardCol: 3),
          ],
          isHuman: false,
        ),
        seed: 2,
      );
      final ks = engRev.units.firstWhere((u) => u.sourceUnitId == 'ks');
      ks.reviverUsed = true;
      ks.hasRevive = false;
      ks.mana = ks.maxMana;
      engRev.tick(1.0 / 30.0);
      expect(ks.hasRevive, isFalse);

      // 3. Non-hook Blitzcranks do not resolve to hookPull
      for (final (path, cid) in [
        ('assets/sets/set_08_monsters.json', 's8_blitzcrank'),
        ('assets/sets/set_10_remix.json', 's10_blitzcrank'),
        ('assets/sets/set_12_magic.json', 's12_blitzcrank'),
        ('assets/sets/set_13_arcane.json', 's13_blitzcrank'),
        ('assets/sets/set_16_lore.json', 's16_blitzcrank'),
        ('assets/sets/set_17_spacegods.json', 's17_blitzcrank'),
      ]) {
        final s = _loadSet(path);
        final c = s.getChampion(cid)!;
        final sig = ChampionCombatProfile.resolve(
          name: c.name,
          range: c.range,
          spriteArchetype: c.spriteArchetype,
          ability: c.ability,
        ).signature;
        expect(sig, isNot(SignatureSkill.hookPull), reason: '$cid should not hookPull');
      }

      // 4. S14 Veigar (2g) & S18 Veigar (1g M30) do not gain permanent AP on kill
      for (final (path, cid, enemyId) in [
        ('assets/sets/set_14_cyber.json', 's14_veigar', 's14_poppy'),
        ('assets/sets/set_18_wilds.json', 's18_veigar', 's18_camille'),
      ]) {
        final s = _loadSet(path);
        final engV = CombatEngine(
          set: s,
          player: _makePlayer('p0', [
            UnitInstance(
              id: 'v',
              championId: cid,
              starLevel: 3,
              boardRow: 6,
              boardCol: 3,
              itemIds: const ['rabadons'],
            ),
          ]),
          enemyPlayer: _makePlayer(
            'p1',
            [
              UnitInstance(id: 'e', championId: enemyId, starLevel: 1, boardRow: 4, boardCol: 3),
            ],
            isHuman: false,
          ),
          seed: 3,
        );
        final lv = engV.units.firstWhere((u) => u.sourceUnitId == 'v');
        lv.mana = lv.maxMana;
        engV.runToCompletion();
        expect(engV.permanentUnitStacks['v']?['ap'] ?? 0, 0,
            reason: '$cid should not gain permanent AP on kill');
      }
    });

    test('Wave 2–5 trait spot checks: multicaster, replicator, civilian, spirit_walker, behemoth, caustic, windblessed, beat_master', () {
      // Civilian (S8): periodic +5 mana to team while alive
      final s8 = _loadSet('assets/sets/set_08_monsters.json');
      final civChamp = s8.champions.firstWhere((c) => c.traits.contains('civilian'));
      final engCiv = CombatEngine(
        set: s8,
        player: _makePlayer('p0', [
          UnitInstance(id: 'cv', championId: civChamp.id, starLevel: 2, boardRow: 6, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [UnitInstance(id: 'e', championId: 's8_blitzcrank', starLevel: 2, boardRow: 4, boardCol: 3)],
          isHuman: false,
        ),
        seed: 1,
      );
      final cv = engCiv.units.firstWhere((u) => u.sourceUnitId == 'cv');
      cv.mana = 0;
      cv.maxMana = 100;
      TraitMechanics.applyPeriodicTick(
        dt: 3.0,
        units: engCiv.units,
        teamMechanics: const {0: {'civilian': 1}},
        mechTraitIds: TraitMechanics.buildMechanicTraitMap(s8),
        applyDamage: (_, _, _, {required bool isMagic, bool canCrit = false, bool isTrue = false}) {},
        healUnit: (_, _, _) {},
        effects: [],
        floatingTexts: [],
      );
      expect(cv.mana, 5.0);

      // Spirit Walker (S11): <=50% HP cleanse CC + heal
      final s11 = _loadSet('assets/sets/set_11_inkborn.json');
      final swChamp = s11.champions.firstWhere((c) => c.traits.contains('spirit_walker'));
      final behChamps = s11.champions.where((c) => c.traits.contains('behemoth')).take(2).toList();
      final eng11 = CombatEngine(
        set: s11,
        player: _makePlayer('p0', [
          UnitInstance(id: 'sw', championId: swChamp.id, starLevel: 2, boardRow: 6, boardCol: 6),
          UnitInstance(id: 'b1', championId: behChamps[0].id, starLevel: 2, boardRow: 4, boardCol: 0),
          UnitInstance(id: 'b2', championId: behChamps[1].id, starLevel: 2, boardRow: 4, boardCol: 1),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [UnitInstance(id: 'e', championId: behChamps[0].id, starLevel: 2, boardRow: 4, boardCol: 3)],
          isHuman: false,
        ),
        seed: 2,
      );
      final s11Map = TraitMechanics.buildMechanicTraitMap(s11);
      final sw = eng11.units.firstWhere((u) => u.sourceUnitId == 'sw');
      sw.hp = sw.maxHp * 0.4;
      sw.stunTimer = 2.0;
      double swHeal = 0;
      TraitMechanics.applyOnLowHp(
        target: sw,
        teamMechs: const {'spirit_walker': 1},
        mechTraitIds: s11Map,
        healUnit: (_, _, amt) => swHeal += amt,
      );
      expect(sw.stunTimer, 0.0);
      expect(swHeal, greaterThan(0.0));

      // Behemoth (S11): death transfers +30*tier Armor & MR to nearest alive Behemoth
      final b1 = eng11.units.firstWhere((u) => u.sourceUnitId == 'b1');
      final b2 = eng11.units.firstWhere((u) => u.sourceUnitId == 'b2');
      b1.alive = false;
      final beforeArmor = b2.armor;
      TraitMechanics.applyOnDeath(
        deadUnit: b1,
        units: eng11.units,
        teamMechs: const {'behemoth': 1},
        mechTraitIds: s11Map,
        applyDamage: (_, _, _, {required bool isMagic, bool canCrit = false, bool isTrue = false}) {},
        effects: [],
      );
      expect(b2.armor, beforeArmor + 30.0);

      // Caustic (S18): sunder & shred on attack
      final s18 = _loadSet('assets/sets/set_18_wilds.json');
      final caustChamp = s18.champions.firstWhere((c) => c.traits.contains('caustic'));
      final eng18 = CombatEngine(
        set: s18,
        player: _makePlayer('p0', [
          UnitInstance(id: 'cs', championId: caustChamp.id, starLevel: 2, boardRow: 4, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [UnitInstance(id: 'e', championId: 's18_camille', starLevel: 2, boardRow: 4, boardCol: 3)],
          isHuman: false,
        ),
        seed: 3,
      );
      final cs = eng18.units.firstWhere((u) => u.sourceUnitId == 'cs');
      final foe18 = eng18.units.firstWhere((u) => u.sourceUnitId == 'e');
      TraitMechanics.applyOnAttack(
        attacker: cs,
        target: foe18,
        units: eng18.units,
        teamMechs: const {'caustic': 1},
        mechTraitIds: TraitMechanics.buildMechanicTraitMap(s18),
        applyDamage: (_, _, _, {required bool isMagic, bool canCrit = false, bool isTrue = false}) {},
        healUnit: (_, _, _) {},
        effects: [],
      );
      expect(foe18.sunderTimer, greaterThan(0));
      expect(foe18.shredTimer, greaterThan(0));

      // Windblessed & Beat Master (S19)
      final s19 = _loadSet('assets/sets/set_19_prismatic.json');
      final wbChamp = s19.champions.firstWhere((c) => c.traits.contains('windblessed'));
      final bmChamp = s19.champions.firstWhere((c) => c.traits.contains('beat_master'));
      final eng19 = CombatEngine(
        set: s19,
        player: _makePlayer('p0', [
          UnitInstance(id: 'wb', championId: wbChamp.id, starLevel: 2, boardRow: 6, boardCol: 3),
          UnitInstance(id: 'bm', championId: bmChamp.id, starLevel: 2, boardRow: 4, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [UnitInstance(id: 'e', championId: 's19_sett', starLevel: 2, boardRow: 4, boardCol: 3)],
          isHuman: false,
        ),
        seed: 4,
      );
      final foe19 = eng19.units.firstWhere((u) => u.sourceUnitId == 'e');
      TraitMechanics.applyBoardStart(
        units: eng19.units,
        teamMechanics: const {0: {'windblessed': 1}, 1: {}},
        stage: 2,
        rng: Random(1),
        spawnSummon: ({required int team, required String name, required String spriteKey, required int row, required int col, required double hp, required double ad, required int range, required Color color}) {},
        applyCc: (t, cc, dur) {
          if (cc == CcType.knockup) t.knockupTimer = dur;
        },
        effects: [],
        floatingTexts: [],
      );
      expect(foe19.knockupTimer, 1.5);

      final bm = eng19.units.firstWhere((u) => u.sourceUnitId == 'bm');
      bm.maxMana = 100.0;
      bm.hp = bm.maxHp * 0.4;
      double bmHeal = 0;
      TraitMechanics.applyOnLowHp(
        target: bm,
        teamMechs: const {'beat_master': 1},
        mechTraitIds: TraitMechanics.buildMechanicTraitMap(s19),
        healUnit: (_, _, amt) => bmHeal += amt,
      );
      expect(bmHeal, greaterThan(0));
      expect(bm.maxMana, 75.0);

      // Multicaster (S9) & Replicator (S17) registered keys active check
      expect(TraitMechanics.registeredMechanicKeys.contains('multicaster'), isTrue);
      expect(TraitMechanics.registeredMechanicKeys.contains('replicator'), isTrue);
    });
  });
}
