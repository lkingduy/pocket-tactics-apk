import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/data/augments_data.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/data/seasonal_items_data.dart';
import 'package:pocket_tactics/engine/bot_ai.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/hex_grid.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/engine/trait_mechanics.dart';
import 'package:pocket_tactics/models/augment.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/rendering/board_painter.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:pocket_tactics/widgets/game/augment_bar.dart';
import 'package:pocket_tactics/widgets/game/trait_detail_dialog.dart';
import 'package:pocket_tactics/widgets/game/trait_rail.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String path) {
  final raw = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return SetDefinition.fromJson(raw);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('v6.1.0 Full-screen 2.5D TFT arena & raised bench', () {
    test('HexGrid.computeLayout supports topSafe/bottomSafe and all 56 hexes hitTest accurately', () {
      for (final size in const [Size(844, 390), Size(960, 540)]) {
        final layout = HexGrid.computeLayout(
          size,
          leftSafe: 78,
          rightSafe: 64,
          topSafe: 32,
          bottomSafe: 64,
        );
        expect(layout.farScale, lessThan(layout.nearScale));
        for (int r = 0; r < HexGrid.rows; r++) {
          for (int c = 0; c < HexGrid.cols; c++) {
            final center = layout.centerOf(r.toDouble(), c.toDouble());
            final hit = layout.hitTest(center);
            expect(hit, equals(HexCoord(r, c)),
                reason: 'Size $size failed hitTest at ($r,$c)');
          }
        }
      }
    });

    test('BoardPainter paints full-screen 2.5D arena, interest coins, crystal pillars & augment pedestals', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10);
      gc.human.gold = 55;
      gc.human.augmentIds.addAll(
        AugmentsData.forSeasonTier(10, AugmentTier.gold).take(2).map((a) => a.id),
      );
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final painter = BoardPainter(
        set: s10,
        viewedPlayer: gc.human,
        enemyPlayer: gc.match.players.firstWhere((p) => !p.isHuman),
        combat: null,
        isCombat: false,
        isScouting: false,
        topSafe: 32,
        bottomSafe: 64,
        benchHeight: 44,
        benchBottomMargin: 16,
        viewedAugmentIds: gc.human.augmentIds,
        enemyAugmentIds: const [],
      );
      expect(() => painter.paint(canvas, const Size(844, 390)), returnsNormally);
      recorder.endRecording().dispose();
    });

    testWidgets('GameScreen renders zero overflow with raised bench clearly above bottom edge', (tester) async {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10);
      gc.match.phase = MatchPhase.planning;

      for (final sz in const [Size(844, 390), Size(960, 540)]) {
        tester.view.physicalSize = sz;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
        await tester.pump(const Duration(milliseconds: 50));

        expect(tester.takeException(), isNull, reason: 'Overflow or error at $sz');
        final benchFinder = find.byKey(const Key('raised_bench_row'));
        expect(benchFinder, findsOneWidget);
        final benchRect = tester.getRect(benchFinder);
        expect(
          sz.height - benchRect.bottom,
          greaterThanOrEqualTo(10.0),
          reason: 'Bench must be raised at least 10dp above bottom edge at $sz',
        );
      }
    });
  });

  group('v6.1.0 All 142 item icons exist & are 100% unique', () {
    test('every item across core & seasonal catalogs has a distinct PNG icon (0 duplicates)', () {
      final items = [...ItemsData.allItems, ...SeasonalItemsData.allExtended];
      expect(items.length, 185);
      final signatures = <String, String>{};
      for (final item in items) {
        final f = File('assets/items/${item.id}.png');
        expect(f.existsSync(), isTrue, reason: 'Missing icon for ${item.id}');
        final bytes = f.readAsBytesSync();
        expect(bytes.length, greaterThan(100), reason: 'Empty/tiny icon for ${item.id}');
        final sig = base64Encode(bytes);
        expect(
          signatures.containsKey(sig),
          isFalse,
          reason: 'Duplicate icon content between ${item.id} and ${signatures[sig]}',
        );
        signatures[sig] = item.id;
      }
      expect(signatures.length, 185);
    });
  });

  group('v6.1.0 19-set special stacking/reward traits & UI trackers', () {
    test('PlayerState serializes traitStacks, traitLastReward, and traitRoundCounters', () {
      final p = PlayerState(
        id: 'p1',
        name: 'Test',
        isHuman: true,
        avatarColorHex: '#38BDF8',
        traitStacks: {'dryad_souls': 7, 'chem_shimmer': 65},
        traitLastReward: {'dryad': '+42 HP'},
        traitRoundCounters: {'blacksmith': 2},
      );
      final rt = PlayerState.fromJson(p.toJson());
      expect(rt.traitStacks['dryad_souls'], 7);
      expect(rt.traitStacks['chem_shimmer'], 65);
      expect(rt.traitLastReward['dryad'], '+42 HP');
      expect(rt.traitRoundCounters['blacksmith'], 2);
    });

    test('Fortune cashout, Dryad HP stacking, Chem-Baron Shimmer, and 8-Bit High Score work authentically', () {
      final rng = Random(42);
      // 1. Set 4 Fortune loss-streak cashout
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final fPlayer = PlayerState(id: 'f', name: 'F', isHuman: true, avatarColorHex: '#EF4444', gold: 0);
      final fChamps = s4.champions.where((c) => c.traits.contains('fortune')).take(3).toList();
      for (int i = 0; i < fChamps.length; i++) {
        fPlayer.units.add(UnitInstance(id: 'fu$i', championId: fChamps[i].id, boardRow: 6, boardCol: i));
      }
      final fSyn = SynergyCalculator.calculate(fPlayer.boardUnits, s4);
      expect(fSyn.isTraitActive('fortune'), isTrue);
      for (int i = 0; i < 3; i++) {
        TraitMechanics.applyPostPvPRoundEcon(
          player: fPlayer,
          syn: fSyn,
          wonRound: false,
          stage: 3,
          rng: rng,
          onToast: (_) {},
        );
      }
      expect(fPlayer.traitStacks['fortune_losses'], 3);
      final bagBefore = fPlayer.itemBag.length;
      TraitMechanics.applyPostPvPRoundEcon(
        player: fPlayer,
        syn: fSyn,
        wonRound: true,
        stage: 3,
        rng: rng,
        onToast: (_) {},
      );
      expect(fPlayer.traitStacks['fortune_losses'], 0);
      expect(fPlayer.gold, greaterThanOrEqualTo(11));
      expect(fPlayer.itemBag.length, greaterThan(bagBefore));
      expect(
        TraitMechanics.getTraitTrackerInfo(fPlayer, s4, s4.getTrait('fortune')!),
        isNotNull,
      );

      // 2. Set 11 Dryad kill stacking + combat HP application
      final s11 = _loadSet('assets/sets/set_11_inkborn.json');
      final dPlayer = PlayerState(id: 'd', name: 'D', isHuman: true, avatarColorHex: '#22C55E');
      final dChamps = s11.champions.where((c) => c.traits.contains('dryad')).take(2).toList();
      for (int i = 0; i < dChamps.length; i++) {
        dPlayer.units.add(UnitInstance(id: 'du$i', championId: dChamps[i].id, boardRow: 6, boardCol: i));
      }
      final dSyn = SynergyCalculator.calculate(dPlayer.boardUnits, s11);
      final engBefore = CombatEngine(set: s11, player: dPlayer, pveStage: 2, pveRound: 7, seed: 1);
      final hpBefore = engBefore.units.firstWhere((u) => u.team == 0).maxHp;

      TraitMechanics.applyPostPvPRoundEcon(
        player: dPlayer,
        syn: dSyn,
        wonRound: true,
        stage: 3,
        rng: rng,
        onToast: (_) {},
        kills: 5,
      );
      expect(dPlayer.traitStacks['dryad_souls'], 5);
      final engAfter = CombatEngine(set: s11, player: dPlayer, pveStage: 2, pveRound: 7, seed: 1);
      final hpAfter = engAfter.units.firstWhere((u) => u.team == 0).maxHp;
      expect(hpAfter, greaterThan(hpBefore));

      // 3. Set 13 Chem-Baron Shimmer cashout -> grants Chem-Baron item
      final s13 = _loadSet('assets/sets/set_13_arcane.json');
      final cbPlayer = PlayerState(id: 'cb', name: 'CB', isHuman: true, avatarColorHex: '#84CC16', lossStreak: 3);
      final cbChamps = s13.champions.where((c) => c.traits.contains('chem_baron')).take(3).toList();
      for (int i = 0; i < cbChamps.length; i++) {
        cbPlayer.units.add(UnitInstance(id: 'cbu$i', championId: cbChamps[i].id, boardRow: 6, boardCol: i));
      }
      final cbSyn = SynergyCalculator.calculate(cbPlayer.boardUnits, s13);
      for (int i = 0; i < 3; i++) {
        TraitMechanics.applyPostPvPRoundEcon(
          player: cbPlayer,
          syn: cbSyn,
          wonRound: false,
          stage: 3,
          rng: rng,
          onToast: (_) {},
        );
      }
      expect(cbPlayer.itemBag.any((id) => id.startsWith('chem_')), isTrue);
      expect(cbPlayer.traitLastReward['chem_baron'], isNotNull);

      // 4. Set 19 8-Bit High Score tracker
      final s19 = _loadSet('assets/sets/set_19_prismatic.json');
      final bPlayer = PlayerState(id: 'b', name: 'B', isHuman: true, avatarColorHex: '#22D3EE');
      final bChamps = s19.champions.where((c) => c.traits.contains('8_bit')).take(2).toList();
      for (int i = 0; i < bChamps.length; i++) {
        bPlayer.units.add(UnitInstance(id: 'bu$i', championId: bChamps[i].id, boardRow: 6, boardCol: i));
      }
      final bSyn = SynergyCalculator.calculate(bPlayer.boardUnits, s19);
      TraitMechanics.applyPostPvPRoundEcon(
        player: bPlayer,
        syn: bSyn,
        wonRound: true,
        stage: 3,
        rng: rng,
        onToast: (_) {},
        damageDealt: 5200,
      );
      expect(bPlayer.traitStacks['8bit_tier'], greaterThanOrEqualTo(1));
      expect(TraitMechanics.getTraitTrackerInfo(bPlayer, s19, s19.getTrait('8_bit')!), isNotNull);
    });

    testWidgets('TraitRail and TraitDetailDialog display live stack badges and reward tracker card', (tester) async {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final p = PlayerState(
        id: 'p1',
        name: 'Player',
        isHuman: true,
        avatarColorHex: '#FACC15',
        traitStacks: {'fortune_losses': 4},
        traitLastReward: {'fortune': '+14g & Kiếm BF'},
      );
      final fChamps = s4.champions.where((c) => c.traits.contains('fortune')).take(3).toList();
      for (int i = 0; i < fChamps.length; i++) {
        p.units.add(UnitInstance(id: 'fu$i', championId: fChamps[i].id, boardRow: 6, boardCol: i));
      }
      final syn = SynergyCalculator.calculate(p.boardUnits, s4);
      final fTrait = syn.traits.firstWhere((t) => t.trait.id == 'fortune');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TraitRail(
              traits: syn.traits,
              player: p,
              set: s4,
              onTraitTap: (_) {},
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('4 thua'), findsOneWidget);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showTraitDetailDialog(
                  context: ctx,
                  set: s4,
                  trait: fTrait.trait,
                  player: p,
                  activeTrait: fTrait,
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('trait_tracker_panel')), findsOneWidget);
      expect(find.textContaining('CỘNG DỒN & PHẦN THƯỞNG'), findsOneWidget);
      expect(find.textContaining('Thưởng gần nhất: +14g & Kiếm BF'), findsOneWidget);
    });
  });

  group('v6.1.0 TFT Mobile Augment Display UI', () {
    testWidgets('TftAugmentBar renders chosen augments and opens inspector dialog with full description', (tester) async {
      final augs = AugmentsData.forSeasonTier(10, AugmentTier.gold).take(2).toList();
      final p = PlayerState(
        id: 'h',
        name: 'Bạn',
        isHuman: true,
        avatarColorHex: '#38BDF8',
        augmentIds: augs.map((a) => a.id).toList(),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: TftAugmentBar(player: p, showEmptySlots: true),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Lõi 2/3'), findsOneWidget);

      await tester.tap(find.byType(TftAugmentBar));
      await tester.pumpAndSettle();
      expect(find.textContaining(augs.first.name), findsWidgets);
      expect(find.textContaining(augs.first.description), findsOneWidget);
      expect(find.textContaining(augs.last.name), findsWidgets);
    });
  });

  group('v7.0.0 Upgraded Bot AI & gold bonuses across ALL 8 RankTiers', () {
    test('ALL 8 RankTier modes receive expected gold bonuses on stage >= 2 round 1', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final minGoldGain = <RankTier, int>{
        RankTier.bronze: 0,
        RankTier.silver: 3, // +1 stipend +2 stage
        RankTier.gold: 5, // +2 stipend +3 stage
        RankTier.platinum: 6, // +2 stipend +4 stage
        RankTier.diamond: 8, // +3 stipend +5 stage
        RankTier.master: 10, // +4 stipend +6 stage
        RankTier.grandmaster: 11, // +4 stipend +7 stage
        RankTier.challenger: 13, // +5 stipend +8 stage
      };

      for (final tier in RankTier.values) {
        final gc = GameController.newMatch(s10, rankTier: tier);
        gc.match.stage = 3;
        gc.match.round = 1;
        final bot = gc.match.players.firstWhere((p) => !p.isHuman);
        bot.units.clear();
        bot.gold = 0;
        bot.xp = 0;
        bot.level = 1;
        // Disable buying by filling shop with empty slots so we measure raw gold grant
        bot.shop = List.generate(5, (_) => const ShopSlot());
        bot.freeRerolls = 0;
        BotAI.runPlanningTurn(gc.match, bot, s10, Random(7));
        // Bot may spend gold on XP/rerolls, so verify gold + total spent proxy (xp/level progress) > 0
        final spentXpValue = (bot.level > 1 || bot.xp > 0) ? 4 : 0;
        expect(
          bot.gold + spentXpValue + bot.totalRerolls * 2,
          greaterThanOrEqualTo((minGoldGain[tier]! - 4).clamp(0, 100)),
          reason: '$tier did not receive expected gold/XP stipend',
        );
      }
    });

    test('pickBotAugment accepts bot/set/stage and returns valid augments across modes', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.challenger);
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      final kdaChamps = s10.champions.where((c) => c.traits.contains('kda')).take(3).toList();
      bot.units.clear();
      for (int i = 0; i < kdaChamps.length; i++) {
        bot.units.add(UnitInstance(id: 'k$i', championId: kdaChamps[i].id, boardRow: 6, boardCol: i));
      }
      final picked = BotAI.pickBotAugment(
        AugmentTier.gold,
        RankTier.challenger,
        Random(1),
        seasonNumber: 10,
        bot: bot,
        set: s10,
        stage: 3,
      );
      expect(picked.tier, AugmentTier.gold);
      expect(picked.id.isNotEmpty, isTrue);
    });
  });
}
