import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/input/gamepad_handler.dart';
import 'package:pocket_tactics/models/combat_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:pocket_tactics/widgets/game/board_camera.dart';
import 'package:pocket_tactics/widgets/game/trait_detail_dialog.dart';

SetDefinition _loadSet1() {
  final raw = File('assets/sets/set_01_classic.json').readAsStringSync();
  return SetDefinition.fromJson(jsonDecode(raw) as Map<String, dynamic>);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BoardCamera', () {
    test('screenToBoard and boardToScreen are inverses', () {
      final cam = BoardCamera(scale: 1.8, offset: const Offset(-120, -45));
      const p = Offset(340, 210);
      final board = cam.screenToBoard(p);
      final back = cam.boardToScreen(board);
      expect((back - p).distance, lessThan(0.001));
    });

    test('zoomAt keeps focal point anchored in board coordinates', () {
      final cam = BoardCamera();
      const vp = Size(800, 400);
      const focal = Offset(500, 220);
      final before = cam.screenToBoard(focal);
      cam.zoomAt(2.0, focal, vp);
      final after = cam.screenToBoard(focal);
      expect((after - before).distance, lessThan(0.01));
    });

    test('clamp keeps scale in bounds and centers when zoomed out', () {
      final cam = BoardCamera();
      const vp = Size(800, 400);
      cam.zoomAt(99.0, const Offset(400, 200), vp);
      expect(cam.scale, BoardCamera.maxScale);

      cam.zoomAt(0.1, const Offset(400, 200), vp);
      expect(cam.scale, BoardCamera.minScale);
      expect(cam.offset.dx, closeTo((800 - 800 * BoardCamera.minScale) / 2, 0.01));
      expect(cam.offset.dy, closeTo((400 - 400 * BoardCamera.minScale) / 2, 0.01));

      cam.reset();
      expect(cam.isDefault, isTrue);
    });
  });

  group('Gamepad zoom bindings', () {
    test('maps R2/L2 and +/-/0 to camera actions', () {
      expect(
        GamepadHandler.mapKeyEvent(
          const KeyDownEvent(
            physicalKey: PhysicalKeyboardKey.equal,
            logicalKey: LogicalKeyboardKey.equal,
            timeStamp: Duration.zero,
          ),
        ),
        GameInputAction.zoomIn,
      );
      expect(
        GamepadHandler.mapKeyEvent(
          const KeyDownEvent(
            physicalKey: PhysicalKeyboardKey.minus,
            logicalKey: LogicalKeyboardKey.minus,
            timeStamp: Duration.zero,
          ),
        ),
        GameInputAction.zoomOut,
      );
      expect(
        GamepadHandler.mapKeyEvent(
          const KeyDownEvent(
            physicalKey: PhysicalKeyboardKey.digit0,
            logicalKey: LogicalKeyboardKey.digit0,
            timeStamp: Duration.zero,
          ),
        ),
        GameInputAction.resetCamera,
      );
    });
  });

  group('Combat unit animation states', () {
    test('units transition through active states and deathProgress advances', () {
      final set = _loadSet1();
      final p0 = PlayerState(
        id: 'p0',
        name: 'P0',
        isHuman: true,
        avatarColorHex: '#FFFFFF',
        units: [
          UnitInstance(
            id: 'u0',
            championId: 's1_garen',
            starLevel: 3,
            boardRow: 4,
            boardCol: 3,
            itemIds: const ['infinity_edge'],
          ),
        ],
      );
      final p1 = PlayerState(
        id: 'p1',
        name: 'P1',
        isHuman: false,
        avatarColorHex: '#EF4444',
        units: [
          UnitInstance(id: 'u1', championId: 's1_fiora', starLevel: 1, boardRow: 4, boardCol: 3),
        ],
      );

      final engine = CombatEngine(set: set, player: p0, enemyPlayer: p1, seed: 42);
      final seenStates = <UnitAnimState>{};
      for (int i = 0; i < 1200 && !engine.finished; i++) {
        engine.tick(1 / 30);
        for (final u in engine.units) {
          seenStates.add(u.animState);
        }
      }
      // Step a bit further so death animation progresses even after combat finishes
      engine.tick(0.3);
      expect(seenStates.contains(UnitAnimState.attack), isTrue);
      final dead = engine.units.where((u) => !u.alive).toList();
      expect(dead, isNotEmpty);
      expect(dead.first.animState, UnitAnimState.death);
      expect(dead.first.deathProgress, greaterThan(0.0));
    });
  });

  group('Set 1 trait icons & v4 sprites', () {
    test('all 24 Set 1 trait icons exist on disk', () {
      final set = _loadSet1();
      expect(set.traits.length, 24);
      for (final t in set.traits) {
        final f = File('assets/traits/${t.id}.png');
        expect(f.existsSync(), isTrue, reason: 'Missing trait icon: ${f.path}');
      }
    });

    test('upgraded hero sprites and portraits are registered as TFT medallions in manifest', () {
      final m = jsonDecode(File('assets/art_manifest.json').readAsStringSync())
          as Map<String, dynamic>;
      for (final id in const ['s1_jinx', 's1_ahri', 's1_yasuo', 's1_garen']) {
        final entry = m[id] as Map<String, dynamic>;
        expect(entry['chibi'], contains('tft_'));
        expect(File(entry['chibi'] as String).existsSync(), isTrue);
        expect(File(entry['portrait'] as String).existsSync(), isTrue);
      }
    });
  });

  group('Trait detail dialog & GameScreen layout', () {
    testWidgets('showTraitDetailDialog lists all champions belonging to trait', (tester) async {
      final set = _loadSet1();
      final noble = set.getTrait('noble')!;
      final player = PlayerState(
        id: 'human',
        name: 'You',
        isHuman: true,
        avatarColorHex: '#FACC15',
        units: [
          UnitInstance(id: 'g1', championId: 's1_garen', boardRow: 4, boardCol: 2),
        ],
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showTraitDetailDialog(
                  context: ctx,
                  set: set,
                  trait: noble,
                  player: player,
                ),
                child: const Text('OPEN_TRAIT'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN_TRAIT'));
      await tester.pumpAndSettle();

      // Noble in Set 1 has Fiora, Garen, Vayne, Lucian, Leona, Kayle
      expect(find.text('Garen'), findsOneWidget);
      expect(find.text('Fiora'), findsOneWidget);
      expect(find.text('Vayne'), findsOneWidget);
      expect(find.text('Lucian'), findsOneWidget);
      expect(find.text('Leona'), findsOneWidget);
      expect(find.text('Kayle'), findsOneWidget);
      // Owned Garen shows a checkmark icon
      expect(find.byIcon(Icons.check), findsOneWidget);
    });

    testWidgets('GameScreen renders cleanly without overflow on phone and Retroid sizes', (tester) async {
      final set = _loadSet1();
      for (final size in const [Size(844, 390), Size(960, 540)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final gc = GameController.newMatch(set, tacticianId: 'pengu');
        gc.finishCarouselNow();

        await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull, reason: 'Overflow or error at $size');
        expect(find.text('CHIẾN!'), findsOneWidget);
      }
    });
  });
}
