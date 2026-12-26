import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/engine/bot_ai.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/hex_grid.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/tactician.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:pocket_tactics/widgets/game/trait_rail.dart';
import 'package:pocket_tactics/widgets/pixel_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String fileName) {
  final raw = File('assets/sets/$fileName').readAsStringSync();
  return SetDefinition.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

(int, int) _readImageDimensions(File file) {
  final b = file.readAsBytesSync();
  if (b.length >= 24 && b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
    final data = ByteData.sublistView(b);
    return (data.getUint32(16, Endian.big), data.getUint32(20, Endian.big));
  }
  if (b.length >= 30 &&
      b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 &&
      b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) {
    final chunk = String.fromCharCodes(b.sublist(12, 16));
    if (chunk == 'VP8X') {
      final w = 1 + (b[24] | (b[25] << 8) | (b[26] << 16));
      final h = 1 + (b[27] | (b[28] << 8) | (b[29] << 16));
      return (w, h);
    }
    if (chunk == 'VP8L') {
      final bits = b[21] | (b[22] << 8) | (b[23] << 16) | (b[24] << 24);
      return ((bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1);
    }
    if (chunk == 'VP8 ') {
      return ((b[26] | (b[27] << 8)) & 0x3FFF, (b[28] | (b[29] << 8)) & 0x3FFF);
    }
  }
  throw FormatException('Unsupported image format: ${file.path}');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Consumables as TFT items & legacy migration', () {
    test('duplicator, reforger, remover exist as consumable items and keep 36 combined items', () {
      expect(ItemsData.combinedItems.length, 36);
      expect(ItemsData.consumables.length, 3);
      for (final id in const ['duplicator', 'reforger', 'remover']) {
        final def = ItemsData.byId(id);
        expect(def, isNotNull, reason: 'Missing $id');
        expect(def!.isConsumable, isTrue);
        expect(def.isComponent, isFalse);
        expect(ItemsData.isConsumable(id), isTrue);
        expect(File('assets/items/$id.png').existsSync(), isTrue);
      }
    });

    test('PlayerState.fromJson migrates legacy consumable counters into itemBag', () {
      final p = PlayerState(
        id: 'p1',
        name: 'Tester',
        isHuman: true,
        avatarColorHex: '#FFFFFF',
        duplicators: 1,
        removers: 2,
        reforgers: 1,
        itemBag: ['sword'],
      );
      final migrated = PlayerState.fromJson(p.toJson());
      expect(migrated.duplicators, 0);
      expect(migrated.removers, 0);
      expect(migrated.reforgers, 0);
      expect(migrated.duplicatorCount, 1);
      expect(migrated.removerCount, 2);
      expect(migrated.reforgerCount, 1);
      expect(migrated.itemBag, ['sword', 'duplicator', 'remover', 'remover', 'reforger']);
    });

    test('GameController.applyBagItemOnUnit executes duplicator, reforger, remover and BotAI ignores consumables', () {
      final set1 = _loadSet('set_01_classic.json');
      final gc = GameController.newMatch(set1);
      gc.finishCarouselNow();

      final target = gc.human.boardUnits.first;
      target.itemIds
        ..clear()
        ..addAll(['sword', 'guinsoo']);
      gc.human.itemBag
        ..clear()
        ..addAll(['duplicator', 'reforger', 'remover']);

      // Duplicator creates a 1-star copy on bench
      final beforeUnits = gc.human.units.length;
      expect(gc.applyBagItemOnUnit(target, 'duplicator'), isTrue);
      expect(gc.human.units.length, beforeUnits + 1);
      expect(gc.human.itemBag.contains('duplicator'), isFalse);

      // Reforger pops and rerolls items into bag
      expect(gc.applyBagItemOnUnit(target, 'reforger'), isTrue);
      expect(target.itemIds, isEmpty);
      expect(gc.human.itemBag.contains('reforger'), isFalse);

      // Remover pops equipped items back to bag
      target.itemIds.add('infinity_edge');
      expect(gc.applyBagItemOnUnit(target, 'remover'), isTrue);
      expect(target.itemIds, isEmpty);
      expect(gc.human.itemBag.contains('infinity_edge'), isTrue);
      expect(gc.human.itemBag.contains('remover'), isFalse);

      // BotAI ignores consumable items when equipping
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      bot.itemBag
        ..clear()
        ..addAll(['reforger', 'remover']);
      BotAI.runPlanningTurn(gc.match, bot, set1, Random(5));
      for (final u in bot.units) {
        expect(u.itemIds.contains('reforger'), isFalse);
        expect(u.itemIds.contains('remover'), isFalse);
      }
    });
  });

  group('Free unequip & quick-craft inside itemBag', () {
    test('free single and all-item unequip return items without needing a remover', () {
      final set1 = _loadSet('set_01_classic.json');
      final gc = GameController.newMatch(set1);
      gc.finishCarouselNow();
      gc.human.removers = 0;
      gc.human.itemBag.clear();

      final u = gc.human.boardUnits.first;
      u.itemIds
        ..clear()
        ..addAll(['sword', 'bow', 'rabadons']);

      expect(gc.unequipItemFromUnit(u, 1), isTrue);
      expect(u.itemIds, ['sword', 'rabadons']);
      expect(gc.human.itemBag, ['bow']);

      expect(gc.unequipAllItemsFromUnit(u), isTrue);
      expect(u.itemIds, isEmpty);
      expect(gc.human.itemBag, ['bow', 'sword', 'rabadons']);
    });

    test('combineInBag crafts distinct, identical, and spatula combos and rejects invalid merges', () {
      final set1 = _loadSet('set_01_classic.json');
      final gc = GameController.newMatch(set1);
      gc.finishCarouselNow();
      gc.human.itemBag
        ..clear()
        ..addAll(['sword', 'sword', 'spatula', 'glove', 'reforger']);

      // Reject self-combine
      expect(ShopManager.combineInBag(gc.human, 0, 0), isNull);
      // Reject consumable merge
      expect(ShopManager.combineInBag(gc.human, 0, 4), isNull);

      // Identical components: sword + sword -> deathblade
      expect(gc.combineBagItems(0, 1), isTrue);
      expect(gc.human.itemBag.first, 'deathblade');

      // Spatula + glove -> emblem_glove (Yordle in Set 1)
      expect(gc.combineBagItems(1, 2), isTrue);
      expect(gc.human.itemBag[1], 'emblem_glove');
      expect(ItemsData.displayNameFor('emblem_glove', set1), 'Ấn Yordle');
    });
  });

  group('All 19 seasons Spatula emblems & v4.1.1 3D-pixel sprites', () {
    test('all 19 seasons map all 8 Spatula emblem components to valid traits with clear text', () {
      final setFiles = Directory('assets/sets')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      expect(setFiles.length, 19);
      for (final file in setFiles) {
        final set = SetDefinition.fromJson(
          jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
        );
        final mappedTraits = <String>{};
        for (final comp in ItemsData.standardComponentIds) {
          final emblemId = 'emblem_$comp';
          final trait = set.emblemTraitFor(emblemId);
          expect(trait, isNotNull, reason: '${file.path} missing emblem trait for $comp');
          expect(trait!.emblemComponent, comp,
              reason: '${file.path} trait ${trait.id} did not explicitly declare emblemComponent=$comp');
          mappedTraits.add(trait.id);
          final name = ItemsData.displayNameFor(emblemId, set);
          final desc = ItemsData.displayDescriptionFor(emblemId, set);
          expect(name, contains(trait.name));
          expect(desc, contains(trait.name));
        }
        expect(mappedTraits.length, 8, reason: '${file.path} should have 8 distinct emblem traits');
      }
    });

    test('all champions in art_manifest point to existing 192x192 HD 3D sprites', () {
      final manifest = jsonDecode(File('assets/art_manifest.json').readAsStringSync())
          as Map<String, dynamic>;
      expect(manifest.length, greaterThanOrEqualTo(190));
      for (final entry in manifest.entries) {
        final m = entry.value as Map<String, dynamic>;
        final chibi = m['chibi'] as String;
        expect(chibi, startsWith('assets/sprites/'), reason: entry.key);
        expect(chibi, isNot(contains('tft_')), reason: 'Should keep 3D sprites, not old medallions');
        final f = File(chibi);
        expect(f.existsSync(), isTrue, reason: 'Missing $chibi');
        final (w, h) = _readImageDimensions(f);
        expect(w, 192, reason: 'Expected 192px width for $chibi');
        expect(h, 192, reason: 'Expected 192px height for $chibi');
      }
    });
  });

  group('PvP Tactician damage animation', () {
    test('winning PvP sets humanTactician attack state, launches bolts, drains enemy HP & creates popups', () {
      final set1 = _loadSet('set_01_classic.json');
      final gc = GameController.newMatch(set1, tacticianId: 'pengu');
      gc.finishCarouselNow();

      // Advance past PvE 1-2, 1-3 to PvP 2-1
      while (gc.match.isPvERound || gc.match.phase == MatchPhase.carousel) {
        gc.resolveRoundHeadlessForTest();
      }
      expect(gc.match.isPvERound, isFalse);

      // Make human overwhelmingly strong so human wins cleanly
      final opp = gc.match.findPlayer(gc.match.currentOpponentId!)!;
      opp.units.clear();
      opp.units.add(UnitInstance(
        id: 'weak_e',
        championId: 's1_vayne',
        starLevel: 1,
        boardRow: 4,
        boardCol: 3,
      ));
      gc.human.units.clear();
      gc.human.units.add(UnitInstance(
        id: 'strong_h',
        championId: 's1_garen',
        starLevel: 3,
        itemIds: const ['infinity_edge', 'warmogs', 'bloodthirster'],
        boardRow: 4,
        boardCol: 3,
      ));

      final initialOppHp = opp.hp;
      gc.startCombatNow();
      expect(gc.enemyTactician, isNotNull);
      expect(gc.enemyTactician!.displayHp, initialOppHp);

      // Step frames until combat finishes and Tactician fires bolts
      bool sawAttackState = false;
      bool sawBolts = false;
      bool sawPopup = false;
      for (int i = 0; i < 600 && gc.match.phase == MatchPhase.combat; i++) {
        gc.stepFrame(0.033);
        if (gc.humanTactician.animState == TacticianAnimState.attack) {
          sawAttackState = true;
        }
        if (gc.damageBolts.isNotEmpty) sawBolts = true;
        if (gc.tacticianPopups.isNotEmpty) sawPopup = true;
      }

      expect(sawAttackState, isTrue, reason: 'humanTactician should enter attack state on PvP win');
      expect(sawBolts, isTrue, reason: 'damage bolts should spawn on PvP win');
      expect(sawPopup, isTrue, reason: 'tactician damage popups should spawn on impact');
      expect(opp.hp, lessThan(initialOppHp));
    });
  });

  group('GameScreen UX widget tests', () {
    testWidgets('shows visible trait text in TraitRail and renders cleanly at 844x390 and 960x540', (tester) async {
      final set1 = _loadSet('set_01_classic.json');
      for (final size in const [Size(844, 390), Size(960, 540)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final gc = GameController.newMatch(set1, tacticianId: 'pengu');
        gc.finishCarouselNow();
        gc.human.units
          ..clear()
          ..add(UnitInstance(
            id: 'garen_1',
            championId: 's1_garen',
            starLevel: 1,
            boardRow: 5,
            boardCol: 3,
          ));

        await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull, reason: 'Overflow at $size');
        // Garen has Noble (Quý Tộc) and Knight (Hiệp Sĩ) -> visible directly on TraitRail!
        expect(
          find.descendant(
            of: find.byType(TraitRail),
            matching: find.text('Quý Tộc'),
          ),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: find.byType(TraitRail),
            matching: find.text('Hiệp Sĩ'),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('tapping a unit on board opens champion detail dialog immediately', (tester) async {
      const size = Size(960, 540);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final set1 = _loadSet('set_01_classic.json');
      final gc = GameController.newMatch(set1, tacticianId: 'pengu');
      gc.finishCarouselNow();
      gc.human.units
        ..clear()
        ..add(UnitInstance(
          id: 'garen_tap',
          championId: 's1_garen',
          starLevel: 1,
          itemIds: ['sword'],
          boardRow: 5,
          boardCol: 3,
        ));

      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 100));

      final boardFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter.runtimeType.toString() == 'BoardPainter',
      );
      final boardRect = tester.getRect(boardFinder);
      final layout = HexGrid.computeLayout(boardRect.size);
      final unitPos = boardRect.topLeft + layout.centerOf(5, 3);

      await tester.tapAt(unitPos);
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 200));

      expect(gc.selectedUnitId, isNull);
      expect(find.textContaining('Garen'), findsWidgets);
      expect(find.text('Tháo hết đồ'), findsOneWidget);

      // Free unequip directly inside dialog!
      await tester.tap(find.text('Tháo hết đồ'));
      await tester.pump();
      expect(gc.human.findUnitById('garen_tap')!.itemIds, isEmpty);
      expect(gc.human.itemBag, contains('sword'));
    });

    testWidgets('dragging a unit from board to bench moves it to bench slot', (tester) async {
      const size = Size(960, 540);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final set1 = _loadSet('set_01_classic.json');
      final gc = GameController.newMatch(set1, tacticianId: 'pengu');
      gc.finishCarouselNow();
      gc.human.units
        ..clear()
        ..add(UnitInstance(
          id: 'garen_drag',
          championId: 's1_garen',
          starLevel: 1,
          boardRow: 5,
          boardCol: 3,
        ));

      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 100));

      final boardFinder = find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter.runtimeType.toString() == 'BoardPainter',
      );
      final boardRect = tester.getRect(boardFinder);
      final layout = HexGrid.computeLayout(
        boardRect.size,
        leftSafe: 78,
        rightSafe: 64,
        topSafe: 34,
        bottomSafe: 68,
      );
      final start = boardRect.topLeft + layout.centerOf(5, 3);
      // Raised bench row now floats cleanly above the bottom edge of the full-screen arena
      final end = tester.getCenter(find.byKey(const Key('raised_bench_row')));

      final gesture = await tester.startGesture(start);
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveTo(Offset.lerp(start, end, 0.5)!);
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.moveTo(end);
      await tester.pump(const Duration(milliseconds: 40));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 80));

      final moved = gc.human.findUnitById('garen_drag')!;
      expect(moved.isOnBench, isTrue);
      expect(moved.isOnBoard, isFalse);
    });

    testWidgets('showItemRecipesDialog displays exact season Spatula emblem trait', (tester) async {
      final set1 = _loadSet('set_01_classic.json');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showItemRecipesDialog(ctx, set: set1),
                child: const Text('OPEN_RECIPES'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('OPEN_RECIPES'));
      await tester.pumpAndSettle();

      // Tap Spatula chip ('Xẻng')
      await tester.tap(find.text('Xẻng'));
      await tester.pumpAndSettle();

      final listScroll = find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(find.text('Ấn Sát Thủ'), 120, scrollable: listScroll);
      expect(find.text('Ấn Sát Thủ'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Ấn Hiệp Sĩ'), 120, scrollable: listScroll);
      expect(find.text('Ấn Hiệp Sĩ'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('Ấn Yordle'), 120, scrollable: listScroll);
      expect(find.text('Ấn Yordle'), findsOneWidget);
    });
  });
}
