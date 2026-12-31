import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/bot_ai.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/augment.dart';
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

  group('v7.4.0 Smart Bot AI & +2 Gold/Round Rebalance', () {
    test('goldStipendPerRound increased by +2 across ALL 32 difficulty levels while staying fair', () {
      const baseExpected = {
        RankTier.bronze: 4,
        RankTier.silver: 5,
        RankTier.gold: 5,
        RankTier.platinum: 6,
        RankTier.diamond: 6,
        RankTier.master: 7,
        RankTier.grandmaster: 8,
        RankTier.challenger: 9,
      };
      for (final tier in RankTier.values) {
        expect(RankBotProfile.forTier(tier).goldStipendPerRound, baseExpected[tier]);
      }
      for (final d in DifficultyRank.allLevels) {
        final p = RankBotProfile.forRank(d.tier, d.division);
        expect(p.goldStipendPerRound, greaterThanOrEqualTo(baseExpected[d.tier]!));
        expect(p.botStatBuffPct, 0.0);
        expect(p.freeRerollChance, 0.0);
        expect(p.totalRollBoost, greaterThan(0.0));
        expect(p.totalRollBoost, lessThanOrEqualTo(0.10 + 1e-9));
        expect(p.pveStatBuffPct, 0.0);
      }
    });

    test('AP carry NEVER receives pure AD items and holds incompatible components early when healthy', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final apCarry = s10.champions.firstWhere(
        (c) => c.range >= 3 && c.ability.isMagic && c.cost <= 2,
      );
      final gc = GameController.newMatch(s10, rankTier: RankTier.challenger);
      gc.match.stage = 2;
      gc.match.round = 3;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 1;
      bot.hp = 90;
      bot.gold = 0;
      bot.units.add(UnitInstance(
        id: 'ap_1',
        championId: apCarry.id,
        starLevel: 2,
        boardRow: 6,
        boardCol: 0,
      ));
      // Give pure AD components (sword + sword -> deathblade, sword + glove -> IE)
      // plus a pure AD completed item (last_whisper) and radiant AD (rad_infinity_edge)
      bot.itemBag.addAll(['sword', 'sword', 'last_whisper', 'rad_infinity_edge']);

      BotAI.runPlanningTurn(gc.match, bot, s10, Random(42));

      final unit = bot.units.firstWhere((u) => u.id == 'ap_1');
      expect(unit.itemIds.contains('deathblade'), isFalse,
          reason: 'AP carry must NOT craft/equip Deathblade');
      expect(unit.itemIds.contains('last_whisper'), isFalse,
          reason: 'AP carry must NOT equip Last Whisper');
      expect(unit.itemIds.contains('rad_infinity_edge'), isFalse,
          reason: 'AP carry must NOT equip Radiant Infinity Edge');
      expect(unit.itemIds.contains('sword'), isFalse,
          reason: 'AP carry must NOT hold loose B.F. Sword');
      expect(bot.itemBag.contains('sword'), isTrue,
          reason: 'Incompatible AD components should stay held in bag');
    });

    test('AD carry NEVER receives pure AP items (Rabadons/Blue Buff/Archangels) and equips AD BIS', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final adCarry = s10.champions.firstWhere(
        (c) => c.range >= 3 && !c.ability.isMagic && c.cost >= 1,
      );
      final apUnit = s10.champions.firstWhere(
        (c) => c.range >= 3 && c.ability.isMagic && c.cost >= 2,
      );
      final gc = GameController.newMatch(s10, rankTier: RankTier.challenger);
      gc.match.stage = 3;
      gc.match.round = 2;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 2;
      bot.hp = 85;
      bot.gold = 0;
      bot.units.addAll([
        UnitInstance(
          id: 'ad_main',
          championId: adCarry.id,
          starLevel: 2,
          boardRow: 6,
          boardCol: 0,
        ),
        UnitInstance(
          id: 'ap_sec',
          championId: apUnit.id,
          starLevel: 1,
          boardRow: 6,
          boardCol: 6,
        ),
      ]);
      bot.itemBag.addAll(['sword', 'glove', 'rod', 'rod']);

      BotAI.runPlanningTurn(gc.match, bot, s10, Random(99));

      final adU = bot.units.firstWhere((u) => u.id == 'ad_main');
      final apU = bot.units.firstWhere((u) => u.id == 'ap_sec');
      expect(adU.itemIds.contains('infinity_edge'), isTrue,
          reason: 'AD carry should craft and equip Infinity Edge');
      expect(adU.itemIds.contains('rabadons'), isFalse,
          reason: 'AD carry must NOT receive Rabadons');
      expect(apU.itemIds.contains('rabadons'), isTrue,
          reason: 'AP unit should receive Rabadons instead of AD carry');
    });

    test('Secondary carry respects AP vs AD role and avoids IE + JG redundancy', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final adCarry = s10.champions.firstWhere(
        (c) => c.range >= 3 && !c.ability.isMagic && c.cost == 4,
      );
      final apCarry = s10.champions.firstWhere(
        (c) => c.range >= 3 && c.ability.isMagic && c.cost == 3,
      );
      final gc = GameController.newMatch(s10, rankTier: RankTier.diamond);
      gc.match.stage = 4;
      gc.match.round = 1;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 2;
      bot.hp = 70;
      bot.gold = 0;
      bot.units.addAll([
        UnitInstance(
          id: 'ad_1',
          championId: adCarry.id,
          starLevel: 2,
          boardRow: 6,
          boardCol: 0,
          itemIds: const ['infinity_edge', 'guinsoo', 'last_whisper'],
        ),
        UnitInstance(
          id: 'ap_2',
          championId: apCarry.id,
          starLevel: 2,
          boardRow: 6,
          boardCol: 6,
        ),
      ]);
      // Main AD carry is full; bag has a pure AD item (runaans) and AP item (archangels)
      bot.itemBag.addAll(['runaans', 'archangels']);
      BotAI.runPlanningTurn(gc.match, bot, s10, Random(7));

      final apU = bot.units.firstWhere((u) => u.id == 'ap_2');
      expect(apU.itemIds.contains('archangels'), isTrue);
      expect(apU.itemIds.contains('runaans'), isFalse,
          reason: 'AP secondary carry must NOT receive Runaans');
    });

    test('Disciplined 3-star AI refuses to hoard random non-target 2-star unit copies', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.challenger);
      gc.match.stage = 4;
      gc.match.round = 3;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman && p.botStyle == BotStyle.econ);
      bot.level = 2;
      bot.gold = 20;

      // Give bot a 2-star 1-cost filler (no items, raw == 3), a 4-cost carry, and a 3-cost tank
      // (3 units total fills Challenger Stage 4's level 2 + 1 bonus slot!)
      final filler = s10.champions.firstWhere((c) => c.cost == 1);
      final carry4 = s10.champions.firstWhere(
        (c) => c.cost == 4 && !c.traits.any(filler.traits.contains),
      );
      final tank3 = s10.champions.firstWhere(
        (c) =>
            c.cost == 3 &&
            c.range == 1 &&
            !c.traits.any(filler.traits.contains) &&
            c.id != carry4.id,
      );
      bot.units.addAll([
        UnitInstance(
          id: 'f_2s',
          championId: filler.id,
          starLevel: 2,
          boardRow: 4,
          boardCol: 3,
        ),
        UnitInstance(
          id: 't_2s',
          championId: tank3.id,
          starLevel: 2,
          boardRow: 4,
          boardCol: 2,
        ),
        UnitInstance(
          id: 'c4_2s',
          championId: carry4.id,
          starLevel: 2,
          boardRow: 6,
          boardCol: 0,
          itemIds: const ['infinity_edge'],
        ),
      ]);
      bot.shop = [
        ShopSlot(championId: filler.id, cost: filler.cost),
        const ShopSlot(),
        const ShopSlot(),
        const ShopSlot(),
        const ShopSlot(),
      ];

      BotAI.runPlanningTurn(gc.match, bot, s10, Random(11));

      final fillerCopies = bot.units.where((u) => u.championId == filler.id).length;
      expect(fillerCopies, 1,
          reason: 'Econ Challenger bot at Stage 4 Lv8 must NOT hoard extra copy of bare 1-cost 2★ filler');
    });

    test('Carousel slot scoring favors BIS component & 3-star merge for bot carry', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final apCarry = s10.champions.firstWhere(
        (c) => c.range >= 3 && c.ability.isMagic && c.cost == 4,
      );
      final other = s10.champions.firstWhere(
        (c) => c.cost == 2 && !c.traits.any(apCarry.traits.contains),
      );
      final bot = PlayerState(
        id: 'b_test',
        name: 'Bot',
        isHuman: false,
        avatarColorHex: '#38BDF8',
        units: [
          UnitInstance(
            id: 'ap_2s',
            championId: apCarry.id,
            starLevel: 2,
            boardRow: 6,
            boardCol: 0,
          ),
        ],
        itemBag: ['rod'],
      );
      final tearScore = BotAI.scoreCarouselSlot(bot, s10, other.id, 'tear');
      final swordScore = BotAI.scoreCarouselSlot(bot, s10, other.id, 'sword');
      expect(tearScore, greaterThan(swordScore),
          reason: 'AP carry bot holding Rod should prefer Tear (Archangels) over Sword');
    });

    test('Reroll bot pivots to higher level at Stage 4-2 when stuck without a real 3-star chase', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final c1 = s10.champions.firstWhere((c) => c.cost == 1);
      final gc = GameController.newMatch(s10, rankTier: RankTier.challenger);
      gc.match.stage = 4;
      gc.match.round = 2;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman && p.botStyle == BotStyle.reroll);
      bot.level = 5;
      bot.xp = 0;
      bot.gold = 60;
      bot.units.add(UnitInstance(
        id: 'stuck_1',
        championId: c1.id,
        starLevel: 1,
        boardRow: 4,
        boardCol: 3,
      ));
      BotAI.runPlanningTurn(gc.match, bot, s10, Random(33));
      expect(bot.level, greaterThanOrEqualTo(6),
          reason: 'Stuck reroll bot at 4-2 without 5+ copies should pivot and level up');
    });

    test('Multi-stage simulation keeps zero off-role items on AP/AD carries across S10', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.challenger);
      final bots = gc.match.players.where((p) => !p.isHuman).toList();
      final rng = Random(2027);
      for (final b in bots) {
        b.itemBag.addAll(['sword', 'bow', 'rod', 'tear', 'vest', 'belt', 'glove']);
      }
      for (int turn = 0; turn < 14; turn++) {
        gc.match.stage = 2 + (turn ~/ 4);
        gc.match.round = 1 + (turn % 4);
        for (final b in bots) {
          b.gold += 10;
          BotAI.runPlanningTurn(gc.match, b, s10, rng);
        }
      }
      const pureAd = {'deathblade', 'infinity_edge', 'last_whisper', 'runaans', 'steraks_gage'};
      const pureAp = {'rabadons', 'archangels', 'blue_buff', 'jeweled_gauntlet'};
      for (final b in bots) {
        final syn = SynergyCalculator.calculate(b.boardUnits, s10);
        expect(syn.traits.where((t) => t.isActive).length, greaterThanOrEqualTo(1));
        for (final u in b.boardUnits) {
          final c = s10.getChampion(u.championId);
          if (c == null) continue;
          if (c.range > 1 && c.ability.isMagic) {
            for (final id in u.itemIds) {
              expect(pureAd.contains(id), isFalse,
                  reason: 'AP carry ${c.name} illegally holds pure AD item $id');
            }
          }
          if (c.range > 1 && !c.ability.isMagic) {
            for (final id in u.itemIds) {
              expect(pureAp.contains(id), isFalse,
                  reason: 'AD carry ${c.name} illegally holds pure AP item $id');
            }
          }
        }
      }
      // Verify augment selection works cleanly with new quantitative bonus scoring
      final aug = BotAI.pickBotAugment(
        AugmentTier.gold,
        RankTier.challenger,
        Random(5),
        seasonNumber: 10,
        bot: bots.first,
        set: s10,
        stage: 3,
      );
      expect(aug.id, isNotEmpty);
    });
  });
}
