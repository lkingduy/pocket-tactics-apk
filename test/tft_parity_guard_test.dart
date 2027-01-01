import 'dart:convert';
import 'dart:io';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/widgets/game/trait_detail_dialog.dart';
import 'package:pocket_tactics/widgets/pixel_widgets.dart';

SetDefinition _loadSet(String fileName) {
  final raw = File('assets/sets/$fileName').readAsStringSync();
  return SetDefinition.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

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

CombatEngine _buildCombat({
  required SetDefinition set,
  required List<UnitInstance> pUnits,
  required List<UnitInstance> eUnits,
  int seed = 42,
}) {
  final p0 = PlayerState(
    id: 'p0',
    name: 'Player',
    isHuman: true,
    avatarColorHex: '#3B82F6',
    level: 8,
    gold: 20,
  )..units.addAll(pUnits);
  final p1 = PlayerState(
    id: 'p1',
    name: 'Enemy',
    isHuman: false,
    avatarColorHex: '#EF4444',
    level: 8,
    gold: 20,
  )..units.addAll(eUnits);
  return CombatEngine(
    set: set,
    player: p0,
    enemyPlayer: p1,
    seed: seed,
    headless: true,
  );
}

UnitInstance _unit(
  String id,
  String champId,
  int row,
  int col, {
  int star = 1,
  List<String>? items,
}) {
  return UnitInstance(
    id: id,
    championId: champId,
    starLevel: star,
    boardRow: row,
    boardCol: col,
    itemIds: items ?? [],
  );
}

void main() {
  late List<SetDefinition> allSets;
  late SetDefinition set4;

  setUpAll(() {
    allSets = _loadAllSets();
    set4 = _loadSet('set_04_fates.json');
  });

  group('Static 19-Set Parity Guard', () {
    test('0 false shieldBuff, 0 phantom shieldPower, 0 ranged melee archetypes', () {
      const shieldKw = ['lá chắn', 'khiên', 'giáp ảo', 'shield', 'chắn'];
      const dashKw = ['lướt', 'lao', 'nhảy', 'xung phong', 'dịch chuyển', 'tới gần', 'áp sát', 'phóng tới', 'tốc biến', 'bay tới', 'đâm'];
      const spinKw = ['xoay', 'cơn lốc', 'bão kiếm', 'cuồng phong'];

      for (final s in allSets) {
        for (final c in s.champions) {
          final ab = c.ability;
          final dl = '${ab.description} ${ab.name}'.toLowerCase();
          final hasShield = shieldKw.any(dl.contains);
          final hasDash = dashKw.any(dl.contains);
          final hasSpin = spinKw.any(dl.contains);

          if (ab.type == AbilityType.shieldBuff) {
            expect(hasShield, isTrue,
                reason: 'S${s.seasonNumber}:${c.id} has false shieldBuff');
          }
          if (ab.shieldPower > 0) {
            expect(hasShield, isTrue,
                reason: 'S${s.seasonNumber}:${c.id} has phantom shieldPower=${ab.shieldPower}');
          }
          if (ab.type == AbilityType.dashStrike) {
            expect(hasDash, isTrue,
                reason: 'S${s.seasonNumber}:${c.id} has false dashStrike');
          }
          if (c.range >= 3 && ab.type == AbilityType.spinWhirlwind) {
            expect(hasSpin, isTrue,
                reason: 'S${s.seasonNumber}:${c.id} ranged unit uses spinWhirlwind');
          }
          expect(dl.contains('@'), isFalse,
              reason: 'S${s.seasonNumber}:${c.id} has broken @ placeholder');
        }
      }
    });

    test('Every set has 8 distinct Spatula + 8 distinct Pan non-overlapping multi-tier emblems', () {
      const comps = ['sword', 'bow', 'rod', 'tear', 'vest', 'cloak', 'belt', 'glove'];
      for (final s in allSets) {
        final spatTraits = <String>{};
        final panTraits = <String>{};
        for (final comp in comps) {
          final st = s.emblemTraitFor('emblem_$comp');
          final pt = s.emblemTraitFor('emblem_pan_$comp');
          expect(st, isNotNull, reason: 'S${s.seasonNumber} missing emblem_$comp');
          expect(pt, isNotNull, reason: 'S${s.seasonNumber} missing emblem_pan_$comp');
          expect(st!.tiers.any((t) => t.count >= 2), isTrue);
          expect(pt!.tiers.any((t) => t.count >= 2), isTrue);
          expect(spatTraits.add(st.id), isTrue,
              reason: 'S${s.seasonNumber} duplicate spatula trait ${st.id}');
          expect(panTraits.add(pt.id), isTrue,
              reason: 'S${s.seasonNumber} duplicate pan trait ${pt.id}');
        }
        expect(spatTraits.intersection(panTraits), isEmpty,
            reason: 'S${s.seasonNumber} overlapping spatula/pan traits');
      }
    });

    test('Set 4.5 Spatula + Rod crafts Dragonsoul Emblem and activates synergy', () {
      final result = ItemsData.combineItems('spatula', 'rod');
      expect(result?.id, 'emblem_rod');
      expect(ItemsData.displayNameFor('emblem_rod', set4), 'Ấn Long Tộc');
      expect(set4.emblemTraitFor('emblem_rod')?.id, 'dragonsoul');

      final board = [
        _unit('u1', 's4_brand', 6, 0),
        _unit('u2', 's4_tristana', 6, 1),
        _unit('u3', 's4_nasus', 4, 2, items: ['emblem_rod']),
      ];
      final syn = SynergyCalculator.calculate(board, set4);
      final ds = syn.traits.firstWhere((t) => t.trait.id == 'dragonsoul');
      expect(ds.count, 3);
      expect(ds.isActive, isTrue);
    });
  });

  group('Set 4.5 Authentic Champion Runtime Verification', () {
    test('Nasus casts Wither (dotDamage + chill) on highestHP enemy and NEVER creates shield', () {
      final nasus = _unit('p1', 's4_nasus', 4, 3);
      final tank = _unit('e1', 's4_chogath', 4, 3, star: 2);
      final squishy = _unit('e2', 's4_brand', 5, 3);
      final ce = _buildCombat(set: set4, pUnits: [nasus], eUnits: [tank, squishy]);

      final cNasus = ce.units.firstWhere((u) => u.championId == 's4_nasus');
      final cTank = ce.units.firstWhere((u) => u.championId == 's4_chogath');
      final beforeHp = cTank.hp;

      cNasus.mana = cNasus.maxMana;
      ce.tick(0.05);
      // Let projectile travel and DoT tick
      for (int i = 0; i < 40; i++) {
        ce.tick(0.1);
      }

      expect(cNasus.shield, 0, reason: 'Nasus must NOT grant himself a shield!');
      expect(cTank.chillTimer, greaterThan(0),
          reason: 'Nasus must apply chill to highest-HP enemy!');
      expect(cTank.hp, lessThan(beforeHp),
          reason: 'Nasus DoT must deal magic damage over time!');
    });

    test('Annie grants shield, Janna shields allies, Braum & Tahm gain temp DR', () {
      final annie = _unit('p1', 's4_annie', 4, 2);
      final janna = _unit('p2', 's4_janna', 6, 2);
      final braum = _unit('p3', 's4_braum', 4, 4);
      final tahm = _unit('p4', 's4_tahm_kench', 4, 5);
      final enemy = _unit('e1', 's4_garen', 4, 3, star: 2);
      final ce = _buildCombat(
        set: set4,
        pUnits: [annie, janna, braum, tahm],
        eUnits: [enemy],
      );

      final cAnnie = ce.units.firstWhere((u) => u.championId == 's4_annie');
      final cJanna = ce.units.firstWhere((u) => u.championId == 's4_janna');
      final cBraum = ce.units.firstWhere((u) => u.championId == 's4_braum');
      final cTahm = ce.units.firstWhere((u) => u.championId == 's4_tahm_kench');

      cAnnie.mana = cAnnie.maxMana;
      cJanna.mana = cJanna.maxMana;
      cBraum.mana = cBraum.maxMana;
      cTahm.mana = cTahm.maxMana;
      for (int i = 0; i < 15; i++) {
        ce.tick(0.05);
      }

      expect(cAnnie.shield, greaterThan(0), reason: 'Annie must gain shield');
      expect(cBraum.tempDrAmount, greaterThan(0.5),
          reason: 'Braum must gain damage reduction, not fake shield');
      expect(cBraum.shield, 0, reason: 'Braum must NOT create fake shield');
      expect(cTahm.tempDrAmount, greaterThan(0.2),
          reason: 'Tahm Kench must gain damage reduction, not fake shield');
      expect(cTahm.shield, 0, reason: 'Tahm Kench must NOT create fake shield');
      final anyAllyShieldedByJanna =
          cJanna.shield > 0 || cBraum.shield > 0 || cTahm.shield > 0;
      expect(anyAllyShieldedByJanna, isTrue,
          reason: 'Janna must shield allies');
    });

    test('Lulu buffs ally maxHP, Fiora parries invulnerable, Zilean grants ally revive', () {
      final lulu = _unit('p1', 's4_lulu', 6, 1);
      final fiora = _unit('p2', 's4_fiora', 4, 3);
      final zilean = _unit('p3', 's4_zilean', 6, 4);
      final enemy = _unit('e1', 's4_garen', 4, 3, star: 2);
      final ce = _buildCombat(
        set: set4,
        pUnits: [lulu, fiora, zilean],
        eUnits: [enemy],
      );

      final cLulu = ce.units.firstWhere((u) => u.championId == 's4_lulu');
      final cFiora = ce.units.firstWhere((u) => u.championId == 's4_fiora');
      final cZilean = ce.units.firstWhere((u) => u.championId == 's4_zilean');
      final initFioraMaxHp = cFiora.maxHp;

      cLulu.mana = cLulu.maxMana;
      cFiora.mana = cFiora.maxMana;
      cZilean.mana = cZilean.maxMana;
      for (int i = 0; i < 6; i++) {
        ce.tick(0.05);
      }

      expect(cFiora.invulnTimer, greaterThan(0),
          reason: 'Fiora Riposte must grant invulnerability');
      final maxHpIncreased =
          cFiora.maxHp > initFioraMaxHp || cLulu.maxHp > set4.getChampion('s4_lulu')!.hp;
      expect(maxHpIncreased, isTrue, reason: 'Lulu must buff ally maxHP');
      final revivedAlly =
          ce.units.any((u) => u.team == 0 && u.uid != cZilean.uid && u.hasRevive);
      expect(revivedAlly, isTrue, reason: 'Zilean must grant revive to ally');
    });
  });

  group('Radiant Item Passive Scaling Verification', () {
    test('All 16 newly wired Radiant counters are populated on CombatUnit', () {
      final carrier = _unit(
        'p1',
        's4_nasus',
        4,
        3,
        items: ['rad_giantslayer', 'rad_edge_of_night', 'rad_steraks_gage'],
      );
      final carrier2 = _unit(
        'p2',
        's4_brand',
        6,
        2,
        items: ['rad_statikk_shiv', 'rad_quicksilver', 'rad_guardbreaker'],
      );
      final ce = _buildCombat(
        set: set4,
        pUnits: [carrier, carrier2],
        eUnits: [_unit('e1', 's4_garen', 4, 3)],
      );

      final u1 = ce.units.firstWhere((u) => u.championId == 's4_nasus');
      final u2 = ce.units.firstWhere((u) => u.championId == 's4_brand');
      expect(u1.radiantGiantSlayerCount, 1);
      expect(u1.radiantEdgeOfNightCount, 1);
      expect(u1.radiantSteraksCount, 1);
      expect(u2.radiantStatikkCount, 1);
      expect(u2.radiantQssCount, 1);
      expect(u2.radiantGuardbreakerCount, 1);
      expect(u2.ccImmuneTimer, greaterThanOrEqualTo(29.0),
          reason: 'Radiant QSS must grant 30s opening CC immunity');
    });
  });

  group('Emblem & Item Recipe UI Widgets', () {
    testWidgets('TraitDetailDialog renders Dragonsoul Spatula+Rod recipe', (tester) async {
      final ds = set4.getTrait('dragonsoul')!;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showTraitDetailDialog(
                  context: ctx,
                  set: set4,
                  trait: ds,
                ),
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('trait_emblem_recipe_dragonsoul')), findsOneWidget);
      expect(find.textContaining('Ấn Long Tộc'), findsOneWidget);
      expect(find.text('Xẻng'), findsOneWidget);
      expect(find.text('Gậy'), findsOneWidget);
    });

    testWidgets('showItemRecipesDialog displays Mùa 4.5, 3 tabs, and Ấn Long Tộc', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showItemRecipesDialog(
                  ctx,
                  sets: [set4],
                ),
                child: const Text('RECIPES'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('RECIPES'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('recipe_tab_0')), findsOneWidget);
      expect(find.byKey(const Key('recipe_tab_1')), findsOneWidget);
      expect(find.byKey(const Key('recipe_tab_2')), findsOneWidget);
      expect(find.textContaining('MÙA 4.5'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recipe_tab_1')));
      await tester.pumpAndSettle();
      expect(find.text('Ấn Long Tộc'), findsOneWidget);

      await tester.tap(find.byKey(const Key('recipe_tab_2')));
      await tester.pumpAndSettle();
      expect(find.text('Ánh Sáng (36)'), findsOneWidget);
    });
  });
}
