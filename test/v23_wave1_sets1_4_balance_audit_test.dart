import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/champion_combat_profiles.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/engine/trait_mechanics.dart';
import 'package:pocket_tactics/engine/unit_stat_calculator.dart';
import 'package:pocket_tactics/models/combat_state.dart';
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
  group('v7.3.0 Phase 0: Global Mana Economy & Item Parity', () {
    test('Blue Buff is Unique (non-stacking) and enforces minimum maxMana floor of 20', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final vei = s4.getChampion('s4_veigar')!; // maxMana 45
      final singleBb = UnitStatCalculator.calculate(
        champion: vei,
        set: s4,
        itemIdsOverride: const ['blue_buff'],
      );
      final doubleBb = UnitStatCalculator.calculate(
        champion: vei,
        set: s4,
        itemIdsOverride: const ['blue_buff', 'blue_buff'],
      );
      expect(singleBb.maxMana.total, 35.0);
      expect(doubleBb.maxMana.total, 35.0);

      // Chosen Mana (x0.75) + Blue Buff (-10) on 30-mana unit stays >= 20
      final riven = s4.getChampion('s4_riven')!; // maxMana 30
      final chosenUnit = UnitInstance(
        id: 'rv',
        championId: 's4_riven',
        starLevel: 2,
        boardRow: 4,
        boardCol: 3,
        isChosen: true,
        chosenStatType: 'mana',
        itemIds: const ['blue_buff', 'blue_buff'],
      );
      final chosenBd = UnitStatCalculator.calculate(
        champion: riven,
        set: s4,
        unit: chosenUnit,
      );
      expect(chosenBd.maxMana.total, greaterThanOrEqualTo(20.0));

      // Post-cast refund is Unique: 2x blue_buff still refunds 10 mana, not 20
      final eng = CombatEngine(
        set: s4,
        player: _makePlayer('p0', [
          UnitInstance(
            id: 'v1',
            championId: 's4_veigar',
            starLevel: 2,
            boardRow: 6,
            boardCol: 3,
            itemIds: const ['blue_buff', 'blue_buff'],
          ),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(
              id: 't1',
              championId: 's4_tahm_kench',
              starLevel: 3,
              boardRow: 4,
              boardCol: 3,
              itemIds: const ['warmogs', 'dragons_claw'],
            ),
          ],
          isHuman: false,
        ),
        seed: 7,
      );
      final lv = eng.units.firstWhere((u) => u.sourceUnitId == 'v1');
      lv.mana = lv.maxMana;
      eng.tick(1.0 / 30.0);
      expect(lv.mana, lessThanOrEqualTo(10.01));
    });

    test('Manazane respects manaLockTimer and grants no mana while locked', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final eng = CombatEngine(
        set: s4,
        player: _makePlayer('p0', [
          UnitInstance(
            id: 'v1',
            championId: 's4_veigar',
            starLevel: 2,
            boardRow: 6,
            boardCol: 3,
            itemIds: const ['art_manazane'],
          ),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(
              id: 't1',
              championId: 's4_tahm_kench',
              starLevel: 3,
              boardRow: 4,
              boardCol: 3,
              itemIds: const ['warmogs'],
            ),
          ],
          isHuman: false,
        ),
        seed: 3,
      );
      final lv = eng.units.firstWhere((u) => u.sourceUnitId == 'v1');
      lv.mana = 0;
      lv.manazaneTimer = 4.0;
      lv.manaLockTimer = 0.85;
      eng.tick(0.2);
      expect(lv.mana, 0.0);

      // Once lock expires, Manazane resumes granting mana
      lv.manaLockTimer = 0.0;
      lv.stunTimer = 0.0;
      eng.tick(0.2);
      expect(lv.mana, greaterThan(0.0));
    });
  });

  group('v7.3.0 Wave 1: Sets 1–4 Authentic TFT Mechanics & Counterplay', () {
    test('Set 4 Lee Sin kicks off non-immune edge target but QSS blocks kick-off & displacement', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');

      // Non-immune at row 0 edge (enemy team row 7 mirrors to row 0)
      final engNoQss = CombatEngine(
        set: s4,
        player: _makePlayer('p0', [
          UnitInstance(id: 'lee', championId: 's4_lee_sin', starLevel: 1, boardRow: 4, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(
              id: 'tk',
              championId: 's4_tahm_kench',
              starLevel: 2,
              boardRow: 7,
              boardCol: 3,
              itemIds: const ['warmogs', 'dragons_claw'],
            ),
          ],
          isHuman: false,
        ),
        seed: 1,
      );
      final lee1 = engNoQss.units.firstWhere((u) => u.sourceUnitId == 'lee');
      final tk1 = engNoQss.units.firstWhere((u) => u.sourceUnitId == 'tk');
      lee1.row = 1;
      lee1.col = 3;
      lee1.mana = lee1.maxMana;
      engNoQss.tick(1.0 / 30.0);
      expect(tk1.alive, isFalse, reason: 'Authentic S4 Lee Sin kicks non-immune edge target off');

      // With QSS (ccImmuneTimer > 0) at edge: blocked!
      final engQss = CombatEngine(
        set: s4,
        player: _makePlayer('p0', [
          UnitInstance(id: 'lee', championId: 's4_lee_sin', starLevel: 1, boardRow: 4, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(
              id: 'tk',
              championId: 's4_tahm_kench',
              starLevel: 2,
              boardRow: 7,
              boardCol: 3,
              itemIds: const ['quicksilver', 'warmogs', 'dragons_claw'],
            ),
          ],
          isHuman: false,
        ),
        seed: 1,
      );
      final lee2 = engQss.units.firstWhere((u) => u.sourceUnitId == 'lee');
      final tk2 = engQss.units.firstWhere((u) => u.sourceUnitId == 'tk');
      lee2.row = 1;
      lee2.col = 3;
      final startRow = tk2.row;
      final startCol = tk2.col;
      lee2.mana = lee2.maxMana;
      engQss.tick(1.0 / 30.0);
      expect(tk2.alive, isTrue, reason: 'QSS must block Lee Sin kick-off');
      expect(tk2.row, startRow);
      expect(tk2.col, startCol);
    });

    test('Set 4 Veigar gains 0 AP without kill, +1 at 2★ and +2 at 3★ on kill (1 meteor per cast)', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');

      // Cast against huge HP tank -> no kill -> 0 permanent AP
      final engTank = CombatEngine(
        set: s4,
        player: _makePlayer('p0', [
          UnitInstance(id: 'v', championId: 's4_veigar', starLevel: 2, boardRow: 6, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(
              id: 'tk',
              championId: 's4_tahm_kench',
              starLevel: 3,
              boardRow: 4,
              boardCol: 3,
              itemIds: const ['warmogs', 'dragons_claw'],
            ),
          ],
          isHuman: false,
        ),
        seed: 5,
      );
      final vt = engTank.units.firstWhere((u) => u.sourceUnitId == 'v');
      vt.mana = vt.maxMana;
      for (int i = 0; i < 18; i++) {
        engTank.tick(1.0 / 30.0);
      }
      expect(engTank.permanentUnitStacks['v']?['ap'] ?? 0, 0);

      // 3★ Veigar killing 1 target gains exactly +2 perm AP
      final engKill3 = CombatEngine(
        set: s4,
        player: _makePlayer('p0', [
          UnitInstance(
            id: 'v3',
            championId: 's4_veigar',
            starLevel: 3,
            boardRow: 6,
            boardCol: 3,
            itemIds: const ['rabadons'],
          ),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(id: 'w1', championId: 's4_nami', starLevel: 1, boardRow: 4, boardCol: 3),
          ],
          isHuman: false,
        ),
        seed: 5,
      );
      final v3 = engKill3.units.firstWhere((u) => u.sourceUnitId == 'v3');
      v3.mana = v3.maxMana;
      engKill3.runToCompletion();
      expect(engKill3.permanentUnitStacks['v3']?['ap'], 2);

      // 3★ Veigar vs 2 healthy enemies casts only 1 meteor per cast (not 2)
      final engMeteors = CombatEngine(
        set: s4,
        player: _makePlayer('p0', [
          UnitInstance(id: 'v3m', championId: 's4_veigar', starLevel: 3, boardRow: 6, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(id: 'a', championId: 's4_tahm_kench', starLevel: 2, boardRow: 4, boardCol: 2),
            UnitInstance(id: 'b', championId: 's4_tahm_kench', starLevel: 2, boardRow: 4, boardCol: 4),
          ],
          isHuman: false,
        ),
        seed: 5,
      );
      final v3m = engMeteors.units.firstWhere((u) => u.sourceUnitId == 'v3m');
      v3m.mana = v3m.maxMana;
      engMeteors.tick(1.0 / 30.0);
      final meteorCount = engMeteors.effects.where((e) => e.type == VfxType.meteor).length;
      expect(meteorCount, 1);
    });

    test('Set 1 & 2 Veigar use lower-star bonus damage and grant 0 permanent AP', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final s2 = _loadSet('assets/sets/set_02_elements.json');
      expect(s1.getChampion('s1_veigar')!.ability.customHandlerKey, isNull);
      expect(s2.getChampion('s2_veigar')!.ability.customHandlerKey, isNull);

      final eng = CombatEngine(
        set: s1,
        player: _makePlayer('p0', [
          UnitInstance(id: 'v1', championId: 's1_veigar', starLevel: 2, boardRow: 6, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(id: 'w', championId: 's1_tristana', starLevel: 1, boardRow: 4, boardCol: 3),
          ],
          isHuman: false,
        ),
        seed: 2,
      );
      final lv = eng.units.firstWhere((u) => u.sourceUnitId == 'v1');
      lv.mana = lv.maxMana;
      eng.runToCompletion();
      expect(eng.permanentUnitStacks['v1']?['ap'] ?? 0, 0);
    });

    test('No fake clones for non-Zed assassins and fixed SignatureSkill mappings', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final s2 = _loadSet('assets/sets/set_02_elements.json');
      final s3 = _loadSet('assets/sets/set_03_galaxies.json');
      final s4 = _loadSet('assets/sets/set_04_fates.json');

      SignatureSkill sigOf(ChampionDefinition c) => ChampionCombatProfile.resolve(
            name: c.name,
            range: c.range,
            spriteArchetype: c.spriteArchetype,
            ability: c.ability,
          ).signature;

      expect(sigOf(s1.getChampion('s1_darius')!),
          isNot(SignatureSkill.dariusDunk));
      expect(sigOf(s2.getChampion('s2_ashe')!),
          isNot(SignatureSkill.asheCrystalArrow));
      expect(sigOf(s4.getChampion('s4_ashe')!),
          isNot(SignatureSkill.asheCrystalArrow));
      expect(sigOf(s3.getChampion('s3_jhin')!),
          isNot(SignatureSkill.sniperLock));
      expect(sigOf(s4.getChampion('s4_jhin')!),
          isNot(SignatureSkill.sniperLock));

      // Talon S4 should NOT spawn a clone
      final engTalon = CombatEngine(
        set: s4,
        player: _makePlayer('p0', [
          UnitInstance(id: 'tl', championId: 's4_talon', starLevel: 2, boardRow: 4, boardCol: 3),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(id: 'tk', championId: 's4_tahm_kench', starLevel: 2, boardRow: 4, boardCol: 4),
          ],
          isHuman: false,
        ),
        seed: 11,
      );
      final lt = engTalon.units.firstWhere((u) => u.sourceUnitId == 'tl');
      lt.mana = lt.maxMana;
      for (int i = 0; i < 10; i++) {
        engTalon.tick(1.0 / 30.0);
      }
      expect(engTalon.units.any((u) => u.isSummon), isFalse);
    });

    test('Set 3 Mana-Reaver, Battlecast, and Paragon traits work and all 19 sets have valid mechanicKeys', () {
      final s3 = _loadSet('assets/sets/set_03_galaxies.json');
      expect(s3.getTrait('mana_reaver')!.mechanicKey, 'mana_reaver');
      expect(s3.getTrait('battlecast')!.mechanicKey, 'battlecast');
      expect(s3.getTrait('paragon')!.mechanicKey, 'paragon');
      expect(s3.getTrait('mercenary')!.mechanicKey, 'mercenary_s3');

      final sets = SetRepository.bundledSetAssets.map(_loadSet).toList();
      for (final s in sets) {
        for (final t in s.traits) {
          if (t.mechanicKey != null && t.mechanicKey!.isNotEmpty) {
            expect(TraitMechanics.registeredMechanicKeys.contains(t.mechanicKey), isTrue,
                reason: '${s.id}/${t.id} has unregistered mechanicKey ${t.mechanicKey}');
          }
        }
      }

      // Mana-Reaver drains target mana on attack (Set 3.5 Mana-Reavers: s3_irelia, s3_darius, s3_thresh)
      final mrEng = CombatEngine(
        set: s3,
        player: _makePlayer('p0', [
          UnitInstance(id: 'mr1', championId: 's3_irelia', starLevel: 2, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'mr2', championId: 's3_darius', starLevel: 2, boardRow: 4, boardCol: 2),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(
              id: 'foe',
              championId: 's3_mordekaiser',
              starLevel: 2,
              boardRow: 4,
              boardCol: 3,
              itemIds: const ['warmogs'],
            ),
          ],
          isHuman: false,
        ),
        seed: 4,
      );
      final foe = mrEng.units.firstWhere((u) => u.sourceUnitId == 'foe');
      final ir = mrEng.units.firstWhere((u) => u.sourceUnitId == 'mr1');
      final dar = mrEng.units.firstWhere((u) => u.sourceUnitId == 'mr2');
      expect(ir.traits.contains('mana_reaver') && dar.traits.contains('mana_reaver'), isTrue);
      foe.mana = 60.0;
      foe.maxMana = 120.0;
      TraitMechanics.applyOnAttack(
        attacker: ir,
        target: foe,
        units: mrEng.units,
        teamMechs: const {'mana_reaver': 1},
        mechTraitIds: TraitMechanics.buildMechanicTraitMap(s3),
        applyDamage: (_, _, _, {required bool isMagic, bool canCrit = false, bool isTrue = false}) {},
        healUnit: (_, _, _) {},
        effects: [],
      );
      expect(foe.mana, 48.0);

      // Paragon (s3_janna) activates and converts ally basic attacks against high-armor/low-MR targets
      final pNoParagon = _makePlayer('p0', [
        UnitInstance(id: 'at', championId: 's3_darius', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final pParagon = _makePlayer('p0', [
        UnitInstance(id: 'at', championId: 's3_darius', starLevel: 2, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'jn', championId: 's3_janna', starLevel: 2, boardRow: 6, boardCol: 3),
      ]);
      expect(SynergyCalculator.calculate(pParagon.boardUnits, s3).activeMechanics['paragon'], greaterThan(0));
      final pArmorTank = _makePlayer(
        'p1',
        [
          UnitInstance(
            id: 'tk',
            championId: 's3_mordekaiser',
            starLevel: 3,
            boardRow: 4,
            boardCol: 3,
            itemIds: const ['bramble_vest', 'bramble_vest'],
          ),
        ],
        isHuman: false,
      );
      final engNoP = CombatEngine(set: s3, player: pNoParagon, enemyPlayer: pArmorTank, seed: 8);
      final engP = CombatEngine(set: s3, player: pParagon, enemyPlayer: pArmorTank, seed: 8);
      final tkNoP = engNoP.units.firstWhere((u) => u.sourceUnitId == 'tk');
      final tkP = engP.units.firstWhere((u) => u.sourceUnitId == 'tk');
      final atNoP = engNoP.units.firstWhere((u) => u.sourceUnitId == 'at');
      final atP = engP.units.firstWhere((u) => u.sourceUnitId == 'at');
      final jnP = engP.units.firstWhere((u) => u.sourceUnitId == 'jn');
      atNoP.mana = 0;
      atP.mana = 0;
      jnP.attackSpeed = 0.0;
      jnP.mana = 0;
      jnP.range = 0;
      tkNoP.mr = 0;
      tkP.mr = 0;
      for (int i = 0; i < 45; i++) {
        engNoP.tick(1.0 / 30.0);
        engP.tick(1.0 / 30.0);
      }
      final dmgNoP = tkNoP.maxHp - tkNoP.hp;
      final dmgP = tkP.maxHp - tkP.hp;
      expect(dmgP, greaterThan(dmgNoP),
          reason: 'Paragon should convert ally physical attacks to magic (bypassing high armor / 0 MR)');

      // Battlecast heals when <50% HP and deals magic damage when >=50% HP on 3rd attack
      final bcChamps = s3.champions.where((c) => c.traits.contains('battlecast')).take(2).toList();
      expect(bcChamps.length, 2);
      final bcEng = CombatEngine(
        set: s3,
        player: _makePlayer('p0', [
          UnitInstance(id: 'bc1', championId: bcChamps[0].id, starLevel: 2, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'bc2', championId: bcChamps[1].id, starLevel: 2, boardRow: 4, boardCol: 2),
        ]),
        enemyPlayer: _makePlayer(
          'p1',
          [
            UnitInstance(id: 'e1', championId: 's3_mordekaiser', starLevel: 2, boardRow: 4, boardCol: 3),
          ],
          isHuman: false,
        ),
        seed: 5,
      );
      final bcUnit = bcEng.units.firstWhere((u) => u.sourceUnitId == 'bc1');
      final e1 = bcEng.units.firstWhere((u) => u.sourceUnitId == 'e1');
      final bcMap = TraitMechanics.buildMechanicTraitMap(s3);
      double dmgDealt = 0;
      double healed = 0;
      for (int i = 0; i < 3; i++) {
        TraitMechanics.applyOnAttack(
          attacker: bcUnit,
          target: e1,
          units: bcEng.units,
          teamMechs: const {'battlecast': 1},
          mechTraitIds: bcMap,
          applyDamage: (_, _, dmg, {required bool isMagic, bool canCrit = false, bool isTrue = false}) {
            if (isMagic) dmgDealt += dmg;
          },
          healUnit: (_, _, amt) => healed += amt,
          effects: [],
        );
      }
      expect(dmgDealt, 70.0);
      bcUnit.hp = bcUnit.maxHp * 0.3;
      for (int i = 0; i < 3; i++) {
        TraitMechanics.applyOnAttack(
          attacker: bcUnit,
          target: e1,
          units: bcEng.units,
          teamMechs: const {'battlecast': 1},
          mechTraitIds: bcMap,
          applyDamage: (_, _, _, {required bool isMagic, bool canCrit = false, bool isTrue = false}) {},
          healUnit: (_, _, amt) => healed += amt,
          effects: [],
        );
      }
      expect(healed, 70.0);
    });

    test('Sets 1–4 have zero duplicate handler+effect overlaps and zero missing starScaling', () {
      for (final path in [
        'assets/sets/set_01_classic.json',
        'assets/sets/set_02_elements.json',
        'assets/sets/set_03_galaxies.json',
        'assets/sets/set_04_fates.json',
      ]) {
        final s = _loadSet(path);
        for (final c in s.champions) {
          expect(c.ability.starScaling, isNotEmpty, reason: '${c.id} missing starScaling');
          final ck = c.ability.customHandlerKey;
          final effs = c.ability.effects.map((e) => e.type.name).toSet();
          if (ck == 'veigar_perm_ap') {
            expect(effs.contains('permanentStack'), isFalse,
                reason: '${c.id} should not double-trigger permanentStack');
          }
          if (ck == 'leesin_kick') {
            expect(effs.contains('push'), isFalse,
                reason: '${c.id} should not double-trigger push');
          }
          if (ck == 'blitzcrank_hook' || ck == 'thresh_lantern_pull') {
            expect(effs.contains('pull'), isFalse,
                reason: '${c.id} should not double-trigger pull');
          }
          if (ck == 'zed_clone') {
            expect(effs.contains('clone'), isFalse,
                reason: '${c.id} should not double-trigger clone');
          }
          if (ck == 'kassadin_mana_steal') {
            expect(effs.contains('manaDrain'), isFalse,
                reason: '${c.id} should not double-trigger manaDrain');
          }
        }
      }
    });
  });
}
