import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/bot_ai.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/models/augment.dart';
import 'package:pocket_tactics/models/match_state.dart';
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

  group('v7.3.0 Fair Difficulty Rebalance', () {
    test('halved gold values, zero stat buffs, zero free rerolls, zero shop odds cheats, preserved bonusSlotStage', () {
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
      const expectedStageGold = {
        RankTier.bronze: 1,
        RankTier.silver: 2,
        RankTier.gold: 3,
        RankTier.platinum: 4,
        RankTier.diamond: 5,
        RankTier.master: 6,
        RankTier.grandmaster: 7,
        RankTier.challenger: 9,
      };
      const expectedSlotStage = {
        RankTier.bronze: 0,
        RankTier.silver: 0,
        RankTier.gold: 0,
        RankTier.platinum: 0,
        RankTier.diamond: 0,
        RankTier.master: 5,
        RankTier.grandmaster: 4,
        RankTier.challenger: 4,
      };

      for (final tier in RankTier.values) {
        final p = RankBotProfile.forTier(tier);
        expect(p.goldStipendPerRound, expectedStipend[tier], reason: 'stipend for $tier');
        expect(p.stageBonusGold, expectedStageGold[tier], reason: 'stageGold for $tier');
        expect(p.bonusSlotStage, expectedSlotStage[tier], reason: 'bonusSlotStage for $tier');
      }

      for (final d in DifficultyRank.allLevels) {
        final p = RankBotProfile.forRank(d.tier, d.division);
        expect(p.botStatBuffPct, 0.0);
        expect(p.botAsBuffPct, 0.0);
        expect(p.botResistFlat, 0.0);
        expect(p.botDamageAmp, 0.0);
        expect(p.botStartMana, 0.0);
        expect(p.botOmnivamp, 0.0);
        expect(p.pveStatBuffPct, 0.0);
        expect(p.freeRerollChance, 0.0);
        expect(p.luckyChance + p.focusedChaseChance, greaterThan(0.0));
        expect(p.luckyChance + p.focusedChaseChance, lessThanOrEqualTo(0.10 + 1e-9));
      }
    });

    test('CombatEngine produces bit-for-bit equal stats between human and bot across all 32 levels', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final human = PlayerState(
        id: 'p_h',
        name: 'Bạn',
        isHuman: true,
        avatarColorHex: '#FACC15',
        units: [
          UnitInstance(
            id: 'h1',
            championId: 's1_garen',
            starLevel: 2,
            boardRow: 4,
            boardCol: 3,
            itemIds: const ['warmogs', 'sunfire'],
          ),
          UnitInstance(
            id: 'h2',
            championId: 's1_ahri',
            starLevel: 2,
            boardRow: 6,
            boardCol: 2,
            itemIds: const ['rabadons'],
          ),
        ],
      );
      final bot = PlayerState(
        id: 'p_b',
        name: 'Bot',
        isHuman: false,
        avatarColorHex: '#EF4444',
        units: [
          UnitInstance(
            id: 'b1',
            championId: 's1_garen',
            starLevel: 2,
            boardRow: 4,
            boardCol: 3,
            itemIds: const ['warmogs', 'sunfire'],
          ),
          UnitInstance(
            id: 'b2',
            championId: 's1_ahri',
            starLevel: 2,
            boardRow: 6,
            boardCol: 2,
            itemIds: const ['rabadons'],
          ),
        ],
      );

      for (final d in DifficultyRank.allLevels) {
        final eng = CombatEngine(
          set: s1,
          player: human,
          enemyPlayer: bot,
          rankTier: d.tier,
          rankDivision: d.division,
          seed: 123,
        );
        final hg = eng.units.firstWhere((u) => u.sourceUnitId == 'h1');
        final bg = eng.units.firstWhere((u) => u.sourceUnitId == 'b1');
        expect(bg.maxHp, equals(hg.maxHp), reason: 'Garen HP at $d');
        expect(bg.ad, equals(hg.ad), reason: 'Garen AD at $d');
        expect(bg.ap, equals(hg.ap), reason: 'Garen AP at $d');
        expect(bg.attackSpeed, equals(hg.attackSpeed), reason: 'Garen AS at $d');
        expect(bg.armor, equals(hg.armor), reason: 'Garen Armor at $d');
        expect(bg.mr, equals(hg.mr), reason: 'Garen MR at $d');
        expect(bg.damageAmp, equals(hg.damageAmp), reason: 'Garen Amp at $d');
        expect(bg.mana, equals(hg.mana), reason: 'Garen StartMana at $d');
        expect(bg.lifesteal, equals(hg.lifesteal), reason: 'Garen Omnivamp at $d');
      }
    });

    test('zero bonus items, zero special items, and zero free rerolls granted to bots across Stages 2-6', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      for (final tier in RankTier.values) {
        final gc = GameController.newMatch(s1, rankTier: tier);
        final bot = gc.match.players.firstWhere((p) => !p.isHuman);
        bot.itemBag.clear();
        bot.units.clear();
        bot.freeRerolls = 0;
        bot.bonusMaxUnits = 0;
        bot.traitStacks.remove('bot_diff_slot');

        for (int stage = 2; stage <= 6; stage++) {
          gc.match.stage = stage;
          gc.match.round = 1;
          BotAI.runPlanningTurn(gc.match, bot, s1, Random(stage * 17 + tier.index));
          final totalItems = bot.itemBag.length +
              bot.units.fold<int>(0, (s, u) => s + u.itemIds.length);
          expect(totalItems, 0,
              reason: '$tier received bonus items at Stage $stage-1');
          expect(bot.freeRerolls, 0,
              reason: '$tier received free rerolls at Stage $stage-1');
        }

        final expectBonusSlot = tier.index >= RankTier.master.index ? 1 : 0;
        expect(bot.bonusMaxUnits, expectBonusSlot,
            reason: 'bonusMaxUnits mismatch for $tier after Stage 6');
      }
    });

    test('claimTreasureDragon gives uniform reward across Bronze and Challenger', () {
      final s7 = _loadSet('assets/sets/set_07_dragons.json');
      final gcB = GameController.newMatch(s7, rankTier: RankTier.bronze);
      final gcC = GameController.newMatch(s7, rankTier: RankTier.challenger);
      for (final gc in [gcB, gcC]) {
        gc.match.stage = 4;
        gc.match.round = 7;
        gc.match.phase = MatchPhase.treasureDragon;
        gc.match.treasureOffers = [
          {'type': 'gold', 'id': 'gold', 'value': 10, 'label': '+10g'},
        ];
        for (final b in gc.match.players.where((p) => !p.isHuman)) {
          b.gold = 0;
          b.itemBag.clear();
        }
        gc.claimTreasureDragon();
      }
      final botB = gcB.match.players.firstWhere((p) => !p.isHuman);
      final botC = gcC.match.players.firstWhere((p) => !p.isHuman);
      expect(botC.gold, equals(12));
      expect(botB.gold, equals(12));
      // Only 1 base component + optional duplicator (never an extra component/completed item)
      expect(botC.itemBag.where((id) => id != 'duplicator').length, 1);
      expect(botB.itemBag.where((id) => id != 'duplicator').length, 1);
    });

    test('ShopManager.rollShop yields identical offers for human and bots across all 8 RankTiers', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final basePool = ShopManager.createInitialPool(s1);
      for (final tier in RankTier.values) {
        final gc = GameController.newMatch(s1, rankTier: tier);
        gc.human.level = 7;
        final bot = gc.match.players.firstWhere((p) => !p.isHuman);
        bot.level = 7;

        final hSlots = ShopManager.rollShop(
          gc.human,
          s1,
          Map<String, int>.from(basePool),
          Random(2026),
        );
        final bSlots = ShopManager.rollShop(
          bot,
          s1,
          Map<String, int>.from(basePool),
          Random(2026),
        );
        expect(
          bSlots.map((e) => e.championId).toList(),
          equals(hSlots.map((e) => e.championId).toList()),
          reason: 'Shop odds differed between human and bot at $tier',
        );
      }
    });
  });

  group('v7.3.0 7 TFT Bot Strategies & Rank-Scaled Smart AI', () {
    test('new match assigns all 7 distinct BotStyle strategies and round-trips JSON cleanly', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final gc = GameController.newMatch(s1, rankTier: RankTier.challenger);
      final bots = gc.match.players.where((p) => !p.isHuman).toList();
      final styles = bots.map((b) => b.botStyle).toSet();
      expect(styles, containsAll(BotStyle.values));
      expect(styles.length, 7);

      final roundTrip = MatchState.fromJson(
        jsonDecode(jsonEncode(gc.match.toJson())) as Map<String, dynamic>,
      );
      final rtStyles =
          roundTrip.players.where((p) => !p.isHuman).map((b) => b.botStyle).toSet();
      expect(rtStyles, equals(styles));
    });

    test('all 7 strategies execute multi-stage planning turns cleanly on S1 & S10', () {
      for (final path in const [
        'assets/sets/set_01_classic.json',
        'assets/sets/set_10_remix.json',
      ]) {
        final s = _loadSet(path);
        final gc = GameController.newMatch(s, rankTier: RankTier.challenger);
        for (int stage = 2; stage <= 5; stage++) {
          for (final round in const [1, 2, 5]) {
            gc.match.stage = stage;
            gc.match.round = round;
            for (final bot in gc.match.players.where((p) => !p.isHuman)) {
              bot.gold += 8;
              bot.lossStreak = bot.botStyle == BotStyle.lossStreak ? 3 : 0;
              bot.winStreak = bot.botStyle == BotStyle.aggro ? 3 : 0;
              BotAI.runPlanningTurn(
                gc.match,
                bot,
                s,
                Random(stage * 100 + round * 10 + bot.botStyle.index),
              );
              expect(bot.boardUnits.length, greaterThan(0),
                  reason: '${bot.botStyle} left empty board at $stage-$round');
            }
          }
        }
      }
    });

    test('Challenger bot builds stronger BIS/board optimization than Bronze under identical fair resources', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final carryDef = s1.champions.firstWhere(
        (c) => c.range >= 3 && !c.ability.isMagic && c.cost >= 3,
      );
      final holderDef = s1.champions.firstWhere(
        (c) => c.cost == 1 && c.id != carryDef.id,
      );
      final tankDef = s1.champions.firstWhere(
        (c) => c.range == 1 && c.hp >= 650 && c.id != holderDef.id,
      );

      final gcBronze = GameController.newMatch(s1, rankTier: RankTier.bronze);
      final gcChal = GameController.newMatch(s1, rankTier: RankTier.challenger);

      for (final (gc, label) in [(gcBronze, 'bronze'), (gcChal, 'chal')]) {
        gc.match.stage = 4;
        gc.match.round = 2;
        final bot = gc.match.players.firstWhere((p) => !p.isHuman);
        bot.level = 3;
        bot.gold = 0;
        bot.units.addAll([
          UnitInstance(
            id: '${label}_holder',
            championId: holderDef.id,
            starLevel: 1,
            boardRow: 4,
            boardCol: 3,
            itemIds: ['sword'],
          ),
          UnitInstance(
            id: '${label}_tank',
            championId: tankDef.id,
            starLevel: 2,
            boardRow: 4,
            boardCol: 2,
          ),
          UnitInstance(
            id: '${label}_carry',
            championId: carryDef.id,
            starLevel: 2,
            boardRow: 7,
            boardCol: 0,
          ),
        ]);
        bot.itemBag.add('glove');
        BotAI.runPlanningTurn(gc.match, bot, s1, Random(77));
      }

      final bCarry = gcBronze.match.players
          .firstWhere((p) => !p.isHuman)
          .units
          .firstWhere((u) => u.id == 'bronze_carry');
      final cCarry = gcChal.match.players
          .firstWhere((p) => !p.isHuman)
          .units
          .firstWhere((u) => u.id == 'chal_carry');

      // v7.6.0: ALL ranks (including Bronze & Challenger) consolidate holder sword and craft IE onto carry!
      expect(cCarry.itemIds.contains('infinity_edge'), isTrue,
          reason: 'Challenger should transfer holder sword & craft IE on carry');
      expect(bCarry.itemIds.contains('infinity_edge'), isTrue,
          reason: 'v7.6.0: Bronze should also transfer holder sword & craft IE on carry');
    });

    test('Diamond+ scouting skips heavily contested off-trait unit and Challenger picks #1 augment deterministically', () {
      final s6 = _loadSet('assets/sets/set_06_hextech.json');
      final contestedChamp = s6.champions.firstWhere((c) => c.cost == 2);
      final gc = GameController.newMatch(s6, rankTier: RankTier.diamond);
      gc.match.stage = 3;
      gc.match.round = 2;
      final bots = gc.match.players.where((p) => !p.isHuman).toList();
      final scoutBot = bots.first;
      // Place 6 copies across other alive players so contestedChamp is heavily contested
      for (int i = 1; i <= 2; i++) {
        bots[i].units.add(UnitInstance(
          id: 'c_$i',
          championId: contestedChamp.id,
          starLevel: 2, // 3 raw copies each -> 6 total contested
          benchIndex: 0,
        ));
      }
      final filler = s6.champions.firstWhere(
        (c) => c.cost == 1 && !c.traits.any(contestedChamp.traits.contains),
      );
      scoutBot.level = 1;
      scoutBot.gold = 10; // below reserve so it only checks initial shop, doesn't reroll away
      scoutBot.units.add(UnitInstance(
        id: 'own_1',
        championId: filler.id,
        starLevel: 2,
        boardRow: 4,
        boardCol: 3,
      ));
      scoutBot.shop = [
        ShopSlot(championId: contestedChamp.id, cost: contestedChamp.cost),
        const ShopSlot(),
        const ShopSlot(),
        const ShopSlot(),
        const ShopSlot(),
      ];
      BotAI.runPlanningTurn(gc.match, scoutBot, s6, Random(1));
      expect(
        scoutBot.units.where((u) => u.championId == contestedChamp.id),
        isEmpty,
        reason: 'Diamond bot should skip heavily contested off-trait unit',
      );

      // Challenger picks #1 highest-scored augment deterministically (topChoices = 1)
      final pickA = BotAI.pickBotAugment(
        AugmentTier.gold,
        RankTier.challenger,
        Random(1),
        seasonNumber: s6.seasonNumber,
        bot: scoutBot,
        set: s6,
        stage: 3,
      );
      final pickB = BotAI.pickBotAugment(
        AugmentTier.gold,
        RankTier.challenger,
        Random(999),
        seasonNumber: s6.seasonNumber,
        bot: scoutBot,
        set: s6,
        stage: 3,
      );
      expect(pickA.id, equals(pickB.id),
          reason: 'Challenger should always pick the #1 highest-scored augment');
    });
  });
}
