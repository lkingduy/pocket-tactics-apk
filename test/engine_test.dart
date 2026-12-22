import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/hex_grid.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';

SetDefinition _loadSet(String path) =>
    SetDefinition.fromJson(jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>);

void main() {
  group('HexGrid', () {
    test('distance and mirroring are accurate', () {
      expect(HexGrid.hexDistance(4, 3, 4, 3), 0);
      expect(HexGrid.hexDistance(4, 3, 4, 4), 1);
      expect(HexGrid.hexDistance(0, 0, 7, 6), greaterThanOrEqualTo(7));
      final mirrored = HexGrid.mirrorForEnemy(4, 2);
      expect(mirrored.row, 3);
      expect(mirrored.col, 4);
    });

    test('nextStepToward navigates around occupied hex', () {
      final occ = {const HexCoord(4, 4), const HexCoord(3, 3)};
      final next = HexGrid.nextStepToward(4, 3, 4, 5, occ);
      expect(next, isNotNull);
      expect(occ.contains(next), isFalse);
    });
  });

  group('Synergy & Shop Mechanics', () {
    test('Chosen bonus trait adds +1 and Dragon adds +3 to origin trait', () {
      final set7 = _loadSet('assets/sets/set_07_dragons.json');
      final dragon = set7.champions.firstWhere((c) => c.isDragon);
      final units = [
        UnitInstance(
          id: 'u1',
          championId: dragon.id,
          isChosen: true,
          bonusTraitId: dragon.traits.first,
          boardRow: 4,
          boardCol: 3,
        ),
      ];
      final syn = SynergyCalculator.calculate(units, set7);
      final origin = syn.traits.firstWhere((t) => t.trait.id == dragon.traits.first);
      expect(origin.count, 4); // 3 from Dragon + 1 from Chosen
      expect(origin.isActive, isTrue);
    });

    test('3 copies auto-combine into 2-star and 3x2-star into 3-star', () {
      final set1 = _loadSet('assets/sets/set_01_classic.json');
      final champ = set1.champions.first;
      final player = PlayerState(
        id: 'p1',
        name: 'Tester',
        isHuman: true,
        avatarColorHex: '#FFFFFF',
      );
      for (int i = 0; i < 9; i++) {
        player.units.add(UnitInstance(
          id: 'u_$i',
          championId: champ.id,
          starLevel: 1,
          itemIds: i == 0 ? ['sword'] : i == 1 ? ['bow'] : [],
          benchIndex: i,
        ));
      }
      final merged = ShopManager.tryAutoCombine(player, champ.id);
      expect(merged, isTrue);
      expect(player.units.length, 1);
      expect(player.units.first.starLevel, 3);
      // sword + bow must auto-combine into giantslayer!
      expect(player.units.first.itemIds, contains('giantslayer'));
    });

    test('shop rolling draws from shared pool and respects Chosen mechanic', () {
      final set4 = _loadSet('assets/sets/set_04_fates.json');
      final pool = ShopManager.createInitialPool(set4);
      final p = PlayerState(
        id: 'p1',
        name: 'Tester',
        isHuman: true,
        avatarColorHex: '#FFFFFF',
        gold: 50,
        level: 6,
      );
      final rng = Random(42);
      bool sawChosen = false;
      for (int i = 0; i < 20; i++) {
        final shop = ShopManager.rollShop(p, set4, pool, rng);
        expect(shop.length, 5);
        if (shop.any((s) => s.isChosen)) sawChosen = true;
      }
      expect(sawChosen, isTrue);
    });

    test('buySlot deducts gold and pool copies', () {
      final set1 = _loadSet('assets/sets/set_01_classic.json');
      final pool = ShopManager.createInitialPool(set1);
      final c = set1.champions.first;
      final beforePool = pool[c.id]!;
      final p = PlayerState(
        id: 'p1',
        name: 'Tester',
        isHuman: true,
        avatarColorHex: '#FFFFFF',
        gold: 20,
        shop: [ShopSlot(championId: c.id, cost: c.cost)],
      );
      final match = MatchState(
        setId: set1.id,
        players: [p],
        poolCounts: pool,
      );
      final ok = ShopManager.buySlot(match, p, set1, 0);
      expect(ok, isTrue);
      expect(p.gold, 20 - c.cost);
      expect(match.poolCounts[c.id], beforePool - 1);
      expect(p.units.length, 1);
    });
  });

  group('CombatEngine', () {
    test('headless PvP combat resolves cleanly with a winner', () {
      final set1 = _loadSet('assets/sets/set_01_classic.json');
      final c1 = set1.champions.where((c) => c.cost == 1).toList();
      final p0 = PlayerState(
        id: 'p0',
        name: 'P0',
        isHuman: true,
        avatarColorHex: '#FFFFFF',
        units: [
          UnitInstance(id: 'a1', championId: c1[0].id, starLevel: 2, boardRow: 4, boardCol: 2, itemIds: ['warmogs']),
          UnitInstance(id: 'a2', championId: c1[1].id, starLevel: 2, boardRow: 7, boardCol: 3, itemIds: ['infinity_edge']),
        ],
      );
      final p1 = PlayerState(
        id: 'p1',
        name: 'P1',
        isHuman: false,
        avatarColorHex: '#FF0000',
        units: [
          UnitInstance(id: 'b1', championId: c1[2].id, starLevel: 1, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'b2', championId: c1[3].id, starLevel: 1, boardRow: 5, boardCol: 4),
        ],
      );
      final engine = CombatEngine(set: set1, player: p0, enemyPlayer: p1, seed: 7);
      final res = engine.runToCompletion();
      expect(res.winnerTeam, 0);
      expect(res.team0Survivors, greaterThan(0));
      expect(res.duration, lessThanOrEqualTo(CombatEngine.maxCombatDuration));
    });

    test('headless PvE round resolves cleanly', () {
      final set6 = _loadSet('assets/sets/set_06_hextech.json');
      final c1 = set6.champions.where((c) => c.cost == 1).first;
      final p0 = PlayerState(
        id: 'p0',
        name: 'P0',
        isHuman: true,
        avatarColorHex: '#FFFFFF',
        units: [
          UnitInstance(id: 'a1', championId: c1.id, starLevel: 2, boardRow: 4, boardCol: 3),
        ],
      );
      final engine = CombatEngine(set: set6, player: p0, pveStage: 1, pveRound: 1, seed: 3);
      final res = engine.runToCompletion();
      expect(res.winnerTeam, anyOf(0, 1));
    });
  });
}
