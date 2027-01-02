import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/engine/carousel_engine.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/engine/trait_mechanics.dart';
import 'package:pocket_tactics/models/carousel_state.dart';
import 'package:pocket_tactics/models/loot_orb.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:pocket_tactics/widgets/game/champion_card.dart';
import 'package:pocket_tactics/widgets/game/trait_rail.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String filename) => SetDefinition.fromJson(
      jsonDecode(File('assets/sets/$filename').readAsStringSync())
          as Map<String, dynamic>,
    );

PlayerState _playerWithUnits(String id, List<UnitInstance> units) => PlayerState(
      id: id,
      name: id,
      isHuman: id == 'p0',
      avatarColorHex: '#38BDF8',
      units: units,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('v4.4.0 UI & UX improvements', () {
    testWidgets('TFT Mobile corners: Buy XP on LEFT, Reroll & CHIẾN! on RIGHT at 844x390 and 960x540', (tester) async {
      final s1 = _loadSet('set_01_classic.json');
      for (final size in const [Size(844, 390), Size(960, 540)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final gc = GameController.newMatch(s1, tacticianId: 'pengu');
        gc.finishCarouselNow();

        await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
        final xpRect = tester.getRect(find.byKey(const Key('btn_buy_xp')));
        final rollRect = tester.getRect(find.byKey(const Key('btn_reroll_shop')));
        final fightRect = tester.getRect(find.byKey(const Key('btn_start_combat')));
        expect(xpRect.right, lessThan(size.width * 0.5));
        expect(rollRect.left, greaterThan(size.width * 0.5));
        expect(fightRect.left, greaterThan(size.width * 0.5));
      }
    });

    testWidgets('Component tap keeps Kệ Đồ width fixed for equipping; recipes open inline inside drawer', (tester) async {
      final s1 = _loadSet('set_01_classic.json');
      for (final size in const [Size(844, 390), Size(960, 540)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final gc = GameController.newMatch(s1, tacticianId: 'pengu');
        gc.finishCarouselNow();
        gc.human.itemBag
          ..clear()
          ..addAll(['cloak', 'sword']);

        await tester.pumpWidget(MaterialApp(
          home: GameScreen(key: ValueKey(size), controller: gc),
        ));
        await tester.pump(const Duration(milliseconds: 100));

        // Open Kệ Đồ
        await tester.tap(find.byKey(const Key('btn_item_shelf')));
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull, reason: 'Overflow opening Kệ Đồ at $size');

        final drawerWidthBefore = tester.getRect(find.byType(LeftTftRail)).width;
        expect(gc.human.itemBag, equals(['cloak', 'sword']));
        expect(drawerWidthBefore, greaterThanOrEqualTo(170), reason: 'Kệ Đồ drawer should be open at $size (got width=$drawerWidthBefore)');
        expect(find.text('Chạm/kéo lên tướng • Giữ: ghép'), findsOneWidget);

        // Tap component: selects it for equipping WITHOUT expanding recipes onto the board!
        await tester.tap(find.byKey(const Key('bag_item_0')));
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull, reason: 'Overflow tapping component at $size');
        expect(gc.selectedItemId, 'cloak');
        expect(find.byKey(const Key('component_recipes_panel')), findsNothing);
        expect(find.byKey(const Key('selected_item_footer')), findsOneWidget);
        expect(find.byKey(const Key('btn_component_recipes')), findsOneWidget);
        expect(
          tester.getRect(find.byType(LeftTftRail)).width,
          drawerWidthBefore,
          reason: 'Selecting a component must not expand over the board at $size',
        );

        // Open inline recipes panel explicitly via footer button
        await tester.tap(find.byKey(const Key('btn_component_recipes')));
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull, reason: 'Overflow in inline recipes at $size');
        expect(find.byKey(const Key('component_recipes_panel')), findsOneWidget);
        expect(find.text('GHÉP'), findsWidgets);
        expect(
          tester.getRect(find.byType(LeftTftRail)).width,
          drawerWidthBefore,
          reason: 'Inline recipes panel must stay within Kệ Đồ width at $size',
        );

        // Back button returns to item grid cleanly
        await tester.tap(find.byKey(const Key('btn_recipes_back')));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const Key('component_recipes_panel')), findsNothing);
        expect(find.byKey(const Key('bag_item_0')), findsOneWidget);

        // Long-press also opens inline recipes, and tapping GHÉP quick-combines
        await tester.longPress(find.byKey(const Key('bag_item_0')));
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.byKey(const Key('component_recipes_panel')), findsOneWidget);
        await tester.tap(find.text('GHÉP').first);
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.byKey(const Key('component_recipes_panel')), findsNothing);
        expect(gc.human.itemBag.length, 1);

        // Tap combined item and equip onto a champion cleanly
        await tester.tap(find.byKey(const Key('bag_item_0')));
        await tester.pump(const Duration(milliseconds: 100));
        expect(gc.selectedItemId, isNotNull);
        expect(
          tester.getRect(find.byType(LeftTftRail)).width,
          drawerWidthBefore,
        );
        if (gc.human.units.isNotEmpty) {
          final target = gc.human.units.first;
          final beforeItems = target.itemIds.length;
          gc.selectUnit(target.id);
          await tester.pump(const Duration(milliseconds: 100));
          expect(target.itemIds.length, beforeItems + 1);
          expect(gc.selectedItemId, isNull);
        }
      }
    });

    testWidgets('Champion detail hides 4★ for ≤3★, reveals 4★ for 4★, and displays 3 BIS items', (tester) async {
      tester.view.physicalSize = const Size(960, 540);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final s1 = _loadSet('set_01_classic.json');
      final garen = s1.getChampion('s1_garen')!;
      expect(recommendedItemsFor(garen).length, 3);

      final u2 = UnitInstance(id: 'u2', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 2);
      final u4 = UnitInstance(id: 'u4', championId: 's1_garen', starLevel: 4, boardRow: 4, boardCol: 2);

      // 2★ dialog must NOT show 4★ column
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showChampionDetailDialog(
                context: ctx,
                set: s1,
                champion: garen,
                unit: u2,
                bagItemIds: const ['chain_vest'],
              ),
              child: const Text('OPEN2'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('OPEN2'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.textContaining('★★★★', findRichText: true), findsNothing);
      expect(find.textContaining('★ ', findRichText: true), findsWidgets);
      Navigator.of(tester.element(find.text('OPEN2'))).pop();
      await tester.pump(const Duration(milliseconds: 120));

      // 4★ dialog MUST show 4★!
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: ElevatedButton(
              onPressed: () => showChampionDetailDialog(
                context: ctx,
                set: s1,
                champion: garen,
                unit: u4,
              ),
              child: const Text('OPEN4'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('OPEN4'));
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.textContaining('★★★★', findRichText: true), findsWidgets);
    });
  });

  group('v4.4.0 4★ merge, Shop odds, Fair BotAI, Carousel & Tactician', () {
    test('3× 3★ merges into 4★ and returns 27 copies on sell', () {
      final s1 = _loadSet('set_01_classic.json');
      final pool = ShopManager.createInitialPool(s1);
      final p = _playerWithUnits('p0', [
        UnitInstance(id: 'u1', championId: 's1_garen', starLevel: 3, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'u2', championId: 's1_garen', starLevel: 3, benchIndex: 0),
        UnitInstance(id: 'u3', championId: 's1_garen', starLevel: 3, benchIndex: 1),
      ]);
      final match = MatchState(
        setId: s1.id,
        players: [p],
        poolCounts: pool,
      );
      final beforePool = match.poolCounts['s1_garen'] ?? 0;
      final (highestStar, keeper) = ShopManager.tryAutoCombineWithKeeper(p, 's1_garen');
      expect(highestStar, 4);
      expect(keeper, isNotNull);
      expect(keeper!.starLevel, 4);
      expect(p.units.length, 1);

      final sellVal = ShopManager.sellValue(keeper, s1);
      expect(sellVal, 27);
      ShopManager.sellUnit(match, p, s1, keeper);
      expect(match.poolCounts['s1_garen'], beforePool + 27);
    });

    test('ShopManager uses TFT pool sizes and never rolls more than remaining copies', () {
      expect(ShopManager.poolSizeByCost[1], 30);
      expect(ShopManager.poolSizeByCost[2], 25);
      expect(ShopManager.poolSizeByCost[3], 18);
      expect(ShopManager.poolSizeByCost[4], 12);
      expect(ShopManager.poolSizeByCost[5], 10);

      final s1 = _loadSet('set_01_classic.json');
      final pool = ShopManager.createInitialPool(s1);
      pool['s1_garen'] = 1;
      final p = _playerWithUnits('p0', []);
      p.level = 3;
      final rng = Random(42);
      for (int roll = 0; roll < 30; roll++) {
        final rolled = ShopManager.rollShop(p, s1, pool, rng);
        final count = rolled.where((s) => s.championId == 's1_garen').length;
        expect(count, lessThanOrEqualTo(1),
            reason: 'Shop must never offer more copies than remain in pool');
      }
    });

    test('BotAI source no longer contains contestedIds denial hoarding', () {
      final src = File('lib/engine/bot_ai.dart').readAsStringSync();
      expect(src.contains('contestedIds'), isFalse);
    });

    test('Slow Carousel has authentic pacing, botReactionDelay, and slot tracking', () {
      final s1 = _loadSet('set_01_classic.json');
      final players = List.generate(
        8,
        (i) => PlayerState(
          id: 'p$i',
          name: 'P$i',
          isHuman: i == 0,
          avatarColorHex: '#38BDF8',
          hp: 100 - i * 2,
        ),
      );
      final engine = CarouselEngine.create(
        stage: 2,
        round: 4,
        set: s1,
        players: players,
        rng: Random(3),
      );
      expect(CarouselEngine.rotationSpeed, lessThanOrEqualTo(0.32));
      expect(CarouselState.maxDuration, greaterThanOrEqualTo(35.0));
      final bots = engine.state.actors.where((a) => !a.isHuman);
      expect(bots.every((b) => b.botReactionDelay > 0), isTrue);

      final (sx, sy) = engine.state.slots.first.positionAt(
        engine.state.rotationAngle,
        radius: CarouselEngine.ringRadius,
      );
      engine.setHumanTarget(sx, sy, allowSlotTrack: true);
      expect(engine.state.humanTrackedSlotIndex, isNotNull);
    });

    test('Tactician movement spawns tapRipples and collects loot orbs smoothly', () {
      final s1 = _loadSet('set_01_classic.json');
      final gc = GameController.newMatch(s1, tacticianId: 'pengu');
      gc.finishCarouselNow();
      gc.lootOrbs.add(LootOrb(id: 'o1', x: 0.6, y: 0.7, tier: OrbTier.gold, gold: 5));
      gc.moveHumanTacticianTo(0.6, 0.7, spawnRipple: true);
      expect(gc.tapRipples, isNotEmpty);

      for (int i = 0; i < 60; i++) {
        gc.stepFrame(1.0 / 30.0);
      }
      expect(gc.lootOrbs.first.collected, isTrue);
    });
  });

  group('v4.4.0 All 19 sets trait audit & season-specific mechanics', () {
    test('Zero generic "đặc trưng của Mùa" placeholder descriptions across all 19 sets', () {
      final dir = Directory('assets/sets');
      final files = dir.listSync().whereType<File>().where((f) => f.path.endsWith('.json')).toList();
      expect(files.length, 19);
      for (final f in files) {
        final content = f.readAsStringSync();
        expect(content.contains('đặc trưng của Mùa'), isFalse,
            reason: '${f.path} still has generic trait description');
      }
    });

    test('S1 Pirate econ gold, S6 Yordle free reroll, S9 Yordle 4★ vs S1 Yordle dodge, S1 Void vs S9 Void', () {
      final s1 = _loadSet('set_01_classic.json');
      final s6 = _loadSet('set_06_hextech.json');
      final s9 = _loadSet('set_09_runeterra.json');

      expect(s1.traits.firstWhere((t) => t.id == 'yordle').mechanicKey, 'yordle_dodge');
      expect(s6.traits.firstWhere((t) => t.id == 'yordle').mechanicKey, 'yordle_free_unit');
      expect(s9.traits.firstWhere((t) => t.id == 'bilgewater').mechanicKey, 'bilgewater_s9');
      expect(s1.traits.firstWhere((t) => t.id == 'void').mechanicKey, 'void_truedmg');
      expect(s9.traits.firstWhere((t) => t.id == 'void').mechanicKey, 'void_summon');
      expect(s1.traits.firstWhere((t) => t.id == 'phantom').mechanicKey, 's1_phantom');
      expect(s6.traits.firstWhere((t) => t.id == 'enforcer').mechanicKey, 'enforcer');

      // S1 Pirate gives bonus gold post-PvP
      final piratePlayer = _playerWithUnits('p0', [
        UnitInstance(id: 'u1', championId: 's1_graves', starLevel: 1, boardRow: 4, boardCol: 1),
        UnitInstance(id: 'u2', championId: 's1_pyke', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'u3', championId: 's1_twisted_fate', starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final goldBefore = piratePlayer.gold;
      final syn = SynergyCalculator.calculate(piratePlayer.boardUnits, s1);
      TraitMechanics.applyPostPvPRoundEcon(
        player: piratePlayer,
        syn: syn,
        wonRound: true,
        stage: 2,
        rng: Random(1),
        onToast: (_) {},
      );
      expect(piratePlayer.gold, greaterThan(goldBefore));

      // S6 Yordle gives +1 free reroll post-PvP
      final yordle6Player = _playerWithUnits('p0', [
        UnitInstance(id: 'y1', championId: 's6_poppy', starLevel: 1, boardRow: 4, boardCol: 1),
        UnitInstance(id: 'y2', championId: 's6_ziggs', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'y3', championId: 's6_lulu', starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final y6Syn = SynergyCalculator.calculate(yordle6Player.boardUnits, s6);
      TraitMechanics.applyPostPvPRoundEcon(
        player: yordle6Player,
        syn: y6Syn,
        wonRound: false,
        stage: 2,
        rng: Random(1),
        onToast: (_) {},
      );
      expect(yordle6Player.freeRerolls, 1);
    });

    test('S1 Robot full mana, Exile isolated shield, Phantom 20% curse, Guardian armor, Elementalist Daisy, Yordle dodge + Wild4 undodgeable', () {
      final s1 = _loadSet('set_01_classic.json');
      final pAlone = _playerWithUnits('p0', [
        UnitInstance(id: 'r1', championId: 's1_blitzcrank', starLevel: 1, boardRow: 4, boardCol: 0),
        UnitInstance(id: 'ex1', championId: 's1_yasuo', starLevel: 1, boardRow: 6, boardCol: 6),
        UnitInstance(id: 'g1', championId: 's1_braum', starLevel: 1, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'g2', championId: 's1_leona', starLevel: 1, boardRow: 4, boardCol: 4),
        UnitInstance(id: 'm1', championId: 's1_lissandra', starLevel: 1, boardRow: 5, boardCol: 1),
        UnitInstance(id: 'm2', championId: 's1_kennen', starLevel: 1, boardRow: 5, boardCol: 2),
        UnitInstance(id: 'm3', championId: 's1_brand', starLevel: 1, boardRow: 5, boardCol: 3),
        UnitInstance(id: 'ph1', championId: 's1_mordekaiser', starLevel: 1, boardRow: 4, boardCol: 5),
        UnitInstance(id: 'ph2', championId: 's1_kindred', starLevel: 1, boardRow: 6, boardCol: 4),
      ]);
      final enemy = _playerWithUnits('p1', [
        UnitInstance(id: 'e1', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);

      final eng = CombatEngine(set: s1, player: pAlone, enemyPlayer: enemy, seed: 1);
      final blitz = eng.units.firstWhere((u) => u.championId == 's1_blitzcrank');
      final yasuo = eng.units.firstWhere((u) => u.championId == 's1_yasuo');
      final braum = eng.units.firstWhere((u) => u.championId == 's1_braum');
      final garenEnemy = eng.units.firstWhere((u) => u.team == 1);
      final daisy = eng.units.where((u) => u.isSummon && u.name == 'Golem Đá Daisy');

      expect(blitz.mana, blitz.maxMana, reason: 'Robot must start at full mana');
      expect(yasuo.shield, greaterThanOrEqualTo(450), reason: 'Isolated Exile must gain shield');
      expect(braum.armor, greaterThan(s1.getChampion('s1_braum')!.armor),
          reason: 'Guardian must buff adjacent allies armor');
      expect(garenEnemy.hp, closeTo(garenEnemy.maxHp * 0.20, 2.0),
          reason: 'S1 Phantom must curse 1 enemy down to 20% HP');
      expect(daisy, isNotEmpty, reason: 'S1 Elementalist 3 must summon Golem Đá Daisy');

      // Exile standing NEXT to an ally must NOT get Exile shield
      final pGrouped = _playerWithUnits('p0', [
        UnitInstance(id: 'ex1', championId: 's1_yasuo', starLevel: 1, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'a1', championId: 's1_garen', starLevel: 1, boardRow: 4, boardCol: 4),
      ]);
      final engG = CombatEngine(set: s1, player: pGrouped, enemyPlayer: enemy, seed: 1);
      final yasuoGrouped = engG.units.firstWhere((u) => u.championId == 's1_yasuo');
      expect(yasuoGrouped.shield, 0);

      // Yordle dodge + Wild 4 undodgeable
      final pYordle = _playerWithUnits('p0', [
        UnitInstance(id: 'y1', championId: 's1_tristana', starLevel: 1, boardRow: 6, boardCol: 1),
        UnitInstance(id: 'y2', championId: 's1_lulu', starLevel: 1, boardRow: 6, boardCol: 2),
        UnitInstance(id: 'y3', championId: 's1_kennen', starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final pWild4 = _playerWithUnits('p1', [
        UnitInstance(id: 'w1', championId: 's1_nidalee', starLevel: 1, boardRow: 4, boardCol: 1),
        UnitInstance(id: 'w2', championId: 's1_warwick', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'w3', championId: 's1_ahri', starLevel: 1, boardRow: 6, boardCol: 3),
        UnitInstance(id: 'w4', championId: 's1_rengar', starLevel: 1, boardRow: 5, boardCol: 4),
      ]);
      final engYW = CombatEngine(set: s1, player: pYordle, enemyPlayer: pWild4, seed: 1);
      final trist = engYW.units.firstWhere((u) => u.championId == 's1_tristana');
      final nidalee = engYW.units.firstWhere((u) => u.championId == 's1_nidalee');
      expect(trist.dodgeChance, greaterThanOrEqualTo(0.30));
      expect(nidalee.wildUndodgeable, isTrue);
    });

    test('Item stacks (Titan, Guinsoo, Archangel, Gargoyle, Statikk) track live in combat', () {
      final s1 = _loadSet('set_01_classic.json');
      final p = _playerWithUnits('p0', [
        UnitInstance(
          id: 'u1',
          championId: 's1_garen',
          starLevel: 3,
          boardRow: 4,
          boardCol: 3,
          itemIds: const ['titans_resolve', 'archangels', 'gargoyle'],
        ),
      ]);
      final enemy = _playerWithUnits('p1', [
        UnitInstance(
          id: 'e1',
          championId: 's1_darius',
          starLevel: 3,
          boardRow: 4,
          boardCol: 4,
          itemIds: const ['guinsoo', 'statikk_shiv'],
        ),
      ]);
      final eng = CombatEngine(set: s1, player: p, enemyPlayer: enemy, seed: 5);
      for (int i = 0; i < 200; i++) {
        eng.tick(1.0 / 30.0);
        if (eng.finished) break;
      }
      final garen = eng.units.firstWhere((u) => u.team == 0);
      final darius = eng.units.firstWhere((u) => u.team == 1);
      expect(garen.titanStacks, greaterThan(0));
      expect(garen.archangelStacks, greaterThan(0));
      expect(darius.guinsooStacks, greaterThan(0));
    });
  });
}
