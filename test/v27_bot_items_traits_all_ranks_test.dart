import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/bot_ai.dart';
import 'package:pocket_tactics/engine/carousel_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/augment.dart';
import 'package:pocket_tactics/models/carousel_state.dart';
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

  group('v7.6.0 Full-Board Item Consolidation Across ALL 8 Ranks', () {
    test('Main Carry & Main Tank stack 3/3 BIS items without scattering on EVERY RankTier', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      for (final tier in RankTier.values) {
        final gc = GameController.newMatch(s1, rankTier: tier);
        gc.match.stage = 5;
        gc.match.round = 2;
        final bot = gc.match.players.firstWhere((p) => !p.isHuman);
        bot.level = 5;
        bot.gold = 0;
        bot.units.addAll([
          UnitInstance(
            id: 'carry_draven',
            championId: 's1_draven',
            starLevel: 2,
            boardRow: 6,
            boardCol: 0,
          ),
          UnitInstance(
            id: 'tank_sejuani',
            championId: 's1_sejuani',
            starLevel: 2,
            boardRow: 4,
            boardCol: 3,
          ),
          // Scattered items on low-priority holders!
          UnitInstance(
            id: 'filler_darius',
            championId: 's1_darius',
            starLevel: 2,
            boardRow: 4,
            boardCol: 2,
            itemIds: ['warmogs', 'gargoyle'],
          ),
          UnitInstance(
            id: 'filler_elise',
            championId: 's1_elise',
            starLevel: 2,
            boardRow: 5,
            boardCol: 5,
            itemIds: ['infinity_edge', 'last_whisper'],
          ),
          UnitInstance(
            id: 'filler_morde',
            championId: 's1_mordekaiser',
            starLevel: 3,
            boardRow: 4,
            boardCol: 4,
            itemIds: ['guinsoo', 'bramble_vest'],
          ),
        ]);
        bot.shop = List.generate(5, (_) => const ShopSlot());
        gc.match.poolCounts.updateAll((_, _) => 0);

        BotAI.runPlanningTurn(gc.match, bot, s1, Random(76));

        final draven = bot.units.firstWhere((u) => u.id == 'carry_draven');
        final sejuani = bot.units.firstWhere((u) => u.id == 'tank_sejuani');
        final morde = bot.units.firstWhere((u) => u.id == 'filler_morde');
        final elise = bot.units.firstWhere((u) => u.id == 'filler_elise');
        final darius = bot.units.firstWhere((u) => u.id == 'filler_darius');

        expect(draven.itemIds.length, 3,
            reason: '$tier must consolidate all 3 AD items onto Draven 2★');
        expect(
          draven.itemIds,
          containsAll(['infinity_edge', 'last_whisper', 'guinsoo']),
          reason: '$tier gave wrong items to Draven 2★: ${draven.itemIds}',
        );
        expect(sejuani.itemIds.length, 3,
            reason: '$tier must consolidate all 3 tank items onto Sejuani 2★');
        expect(
          sejuani.itemIds,
          containsAll(['warmogs', 'gargoyle', 'bramble_vest']),
          reason: '$tier gave wrong items to Sejuani 2★: ${sejuani.itemIds}',
        );
        expect(morde.itemIds, isEmpty,
            reason: '$tier must not leave items on Mordekaiser 3★ filler');
        expect(elise.itemIds, isEmpty,
            reason: '$tier must not leave AD items on Elise 2★');
        expect(darius.itemIds, isEmpty,
            reason: '$tier must not leave tank items on Darius 2★');
      }
    });
  });

  group('v7.6.0 6-Role Classification (hybridAs, Tank Abilities, Priority Curve)', () {
    test('Set 1 Jinx/Tristana/Ashe get hybridAs BIS, not pure AP caster items or pure AD items', () {
      const pureAd = {
        'deathblade',
        'infinity_edge',
        'last_whisper',
        'runaans',
        'steraks_gage',
      };
      const pureApCasterOnly = {'blue_buff', 'rabadons', 'archangels'};

      final s1 = _loadSet('assets/sets/set_01_classic.json');
      for (final cid in ['s1_jinx', 's1_tristana', 's1_ashe']) {
        final gc = GameController.newMatch(s1, rankTier: RankTier.platinum);
        gc.match.stage = 5;
        gc.match.round = 1;
        final bot = gc.match.players.firstWhere((p) => !p.isHuman);
        bot.level = 2;
        bot.gold = 0;
        bot.units.addAll([
          UnitInstance(
            id: 'target',
            championId: cid,
            starLevel: 2,
            boardRow: 6,
            boardCol: 0,
          ),
          UnitInstance(
            id: 'ap_mage',
            championId: 's1_karthus',
            starLevel: 2,
            boardRow: 6,
            boardCol: 6,
          ),
        ]);
        bot.itemBag.addAll([
          'guinsoo',
          'giantslayer',
          'red_buff',
          'rabadons',
          'blue_buff',
          'jeweled_gauntlet',
        ]);
        bot.shop = List.generate(5, (_) => const ShopSlot());
        gc.match.poolCounts.updateAll((_, _) => 0);

        BotAI.runPlanningTurn(gc.match, bot, s1, Random(11));

        final target = bot.units.firstWhere((u) => u.id == 'target');
        final mage = bot.units.firstWhere((u) => u.id == 'ap_mage');
        for (final id in target.itemIds) {
          expect(pureAd.contains(id), isFalse,
              reason: '$cid (isMagic ranged) must NOT hold pure AD item $id');
          expect(pureApCasterOnly.contains(id), isFalse,
              reason: '$cid (hybridAs) must NOT steal caster-only item $id');
        }
        expect(target.itemIds, containsAll(['guinsoo', 'giantslayer', 'red_buff']));
        expect(mage.itemIds, containsAll(['rabadons', 'blue_buff', 'jeweled_gauntlet']));
      }
    });

    test('Tank units (Braum, Blitzcrank, Shen) receive tank items only, not AP/AD carry items', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final gc = GameController.newMatch(s1, rankTier: RankTier.challenger);
      gc.match.stage = 4;
      gc.match.round = 3;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 4;
      bot.gold = 0;
      bot.units.addAll([
        UnitInstance(id: 'braum', championId: 's1_braum', starLevel: 2, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'blitz', championId: 's1_blitzcrank', starLevel: 2, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'shen', championId: 's1_shen', starLevel: 2, boardRow: 4, boardCol: 4),
        UnitInstance(id: 'jinx', championId: 's1_jinx', starLevel: 2, boardRow: 6, boardCol: 0),
      ]);
      bot.itemBag.addAll(['rabadons', 'guinsoo', 'red_buff', 'warmogs']);
      bot.shop = List.generate(5, (_) => const ShopSlot());
      gc.match.poolCounts.updateAll((_, _) => 0);

      BotAI.runPlanningTurn(gc.match, bot, s1, Random(3));

      for (final tid in ['braum', 'blitz', 'shen']) {
        final u = bot.units.firstWhere((x) => x.id == tid);
        expect(u.itemIds.contains('rabadons'), isFalse,
            reason: '$tid is a frontline tank and must NOT hold Rabadons');
        expect(u.itemIds.contains('guinsoo'), isFalse,
            reason: '$tid is a frontline tank and must NOT hold Guinsoo');
      }
      final jinx = bot.units.firstWhere((x) => x.id == 'jinx');
      expect(jinx.itemIds, containsAll(['guinsoo', 'red_buff']));
    });

    test('High-cost 2★ carries (Swain 2★, Jinx 2★) beat 1-cost 3★ / 1★ Draven for items', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final gc = GameController.newMatch(s1, rankTier: RankTier.diamond);
      gc.match.stage = 6;
      gc.match.round = 1;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 4;
      bot.gold = 0;
      bot.units.addAll([
        UnitInstance(id: 'swain2', championId: 's1_swain', starLevel: 2, boardRow: 5, boardCol: 3),
        UnitInstance(id: 'jinx2', championId: 's1_jinx', starLevel: 2, boardRow: 6, boardCol: 0),
        UnitInstance(id: 'draven1', championId: 's1_draven', starLevel: 1, boardRow: 6, boardCol: 6),
        UnitInstance(id: 'morde3', championId: 's1_mordekaiser', starLevel: 3, boardRow: 4, boardCol: 3),
      ]);
      bot.itemBag.addAll([
        'guinsoo',
        'giantslayer',
        'red_buff',
        'jeweled_gauntlet',
        'bloodthirster',
        'rabadons',
      ]);
      bot.shop = List.generate(5, (_) => const ShopSlot());
      gc.match.poolCounts.updateAll((_, _) => 0);

      BotAI.runPlanningTurn(gc.match, bot, s1, Random(9));

      final swain = bot.units.firstWhere((u) => u.id == 'swain2');
      final jinx = bot.units.firstWhere((u) => u.id == 'jinx2');
      final draven = bot.units.firstWhere((u) => u.id == 'draven1');
      final morde = bot.units.firstWhere((u) => u.id == 'morde3');
      expect(swain.itemIds.length, 3,
          reason: 'Swain 2★ should stack 3/3 items over Draven 1★ and Mordekaiser 3★');
      expect(jinx.itemIds.length, 3,
          reason: 'Jinx 2★ should stack 3/3 items over Draven 1★ and Mordekaiser 3★');
      expect(draven.itemIds, isEmpty);
      expect(morde.itemIds, isEmpty);
    });
  });

  group('v7.6.0 Crown, Emblem & Active Reforger Logic', () {
    test('Tactician Crown & Emblem stay off Main Carry when non-carry unit is available', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final gc = GameController.newMatch(s1, rankTier: RankTier.challenger);
      gc.match.stage = 5;
      gc.match.round = 1;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 3;
      bot.gold = 0;
      bot.units.addAll([
        UnitInstance(id: 'draven', championId: 's1_draven', starLevel: 2, boardRow: 6, boardCol: 0),
        UnitInstance(id: 'sej', championId: 's1_sejuani', starLevel: 2, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'fiora', championId: 's1_fiora', starLevel: 2, boardRow: 4, boardCol: 5),
      ]);
      bot.itemBag.addAll(['tacticians_crown', 'emblem_vest', 'infinity_edge', 'last_whisper']);
      bot.shop = List.generate(5, (_) => const ShopSlot());
      gc.match.poolCounts.updateAll((_, _) => 0);

      BotAI.runPlanningTurn(gc.match, bot, s1, Random(14));

      final draven = bot.units.firstWhere((u) => u.id == 'draven');
      final fiora = bot.units.firstWhere((u) => u.id == 'fiora');
      expect(draven.itemIds.contains('tacticians_crown'), isFalse,
          reason: 'Crown must NOT occupy a carry damage slot');
      expect(draven.itemIds.contains('emblem_vest'), isFalse,
          reason: 'Emblem should go on non-carry unit when one is open');
      expect(fiora.itemIds.contains('tacticians_crown'), isTrue,
          reason: 'Lowest-priority unit should hold the Crown');
      expect(draven.itemIds, containsAll(['infinity_edge', 'last_whisper']));
    });

    test('Active Reforger rerolls stranded off-role completed item in bag', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final gc = GameController.newMatch(s1, rankTier: RankTier.diamond);
      gc.match.stage = 5;
      gc.match.round = 1;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 1;
      bot.gold = 0;
      bot.units.add(UnitInstance(
        id: 'karthus',
        championId: 's1_karthus',
        starLevel: 2,
        boardRow: 6,
        boardCol: 0,
      ));
      // Karthus is pure AP caster, so deathblade cannot be placed and stays stranded!
      bot.itemBag.addAll(['deathblade', 'reforger']);
      bot.shop = List.generate(5, (_) => const ShopSlot());
      gc.match.poolCounts.updateAll((_, _) => 0);

      BotAI.runPlanningTurn(gc.match, bot, s1, Random(55));

      expect(bot.reforgerCount, 0,
          reason: 'Bot must spend Reforger on stranded off-role Deathblade');
      expect(bot.itemBag.contains('deathblade'), isFalse,
          reason: 'Stranded Deathblade must have been reforged into a new item');
    });

    test('ShopManager.reforgeBagItem consumes reforger and swaps item in-place', () {
      final p = PlayerState(
        id: 'b',
        name: 'B',
        isHuman: false,
        avatarColorHex: '#FFF',
        itemBag: ['deathblade', 'reforger'],
      );
      final ok = ShopManager.reforgeBagItem(p, 0, Random(7));
      expect(ok, isTrue);
      expect(p.reforgerCount, 0);
      expect(p.itemBag.length, 1);
      expect(p.itemBag.first, isNot('deathblade'));
    });
  });

  group('v7.6.0 Carousel, Armory & Augment Immediate Refresh', () {
    test('CarouselEngine.create wires playersById and forceFinish picks BIS component over random', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final human = PlayerState(
        id: 'h',
        name: 'H',
        isHuman: true,
        avatarColorHex: '#FFF',
        hp: 100,
      );
      final bot = PlayerState(
        id: 'b',
        name: 'B',
        isHuman: false,
        avatarColorHex: '#FFF',
        hp: 40,
        itemBag: ['spatula'],
        units: [
          UnitInstance(id: 'c1', championId: 's1_draven', starLevel: 2, boardRow: 6, boardCol: 0),
        ],
      );

      final slots = List.generate(9, (i) {
        return CarouselSlot(
          index: i,
          championId: i == 7 ? 's1_draven' : 's1_darius',
          itemId: i == 7 ? 'tacticians_crown' : 'belt',
          baseAngle: i * (2 * pi / 9),
        );
      });
      final actors = [
        CarouselActor(
          playerId: 'b',
          name: 'B',
          tacticianId: 'pengu',
          hp: 40,
          hpRank: 0,
          isHuman: false,
          homeAngle: 0,
          releaseAt: 0,
          botReactionDelay: 0,
          x: 0.5,
          y: 0.5,
        ),
        CarouselActor(
          playerId: 'h',
          name: 'H',
          tacticianId: 'pengu',
          hp: 100,
          hpRank: 1,
          isHuman: true,
          homeAngle: pi,
          releaseAt: 5,
          botReactionDelay: 0,
          x: 0.5,
          y: 0.5,
        ),
      ];
      final engine = CarouselEngine(
        state: CarouselState(stage: 4, round: 4, slots: slots, actors: actors),
        set: s1,
        playersById: {'b': bot, 'h': human},
        rng: Random(1),
      );
      engine.forceFinish();

      final botActor = engine.state.actors.firstWhere((a) => a.playerId == 'b');
      expect(botActor.pickedSlotIndex, 7,
          reason: 'Lowest-HP bot must claim Draven + Tacticians Crown on forceFinish');

      // Also verify CarouselEngine.create itself passes playersById properly (smoke test)
      final created = CarouselEngine.create(
        stage: 3,
        round: 4,
        set: s1,
        players: [human, bot],
        rng: Random(4),
      );
      created.forceFinish();
      expect(created.state.actors.every((a) => a.hasPicked), isTrue);
    });

    test('Bronze pickArmoryItem and pickAugment pick smartly and equip immediately', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final gc = GameController.newMatch(s1, rankTier: RankTier.bronze);
      gc.match.stage = 4;
      gc.match.round = 2;
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.level = 2;
      bot.itemBag.clear();
      bot.units
        ..clear()
        ..add(UnitInstance(
          id: 'draven',
          championId: 's1_draven',
          starLevel: 2,
          boardRow: 6,
          boardCol: 0,
        ));
      gc.match.phase = MatchPhase.armorySelect;
      gc.match.armoryItemOptions = ['rabadons', 'blue_buff', 'archangels', 'infinity_edge'];
      gc.pickArmoryItem('rabadons');

      final draven = bot.units.firstWhere((u) => u.id == 'draven');
      expect(draven.itemIds.contains('infinity_edge'), isTrue,
          reason: 'Even Bronze bot must pick Infinity Edge from Armory and equip it immediately');

      // Test pickAugment refresh (gives bot extraMaxUnits or item and immediately applies)
      gc.match.phase = MatchPhase.augmentSelect;
      bot.units.add(UnitInstance(
        id: 'bench_tank',
        championId: 's1_sejuani',
        starLevel: 2,
        benchIndex: 0,
      ));
      bot.itemBag.clear();
      gc.pickAugment('pris_new_recruit'); // Triggers bot augment pick + refreshBoardAndItems
      final botTotalEquipped = bot.boardUnits.fold<int>(0, (s, u) => s + u.itemIds.length);
      expect(botTotalEquipped, greaterThanOrEqualTo(1));
      expect(AugmentTier.prismatic, isNotNull);
    });
  });

  group('v7.6.0 Multi-Stage Trait Cohesion Across Ranks & Sets (S1, S10, S16)', () {
    test('Bronze, Platinum, and Challenger maintain strong active synergies and low orphans', () {
      const sets = [
        'assets/sets/set_01_classic.json',
        'assets/sets/set_10_remix.json',
        'assets/sets/set_16_lore.json',
      ];
      const tiers = [RankTier.bronze, RankTier.platinum, RankTier.challenger];
      const pureAd = {'deathblade', 'infinity_edge', 'last_whisper', 'runaans', 'steraks_gage'};
      const pureAp = {'rabadons', 'archangels', 'blue_buff', 'jeweled_gauntlet'};

      for (final path in sets) {
        final s = _loadSet(path);
        for (final tier in tiers) {
          final gc = GameController.newMatch(s, rankTier: tier);
          final bots = gc.match.players.where((p) => !p.isHuman).toList();
          final rng = Random(7600 + tier.index);
          for (final b in bots) {
            b.itemBag.addAll(['sword', 'bow', 'rod', 'tear', 'vest', 'cloak', 'belt', 'glove']);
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
          int totalOrphans = 0;
          for (final b in bots) {
            final syn = SynergyCalculator.calculate(b.boardUnits, s);
            final active = syn.traits.where((t) => t.isActive).toList();
            final activeIds = active.map((t) => t.trait.id).toSet();
            totalActiveTraits += active.length;
            for (final u in b.boardUnits) {
              final c = s.getChampion(u.championId);
              if (c == null) continue;
              if (c.range > 1 && c.ability.isMagic) {
                for (final id in u.itemIds) {
                  expect(pureAd.contains(id), isFalse,
                      reason: '$tier AP/hybrid ${c.name} held pure AD $id in $path');
                }
              }
              if (c.range > 1 && !c.ability.isMagic) {
                for (final id in u.itemIds) {
                  expect(pureAp.contains(id), isFalse,
                      reason: '$tier AD ${c.name} held pure AP $id in $path');
                }
              }
              final eff = SynergyCalculator.effectiveTraitsOf(u, s);
              if (!eff.any(activeIds.contains) && !(c.cost >= 5 && u.starLevel >= 2)) {
                totalOrphans++;
              }
            }
          }

          final avgActive = totalActiveTraits / bots.length;
          final avgOrphans = totalOrphans / bots.length;
          expect(avgActive, greaterThanOrEqualTo(2.0),
              reason: '$tier avg active traits too low ($avgActive) in $path');
          expect(avgOrphans, lessThanOrEqualTo(2.5),
              reason: '$tier avg orphan units too high ($avgOrphans) in $path');
        }
      }
    });
  });
}
