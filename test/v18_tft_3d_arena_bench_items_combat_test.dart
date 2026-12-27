import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/hex_grid.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String path) {
  final raw = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return SetDefinition.fromJson(raw);
}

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

  group('v6.3.0 Official 3D TFT Arena assets', () {
    test('All 19 set arenas exist, are valid 1920x1080 WebPs, and > 50 KB', () async {
      final setFiles = Directory('assets/sets')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      expect(setFiles.length, 19);

      for (final f in setFiles) {
        final s = _loadSet(f.path);
        final arenaFile = File('assets/arenas/${s.id}.webp');
        expect(arenaFile.existsSync(), isTrue,
            reason: 'Missing arena asset for ${s.id}');
        expect(arenaFile.lengthSync(), greaterThan(50 * 1024),
            reason: 'Arena asset too small (placeholder?) for ${s.id}');
        final img = await _decodeImage(arenaFile.path);
        expect(img.width, 1920, reason: 'Bad width for ${s.id}');
        expect(img.height, 1080, reason: 'Bad height for ${s.id}');
        img.dispose();
      }
    });
  });

  group('v6.3.0 Fixed screen-space bench & zoom controls', () {
    testWidgets('Bench rect stays invariant across zoom in and zoom out, TopHud displays reset pill for both', (tester) async {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10);
      gc.match.phase = MatchPhase.planning;

      tester.view.physicalSize = const Size(960, 540);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 60));

      final benchFinder = find.byKey(const Key('raised_bench_row'));
      final initialRect = tester.getRect(benchFinder);

      // Zoom in twice
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pump(const Duration(milliseconds: 40));

      expect(tester.getRect(benchFinder), equals(initialRect),
          reason: 'Bench shifted when zooming IN!');
      expect(find.textContaining('×'), findsWidgets);

      // Zoom out three times (below 1.0x!)
      await tester.tap(find.byIcon(Icons.remove).first);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(find.byIcon(Icons.remove).first);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tap(find.byIcon(Icons.remove).first);
      await tester.pump(const Duration(milliseconds: 40));

      expect(tester.getRect(benchFinder), equals(initialRect),
          reason: 'Bench shifted when zooming OUT!');
      expect(find.text('0.8×'), findsOneWidget,
          reason: 'Zoom-out reset pill should be visible at <1.0x');

      // Tap zoom reset pill -> back to 1.0x
      await tester.tap(find.text('0.8×'));
      await tester.pump(const Duration(milliseconds: 40));
      expect(tester.getRect(benchFinder), equals(initialRect));
      expect(find.text('0.8×'), findsNothing);
    });
  });

  group('v6.3.0 Item equipping & combining (planning + mid-combat + quick-equip)', () {
    testWidgets('Tapping selected component on raised torso of row-4 unit equips & combines mid-planning', (tester) async {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10);
      gc.match.phase = MatchPhase.planning;
      final champ = s10.champions.first;
      final hero = UnitInstance(
        id: 'u_front',
        championId: champ.id,
        boardRow: 4,
        boardCol: 3,
      );
      gc.human.units.add(hero);
      gc.human.itemBag.addAll(['sword', 'bow']);

      tester.view.physicalSize = const Size(960, 540);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 60));

      // Collapse shop so row-4 torso is fully tappable
      await tester.tap(find.byKey(const Key('btn_toggle_shop')));
      await tester.pump(const Duration(milliseconds: 220));

      final layout = HexGrid.computeLayout(
        const Size(960, 540),
        leftSafe: 112.0,
        rightSafe: 70.0,
        topSafe: 38.0,
        bottomSafe: 102.0,
      );
      final sc = layout.perspectiveScaleAt(4.0);
      final torsoPos = layout.centerOf(4.0, 3.0) + Offset(0, -layout.radius * sc * 0.48);

      // Select sword and tap torso
      gc.selectItem('sword');
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tapAt(torsoPos);
      await tester.pump(const Duration(milliseconds: 40));
      expect(hero.itemIds, equals(['sword']));

      // Select bow and tap torso -> auto-combines into Giant Slayer!
      gc.selectItem('bow');
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tapAt(torsoPos);
      await tester.pump(const Duration(milliseconds: 40));
      expect(hero.itemIds, equals(['giantslayer']));
      expect(gc.human.itemBag, isEmpty);
    });

    test('Equipping & combining mid-combat syncs immediately to living CombatUnit stats and itemIds', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10);
      gc.match.phase = MatchPhase.planning;
      final champ = s10.champions.first;
      final hero = UnitInstance(
        id: 'u_live',
        championId: champ.id,
        boardRow: 5,
        boardCol: 3,
      );
      gc.human.units.add(hero);
      gc.human.itemBag.addAll(['sword', 'belt']);

      gc.startCombatNow();
      expect(gc.match.phase, MatchPhase.combat);
      final live = gc.activeCombat!.units
          .firstWhere((u) => u.team == 0 && u.uid == '0_${hero.id}');
      final hpBefore = live.maxHp;
      final adBefore = live.ad;

      // Equip sword mid-combat
      expect(gc.equipItemOnUnit(hero, 'sword', bagIndex: 0), isTrue);
      expect(hero.itemIds, equals(['sword']));
      expect(live.itemIds, equals(['sword']));
      expect(live.ad, greaterThan(adBefore));

      // Combine with belt mid-combat -> Sterak's Gage!
      expect(gc.equipItemOnUnit(hero, 'belt', bagIndex: 0), isTrue);
      expect(hero.itemIds, equals(['steraks_gage']));
      expect(live.itemIds, equals(['steraks_gage']));
      expect(live.hasSteraks, isTrue);
      expect(live.maxHp, greaterThan(hpBefore));
    });

    testWidgets('Quick-Equip bar inside showChampionDetailDialog equips and combines items cleanly', (tester) async {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10);
      gc.match.phase = MatchPhase.planning;
      final champ = s10.champions.first;
      final benchHero = UnitInstance(
        id: 'u_bench_eq',
        championId: champ.id,
        benchIndex: 0,
      );
      gc.human.units.add(benchHero);
      gc.human.itemBag.addAll(['rod', 'glove']);

      tester.view.physicalSize = const Size(960, 540);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 60));

      // Open bench unit inspector
      final benchSlot = tester.getRect(find.byKey(const Key('raised_bench_row')));
      final firstSlotCenter = Offset(benchSlot.left + 44, benchSlot.center.dy);
      await tester.tapAt(firstSlotCenter);
      await tester.pump(const Duration(milliseconds: 250));

      expect(find.byKey(const Key('quick_equip_bar')), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('quick_equip_item_0')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('quick_equip_item_0')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(benchHero.itemIds, equals(['rod']));

      // Next item (glove) shows GHÉP badge and combines into Jeweled Gauntlet!
      expect(find.text('GHÉP'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('quick_equip_item_0')));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const Key('quick_equip_item_0')));
      await tester.pump(const Duration(milliseconds: 250));
      expect(benchHero.itemIds, equals([ItemsData.combineItems('rod', 'glove')!.id]));
      expect(gc.human.itemBag, isEmpty);
    });
  });

  group('v6.3.0 Buying & selling champions during combat', () {
    test('buyShopSlot, sellUnit (bench only), and bench-to-bench move all work during combat', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10);
      gc.match.phase = MatchPhase.planning;
      gc.human.gold = 30;
      final champ = s10.champions.first;
      final boardUnit = UnitInstance(
        id: 'u_board',
        championId: champ.id,
        boardRow: 6,
        boardCol: 2,
      );
      final benchUnit = UnitInstance(
        id: 'u_bench',
        championId: champ.id,
        benchIndex: 1,
        itemIds: ['sword'],
      );
      gc.human.units.addAll([boardUnit, benchUnit]);

      gc.startCombatNow();
      expect(gc.match.phase, MatchPhase.combat);

      // Move bench unit to another bench slot during combat -> succeeds
      expect(gc.moveUnitToBench(benchUnit, 4), isTrue);
      expect(benchUnit.benchIndex, 4);

      // Attempt to sell fighting board unit -> refused with toast
      final goldBeforeBoardSell = gc.human.gold;
      gc.sellUnit(boardUnit);
      expect(gc.human.units.contains(boardUnit), isTrue);
      expect(gc.human.gold, goldBeforeBoardSell);
      expect(gc.statusToast, isNotNull);

      // Sell bench unit during combat -> refunds gold & returns sword to bag
      gc.sellUnit(benchUnit);
      expect(gc.human.units.contains(benchUnit), isFalse);
      expect(gc.human.gold, greaterThan(goldBeforeBoardSell));
      expect(gc.human.itemBag.contains('sword'), isTrue);

      // Buy champion from shop during combat -> lands on bench & deducts gold
      final slot = gc.human.shop.firstWhere((s) => !s.isEmpty);
      final slotIdx = gc.human.shop.indexOf(slot);
      final goldBeforeBuy = gc.human.gold;
      final unitsBeforeBuy = gc.human.units.length;
      expect(gc.buyShopSlot(slotIdx), isTrue);
      expect(gc.human.gold, goldBeforeBuy - slot.cost);
      expect(gc.human.units.length, greaterThanOrEqualTo(unitsBeforeBuy));
    });

    testWidgets('Tapping bench unit during combat opens inspector with active Sell button', (tester) async {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10);
      gc.match.phase = MatchPhase.planning;
      gc.human.gold = 10;
      final champ = s10.champions.first;
      final boardUnit = UnitInstance(
        id: 'u_board_cap',
        championId: champ.id,
        boardRow: 6,
        boardCol: 2,
      );
      final benchUnit = UnitInstance(
        id: 'u_bench_sell',
        championId: champ.id,
        benchIndex: 0,
      );
      gc.human.units.addAll([boardUnit, benchUnit]);
      gc.startCombatNow();
      expect(gc.match.phase, MatchPhase.combat);
      expect(benchUnit.isOnBench, isTrue);

      tester.view.physicalSize = const Size(960, 540);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 60));

      final benchRect = tester.getRect(find.byKey(const Key('raised_bench_row')));
      await tester.tapAt(Offset(benchRect.left + 44, benchRect.center.dy));
      await tester.pump(const Duration(milliseconds: 250));

      final sellBtn = find.textContaining('Bán (+');
      expect(sellBtn, findsOneWidget);
      await tester.tap(sellBtn);
      await tester.pump(const Duration(milliseconds: 250));

      expect(gc.human.units.contains(benchUnit), isFalse);
      expect(gc.human.gold, greaterThan(10));
    });
  });
}
