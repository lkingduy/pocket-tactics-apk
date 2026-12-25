import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/hex_grid.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/rendering/board_painter.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:pocket_tactics/widgets/game/champion_card.dart';
import 'package:pocket_tactics/widgets/game/tft_corner_controls.dart';
import 'package:pocket_tactics/widgets/game/trait_rail.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet1() => SetDefinition.fromJson(
      jsonDecode(File('assets/sets/set_01_classic.json').readAsStringSync())
          as Map<String, dynamic>,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('v5.3.0 Official TFT Mobile UI overhaul', () {
    testWidgets(
        'renders cleanly across 844x390, 960x540, and 1280x720 with zero overlap or thin bars',
        (tester) async {
      final s1 = _loadSet1();
      for (final size in const [
        Size(844, 390),
        Size(960, 540),
        Size(1280, 720),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final gc = GameController.newMatch(s1, tacticianId: 'pengu');
        gc.finishCarouselNow();
        gc.human.units
          ..clear()
          ..add(UnitInstance(
            id: 'g1',
            championId: 's1_garen',
            starLevel: 1,
            boardRow: 5,
            boardCol: 3,
          ));

        await tester.pumpWidget(
          MaterialApp(
            home: GameScreen(key: ValueKey(size), controller: gc),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull, reason: 'Overflow at $size');

        // Shop overlay floats in top half with 5 ChampionShopCards & never overlaps side rails
        final shopFinder = find.byKey(const Key('tft_shop_overlay'));
        expect(shopFinder, findsOneWidget);
        final shopRect = tester.getRect(shopFinder);
        expect(shopRect.bottom, lessThan(size.height * 0.55),
            reason: 'Floating shop must stay in top half at $size');

        final leftRailRect = tester.getRect(find.byType(LeftTftRail));
        final dmgBtnRect =
            tester.getRect(find.byKey(const Key('btn_damage_meter')));
        expect(shopRect.left, greaterThanOrEqualTo(leftRailRect.right),
            reason: 'Shop must not overlap LeftTftRail at $size');
        expect(shopRect.right, lessThanOrEqualTo(dmgBtnRect.left),
            reason: 'Shop must not overlap RightPlayerRail Damage button at $size');

        // Check swapped enlarged circular corner medallions
        final xpRect = tester.getRect(find.byKey(const Key('btn_buy_xp')));
        final rollRect =
            tester.getRect(find.byKey(const Key('btn_reroll_shop')));
        final fightRect =
            tester.getRect(find.byKey(const Key('btn_start_combat')));
        expect(xpRect.right, lessThan(size.width * 0.5));
        expect(rollRect.left, greaterThan(size.width * 0.5));
        expect(fightRect.left, greaterThan(size.width * 0.5));
        expect(fightRect.width, closeTo(fightRect.height, 0.5),
            reason: 'CHIẾN! must be circular at $size');
        expect(rollRect.bottom, lessThanOrEqualTo(fightRect.top - 6),
            reason: 'Đổi lại must sit cleanly above CHIẾN! at $size');
        final expectedMin = size.height < 430 ? 64.0 : 74.0;
        expect(xpRect.height, greaterThanOrEqualTo(expectedMin));
        expect(rollRect.height, greaterThanOrEqualTo(expectedMin));
        expect(fightRect.height, greaterThanOrEqualTo(expectedMin));

        // Verify RightPlayerRail HP strip is wide enough for 3-digit HP '100'
        expect(find.text('100'), findsWidgets);
        final hpRect = tester.getRect(find.text('100').first);
        expect(hpRect.width, greaterThanOrEqualTo(14.0),
            reason: '100 HP label must not be clipped at $size');

        // Verify no thin 1-2px top overlay dash bars
        final thinBars = find.byWidgetPredicate((w) {
          if (w is Positioned &&
              w.top != null &&
              w.top! <= 2.0 &&
              w.child is IgnorePointer) {
            final inner = (w.child as IgnorePointer).child;
            if (inner is Container &&
                inner.constraints?.maxHeight != null &&
                inner.constraints!.maxHeight <= 2.0) {
              return true;
            }
          }
          return false;
        });
        expect(thinBars, findsNothing);

        // Verify 5 shop cards rendered (or empty placeholders)
        expect(find.byType(ChampionShopCard), findsWidgets);
        // Verify odds pill renders percentages
        expect(find.textContaining('%'), findsWidgets);
      }
    });

    testWidgets('floating shop collapses and expands via TopHud toggle pill',
        (tester) async {
      const size = Size(960, 540);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final s1 = _loadSet1();
      final gc = GameController.newMatch(s1, tacticianId: 'pengu');
      gc.finishCarouselNow();

      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byKey(const Key('tft_shop_overlay')), findsOneWidget);

      // Collapse shop
      await tester.tap(find.byKey(const Key('btn_toggle_shop')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byKey(const Key('tft_shop_overlay')), findsNothing);

      // Expand shop again
      await tester.tap(find.byKey(const Key('btn_toggle_shop')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byKey(const Key('tft_shop_overlay')), findsOneWidget);
    });

    testWidgets(
        'shop auto-opens in planning, auto-closes when combat starts, and reopens on next planning phase',
        (tester) async {
      const size = Size(960, 540);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final s1 = _loadSet1();
      final gc = GameController.newMatch(s1, tacticianId: 'pengu');
      gc.finishCarouselNow();
      gc.human.units
        ..clear()
        ..add(UnitInstance(
          id: 'g_phase',
          championId: 's1_garen',
          starLevel: 1,
          boardRow: 5,
          boardCol: 3,
        ));

      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 100));
      // Planning phase -> shop auto-expanded
      expect(find.byKey(const Key('tft_shop_overlay')), findsOneWidget);

      // Start combat -> shop auto-collapses
      await tester.tap(find.byKey(const Key('btn_start_combat')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byKey(const Key('tft_shop_overlay')), findsNothing);

      // Pressing Reroll re-opens the shop immediately
      gc.human.gold = 20;
      await tester.tap(find.byKey(const Key('btn_reroll_shop')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 260));
      expect(find.byKey(const Key('tft_shop_overlay')), findsOneWidget);
    });

    testWidgets(
        'LeftTftRail merges Traits and Item Shelf cleanly across landscape sizes',
        (tester) async {
      final s1 = _loadSet1();
      for (final size in const [
        Size(844, 390),
        Size(960, 540),
        Size(1280, 720),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final gc = GameController.newMatch(s1, tacticianId: 'pengu');
        gc.finishCarouselNow();
        gc.human.itemBag
          ..clear()
          ..addAll(['sword', 'cloak']);

        await tester.pumpWidget(
          MaterialApp(home: GameScreen(key: ValueKey('rail_$size'), controller: gc)),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(const Key('tab_traits')), findsOneWidget);
        expect(find.byKey(const Key('btn_item_shelf')), findsOneWidget);
        expect(find.byType(TraitRail), findsOneWidget);

        await tester.tap(find.byKey(const Key('btn_item_shelf')));
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull, reason: 'Overflow on Kệ Đồ tab at $size');
        expect(find.byKey(const Key('bag_item_0')), findsOneWidget);

        // Toggle back to traits tab
        await tester.tap(find.byKey(const Key('tab_traits')));
        await tester.pump(const Duration(milliseconds: 120));
        expect(find.byType(TraitRail), findsOneWidget);
      }
    });

    testWidgets(
        'dragging a unit reveals dual curved sell zones and dropping sells unit for gold',
        (tester) async {
      const size = Size(960, 540);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final s1 = _loadSet1();
      final gc = GameController.newMatch(s1, tacticianId: 'pengu');
      gc.finishCarouselNow();
      gc.human.gold = 10;
      gc.human.units
        ..clear()
        ..add(UnitInstance(
          id: 'garen_sell',
          championId: 's1_garen',
          starLevel: 1,
          boardRow: 5,
          boardCol: 3,
        ));

      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 100));

      final boardFinder = find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter.runtimeType.toString() == 'BoardPainter',
      );
      final boardRect = tester.getRect(boardFinder);
      final layout = HexGrid.computeLayout(
        boardRect.size,
        leftSafe: 112.0,
        rightSafe: 112.0,
      );
      final start = boardRect.topLeft + layout.centerOf(5, 3);
      final leftCorner = const Offset(28, 512);

      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveTo(Offset.lerp(start, leftCorner, 0.5)!);
      await tester.pump(const Duration(milliseconds: 40));

      // Dual curved sell zones appear while dragging!
      expect(find.byType(TftCurvedSellZone), findsNWidgets(2));

      await gesture.moveTo(leftCorner);
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));

      // Unit sold and gold increased!
      expect(gc.human.findUnitById('garen_sell'), isNull);
      expect(gc.human.gold, greaterThan(10));
      // Corner controls return after drop
      expect(find.byType(TftCurvedSellZone), findsNothing);
      expect(find.byKey(const Key('btn_buy_xp')), findsOneWidget);
      expect(find.byKey(const Key('btn_reroll_shop')), findsOneWidget);
    });

    test('BoardPainter uses animNotifier value for live animation ticks', () {
      final s1 = _loadSet1();
      final notifier = ValueNotifier<double>(1.25);
      addTearDown(notifier.dispose);

      final gc = GameController.newMatch(s1, tacticianId: 'pengu');
      final painter = BoardPainter(
        set: s1,
        viewedPlayer: gc.human,
        combat: null,
        isCombat: false,
        isScouting: false,
        animTime: 0.0,
        animNotifier: notifier,
      );

      expect(painter.animTime, 1.25);
      notifier.value = 2.75;
      expect(painter.animTime, 2.75);
    });
  });
}
