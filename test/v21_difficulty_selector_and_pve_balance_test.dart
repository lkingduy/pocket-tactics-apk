import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/screens/season_select_screen.dart';
import 'package:pocket_tactics/services/difficulty_store.dart';
import 'package:pocket_tactics/services/set_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String path) => SetDefinition.fromJson(
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
    );

List<SetDefinition> _loadAllSets() =>
    SetRepository.bundledSetAssets.map(_loadSet).toList();

PlayerState _makePlayer(List<UnitInstance> units) => PlayerState(
      id: 'p_human',
      name: 'Bạn',
      isHuman: true,
      avatarColorHex: '#FACC15',
      units: units,
    );

ChampionDefinition _pickByCost(
  SetDefinition s,
  int cost, {
  int skip = 0,
  bool preferTank = false,
  bool preferRanged = false,
}) {
  var list = s.champions.where((c) => c.cost == cost && !c.isDragon).toList();
  if (list.isEmpty) {
    list = s.champions.where((c) => c.shopTier == cost && !c.isDragon).toList();
  }
  if (preferTank) {
    list.sort((a, b) {
      final scoreA = (a.range == 1 ? 1000 : 0) + a.hp;
      final scoreB = (b.range == 1 ? 1000 : 0) + b.hp;
      return scoreB.compareTo(scoreA);
    });
  } else if (preferRanged) {
    list.sort((a, b) {
      final scoreA = (a.range >= 3 ? 1000 : 0) + a.ad * 10;
      final scoreB = (b.range >= 3 ? 1000 : 0) + b.ad * 10;
      return scoreB.compareTo(scoreA);
    });
  } else {
    list.sort((a, b) => (b.hp + b.ad * 8).compareTo(a.hp + a.ad * 8));
  }
  return list[skip % list.length];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('v7.1.0 Free 32-level Difficulty Selector (Đồng V -> Thách Đấu)', () {
    test('DifficultyRank.allLevels enumerates all 32 ascending ranks and profile scales monotonically', () async {
      final levels = DifficultyRank.allLevels;
      expect(levels.length, 32);
      expect(levels.first.displayLabel, 'Đồng V');
      expect(levels[4].displayLabel, 'Đồng I');
      expect(levels[5].displayLabel, 'Bạc V');
      expect(levels[29].displayLabel, 'Cao Thủ I');
      expect(levels[30].displayLabel, 'Đại Cao Thủ');
      expect(levels[31].displayLabel, 'Thách Đấu');

      double prevIntel = -1;
      double prevSyn = -1;
      int prevGold = -1;
      double prevBoost = -1;
      for (int i = 0; i < levels.length; i++) {
        final d = levels[i];
        expect(d.levelIndex, i);
        final p = RankBotProfile.forRank(d.tier, d.division);
        expect(p.pveStatBuffPct, 0.0, reason: 'PvE must never scale for $d');
        expect(p.botStatBuffPct, 0.0, reason: 'Champion stat buff must be 0 for $d');
        expect(p.freeRerollChance, 0.0, reason: 'Free rerolls must be 0 for $d');
        expect(p.luckyChance + p.focusedChaseChance, greaterThan(0.0),
            reason: 'Bot roll boost should be active for $d');
        expect(p.luckyChance + p.focusedChaseChance, lessThanOrEqualTo(0.10 + 1e-9),
            reason: 'Total bot roll boost must never exceed 10% for $d');
        expect(p.totalRollBoost, greaterThanOrEqualTo(prevBoost - 1e-9));
        expect(p.aiIntelligence, greaterThanOrEqualTo(prevIntel));
        expect(p.synergyScoreWeight, greaterThanOrEqualTo(prevSyn));
        expect(p.goldStipendPerRound + p.stageBonusGold, greaterThanOrEqualTo(prevGold));
        prevIntel = p.aiIntelligence;
        prevSyn = p.synergyScoreWeight;
        prevGold = p.goldStipendPerRound + p.stageBonusGold;
        prevBoost = p.totalRollBoost;
      }

      await DifficultyStore.save(const DifficultyRank(tier: RankTier.master, division: 2));
      expect(await DifficultyStore.load(), const DifficultyRank(tier: RankTier.master, division: 2));
      await DifficultyStore.save(const DifficultyRank(tier: RankTier.challenger, division: 5));
      final apex = await DifficultyStore.load();
      expect(apex.tier, RankTier.challenger);
      expect(apex.division, 0);
      expect(apex.displayLabel, 'Thách Đấu');
      await DifficultyStore.reset();
      expect(await DifficultyStore.load(), DifficultyRank.defaultLevel);
    });

    test('zero SeasonRankStore or RankCalculator references remain anywhere under lib/', () {
      final libDir = Directory('lib');
      final hits = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          final content = entity.readAsStringSync();
          if (content.contains('SeasonRankStore') ||
              content.contains('RankCalculator') ||
              content.contains('SeasonRankState') ||
              content.contains('RankUpdateResult')) {
            hits.add(entity.path);
          }
        }
      }
      expect(hits, isEmpty, reason: 'Found obsolete ranked climbing refs in: $hits');
    });

    for (final size in const [Size(844, 390), Size(960, 540)]) {
      testWidgets('SeasonSelectScreen free difficulty selector works cleanly at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final sets = _loadAllSets();
        await DifficultyStore.reset();

        await tester.pumpWidget(MaterialApp(
          home: SeasonSelectScreen(
            initialSets: sets,
            onSetsChanged: () async {},
          ),
        ));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byKey(const Key('selected_difficulty_badge')), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Select Vàng III
        final goldChip = find.byKey(const Key('diff_tier_gold'));
        await tester.ensureVisible(goldChip);
        await tester.tap(goldChip);
        await tester.pump(const Duration(milliseconds: 120));
        final div3 = find.byKey(const Key('diff_div_3'));
        await tester.ensureVisible(div3);
        await tester.tap(div3);
        await tester.pump(const Duration(milliseconds: 120));
        expect(
          find.descendant(
            of: find.byKey(const Key('selected_difficulty_badge')),
            matching: find.text('Vàng III'),
          ),
          findsOneWidget,
        );
        expect(await DifficultyStore.load(), const DifficultyRank(tier: RankTier.gold, division: 3));
        expect(tester.takeException(), isNull);

        // Select Thách Đấu (hides division buttons)
        final chalChip = find.byKey(const Key('diff_tier_challenger'));
        await tester.ensureVisible(chalChip);
        await tester.tap(chalChip);
        await tester.pump(const Duration(milliseconds: 120));
        expect(
          find.descendant(
            of: find.byKey(const Key('selected_difficulty_badge')),
            matching: find.text('Thách Đấu'),
          ),
          findsOneWidget,
        );
        expect(find.byKey(const Key('diff_div_5')), findsNothing);
        expect(await DifficultyStore.load(), const DifficultyRank(tier: RankTier.challenger, division: 0));
        expect(tester.takeException(), isNull);

        // Back to Đồng V
        final bronzeChip = find.byKey(const Key('diff_tier_bronze'));
        await tester.ensureVisible(bronzeChip);
        await tester.tap(bronzeChip);
        await tester.pump(const Duration(milliseconds: 120));
        final div5 = find.byKey(const Key('diff_div_5'));
        await tester.ensureVisible(div5);
        await tester.tap(div5);
        await tester.pump(const Duration(milliseconds: 120));
        expect(
          find.descendant(
            of: find.byKey(const Key('selected_difficulty_badge')),
            matching: find.text('Đồng V'),
          ),
          findsOneWidget,
        );
        expect(await DifficultyStore.load(), const DifficultyRank(tier: RankTier.bronze, division: 5));
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('v7.1.0 PvE Difficulty Invariance & Realistic Balance', () {
    test('ALL 8 PvE waves are bit-for-bit identical across all 32 difficulties', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final p = _makePlayer([
        UnitInstance(id: 'u1', championId: s1.champions.first.id, starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      const pveWaves = [
        (1, 2),
        (1, 3),
        (1, 4),
        (2, 7),
        (3, 7),
        (4, 7),
        (5, 7),
        (6, 7),
      ];

      for (final (stage, round) in pveWaves) {
        final baselineEngine = CombatEngine(
          set: s1,
          player: p,
          pveStage: stage,
          pveRound: round,
          stage: stage,
          rankTier: RankTier.bronze,
          rankDivision: 5,
          seed: 42,
        );
        final baseline = baselineEngine.units.where((u) => u.isPvE).toList();
        expect(baseline, isNotEmpty);
        for (final u in baseline) {
          expect(u.starLevel, 1, reason: 'PvE $stage-$round ${u.name} starLevel must be 1');
          expect(u.critChance, 0.0, reason: 'PvE $stage-$round ${u.name} critChance must be 0');
        }
        if (stage < 5) {
          for (final u in baseline) {
            expect(u.maxMana, 0.0, reason: 'Non-boss PvE $stage-$round ${u.name} should have maxMana 0');
          }
        }

        for (final diff in DifficultyRank.allLevels) {
          expect(RankBotProfile.forRank(diff.tier, diff.division).pveStatBuffPct, 0.0);
          final eng = CombatEngine(
            set: s1,
            player: p,
            pveStage: stage,
            pveRound: round,
            stage: stage,
            rankTier: diff.tier,
            rankDivision: diff.division,
            seed: 42,
          );
          final units = eng.units.where((u) => u.isPvE).toList();
          expect(units.length, baseline.length);
          for (int i = 0; i < baseline.length; i++) {
            expect(units[i].name, baseline[i].name);
            expect(units[i].maxHp, equals(baseline[i].maxHp), reason: '$stage-$round $diff hp');
            expect(units[i].ad, equals(baseline[i].ad), reason: '$stage-$round $diff ad');
            expect(units[i].armor, equals(baseline[i].armor), reason: '$stage-$round $diff armor');
            expect(units[i].mr, equals(baseline[i].mr), reason: '$stage-$round $diff mr');
            expect(units[i].attackSpeed, equals(baseline[i].attackSpeed), reason: '$stage-$round $diff aspd');
            expect(units[i].critChance, equals(0.0));
            expect(units[i].maxMana, equals(baseline[i].maxMana));
            expect(units[i].ability.power, equals(baseline[i].ability.power));
          }
        }
      }
    });

    test('Realistic player boards reliably clear every PvE round across multiple sets while weak boards lose', () {
      const setPaths = [
        'assets/sets/set_01_classic.json',
        'assets/sets/set_06_hextech.json',
        'assets/sets/set_10_remix.json',
        'assets/sets/set_19_prismatic.json',
      ];

      for (final path in setPaths) {
        final s = _loadSet(path);
        final c1Tank = _pickByCost(s, 1, preferTank: true);
        final c1B = _pickByCost(s, 1, skip: 1);
        final c1C = _pickByCost(s, 1, skip: 2, preferRanged: true);
        final c2Tank = _pickByCost(s, 2, preferTank: true);
        final c2Carry = _pickByCost(s, 2, preferRanged: true);
        final c3Tank = _pickByCost(s, 3, preferTank: true);
        final c3Carry = _pickByCost(s, 3, preferRanged: true);
        final c4Tank = _pickByCost(s, 4, preferTank: true);
        final c4Carry = _pickByCost(s, 4, preferRanged: true);

        // 1-2: 1x 1★ 1-cost champion wins
        final p12 = _makePlayer([
          UnitInstance(id: 'u1', championId: c1Tank.id, starLevel: 1, boardRow: 4, boardCol: 3),
        ]);
        expect(
          CombatEngine(set: s, player: p12, pveStage: 1, pveRound: 2, stage: 1, seed: 7).runToCompletion().winnerTeam,
          0,
          reason: '${s.id} 1-2 failed with ${c1Tank.name}',
        );

        // 1-3: 2x 1★ 1-cost champions win
        final p13 = _makePlayer([
          UnitInstance(id: 'u1', championId: c1Tank.id, starLevel: 1, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'u2', championId: c1B.id, starLevel: 1, boardRow: 5, boardCol: 2),
        ]);
        expect(
          CombatEngine(set: s, player: p13, pveStage: 1, pveRound: 3, stage: 1, seed: 7).runToCompletion().winnerTeam,
          0,
          reason: '${s.id} 1-3 failed',
        );

        // 1-4: 3x 1★ 1-cost champions win
        final p14 = _makePlayer([
          UnitInstance(id: 'u1', championId: c1Tank.id, starLevel: 1, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'u2', championId: c1B.id, starLevel: 1, boardRow: 4, boardCol: 2),
          UnitInstance(id: 'u3', championId: c1C.id, starLevel: 1, boardRow: 6, boardCol: 4),
        ]);
        expect(
          CombatEngine(set: s, player: p14, pveStage: 1, pveRound: 4, stage: 1, seed: 7).runToCompletion().winnerTeam,
          0,
          reason: '${s.id} 1-4 failed',
        );

        // 2-7 Krugs: lone standard 1★ 1-cost loses, realistic 4x 1★ mixed 1g/2g board wins (no items)
        final loneKrugChamp = s.champions.firstWhere(
          (c) => c.cost == 1 && !c.isDragon && c.ability.customHandlerKey != 'elise_spider_form',
        );
        final loneKrugPlayer = _makePlayer([
          UnitInstance(id: 'u1', championId: loneKrugChamp.id, starLevel: 1, boardRow: 4, boardCol: 3),
        ]);
        final loneKrugRes = CombatEngine(set: s, player: loneKrugPlayer, pveStage: 2, pveRound: 7, stage: 2, seed: 7).runToCompletion();
        expect(loneKrugRes.winnerTeam, 1, reason: '${s.id} lone 1-cost (${loneKrugChamp.name}) should lose to Krugs');

        final p27 = _makePlayer([
          UnitInstance(id: 'u1', championId: c1Tank.id, starLevel: 1, boardRow: 4, boardCol: 2),
          UnitInstance(id: 'u2', championId: c2Tank.id, starLevel: 1, boardRow: 4, boardCol: 4),
          UnitInstance(id: 'u3', championId: c1C.id, starLevel: 1, boardRow: 6, boardCol: 2),
          UnitInstance(id: 'u4', championId: c2Carry.id, starLevel: 1, boardRow: 6, boardCol: 5),
        ]);
        expect(
          CombatEngine(set: s, player: p27, pveStage: 2, pveRound: 7, stage: 2, seed: 7).runToCompletion().winnerTeam,
          0,
          reason: '${s.id} 2-7 Krugs failed with 4x 1★ board',
        );

        // 3-7 Wolves: verify backline jump + typical Level 6 board (2x 2★ + 4x 1★, 2 items) wins
        final p37 = _makePlayer([
          UnitInstance(id: 'u1', championId: c2Tank.id, starLevel: 2, boardRow: 4, boardCol: 3, itemIds: const ['warmogs']),
          UnitInstance(id: 'u2', championId: c2Carry.id, starLevel: 2, boardRow: 6, boardCol: 5, itemIds: const ['infinity_edge']),
          UnitInstance(id: 'u3', championId: c1Tank.id, starLevel: 1, boardRow: 4, boardCol: 2),
          UnitInstance(id: 'u4', championId: c3Tank.id, starLevel: 1, boardRow: 4, boardCol: 4),
          UnitInstance(id: 'u5', championId: c1C.id, starLevel: 1, boardRow: 6, boardCol: 1),
          UnitInstance(id: 'u6', championId: c3Carry.id, starLevel: 1, boardRow: 6, boardCol: 3),
        ]);
        final wolfEng = CombatEngine(set: s, player: p37, pveStage: 3, pveRound: 7, stage: 3, seed: 7);
        final wolves = wolfEng.units.where((u) => u.pveSpriteKey == 'wolf').toList();
        expect(wolves.length, 5);
        expect(wolves.any((w) => w.row == 7), isTrue, reason: '${s.id} wolves should jump behind backline');
        expect(wolfEng.runToCompletion().winnerTeam, 0, reason: '${s.id} 3-7 Wolves failed');

        // 4-7 Raptors: typical Level 7 board (4x 2★ + 3x 1★, 3 items) wins
        final p47 = _makePlayer([
          UnitInstance(id: 'u1', championId: c2Tank.id, starLevel: 2, boardRow: 4, boardCol: 2, itemIds: const ['warmogs']),
          UnitInstance(id: 'u2', championId: c3Tank.id, starLevel: 2, boardRow: 4, boardCol: 4, itemIds: const ['gargoyle']),
          UnitInstance(id: 'u3', championId: c2Carry.id, starLevel: 2, boardRow: 6, boardCol: 5, itemIds: const ['infinity_edge']),
          UnitInstance(id: 'u4', championId: c3Carry.id, starLevel: 2, boardRow: 6, boardCol: 2),
          UnitInstance(id: 'u5', championId: c1Tank.id, starLevel: 1, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'u6', championId: c4Tank.id, starLevel: 1, boardRow: 4, boardCol: 5),
          UnitInstance(id: 'u7', championId: c4Carry.id, starLevel: 1, boardRow: 6, boardCol: 0),
        ]);
        expect(
          CombatEngine(set: s, player: p47, pveStage: 4, pveRound: 7, stage: 4, seed: 7).runToCompletion().winnerTeam,
          0,
          reason: '${s.id} 4-7 Raptors failed',
        );

        // 5-7 Elder Dragon: typical Level 8 board (5x 2★ + 3x 1★, 4 items) wins
        final p57 = _makePlayer([
          UnitInstance(id: 'u1', championId: c2Tank.id, starLevel: 2, boardRow: 4, boardCol: 2, itemIds: const ['warmogs']),
          UnitInstance(id: 'u2', championId: c3Tank.id, starLevel: 2, boardRow: 4, boardCol: 4, itemIds: const ['gargoyle']),
          UnitInstance(id: 'u3', championId: c4Tank.id, starLevel: 2, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'u4', championId: c3Carry.id, starLevel: 2, boardRow: 6, boardCol: 5, itemIds: const ['infinity_edge', 'guinsoo']),
          UnitInstance(id: 'u5', championId: c2Carry.id, starLevel: 2, boardRow: 6, boardCol: 1),
          UnitInstance(id: 'u6', championId: c1Tank.id, starLevel: 1, boardRow: 4, boardCol: 1),
          UnitInstance(id: 'u7', championId: c4Carry.id, starLevel: 1, boardRow: 6, boardCol: 3),
          UnitInstance(id: 'u8', championId: c1C.id, starLevel: 1, boardRow: 6, boardCol: 0),
        ]);
        expect(
          CombatEngine(set: s, player: p57, pveStage: 5, pveRound: 7, stage: 5, seed: 7).runToCompletion().winnerTeam,
          0,
          reason: '${s.id} 5-7 Elder Dragon failed',
        );
      }
    });
  });
}
