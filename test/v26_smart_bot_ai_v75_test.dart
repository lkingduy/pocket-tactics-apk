import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/bot_ai.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String path) => SetDefinition.fromJson(
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('v7.5.0 Economy (+2g/round) & Capped <=10% Needed-Champion Roll Boost', () {
    test('goldStipendPerRound is [4..9], totalRollBoost is in (0, 0.10], and buffs stay 0 across all 32 levels', () {
      const expectedStipend = {
        RankTier.bronze: 4,
        RankTier.silver: 5,
        RankTier.gold: 5,
        RankTier.platinum: 6,
        RankTier.diamond: 6,
        RankTier.master: 7,
        RankTier.grandmaster: 8,
        RankTier.challenger: 9,
      };
      int prevGold = -1;
      double prevBoost = -1;
      for (final d in DifficultyRank.allLevels) {
        final p = RankBotProfile.forRank(d.tier, d.division);
        expect(p.goldStipendPerRound, greaterThanOrEqualTo(expectedStipend[d.tier]!));
        expect(p.goldStipendPerRound + p.stageBonusGold, greaterThanOrEqualTo(prevGold));
        expect(p.botStatBuffPct, 0.0);
        expect(p.pveStatBuffPct, 0.0);
        expect(p.freeRerollChance, 0.0);
        expect(p.luckyChance + p.focusedChaseChance, greaterThan(0.0));
        expect(p.luckyChance + p.focusedChaseChance, lessThanOrEqualTo(0.10 + 1e-9));
        expect(p.totalRollBoost, greaterThanOrEqualTo(prevBoost - 1e-9));
        prevGold = p.goldStipendPerRound + p.stageBonusGold;
        prevBoost = p.totalRollBoost;
      }
      expect(RankBotProfile.forTier(RankTier.challenger).totalRollBoost, closeTo(0.10, 1e-9));
    });

    test('ShopManager.rollShop ignores bias for human and hard-clamps extreme bot bias to <=10%', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final pool = ShopManager.createInitialPool(s1);
      final target = s1.champions.firstWhere((c) => c.cost == 2);

      // Human shop must be bit-for-bit identical even if huge bias params are passed.
      final hBase = ShopManager.rollShop(
        PlayerState(id: 'h1', name: 'H', isHuman: true, avatarColorHex: '#FFF', level: 6),
        s1,
        Map<String, int>.from(pool),
        Random(4242),
      );
      final hWithBias = ShopManager.rollShop(
        PlayerState(id: 'h2', name: 'H', isHuman: true, avatarColorHex: '#FFF', level: 6),
        s1,
        Map<String, int>.from(pool),
        Random(4242),
        botTraitBiasChance: 0.90,
        botTargetBiasChance: 0.90,
        preferredTraits: target.traits.toSet(),
        preferredChampionIds: {target.id},
      );
      expect(hWithBias.map((s) => s.championId).toList(),
          equals(hBase.map((s) => s.championId).toList()));

      // Bot with extreme bias (0.50 + 0.50) must behave identically to capped (0.05 + 0.05).
      final bHuge = ShopManager.rollShop(
        PlayerState(id: 'b1', name: 'B', isHuman: false, avatarColorHex: '#FFF', level: 6),
        s1,
        Map<String, int>.from(pool),
        Random(777),
        botTraitBiasChance: 0.50,
        botTargetBiasChance: 0.50,
        preferredTraits: target.traits.toSet(),
        preferredChampionIds: {target.id},
      );
      final bCapped = ShopManager.rollShop(
        PlayerState(id: 'b2', name: 'B', isHuman: false, avatarColorHex: '#FFF', level: 6),
        s1,
        Map<String, int>.from(pool),
        Random(777),
        botTraitBiasChance: 0.05,
        botTargetBiasChance: 0.05,
        preferredTraits: target.traits.toSet(),
        preferredChampionIds: {target.id},
      );
      expect(bHuge.map((s) => s.championId).toList(),
          equals(bCapped.map((s) => s.championId).toList()));
    });

    test('Monte Carlo: bot 10% roll boost increases needed champion rate within (0%, 10% + margin] and respects pool', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final basePool = ShopManager.createInitialPool(s1);
      final target = s1.champions.firstWhere((c) => c.cost == 2);
      final targetTraits = target.traits.toSet();
      const trials = 2000;
      const totalSlots = trials * 5;

      int baseTargetHits = 0;
      int boostedTargetHits = 0;
      final rngBase = Random(1337);
      final rngBoost = Random(1337);

      for (int i = 0; i < trials; i++) {
        final b0 = PlayerState(id: 'b0', name: 'B0', isHuman: false, avatarColorHex: '#FFF', level: 6);
        final slots0 = ShopManager.rollShop(
          b0,
          s1,
          Map<String, int>.from(basePool),
          rngBase,
        );
        baseTargetHits += slots0.where((s) => s.championId == target.id).length;

        final b1 = PlayerState(id: 'b1', name: 'B1', isHuman: false, avatarColorHex: '#FFF', level: 6);
        final slots1 = ShopManager.rollShop(
          b1,
          s1,
          Map<String, int>.from(basePool),
          rngBoost,
          botTraitBiasChance: 0.05,
          botTargetBiasChance: 0.05,
          preferredTraits: targetTraits,
          preferredChampionIds: {target.id},
        );
        boostedTargetHits += slots1.where((s) => s.championId == target.id).length;
      }

      final baseRate = baseTargetHits / totalSlots;
      final boostedRate = boostedTargetHits / totalSlots;
      final delta = boostedRate - baseRate;
      expect(delta, greaterThan(0.015),
          reason: 'Boosted bot shop should roll target more often (base=$baseRate, boosted=$boostedRate)');
      expect(delta, lessThanOrEqualTo(0.10),
          reason: 'Boost delta must never exceed 10% (base=$baseRate, boosted=$boostedRate, delta=$delta)');

      // Pool exhaustion safety: if target has 0 copies left in pool, it must NEVER appear even with bias.
      final emptyPool = Map<String, int>.from(basePool)..[target.id] = 0;
      for (int i = 0; i < 100; i++) {
        final b = PlayerState(id: 'be', name: 'BE', isHuman: false, avatarColorHex: '#FFF', level: 6);
        final slots = ShopManager.rollShop(
          b,
          s1,
          emptyPool,
          Random(i),
          botTraitBiasChance: 0.05,
          botTargetBiasChance: 0.05,
          preferredTraits: targetTraits,
          preferredChampionIds: {target.id},
        );
        expect(slots.where((s) => s.championId == target.id), isEmpty,
            reason: 'Roll bias must NEVER pull a depleted champion from pool');
      }
    });
  });

  group('v7.5.0 Bench Hygiene & Dead Unit Selling', () {
    test('cleans up dead raw==4 non-target copy, benched 2-star off-trait unit, and off-trait 1-star fillers', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.challenger);
      gc.match.stage = 4;
      gc.match.round = 3;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman && p.botStyle == BotStyle.econ);
      // Challenger Stage 4 has +1 bonusMaxUnits, so level 4 => 5 slots (xpNeeded=10, no accidental level-up).
      bot.level = 4;
      bot.xp = 0;
      bot.gold = 11;

      final filler1 = s10.champions.firstWhere((c) => c.cost == 1);
      final carry4 = s10.champions.firstWhere(
        (c) => c.cost == 4 && c.range >= 3 && !c.traits.any(filler1.traits.contains),
      );
      final tank3 = s10.champions.firstWhere(
        (c) =>
            c.cost == 3 &&
            c.range == 1 &&
            !c.traits.any(filler1.traits.contains) &&
            c.id != carry4.id,
      );
      final extraBoard = s10.champions
          .where((c) =>
              c.cost == 3 &&
              c.id != filler1.id &&
              c.id != carry4.id &&
              c.id != tank3.id &&
              (c.traits.any(carry4.traits.contains) ||
                  c.traits.any(tank3.traits.contains)))
          .take(2)
          .toList();
      final offTraits = s10.champions
          .where((c) =>
              c.cost <= 2 &&
              c.id != filler1.id &&
              !c.traits.any(carry4.traits.contains) &&
              !c.traits.any(tank3.traits.contains) &&
              !extraBoard.any((e) => c.traits.any(e.traits.contains)))
          .take(4)
          .toList();

      bot.units.addAll([
        UnitInstance(id: 'b_f2s', championId: filler1.id, starLevel: 2, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'b_t2s', championId: tank3.id, starLevel: 2, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'b_e1', championId: extraBoard[0].id, starLevel: 2, boardRow: 4, boardCol: 4),
        UnitInstance(id: 'b_e2', championId: extraBoard[1].id, starLevel: 2, boardRow: 6, boardCol: 6),
        UnitInstance(
          id: 'b_c4',
          championId: carry4.id,
          starLevel: 2,
          boardRow: 6,
          boardCol: 0,
          itemIds: ['infinity_edge'],
        ),
        // Dead extra 1★ copy of bare 1-cost 2★ filler (raw == 4, NOT a 3★ target!)
        UnitInstance(id: 'dead_raw4', championId: filler1.id, starLevel: 1, benchIndex: 0),
        // Dead 2★ off-trait unit sitting on bench
        UnitInstance(id: 'dead_2s', championId: offTraits[0].id, starLevel: 2, benchIndex: 1),
        // Dead 1★ off-trait fillers
        UnitInstance(id: 'dead_1', championId: offTraits[1].id, starLevel: 1, benchIndex: 2),
        UnitInstance(id: 'dead_2', championId: offTraits[2].id, starLevel: 1, benchIndex: 3),
        UnitInstance(id: 'dead_3', championId: offTraits[3].id, starLevel: 1, benchIndex: 4),
      ]);
      bot.shop = List.generate(5, (_) => const ShopSlot());

      BotAI.runPlanningTurn(gc.match, bot, s10, Random(19));

      expect(bot.units.any((u) => u.id == 'dead_raw4'), isFalse,
          reason: 'Must sell dead 1★ extra copy (raw==4) of non-target 2★ filler');
      expect(bot.units.any((u) => u.id == 'dead_2s'), isFalse,
          reason: 'Must sell off-trait 2★ unit bumped to bench');
      expect(bot.units.any((u) => u.id == 'dead_1'), isFalse);
      expect(bot.units.any((u) => u.id == 'dead_2'), isFalse);
      expect(bot.units.any((u) => u.id == 'dead_3'), isFalse);
    });
  });

  group('v7.5.0 Interest & Economy Optimization', () {
    test('sells dead bench units at end of turn to hit 30g interest bracket', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.diamond);
      gc.match.stage = 3;
      gc.match.round = 3;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman && p.botStyle == BotStyle.econ);
      bot.level = 2;
      // Diamond stipend at Stage 3 is +6g, so starting at 21g -> 27g before selling dead bench units!
      bot.gold = 21;
      final core = s10.champions.firstWhere((c) => c.cost == 3 && c.range >= 3);
      final tank = s10.champions.firstWhere((c) => c.cost == 3 && c.range == 1 && c.id != core.id);
      final dead = s10.champions
          .where((c) =>
              c.cost == 2 &&
              !c.traits.any(core.traits.contains) &&
              !c.traits.any(tank.traits.contains))
          .take(2)
          .toList();

      bot.units.addAll([
        UnitInstance(id: 'c_1', championId: core.id, starLevel: 2, boardRow: 6, boardCol: 0),
        UnitInstance(id: 't_1', championId: tank.id, starLevel: 2, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'd_1', championId: dead[0].id, starLevel: 1, benchIndex: 0),
        UnitInstance(id: 'd_2', championId: dead[1].id, starLevel: 1, benchIndex: 1),
      ]);
      bot.shop = List.generate(5, (_) => const ShopSlot());

      BotAI.runPlanningTurn(gc.match, bot, s10, Random(7));

      expect(bot.gold, greaterThanOrEqualTo(30),
          reason: 'Bot at 27g with 4g of dead bench units should sell them to lock 30g interest');
      expect(bot.currentInterest, greaterThanOrEqualTo(3));
    });

    test('protects 30g interest against low-priority off-trait shop purchase', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.platinum);
      gc.match.stage = 3;
      gc.match.round = 3;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman && p.botStyle == BotStyle.econ);
      bot.level = 2;
      // Platinum stipend at Stage 3 is +6g, so start at 24g -> 30g exact bracket.
      bot.gold = 24;
      final core = s10.champions.firstWhere((c) => c.cost == 3 && c.range >= 3);
      final tank = s10.champions.firstWhere((c) => c.cost == 3 && c.range == 1 && c.id != core.id);
      final randomOff = s10.champions.firstWhere(
        (c) =>
            c.cost == 2 &&
            !c.traits.any(core.traits.contains) &&
            !c.traits.any(tank.traits.contains),
      );
      bot.units.addAll([
        UnitInstance(id: 'c_1', championId: core.id, starLevel: 2, boardRow: 6, boardCol: 0),
        UnitInstance(id: 't_1', championId: tank.id, starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      bot.shop = [
        ShopSlot(championId: randomOff.id, cost: randomOff.cost),
        const ShopSlot(),
        const ShopSlot(),
        const ShopSlot(),
        const ShopSlot(),
      ];

      BotAI.runPlanningTurn(gc.match, bot, s10, Random(9));

      expect(bot.gold, greaterThanOrEqualTo(30),
          reason: 'Econ bot at 30g should not drop below 30g for a random off-trait unit');
      expect(bot.units.where((u) => u.championId == randomOff.id), isEmpty);
    });

    test('saves above 50g toward 70g when bonusInterestCap augment is active', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.challenger);
      gc.match.stage = 3;
      gc.match.round = 3;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman && p.botStyle == BotStyle.econ);
      bot.level = 5;
      bot.bonusInterestCap = 2; // interestCap == 7 -> 70g max interest!
      bot.gold = 56; // +9g Challenger stipend -> 65g
      final core = s10.champions.firstWhere((c) => c.cost == 3 && c.range >= 3);
      bot.units.add(UnitInstance(id: 'c_1', championId: core.id, starLevel: 2, boardRow: 6, boardCol: 0));
      bot.shop = List.generate(5, (_) => const ShopSlot());

      BotAI.runPlanningTurn(gc.match, bot, s10, Random(12));

      expect(bot.gold, greaterThanOrEqualTo(60),
          reason: 'Bot with bonusInterestCap=2 should respect 70g cap instead of spending down to 50g');
    });
  });

  group('v7.5.0 Item Transfer, 2-Pair Lookahead & 3-Star Progression', () {
    test('Gold+ transfers BIS items from 1-star 3-cost holder to newly upgraded 2-star 4-cost carry', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.gold);
      gc.match.stage = 4;
      gc.match.round = 2;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 3;
      bot.gold = 0;

      final holder3 = s10.champions.firstWhere(
        (c) => c.cost == 3 && c.range >= 3 && !c.ability.isMagic,
      );
      final carry4 = s10.champions.firstWhere(
        (c) => c.cost == 4 && c.range >= 3 && !c.ability.isMagic && c.id != holder3.id,
      );
      final tank3 = s10.champions.firstWhere(
        (c) => c.cost == 3 && c.range == 1 && c.id != holder3.id && c.id != carry4.id,
      );

      bot.units.addAll([
        UnitInstance(
          id: 'h3',
          championId: holder3.id,
          starLevel: 1,
          boardRow: 6,
          boardCol: 6,
          itemIds: ['infinity_edge', 'last_whisper'],
        ),
        UnitInstance(
          id: 'c4',
          championId: carry4.id,
          starLevel: 2,
          boardRow: 6,
          boardCol: 0,
        ),
        UnitInstance(
          id: 't3',
          championId: tank3.id,
          starLevel: 2,
          boardRow: 4,
          boardCol: 3,
        ),
      ]);
      bot.shop = List.generate(5, (_) => const ShopSlot());

      BotAI.runPlanningTurn(gc.match, bot, s10, Random(5));

      final c4 = bot.units.firstWhere((u) => u.id == 'c4');
      expect(c4.itemIds, containsAll(['infinity_edge', 'last_whisper']),
          reason: 'Gold+ bot must transfer BIS items from 1★ 3-cost holder onto 2★ 4-cost carry');
    });

    test('2-pair lookahead crafts optimal 2 completed items from 4 components', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.challenger);
      gc.match.stage = 3;
      gc.match.round = 3;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 2;
      bot.gold = 0;

      final adCarry = s10.champions.firstWhere((c) => c.cost == 3 && c.range >= 3 && !c.ability.isMagic);
      final tank = s10.champions.firstWhere((c) => c.cost == 3 && c.range == 1 && c.id != adCarry.id);
      bot.units.addAll([
        UnitInstance(id: 'ad_c', championId: adCarry.id, starLevel: 2, boardRow: 6, boardCol: 0),
        UnitInstance(id: 'tk', championId: tank.id, starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      // sword+glove=IE, belt+belt=Warmogs
      bot.itemBag.addAll(['sword', 'glove', 'belt', 'belt']);
      bot.shop = List.generate(5, (_) => const ShopSlot());

      BotAI.runPlanningTurn(gc.match, bot, s10, Random(21));

      final adU = bot.units.firstWhere((u) => u.id == 'ad_c');
      final tkU = bot.units.firstWhere((u) => u.id == 'tk');
      expect(adU.itemIds.contains('infinity_edge'), isTrue);
      expect(tkU.itemIds.contains('warmogs'), isTrue);
    });

    test('2-star core carry (raw==3) is targeted for 3-star and duplicator finishes bench 3-star at 8 copies', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.diamond);
      gc.match.stage = 4;
      gc.match.round = 2;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 7;
      bot.gold = 50;

      final carry3 = s10.champions.firstWhere((c) => c.cost == 3 && c.range >= 3);
      bot.units.addAll([
        UnitInstance(
          id: 'c3_2s',
          championId: carry3.id,
          starLevel: 2,
          boardRow: 6,
          boardCol: 0,
          itemIds: const ['guinsoo'],
        ),
      ]);
      final needed = BotAI.computeNeededShopTargets(gc.match, bot, s10);
      expect(needed.preferredChampionIds.contains(carry3.id), isTrue,
          reason: '2★ itemized 3-cost core carry should immediately become a 3★ chase target');

      // Offer 4th copy in shop and verify bot buys it!
      bot.shop = [
        ShopSlot(championId: carry3.id, cost: carry3.cost),
        const ShopSlot(),
        const ShopSlot(),
        const ShopSlot(),
        const ShopSlot(),
      ];
      BotAI.runPlanningTurn(gc.match, bot, s10, Random(31));
      final copiesAfter = bot.units
          .where((u) => u.championId == carry3.id)
          .fold<int>(0, (s, u) => s + (u.starLevel == 2 ? 3 : 1));
      expect(copiesAfter, greaterThanOrEqualTo(4),
          reason: 'Bot should buy the 4th copy toward 3★');

      // Test Duplicator finishing a 3★ at 8 copies even if sitting on bench!
      final gc2 = GameController.newMatch(s10, rankTier: RankTier.diamond);
      gc2.match.stage = 4;
      gc2.match.round = 3;
      final b2 = gc2.match.players.firstWhere((p) => !p.isHuman);
      b2.level = 2;
      b2.gold = 0;
      b2.itemBag.add('duplicator');
      b2.units.addAll([
        UnitInstance(id: 'u1', championId: carry3.id, starLevel: 2, benchIndex: 0),
        UnitInstance(id: 'u2', championId: carry3.id, starLevel: 2, benchIndex: 1),
        UnitInstance(id: 'u3', championId: carry3.id, starLevel: 1, benchIndex: 2),
        UnitInstance(id: 'u4', championId: carry3.id, starLevel: 1, benchIndex: 3),
      ]);
      b2.shop = List.generate(5, (_) => const ShopSlot());
      BotAI.runPlanningTurn(gc2.match, b2, s10, Random(44));
      expect(b2.units.any((u) => u.championId == carry3.id && u.starLevel >= 3), isTrue,
          reason: 'Duplicator must immediately finish 3★ when at 8 raw copies');
    });

    test('multi-stage lobby simulation on S1 and S10 keeps healthy synergies, clean benches, and zero off-role items', () {
      const pureAd = {'deathblade', 'infinity_edge', 'last_whisper', 'runaans', 'steraks_gage'};
      const pureAp = {'rabadons', 'archangels', 'blue_buff', 'jeweled_gauntlet'};
      for (final path in const [
        'assets/sets/set_01_classic.json',
        'assets/sets/set_10_remix.json',
      ]) {
        final s = _loadSet(path);
        final gc = GameController.newMatch(s, rankTier: RankTier.challenger);
        final bots = gc.match.players.where((p) => !p.isHuman).toList();
        final rng = Random(2028);
        for (final b in bots) {
          b.itemBag.addAll(['sword', 'bow', 'rod', 'tear', 'vest', 'belt', 'glove']);
        }
        for (int turn = 0; turn < 14; turn++) {
          gc.match.stage = 2 + (turn ~/ 4);
          gc.match.round = 1 + (turn % 4);
          for (final b in bots) {
            b.gold += 8;
            BotAI.runPlanningTurn(gc.match, b, s, rng);
          }
        }
        int totalActiveTraits = 0;
        for (final b in bots) {
          final syn = SynergyCalculator.calculate(b.boardUnits, s);
          final activeCount = syn.traits.where((t) => t.isActive).length;
          totalActiveTraits += activeCount;
          expect(activeCount, greaterThanOrEqualTo(1));
          // Bench must never stay permanently dead-locked at 9/9!
          expect(b.benchUnits.length, lessThanOrEqualTo(7),
              reason: '${b.botStyle} clogged bench to ${b.benchUnits.length} in $path');
          for (final u in b.boardUnits) {
            final c = s.getChampion(u.championId);
            if (c == null) continue;
            if (c.range > 1 && c.ability.isMagic) {
              for (final id in u.itemIds) {
                expect(pureAd.contains(id), isFalse,
                    reason: 'AP carry ${c.name} holds pure AD item $id in $path');
              }
            }
            if (c.range > 1 && !c.ability.isMagic) {
              for (final id in u.itemIds) {
                expect(pureAp.contains(id), isFalse,
                    reason: 'AD carry ${c.name} holds pure AP item $id in $path');
              }
            }
          }
        }
        expect(totalActiveTraits, greaterThanOrEqualTo(bots.length * 2),
            reason: 'Lobby bots should average at least 2 active traits by late Stage 5 in $path');
      }
    });
  });
}
