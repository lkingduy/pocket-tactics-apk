import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/engine/carousel_engine.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/hex_grid.dart';
import 'package:pocket_tactics/models/loot_orb.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/tactician.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/rendering/board_painter.dart';
import 'package:pocket_tactics/rendering/carousel_painter.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:pocket_tactics/screens/home_screen.dart';
import 'package:pocket_tactics/screens/season_select_screen.dart';
import 'package:pocket_tactics/services/set_repository.dart';
import 'package:pocket_tactics/widgets/game/champion_card.dart';
import 'package:pocket_tactics/widgets/pixel_widgets.dart';

SetDefinition _loadSet(String filename) => SetDefinition.fromJson(
      jsonDecode(File('assets/sets/$filename').readAsStringSync())
          as Map<String, dynamic>,
    );

List<SetDefinition> _loadAllSets() => [
      for (final path in SetRepository.bundledSetAssets)
        _loadSet(path.split('/').last),
    ];

void main() {
  group('v5.1.0 Full 2.5D HexLayout geometry & hitTest accuracy', () {
    test('perspective deepens properly and all 56 hexes hitTest accurately across landscape sizes', () {
      for (final size in const [
        Size(844, 390),
        Size(960, 540),
        Size(640, 320),
        Size(1280, 720),
      ]) {
        final layout = HexGrid.computeLayout(size);
        expect(layout.tiltY, closeTo(0.68, 0.001));
        expect(layout.farScale, lessThan(layout.nearScale));
        expect(layout.perspectiveScaleAt(7), greaterThan(layout.perspectiveScaleAt(0)));
        expect(layout.centerOf(7, 3).dy, greaterThan(layout.centerOf(0, 3).dy));

        // Verify new 2.5D deck walls, plinth corners, and hex vertices produce valid geometry
        expect(layout.hexVerticesAt(4, 3).length, 6);
        expect(layout.outerPlinthCorners().length, 4);
        expect(layout.boardDeckFrontWallPath().getBounds().height, greaterThan(10));
        expect(layout.boardDeckLeftWallPath().getBounds().width, greaterThan(5));
        expect(layout.boardDeckRightWallPath().getBounds().width, greaterThan(5));
        expect(layout.hexExtrusionFaces(4, 3, thickness: 8.0).length, 3);

        for (int r = 0; r < HexGrid.rows; r++) {
          for (int c = 0; c < HexGrid.cols; c++) {
            final pt = layout.centerOf(r.toDouble(), c.toDouble());
            expect(
              layout.hitTest(pt),
              HexCoord(r, c),
              reason: 'Failed hitTest at ($r,$c) for $size',
            );
          }
        }
      }
    });
  });

  group('v5.1.0 BoardPainter & CarouselPainter 2.5D canvas smoke tests', () {
    test('BoardPainter paints planning, PvP combat, PvE combat, tacticians, and loot orbs without throwing', () {
      final s1 = _loadSet('set_01_classic.json');
      final p0 = PlayerState(
        id: 'p0',
        name: 'Player',
        isHuman: true,
        avatarColorHex: '#38BDF8',
        gold: 50,
        units: [
          UnitInstance(id: 'u1', championId: s1.champions.first.id, starLevel: 3, boardRow: 5, boardCol: 2, itemIds: const ['guinsoo', 'infinity_edge']),
          UnitInstance(id: 'u2', championId: s1.champions.last.id, starLevel: 4, boardRow: 6, boardCol: 4, isChosen: true),
        ],
      );
      final p1 = PlayerState(
        id: 'p1',
        name: 'Enemy',
        isHuman: false,
        avatarColorHex: '#EF4444',
        units: [
          UnitInstance(id: 'e1', championId: s1.champions.first.id, starLevel: 2, boardRow: 4, boardCol: 3),
        ],
      );
      final combat = CombatEngine(set: s1, player: p0, enemyPlayer: p1, seed: 42);
      final pveCombat = CombatEngine(set: s1, player: p0, pveStage: 3, pveRound: 7, seed: 7);
      final humanTact = TacticianEntity(playerId: 'p0', name: 'P', tacticianId: 'pengu', x: 0.25, y: 0.85, displayHp: 100, maxHp: 100);
      final enemyTact = TacticianEntity(playerId: 'p1', name: 'E', tacticianId: 'chonc', x: 0.75, y: 0.15, displayHp: 90, maxHp: 100);
      final orbs = [
        LootOrb(id: 'o1', x: 0.3, y: 0.7, tier: OrbTier.gold),
        LootOrb(id: 'o2', x: 0.6, y: 0.65, tier: OrbTier.prismatic),
      ];

      for (final mode in ['planning', 'pvp', 'pve']) {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        final painter = BoardPainter(
          set: s1,
          viewedPlayer: p0,
          enemyPlayer: p1,
          combat: mode == 'pvp' ? combat : (mode == 'pve' ? pveCombat : null),
          isCombat: mode != 'planning',
          isScouting: false,
          hoverHex: const HexCoord(5, 3),
          cursorHex: const HexCoord(6, 2),
          humanTactician: humanTact,
          enemyTactician: enemyTact,
          lootOrbs: orbs,
          tapRipples: [TacticianTapRipple(x: 0.5, y: 0.7)],
          animTime: 1.25,
        );
        painter.paint(canvas, const Size(844, 340));
        final pic = recorder.endRecording();
        pic.dispose();
      }
    });

    test('CarouselPainter paints 2-tier rotating dais, barriers, and actors without throwing', () {
      final s1 = _loadSet('set_01_classic.json');
      final players = [
        PlayerState(id: 'p0', name: 'You', isHuman: true, avatarColorHex: '#FACC15'),
        PlayerState(id: 'p1', name: 'Bot1', isHuman: false, avatarColorHex: '#38BDF8'),
      ];
      final engine = CarouselEngine.create(
        stage: 2,
        round: 4,
        set: s1,
        players: players,
        rng: math.Random(1),
      );
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      final painter = CarouselPainter(set: s1, state: engine.state, animTime: 2.0);
      painter.paint(canvas, const Size(844, 340));
      final pic = recorder.endRecording();
      pic.dispose();
    });
  });

  group('v5.1.0 Main-screen ascending champion sort across all 19 sets', () {
    test('HomeScreen.sortedPreviewChampions and SeasonSelectScreen.sortedChampionsAscending are strictly non-decreasing by cost', () {
      final sets = _loadAllSets();
      expect(sets.length, 19);

      for (final s in sets) {
        final preview = HomeScreen.sortedPreviewChampions(s.champions, count: 5);
        expect(preview.length, lessThanOrEqualTo(5));
        expect(preview.length, greaterThan(0));
        for (int i = 1; i < preview.length; i++) {
          expect(
            preview[i].cost >= preview[i - 1].cost,
            isTrue,
            reason: 'HomeScreen preview unsorted in ${s.id}: ${preview.map((c) => c.cost).toList()}',
          );
        }

        final sorted = SeasonSelectScreen.sortedChampionsAscending(s.champions);
        expect(sorted.length, s.champions.length);
        for (int i = 1; i < sorted.length; i++) {
          final cmpCost = sorted[i].cost.compareTo(sorted[i - 1].cost);
          expect(
            cmpCost >= 0,
            isTrue,
            reason: 'SeasonSelectScreen unsorted in ${s.id} at index $i',
          );
          if (cmpCost == 0) {
            expect(sorted[i].name.compareTo(sorted[i - 1].name) >= 0, isTrue);
          }
        }
      }
    });
  });

  group('v5.1.0 2.5D UI widgets & layout overflow checks', () {
    testWidgets('PixelButton 2.5D tap callback fires cleanly', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: PixelButton(
                label: 'CHIẾN!',
                icon: Icons.play_arrow,
                onPressed: () => tapped = true,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('CHIẾN!'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });

    testWidgets('ChampionShopCard renders cleanly in 2.5D without overflow', (tester) async {
      final s1 = _loadSet('set_01_classic.json');
      final champ = s1.champions.first;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 112,
              height: 82,
              child: ChampionShopCard(
                champion: champ,
                set: s1,
                cost: champ.cost,
                canAfford: true,
                isFocused: false,
                isChosen: false,
                mergeStar: 2,
                onTap: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text(champ.name), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SeasonSelectScreen displays unsorted Set 19 champions strictly ascending with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(960, 540);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final s19 = _loadSet('set_19_prismatic.json');
      final expectedFirst = SeasonSelectScreen.sortedChampionsAscending(s19.champions).first;

      await tester.pumpWidget(
        MaterialApp(
          home: SeasonSelectScreen(
            initialSets: [s19],
            onSetsChanged: () async {},
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(expectedFirst.name), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('GameScreen 2.5D layout renders cleanly at 844x390 and 960x540', (tester) async {
      final s1 = _loadSet('set_01_classic.json');
      final gc = GameController.newMatch(s1);
      gc.finishCarouselNow();
      for (final sz in const [Size(844, 390), Size(960, 540)]) {
        tester.view.physicalSize = sz;
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpWidget(
          MaterialApp(home: GameScreen(controller: gc)),
        );
        await tester.pump(const Duration(milliseconds: 60));
        expect(find.byKey(const Key('btn_buy_xp')), findsOneWidget);
        expect(find.byKey(const Key('btn_reroll_shop')), findsOneWidget);
        expect(find.byKey(const Key('btn_start_combat')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    });
  });
}
