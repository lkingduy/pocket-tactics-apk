import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/bot_ai.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String path) {
  final raw = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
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

Future<ui.Image> _decodeImage(String path) async {
  final bytes = File(path).readAsBytesSync();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return frame.image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('v6.4.0 Cost-aware 3★ scaling & Set 4 Lee Sin 3★ overhaul', () {
    test('Set 4 5-cost Lee Sin 3★ kicks target off the board and defeats a full 2★ squad', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final p0 = _makePlayer('p0', [
        UnitInstance(id: 'lee', championId: 's4_lee_sin', starLevel: 3, boardRow: 4, boardCol: 3),
      ]);
      final p1 = _makePlayer(
        'p1',
        [
          UnitInstance(id: 'e1', championId: 's4_sejuani', starLevel: 2, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'e2', championId: 's4_shen', starLevel: 2, boardRow: 4, boardCol: 2),
          UnitInstance(id: 'e3', championId: 's4_aatrox', starLevel: 2, boardRow: 4, boardCol: 4),
          UnitInstance(id: 'e4', championId: 's4_xayah', starLevel: 2, boardRow: 6, boardCol: 1),
          UnitInstance(id: 'e5', championId: 's4_aurelion_sol', starLevel: 2, boardRow: 6, boardCol: 5),
        ],
        isHuman: false,
      );

      final eng = CombatEngine(set: s4, player: p0, enemyPlayer: p1, seed: 42);
      final lee = eng.units.firstWhere((u) => u.championId == 's4_lee_sin');
      expect(lee.ccImmuneTimer, greaterThanOrEqualTo(8.0));
      expect(lee.mana, greaterThanOrEqualTo(lee.maxMana * 0.65 - 0.1));
      expect(lee.lifesteal, greaterThanOrEqualTo(0.25));
      expect(lee.damageReduction, greaterThanOrEqualTo(0.20));

      final res = eng.runToCompletion();
      expect(res.winnerTeam, 0, reason: 'Set 4 Lee Sin 3★ (5-cost) must defeat a 2★ board');
      expect(
        eng.floatingTexts.any((t) => t.text.contains('ĐÁ VĂNG')) || res.duration < 10.0,
        isTrue,
        reason: 'Lee Sin 3★ should kick enemies off the board quickly',
      );
    });

    test('Cost-aware star multipliers scale strongly for 4-cost and 5-cost+ at 3★', () {
      expect(CombatEngine.starHpMult(3, 5), greaterThan(CombatEngine.starHpMult(3, 4)));
      expect(CombatEngine.starHpMult(3, 4), greaterThan(CombatEngine.starHpMult(3, 3)));
      expect(CombatEngine.starHpMult(3, 3), greaterThan(CombatEngine.starHpMult(3, 1)));
      expect(CombatEngine.starSkillMult(3, 5, isMagic: true), greaterThanOrEqualTo(10.0));
      expect(CombatEngine.starSkillMult(3, 4, isMagic: true), greaterThanOrEqualTo(5.0));
      expect(CombatEngine.starSkillMult(3, 5, isMagic: false), greaterThanOrEqualTo(9.0));
      expect(CombatEngine.starShieldMult(3, 5), greaterThanOrEqualTo(6.0));
      expect(CombatEngine.starCcMult(3, 5), greaterThanOrEqualTo(1.6));
      expect(CombatEngine.starRadiusBonus(3, 5), 2);
      expect(CombatEngine.starTargetBonus(3, 5), 6);
    });

    test('spinWhirlwind tick damage scales dramatically at 3★ vs 1★', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final p1star = _makePlayer('p0', [
        UnitInstance(id: 'sw1', championId: 's1_swain', starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final p3star = _makePlayer('p0', [
        UnitInstance(id: 'sw3', championId: 's1_swain', starLevel: 3, boardRow: 4, boardCol: 3),
      ]);
      final dummyA = _makePlayer('p1', [
        UnitInstance(id: 'd1', championId: 's1_garen', starLevel: 3, boardRow: 4, boardCol: 2, itemIds: const ['warmogs', 'dragons_claw']),
      ], isHuman: false);
      final dummyB = _makePlayer('p1', [
        UnitInstance(id: 'd2', championId: 's1_garen', starLevel: 3, boardRow: 4, boardCol: 2, itemIds: const ['warmogs', 'dragons_claw']),
      ], isHuman: false);

      final eng1 = CombatEngine(set: s1, player: p1star, enemyPlayer: dummyA, seed: 7);
      final eng3 = CombatEngine(set: s1, player: p3star, enemyPlayer: dummyB, seed: 7);
      final u1 = eng1.units.firstWhere((u) => u.championId == 's1_swain');
      final u3 = eng3.units.firstWhere((u) => u.championId == 's1_swain');
      u1.mana = u1.maxMana;
      u3.mana = u3.maxMana;

      for (int i = 0; i < 60 && !eng1.finished && !eng3.finished; i++) {
        eng1.tick(1 / 30);
        eng3.tick(1 / 30);
      }
      expect(
        u3.totalDamageDealt,
        greaterThan(u1.totalDamageDealt * 5.0),
        reason: '3★ 5-cost spinWhirlwind must deal far higher damage than 1★',
      );
    });

    test('No double-starScale shield bug on shieldBuff / Diana orbs, and 4g/5g 3★ beats 2★ squads', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final s6 = _loadSet('assets/sets/set_06_hextech.json');
      final s1 = _loadSet('assets/sets/set_01_classic.json');

      // Direct shield scaling check for s4_shen (4-cost shieldBuff)
      final shenP = _makePlayer('p0', [
        UnitInstance(id: 'sh', championId: 's4_shen', starLevel: 3, boardRow: 4, boardCol: 3),
      ]);
      final foeP = _makePlayer('p1', [
        UnitInstance(id: 'f1', championId: 's4_garen', starLevel: 1, boardRow: 4, boardCol: 2),
      ], isHuman: false);
      final shenEng = CombatEngine(set: s4, player: shenP, enemyPlayer: foeP, seed: 3);
      final shen = shenEng.units.firstWhere((u) => u.championId == 's4_shen');
      final shenDef = s4.getChampion('s4_shen')!;
      shen.mana = shen.maxMana;
      shenEng.tick(1 / 30);
      // Should be ~shieldPower * starShieldMult (3.8), NOT shieldPower * starSkillMult * starSkillMult (~27x)
      final expectedMax = shenDef.ability.shieldPower * CombatEngine.starShieldMult(3, 4) * 1.5;
      expect(shen.shield, greaterThan(shenDef.ability.shieldPower * 2.0));
      expect(shen.shield, lessThan(expectedMax));

      // Verify several 4g/5g 3★ champions decisively beat a trio of 2★ enemies
      final matchups = <(SetDefinition, String)>[
        (s4, 's4_yone'),
        (s4, 's4_samira'),
        (s4, 's4_sett'),
        (s4, 's4_swain'),
        (s4, 's4_aurelion_sol'),
        (s4, 's4_azir'),
        (s1, 's1_karthus'),
        (s6, 's6_jinx'),
      ];
      for (final (s, cid) in matchups) {
        final enemyIds = s.champions.where((c) => c.cost <= 3).take(3).map((c) => c.id).toList();
        final solo = _makePlayer('p0', [
          UnitInstance(id: 'hero', championId: cid, starLevel: 3, boardRow: 4, boardCol: 3),
        ]);
        final squad = _makePlayer(
          'p1',
          [
            for (int i = 0; i < enemyIds.length; i++)
              UnitInstance(id: 'e$i', championId: enemyIds[i], starLevel: 2, boardRow: 4 + (i == 2 ? 2 : 0), boardCol: 2 + i),
          ],
          isHuman: false,
        );
        final res = CombatEngine(set: s, player: solo, enemyPlayer: squad, seed: 11).runToCompletion();
        expect(res.winnerTeam, 0, reason: '$cid 3★ should beat a trio of 2★ units');
      }
    });
  });

  group('v6.4.0 Reduced combat screen shake', () {
    test('Ordinary heavySlam/brawlerPunch attacks add zero shake and max shakeTrauma <= 0.50', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final p0 = _makePlayer('p0', [
        UnitInstance(id: 'b1', championId: 's1_braum', starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final p1 = _makePlayer('p1', [
        UnitInstance(id: 'b2', championId: 's1_braum', starLevel: 1, boardRow: 4, boardCol: 2),
      ], isHuman: false);

      final eng = CombatEngine(set: s1, player: p0, enemyPlayer: p1, seed: 5);
      // Set high maxMana so only basic attacks happen
      for (final u in eng.units) {
        u.maxMana = 9999;
        u.mana = 0;
        u.critChance = 0.0;
      }
      double maxBasicShake = 0;
      for (int i = 0; i < 60; i++) {
        eng.tick(1 / 30);
        if (eng.shakeTrauma > maxBasicShake) maxBasicShake = eng.shakeTrauma;
      }
      expect(maxBasicShake, equals(0.0), reason: 'Basic attacks should not shake the screen');

      // Cap test
      eng.addShake(2.0);
      expect(eng.shakeTrauma, lessThanOrEqualTo(0.50));
    });

    test('Signature ultimates emit subtle shake (> 0.05 and <= 0.50)', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final p0 = _makePlayer('p0', [
        UnitInstance(id: 'j1', championId: 's1_jinx', starLevel: 2, boardRow: 6, boardCol: 1),
        UnitInstance(id: 'd1', championId: 's1_darius', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final p1 = _makePlayer('p1', [
        UnitInstance(id: 'g1', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'a1', championId: 's1_ashe', starLevel: 2, boardRow: 6, boardCol: 5),
      ], isHuman: false);

      final eng = CombatEngine(set: s1, player: p0, enemyPlayer: p1, seed: 9);
      for (final u in eng.units) {
        u.mana = u.maxMana;
      }
      double maxShake = 0;
      for (int i = 0; i < 600 && !eng.finished; i++) {
        eng.tick(1 / 30);
        if (eng.shakeTrauma > maxShake) maxShake = eng.shakeTrauma;
      }
      expect(maxShake, greaterThan(0.05));
      expect(maxShake, lessThanOrEqualTo(0.50));
    });
  });

  group('v6.4.0 Full HD sharp 3D arenas', () {
    test('All 19 arenas exist as 1920x1080 WebP assets (> 50 KB)', () async {
      final files = Directory('assets/sets')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      expect(files.length, 19);

      for (final f in files) {
        final s = _loadSet(f.path);
        final webp = File('assets/arenas/${s.id}.webp');
        expect(webp.existsSync(), isTrue, reason: 'Missing ${webp.path}');
        expect(webp.lengthSync(), greaterThan(50 * 1024));
        final img = await _decodeImage(webp.path);
        expect(img.width, 1920);
        expect(img.height, 1080);
        img.dispose();
      }
    });
  });

  group('v7.3.0 Fair-odds high-rank AI board strength & pool conservation', () {
    test('Grandmaster & Challenger bots build stronger boards than Bronze/Gold under fair shop odds while conserving pool', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');

      int simulateBoardStrength(RankTier tier) {
        int score = 0;
        for (int seed = 0; seed < 3; seed++) {
          final gc = GameController.newMatch(s4, rankTier: tier);
          final match = gc.match;
          final bots = match.players.where((p) => !p.isHuman).toList();
          final rng = Random(700 + seed * 97);

          for (int turn = 0; turn < 18; turn++) {
            match.stage = 1 + (turn ~/ 4);
            match.round = 1 + (turn % 4);
            for (final bot in bots) {
              bot.gold += 11;
              if (turn == 10 && tier != RankTier.bronze) {
                bot.duplicators += 1;
              }
              BotAI.runPlanningTurn(match, bot, s4, rng);
            }
          }

          // Measure total board strength (cost * star weight + active synergies) across all bots
          for (final bot in bots) {
            for (final u in bot.boardUnits) {
              final cost = s4.getChampion(u.championId)?.cost ?? 1;
              final starWeight = u.starLevel >= 3 ? 9 : (u.starLevel == 2 ? 3 : 1);
              score += cost * starWeight;
            }
            final syn = SynergyCalculator.calculate(bot.boardUnits, s4);
            final activeTraitCount = syn.traits.where((t) => t.isActive).length;
            score += activeTraitCount * 10;
          }

          // Verify shared pool counts are never negative
          for (final rem in match.poolCounts.values) {
            expect(rem, greaterThanOrEqualTo(0));
          }
        }
        return score;
      }

      final bronzeScore = simulateBoardStrength(RankTier.bronze);
      final goldScore = simulateBoardStrength(RankTier.gold);
      final gmScore = simulateBoardStrength(RankTier.grandmaster);
      final chalScore = simulateBoardStrength(RankTier.challenger);

      expect(gmScore, greaterThan(bronzeScore),
          reason: 'Grandmaster ($gmScore) should build stronger boards than Bronze ($bronzeScore)');
      expect(chalScore, greaterThan(bronzeScore),
          reason: 'Challenger ($chalScore) should build stronger boards than Bronze ($bronzeScore)');
      expect(chalScore, greaterThan(goldScore),
          reason: 'Challenger ($chalScore) should build stronger boards than Gold ($goldScore)');
    });

    test('Human ShopManager.rollShop stays identical with default parameters across all 8 RankTiers', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final basePool = ShopManager.createInitialPool(s4);
      List<String>? first;
      for (final tier in RankTier.values) {
        final gc = GameController.newMatch(s4, rankTier: tier);
        gc.human.level = 8;
        gc.human.shopsSinceSpecial = 0;
        final slots = ShopManager.rollShop(
          gc.human,
          s4,
          Map<String, int>.from(basePool),
          Random(2026),
        );
        final ids = slots.map((s) => s.championId ?? '').toList();
        first ??= ids;
        expect(ids, equals(first));
      }
    });
  });
}
