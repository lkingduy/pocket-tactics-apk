import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/engine/bot_ai.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/hex_grid.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/item.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/services/set_repository.dart';

SetDefinition _loadSet(String path) => SetDefinition.fromJson(
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
    );

PlayerState _makePlayer(
  String id, {
  bool isHuman = false,
  int level = 8,
  List<UnitInstance>? units,
  List<String>? itemBag,
}) {
  final p = PlayerState(
    id: id,
    name: id,
    isHuman: isHuman,
    avatarColorHex: '#3B82F6',
    level: level,
    gold: 20,
  );
  if (units != null) p.units.addAll(units);
  if (itemBag != null) p.itemBag.addAll(itemBag);
  return p;
}

UnitInstance _boardUnit(
  String id,
  String championId,
  int row,
  int col, {
  int star = 1,
  List<String>? items,
}) {
  return UnitInstance(
    id: id,
    championId: championId,
    starLevel: star,
    boardRow: row,
    boardCol: col,
    itemIds: items,
  );
}

void main() {
  final allSets = SetRepository.bundledSetAssets.map(_loadSet).toList();
  final set1 = allSets.firstWhere((s) => s.seasonNumber == 1);
  final set4 = allSets.firstWhere((s) => s.seasonNumber == 4);

  group('19-Set Spatula & Frying Pan Emblems', () {
    const components = [
      'sword',
      'bow',
      'rod',
      'tear',
      'vest',
      'cloak',
      'belt',
      'glove',
    ];

    test('every set has 8 Spatula + 8 Pan = 16 unique non-overlapping multi-tier emblems', () {
      for (final s in allSets) {
        final spatTraits = <String>{};
        final panTraits = <String>{};
        for (final comp in components) {
          final st = s.emblemTraitFor('emblem_$comp');
          final pt = s.emblemTraitFor('emblem_pan_$comp');
          expect(st, isNotNull,
              reason: 'S${s.seasonNumber} missing Spatula emblem for $comp');
          expect(pt, isNotNull,
              reason: 'S${s.seasonNumber} missing Pan emblem for $comp');
          expect(st!.tiers.any((t) => t.count >= 2), isTrue,
              reason: 'S${s.seasonNumber} Spatula $comp -> unique trait ${st.id}');
          expect(pt!.tiers.any((t) => t.count >= 2), isTrue,
              reason: 'S${s.seasonNumber} Pan $comp -> unique trait ${pt.id}');
          expect(spatTraits.add(st.id), isTrue,
              reason: 'S${s.seasonNumber} duplicate Spatula trait ${st.id}');
          expect(panTraits.add(pt.id), isTrue,
              reason: 'S${s.seasonNumber} duplicate Pan trait ${pt.id}');
        }
        expect(spatTraits.length, 8, reason: 'S${s.seasonNumber} spat count');
        expect(panTraits.length, 8, reason: 'S${s.seasonNumber} pan count');
        expect(spatTraits.intersection(panTraits), isEmpty,
            reason: 'S${s.seasonNumber} overlapping Spatula/Pan traits');
      }
    });

    test('Set 4.5 authentic Spatula emblem recipes including Dragonsoul', () {
      expect(set4.emblemTraitFor('emblem_rod')?.id, 'dragonsoul');
      expect(ItemsData.displayNameFor('emblem_rod', set4), 'Ấn Long Tộc');
      expect(set4.emblemTraitFor('emblem_sword')?.id, 'divine');
      expect(set4.emblemTraitFor('emblem_bow')?.id, 'duelist');
      expect(set4.emblemTraitFor('emblem_tear')?.id, 'mage');
      expect(set4.emblemTraitFor('emblem_vest')?.id, 'vanguard');
      expect(set4.emblemTraitFor('emblem_cloak')?.id, 'elderwood');
      expect(set4.emblemTraitFor('emblem_belt')?.id, 'warlord');
      expect(set4.emblemTraitFor('emblem_glove')?.id, 'assassin');
    });

    test('uncraftable emblem_trait_* resolves and adds +1 trait count in SynergyCalculator', () {
      final emId = 'emblem_trait_fabled';
      final def = ItemsData.byId(emId);
      expect(def, isNotNull);
      expect(def!.isEmblem, isTrue);
      expect(set4.emblemTraitFor(emId)?.id, 'fabled');

      final unit = _boardUnit('u1', 's4_garen', 5, 3, items: [emId]);
      final syn = SynergyCalculator.calculate([unit], set4);
      final fabled = syn.traits.firstWhere((t) => t.trait.id == 'fabled');
      expect(fabled.count, 1);
    });
  });

  group('Items, Consumables, Icons & Reforger', () {
    test('expanded item registries match v7.8.0 counts', () {
      expect(ItemsData.radiantItems.length, 36);
      expect(ItemsData.artifactItems.length, 22);
      expect(ItemsData.supportItems.length, 12);
      expect(ItemsData.seasonalItemsFor('shimmerscale').length, 9);
      expect(ItemsData.seasonalItemsFor('zaun').length, 6);
      expect(ItemsData.seasonalItemsFor('exotech').length, 7);
      expect(ItemsData.consumableIds, contains('lesser_duplicator'));
      expect(ItemsData.consumableIds, contains('tome_of_traits'));
      expect(ItemsData.consumableIds, contains('masterwork_upgrade'));
    });

    test('radiantUpgradeFor maps all 36 standard combined items to valid Radiant IDs', () {
      expect(ItemsData.radiantUpgradeMap.length, 36);
      for (final entry in ItemsData.radiantUpgradeMap.entries) {
        final base = ItemsData.byId(entry.key);
        final rad = ItemsData.radiantUpgradeFor(entry.key);
        expect(base, isNotNull, reason: 'Invalid base item ${entry.key}');
        expect(rad, entry.value);
        final radDef = ItemsData.byId(rad!);
        expect(radDef, isNotNull, reason: 'Invalid radiant item $rad');
        expect(radDef!.category, ItemCategory.radiant,
            reason: '$rad is not radiant');
      }
    });

    test('Lesser Duplicator works on 1-3g units and rejects 4-5g units', () {
      final lowUnit = _boardUnit('u1', 's4_tristana', 6, 0);
      final highUnit = _boardUnit('u2', 's4_kayle', 6, 6);
      final player = _makePlayer(
        'p1',
        units: [lowUnit, highUnit],
        itemBag: ['lesser_duplicator', 'lesser_duplicator'],
      );
      final match = MatchState(
        setId: set4.id,
        players: [player],
        poolCounts: {},
      );

      expect(
        ShopManager.useLesserDuplicator(match, player, highUnit, set4),
        isFalse,
      );
      expect(player.itemBag.length, 2);

      expect(
        ShopManager.useLesserDuplicator(match, player, lowUnit, set4),
        isTrue,
      );
      expect(player.itemBag.length, 1);
      expect(
        player.units.where((u) => u.championId == 's4_tristana').length,
        2,
      );
    });

    test('Masterwork Upgrade transforms a standard combined item to exact Radiant', () {
      final unit = _boardUnit('u1', 's4_tristana', 6, 0, items: ['guinsoo']);
      final player = _makePlayer(
        'p1',
        units: [unit],
        itemBag: ['masterwork_upgrade'],
      );
      final expectedRad = ItemsData.radiantUpgradeFor('guinsoo');
      expect(expectedRad, isNotNull);

      final result = ShopManager.useMasterworkUpgrade(player, unit);
      expect(result, expectedRad);
      expect(unit.itemIds, contains(expectedRad));
      expect(player.itemBag, isEmpty);
    });

    test('Reforger preserves item tiers', () {
      final rng = Random(42);
      final radId = ItemsData.radiantItems.first.id;
      final artId = ItemsData.artifactItems.first.id;
      final supId = ItemsData.supportItems.first.id;
      final embId = 'emblem_rod';

      final uRad = _boardUnit('u1', 's4_tristana', 6, 0, items: [radId]);
      final uArt = _boardUnit('u2', 's4_olaf', 4, 2, items: [artId]);
      final uSup = _boardUnit('u3', 's4_braum', 4, 3, items: [supId]);
      final uEmb = _boardUnit('u4', 's4_garen', 4, 4, items: [embId]);

      final p = _makePlayer(
        'p1',
        units: [uRad, uArt, uSup, uEmb],
        itemBag: ['reforger', 'reforger', 'reforger', 'reforger'],
      );

      expect(ShopManager.useReforger(p, uRad, rng), isTrue);
      expect(ItemsData.byId(p.itemBag.last)?.category, ItemCategory.radiant);

      expect(ShopManager.useReforger(p, uArt, rng), isTrue);
      expect(ItemsData.byId(p.itemBag.last)?.category, ItemCategory.artifact);

      expect(ShopManager.useReforger(p, uSup, rng), isTrue);
      expect(ItemsData.byId(p.itemBag.last)?.category, ItemCategory.support);

      expect(ShopManager.useReforger(p, uEmb, rng), isTrue);
      expect(ItemsData.byId(p.itemBag.last)?.isEmblem, isTrue);
    });

    test('every item iconKey in ItemsData.allWithExtended exists in assets/items/', () {
      final missing = <String>[];
      for (final item in ItemsData.allWithExtended) {
        final path = 'assets/items/${item.iconKey}.png';
        if (!File(path).existsSync()) {
          missing.add('${item.id} -> $path');
        }
      }
      expect(missing, isEmpty, reason: 'Missing item icons:\n${missing.join('\n')}');
    });
  });

  group('19-Set Balance & Dragonsoul Blessing', () {
    test('0 monotonic stat drops across tiers for numeric trait bonuses', () {
      final regressions = <String>[];
      for (final s in allSets) {
        for (final t in s.traits) {
          if (t.tiers.length < 2) continue;
          final statMap = <String, List<double>>{};
          for (final tier in t.tiers) {
            final j = tier.bonus.toJson();
            for (final entry in j.entries) {
              if (entry.value is num) {
                statMap
                    .putIfAbsent(entry.key, () => [])
                    .add((entry.value as num).toDouble());
              }
            }
          }
          for (final entry in statMap.entries) {
            final vals = entry.value;
            if (vals.length < 2) continue;
            // Skip fields that only appear in a subset of tiers if zero-filled
            for (int i = 1; i < vals.length; i++) {
              if (vals[i] < vals[i - 1] - 1e-6) {
                regressions.add(
                    'S${s.seasonNumber} ${t.id}.${entry.key}: ${vals[i - 1]} -> ${vals[i]}');
              }
            }
          }
        }
      }
      expect(regressions, isEmpty, reason: regressions.join('\n'));
    });

    test('Set 4.5 5x 3-star Warlord/Vanguard/Assassin/Divine beats solo 1-cost Tristana 3-star board', () {
      int fiveThreeStarWins = 0;
      const trials = 12;

      for (int seed = 1; seed <= trials; seed++) {
        final tristBoard = _makePlayer(
          'trist',
          isHuman: true,
          level: 6,
          units: [
            _boardUnit('t1', 's4_tristana', 6, 0,
                star: 3, items: ['guinsoo', 'last_whisper', 'giant_slayer']),
            _boardUnit('t2', 's4_brand', 6, 6, star: 2),
            _boardUnit('t3', 's4_braum', 4, 2, star: 2, items: ['bramble']),
            _boardUnit('t4', 's4_shyvana', 4, 4, star: 2),
            _boardUnit('t5', 's4_aurelion_sol', 6, 3, star: 2),
            _boardUnit('t6', 's4_olaf', 4, 3, star: 1),
          ],
        );

        final strongBoard = _makePlayer(
          'five3s',
          level: 6,
          units: [
            _boardUnit('w1', 's4_garen', 4, 3,
                star: 3, items: ['warmogs', 'dragons_claw']),
            _boardUnit('w2', 's4_wukong', 4, 2, star: 3, items: ['bramble']),
            _boardUnit('w3', 's4_jarvan', 4, 4, star: 3),
            _boardUnit('w4', 's4_vi', 4, 1, star: 3),
            _boardUnit('w5', 's4_katarina', 5, 5,
                star: 3, items: ['hextech_gunblade', 'jeweled_gauntlet']),
            _boardUnit('w6', 's4_irelia', 4, 5, star: 2),
          ],
        );

        final match = MatchState(
          setId: set4.id,
          rankTier: RankTier.diamond,
          players: [tristBoard, strongBoard],
          poolCounts: {},
        );
        BotAI.repositionAgainstOpponent(match, strongBoard, tristBoard, set4);

        final engine = CombatEngine(
          set: set4,
          player: tristBoard,
          enemyPlayer: strongBoard,
          stage: 4,
          rankTier: RankTier.diamond,
          headless: true,
          seed: seed * 97,
        );
        final res = engine.runToCompletion();
        if (res.winnerTeam == 1) fiveThreeStarWins++;
      }

      expect(fiveThreeStarWins, greaterThanOrEqualTo(9),
          reason: '5x 3-star board won only $fiveThreeStarWins/$trials times');
    });
  });

  group('CC Overhaul, Assassin Jump, Headless & Bot Counter-Positioning', () {
    test('0 champions across 19 sets have knockupSlam with ccType == none', () {
      final bad = <String>[];
      for (final s in allSets) {
        for (final c in s.champions) {
          if (c.ability.type == AbilityType.knockupSlam &&
              c.ability.ccType == CcType.none) {
            bad.add('S${s.seasonNumber} ${c.id}');
          }
        }
      }
      expect(bad, isEmpty, reason: 'False knockupSlam: ${bad.join(', ')}');
    });

    test('spinWhirlwind CCs at most once per cast and ccGraceTimer blocks immediate chain stun', () {
      final p0 = _makePlayer('p0', isHuman: true, units: [
        _boardUnit('k0', 's1_kennen', 4, 3, star: 2),
      ]);
      final p1 = _makePlayer('p1', units: [
        _boardUnit('g1', 's1_garen', 4, 3, star: 3, items: ['warmogs', 'warmogs']),
      ]);

      final engine = CombatEngine(
        set: set1,
        player: p0,
        enemyPlayer: p1,
        stage: 3,
        headless: true,
        seed: 7,
      );

      final caster = engine.units.firstWhere((u) => u.team == 0);
      final target = engine.units.firstWhere((u) => u.team == 1);

      // Force Kennen spin right at the first 0.45s pulse
      caster.spinTimer = 1.6;
      caster.spinTickAcc = 0.45;
      caster.spinCcApplied = false;
      target.stunTimer = 0;
      target.ccGraceTimer = 0;

      // First tick triggers the spin pulse -> applies stun and sets spinCcApplied = true
      engine.tick(0.05);
      expect(caster.spinCcApplied, isTrue);
      expect(target.stunTimer, greaterThan(0));

      // Clear stun and grace timer, then advance past another spin pulse (0.45s):
      // spinCcApplied must block re-stunning during the same cast.
      target.stunTimer = 0;
      target.ccGraceTimer = 0;
      caster.spinTickAcc = 0.45;
      engine.tick(0.05);
      expect(target.stunTimer, 0);

      // Verify post-CC grace timer (~0.55s) triggers when stun expires
      target.stunTimer = 0.04;
      target.ccGraceTimer = 0;
      engine.tick(0.05);
      expect(target.stunTimer, 0);
      expect(target.ccGraceTimer, greaterThan(0.45));
      expect(target.ccGraceTimer, lessThanOrEqualTo(0.55));
    });

    test('Assassin jumps to enemy backline even when exact mirrored hex is occupied', () {
      final p0 = _makePlayer('p0', isHuman: true, units: [
        _boardUnit('a0', 's4_katarina', 6, 0, star: 2),
      ]);
      // Occupy exact mirrored backline hex (0, 6) and neighbors
      final p1 = _makePlayer('p1', units: [
        _boardUnit('e0', 's4_tristana', 7, 0, star: 1),
        _boardUnit('e1', 's4_brand', 7, 6, star: 1),
        _boardUnit('e2', 's4_braum', 4, 3, star: 1),
      ]);

      final engine = CombatEngine(
        set: set4,
        player: p0,
        enemyPlayer: p1,
        stage: 2,
        headless: true,
        seed: 13,
      );

      final assassin = engine.units.firstWhere((u) => u.championId == 's4_katarina');
      // After combat start / first tick, Katarina should have jumped to the enemy side (row <= 3)
      engine.tick(0.05);
      expect(assassin.row, lessThanOrEqualTo(3),
          reason: 'Assassin stuck on row ${assassin.row} col ${assassin.col}');
    });

    test('headless CombatEngine leaves effects, floatingTexts, and particles empty', () {
      final p0 = _makePlayer('p0', isHuman: true, units: [
        _boardUnit('a0', 's4_tristana', 6, 0, star: 2),
        _boardUnit('a1', 's4_braum', 4, 3, star: 2),
      ]);
      final p1 = _makePlayer('p1', units: [
        _boardUnit('e0', 's4_garen', 4, 3, star: 2),
        _boardUnit('e1', 's4_nidalee', 6, 6, star: 2),
      ]);

      final engine = CombatEngine(
        set: set4,
        player: p0,
        enemyPlayer: p1,
        stage: 3,
        headless: true,
        seed: 99,
      );
      engine.runToCompletion();
      expect(engine.effects, isEmpty);
      expect(engine.floatingTexts, isEmpty);
      expect(engine.particles, isEmpty);
    });

    test('BotAI.repositionAgainstOpponent counters carry, assassins, and hooks', () {
      // Opponent has carry in col 0 -> mirrored col is 6, so bot safe corner is col 0
      final opp = _makePlayer('human', isHuman: true, units: [
        _boardUnit('hc', 's1_blitzcrank', 4, 2, star: 2),
        _boardUnit('ha', 's4_katarina', 6, 1, star: 2),
        _boardUnit('hcarry', 's4_tristana', 7, 0, star: 3, items: ['guinsoo']),
      ]);

      final botCarry = _boardUnit('bc', 's4_aurelion_sol', 7, 6,
          star: 2, items: ['jeweled_gauntlet']);
      final botBait = _boardUnit('bb', 's4_brand', 7, 3, star: 1);
      final botMainTank = _boardUnit('bt1', 's4_braum', 4, 0,
          star: 2, items: ['bramble', 'dragons_claw']);
      final botGuard = _boardUnit('bt2', 's4_garen', 4, 6, star: 1);
      final botAssassin = _boardUnit('ba', 's4_akali', 6, 2, star: 2);

      final bot = _makePlayer('bot', units: [
        botCarry,
        botBait,
        botMainTank,
        botGuard,
        botAssassin,
      ]);

      final match = MatchState(
        setId: set4.id,
        rankTier: RankTier.diamond,
        players: [opp, bot],
        poolCounts: {},
      );

      BotAI.repositionAgainstOpponent(match, bot, opp, set4);

      // Bot safe corner is opposite oppCarryMirroredCol (6) -> col 0
      expect(botCarry.boardRow, HexGrid.playerMaxRow);
      expect(botCarry.boardCol, 0);

      // Anti-assassin bodyguard tucked beside carry
      expect(botGuard.boardRow, HexGrid.playerMaxRow);
      expect(botGuard.boardCol, 1);

      // Diamond+ aligns main tank and assassin on oppCarryMirroredCol (6)
      expect(botMainTank.boardRow, HexGrid.playerMinRow);
      expect(botMainTank.boardCol, 6);
      expect(botAssassin.boardCol, 6);

      // Hook bait placed in danger corner (col 6) on back row
      final oppWithHook = _makePlayer('hookOpp', isHuman: true, units: [
        _boardUnit('hb', 's1_blitzcrank', 4, 2, star: 2),
        _boardUnit('hc2', 's1_ashe', 7, 0, star: 3, items: ['guinsoo']),
      ]);
      final baitCarry = _boardUnit('sc1', 's1_ashe', 7, 5,
          star: 2, items: ['guinsoo', 'infinity_edge']);
      final baitLow = _boardUnit('sc2', 's1_tristana', 7, 1, star: 1);
      final baitTank = _boardUnit('st1', 's1_garen', 4, 3, star: 2);
      final botS1 = _makePlayer('botS1', units: [baitCarry, baitLow, baitTank]);
      final matchS1 = MatchState(
        setId: set1.id,
        rankTier: RankTier.platinum,
        players: [oppWithHook, botS1],
        poolCounts: {},
      );
      BotAI.repositionAgainstOpponent(matchS1, botS1, oppWithHook, set1);
      expect(baitCarry.boardCol, 0);
      expect(baitLow.boardCol, 6);
      expect(baitLow.boardRow, HexGrid.playerMaxRow);
    });
  });
}
