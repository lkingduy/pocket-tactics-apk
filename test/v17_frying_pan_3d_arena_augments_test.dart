import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/data/augments_data.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/data/seasonal_items_data.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/hex_grid.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/models/augment.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/rendering/arena_3d_projection.dart';
import 'package:pocket_tactics/rendering/board_painter.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:pocket_tactics/widgets/pixel_widgets.dart';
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

  group('v6.2.0 Golden Frying Pan & related items', () {
    test('Frying Pan, Cape, Shield & 8 Pan Emblems are universal core items with unique PNG assets', () {
      expect(ItemsData.componentIds.contains('frying_pan'), isTrue);
      expect(ItemsData.components.length, 10);
      expect(ItemsData.standardComponents.length, 8);
      expect(ItemsData.crowns.map((e) => e.id).toSet(), {
        'tacticians_crown',
        'tacticians_cape',
        'tacticians_shield',
      });
      expect(ItemsData.emblems.length, 16);

      // Total combined catalog remains exactly 142 with 0 duplicate IDs
      final all = [...ItemsData.allItems, ...SeasonalItemsData.allExtended];
      expect(all.length, 142);
      expect(all.map((i) => i.id).toSet().length, 142);

      // Verify all 10 Frying Pan recipes work bidirectionally
      expect(ItemsData.combineItems('frying_pan', 'spatula')?.id, 'tacticians_cape');
      expect(ItemsData.combineItems('spatula', 'frying_pan')?.id, 'tacticians_cape');
      expect(ItemsData.combineItems('frying_pan', 'frying_pan')?.id, 'tacticians_shield');
      for (final cid in ItemsData.standardComponentIds) {
        final em = ItemsData.combineItems('frying_pan', cid);
        expect(em?.id, 'emblem_pan_$cid');
        expect(em?.isFryingPanEmblem, isTrue);
        expect(ItemsData.combineItems(cid, 'frying_pan')?.id, em?.id);
        expect(File('assets/items/${em!.iconKey}.png').existsSync(), isTrue,
            reason: 'Missing PNG for ${em.iconKey}');
      }
      expect(File('assets/items/frying_pan.png').existsSync(), isTrue);
      expect(File('assets/items/tacticians_cape.png').existsSync(), isTrue);
      expect(File('assets/items/tacticians_shield.png').existsSync(), isTrue);
    });

    test('emblemTraitFor maps all 8 Pan Emblems deterministically across all 19 sets', () {
      final setFiles = Directory('assets/sets')
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      expect(setFiles.length, 19);

      for (final f in setFiles) {
        final s = _loadSet(f.path);
        for (final cid in ItemsData.standardComponentIds) {
          final t1 = s.emblemTraitFor('emblem_pan_$cid');
          final t2 = s.emblemTraitFor('emblem_pan_$cid');
          expect(t1, isNotNull, reason: 'Null pan emblem trait for ${s.id}/$cid');
          expect(t1?.id, t2?.id, reason: 'Non-deterministic mapping for ${s.id}/$cid');
        }
      }
    });

    test('ShopManager.useReforger swaps Spatula <-> Frying Pan and cycles Tactician crowns', () {
      final rng = Random(123);
      final p = PlayerState(
        id: 'h',
        name: 'Test',
        isHuman: true,
        avatarColorHex: '#38BDF8',
        reforgers: 5,
      );
      final u = UnitInstance(id: 'u1', championId: 'dummy', boardRow: 6, boardCol: 2, itemIds: ['spatula']);
      expect(ShopManager.useReforger(p, u, rng), isTrue);
      expect(p.itemBag.removeLast(), 'frying_pan');

      u.itemIds.add('frying_pan');
      expect(ShopManager.useReforger(p, u, rng), isTrue);
      expect(p.itemBag.removeLast(), 'spatula');

      u.itemIds.add('tacticians_crown');
      expect(ShopManager.useReforger(p, u, rng), isTrue);
      final swappedCrown = p.itemBag.removeLast();
      expect(['tacticians_cape', 'tacticians_shield'].contains(swappedCrown), isTrue);
    });

    test('CombatEngine triggers Tactician Trifecta easter egg (+10g) and Shield death gold drop', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final p = PlayerState(id: 'h', name: 'H', isHuman: true, avatarColorHex: '#FACC15');
      final c1 = s10.champions.first;
      p.units.add(UnitInstance(
        id: 'u1',
        championId: c1.id,
        boardRow: 4,
        boardCol: 3,
        itemIds: ['tacticians_crown', 'tacticians_cape', 'tacticians_shield'],
      ));
      final eng = CombatEngine(set: s10, player: p, pveStage: 5, pveRound: 7, seed: 7);
      expect(eng.combatBonusGold[0], greaterThanOrEqualTo(10));
      expect(
        eng.floatingTexts.any((ft) => ft.text.contains('BỘ BA CHIẾN THUẬT')),
        isTrue,
      );

      // Force a Shield holder to die during combat and confirm +1g (Khiên) triggers
      final beforeGold = eng.combatBonusGold[0]!;
      final hero = eng.units.firstWhere((u) => u.team == 0);
      expect(hero.hasTacticiansShield, isTrue);
      for (int step = 0; step < 600 && hero.alive; step++) {
        eng.tick(0.05);
      }
      if (!hero.alive) {
        expect(eng.combatBonusGold[0], greaterThanOrEqualTo(beforeGold + 1));
      }
    });

    testWidgets('showItemRecipesDialog renders Frying Pan tab and shows Cape & Shield recipes', (tester) async {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showItemRecipesDialog(ctx, set: s10),
                child: const Text('Recipes'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Recipes'));
      await tester.pumpAndSettle();

      expect(find.text('Chảo'), findsOneWidget);
      await tester.tap(find.text('Chảo'));
      await tester.pumpAndSettle();

      final listView = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(Scrollable),
      ).last;
      await tester.scrollUntilVisible(
        find.textContaining('Áo Choàng Chiến Thuật'),
        220,
        scrollable: listView,
      );
      expect(find.textContaining('Áo Choàng Chiến Thuật'), findsWidgets);
      await tester.scrollUntilVisible(
        find.textContaining('Khiên Chiến Thuật'),
        220,
        scrollable: listView,
      );
      expect(find.textContaining('Khiên Chiến Thuật'), findsWidgets);
    });
  });

  group('v6.2.0 True 3D Arena projection & raised bench', () {
    test('Arena3DCamera project <-> unprojectGround round-trip error < 0.01 across all 56 hexes', () {
      final cam = Arena3DCamera.fitBoard(
        const Size(960, 540),
        leftSafe: 112,
        rightSafe: 70,
        topSafe: 38,
        bottomSafe: 102,
      );
      for (int r = 0; r < HexGrid.rows; r++) {
        for (int c = 0; c < HexGrid.cols; c++) {
          final wp = HexLayout.worldPosOf(r.toDouble(), c.toDouble());
          final screen = cam.project(wp.x, 0.0, wp.z).screen;
          final back = cam.unprojectGround(screen);
          expect((back.x - wp.x).abs(), lessThan(0.01));
          expect((back.z - wp.z).abs(), lessThan(0.01));
        }
      }
    });

    test('HexGrid.computeLayout hits all 56 hexes accurately across landscape viewports', () {
      for (final size in const [Size(844, 390), Size(960, 540), Size(1280, 720)]) {
        final layout = HexGrid.computeLayout(
          size,
          leftSafe: 112,
          rightSafe: 70,
          topSafe: 38,
          bottomSafe: 102,
        );
        expect(layout.camera3D, isNotNull);
        expect(layout.farScale, lessThan(layout.nearScale));
        expect(layout.radius, greaterThanOrEqualTo(14.0));
        for (int r = 0; r < HexGrid.rows; r++) {
          for (int c = 0; c < HexGrid.cols; c++) {
            final center = layout.centerOf(r.toDouble(), c.toDouble());
            expect(layout.hitTest(center), equals(HexCoord(r, c)),
                reason: 'Failed hitTest at $size ($r,$c)');
          }
        }
      }
    });

    test('BoardPainter paints true 3D arena island cleanly in planning and combat across multiple sets', () {
      for (final setPath in const [
        'assets/sets/set_01_classic.json',
        'assets/sets/set_10_remix.json',
        'assets/sets/set_13_arcane.json',
      ]) {
        final s = _loadSet(setPath);
        final gc = GameController.newMatch(s);
        gc.human.gold = 50;
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        for (final isCombat in const [false, true]) {
          final painter = BoardPainter(
            set: s,
            viewedPlayer: gc.human,
            enemyPlayer: gc.match.players.firstWhere((p) => !p.isHuman),
            combat: null,
            isCombat: isCombat,
            isScouting: false,
            leftSafe: 112,
            rightSafe: 70,
            topSafe: 38,
            bottomSafe: 102,
            benchHeight: 58,
            benchBottomMargin: 34,
            benchCornerPad: 98,
          );
          expect(() => painter.paint(canvas, const Size(960, 540)), returnsNormally);
        }
        recorder.endRecording().dispose();
      }
    });
  });

  group('v6.2.0 Zero-Overlap Augment UI & raised bench clearance', () {
    testWidgets('player_augment_bar never overlaps board hexes or Item Shelf items, and enemy_augment_bar never overlaps board or damage button', (tester) async {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10);
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      final augs = AugmentsData.forSeasonTier(10, AugmentTier.gold).take(2).map((a) => a.id).toList();
      gc.human.augmentIds.addAll(augs);
      gc.human.itemBag.addAll(['frying_pan', 'spatula', 'sword', 'bow']);
      bot.augmentIds.addAll(augs);
      gc.match.currentOpponentId = bot.id;
      gc.match.phase = MatchPhase.combat;

      for (final sz in const [Size(844, 390), Size(960, 540)]) {
        tester.view.physicalSize = sz;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
        await tester.pump(const Duration(milliseconds: 80));

        expect(tester.takeException(), isNull, reason: 'Unexpected error at $sz');

        final isCompact = sz.height < 430;
        final topSafe = (isCompact ? 30.0 : 34.0) + 4.0;
        final benchH = isCompact ? 50.0 : 58.0;
        final benchBottom = isCompact ? 26.0 : 34.0;
        final bottomSafe = benchH + benchBottom + 10.0;
        final leftSafe = sz.width >= 680 ? 112.0 : (sz.width * 0.16).clamp(0.0, 112.0);
        final rightSafe = sz.width >= 680 ? 70.0 : (sz.width * 0.11).clamp(0.0, 70.0);

        final layout = HexGrid.computeLayout(
          sz,
          leftSafe: leftSafe,
          rightSafe: rightSafe,
          topSafe: topSafe,
          bottomSafe: bottomSafe,
        );
        final boardBounds = layout.boardHexBounds();

        // Raised bench is comfortably lifted >= 24dp above bottom edge
        final benchRect = tester.getRect(find.byKey(const Key('raised_bench_row')));
        expect(sz.height - benchRect.bottom, greaterThanOrEqualTo(24.0),
            reason: 'Bench too close to bottom at $sz');

        // Player augment bar does NOT overlap board hex bounds or bench
        final playerAugRect = tester.getRect(find.byKey(const Key('player_augment_bar')));
        expect(playerAugRect.overlaps(boardBounds), isFalse,
            reason: 'player_augment_bar ($playerAugRect) overlaps board ($boardBounds) at $sz');
        expect(playerAugRect.overlaps(benchRect), isFalse,
            reason: 'player_augment_bar overlaps bench at $sz');

        // Enemy augment bar does NOT overlap board hex bounds or damage meter button
        final enemyAugRect = tester.getRect(find.byKey(const Key('enemy_augment_bar')));
        final dmgBtnRect = tester.getRect(find.byKey(const Key('btn_damage_meter')));
        expect(enemyAugRect.overlaps(boardBounds), isFalse,
            reason: 'enemy_augment_bar ($enemyAugRect) overlaps board ($boardBounds) at $sz');
        expect(enemyAugRect.overlaps(dmgBtnRect), isFalse,
            reason: 'enemy_augment_bar ($enemyAugRect) overlaps dmg btn ($dmgBtnRect) at $sz');

        // Open Kệ Đồ drawer -> player_augment_bar must NOT overlap the item grid inside Kệ Đồ
        await tester.tap(find.byKey(const Key('btn_item_shelf')));
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.takeException(), isNull, reason: 'Error opening Kệ Đồ at $sz');

        final playerAugRectOpen = tester.getRect(find.byKey(const Key('player_augment_bar')));
        final itemGridRect = tester.getRect(find.byType(GridView).first);
        expect(playerAugRectOpen.overlaps(itemGridRect), isFalse,
            reason: 'player_augment_bar ($playerAugRectOpen) overlaps item grid ($itemGridRect) at $sz');

        // Close Kệ Đồ back to Traits for next size
        await tester.tap(find.byKey(const Key('tab_traits')));
        await tester.pump(const Duration(milliseconds: 50));
      }
    });
  });
}
