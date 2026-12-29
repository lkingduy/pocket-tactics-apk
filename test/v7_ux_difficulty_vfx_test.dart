import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/models/combat_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet1() => SetDefinition.fromJson(
      jsonDecode(File('assets/sets/set_01_classic.json').readAsStringSync())
          as Map<String, dynamic>,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('v4.3.0 UX layout: bigger buttons, right-side Buy XP & Reroll, dual-team Damage Meter', () {
    testWidgets('renders cleanly with large separated buttons at 844x390 and 960x540', (tester) async {
      final s1 = _loadSet1();
      for (final size in const [Size(844, 390), Size(960, 540)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final gc = GameController.newMatch(s1, tacticianId: 'pengu');
        gc.finishCarouselNow();

        await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
        await tester.pump(const Duration(milliseconds: 100));

        expect(tester.takeException(), isNull, reason: 'Overflow at $size');

        // 1. Merged left Item Shelf tab & right Damage Meter button are easy to tap
        final itemBtn = tester.getRect(find.byKey(const Key('btn_item_shelf')));
        final dmgBtn = tester.getRect(find.byKey(const Key('btn_damage_meter')));
        expect(itemBtn.right, lessThan(size.width * 0.35),
            reason: 'Kệ Đồ tab must live on the left merged rail at $size');
        expect(dmgBtn.left, greaterThan(size.width * 0.65),
            reason: 'Sát Thương button must stay on the right rail at $size');
        expect(dmgBtn.width, greaterThanOrEqualTo(56));
        expect(dmgBtn.height, greaterThanOrEqualTo(44));

        // 2. Swapped circular corner medallions: Buy XP bottom-left, CHIẾN! bottom-right, Đổi lại cleanly above CHIẾN!
        final xpRect = tester.getRect(find.byKey(const Key('btn_buy_xp')));
        final rollRect = tester.getRect(find.byKey(const Key('btn_reroll_shop')));
        final fightRect = tester.getRect(find.byKey(const Key('btn_start_combat')));
        expect(xpRect.right, lessThan(size.width * 0.5),
            reason: 'Mua KN medallion must be on the bottom-left at $size');
        expect(rollRect.left, greaterThan(size.width * 0.5),
            reason: 'Đổi lại medallion must be on the right side at $size');
        expect(fightRect.left, greaterThan(size.width * 0.5),
            reason: 'CHIẾN! medallion must be on the bottom-right at $size');
        expect(fightRect.width, closeTo(fightRect.height, 0.5),
            reason: 'CHIẾN! button must be circular at $size');
        expect(xpRect.height, greaterThanOrEqualTo(64));
        expect(rollRect.height, greaterThanOrEqualTo(64));
        expect(fightRect.height, greaterThanOrEqualTo(64));
        expect(fightRect.top - rollRect.bottom, greaterThanOrEqualTo(6),
            reason: 'Đổi lại must sit cleanly above CHIẾN! with a clear gap');
      }
    });

    testWidgets('Damage Meter displays BOTH player and opponent damage and filters accurately', (tester) async {
      const size = Size(960, 540);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final s1 = _loadSet1();
      final gc = GameController.newMatch(s1, tacticianId: 'pengu');
      gc.finishCarouselNow();
      gc.lastDamageMeter = const [
        DamageMeterEntry(
          unitId: 'p0_u1',
          championId: 's1_garen',
          name: 'GarenTa',
          team: 0,
          starLevel: 2,
          physDamage: 420,
          magicDamage: 180,
          trueDamage: 0,
          blocked: 250,
          healed: 50,
        ),
        DamageMeterEntry(
          unitId: 'p1_u1',
          championId: 's1_darius',
          name: 'DariusDich',
          team: 1,
          starLevel: 2,
          physDamage: 300,
          magicDamage: 0,
          trueDamage: 150,
          blocked: 120,
          healed: 80,
        ),
      ];

      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 100));

      // Open Damage Meter
      await tester.tap(find.byKey(const Key('btn_damage_meter')));
      await tester.pump(const Duration(milliseconds: 120));
      expect(tester.takeException(), isNull);

      // Default 'Cả 2' shows BOTH teams!
      expect(find.text('GarenTa'), findsOneWidget);
      expect(find.text('DariusDich'), findsOneWidget);

      // Switch to 'Đối phương' -> only enemy visible
      await tester.tap(find.byKey(const Key('dmg_tab_enemy')));
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('GarenTa'), findsNothing);
      expect(find.text('DariusDich'), findsOneWidget);

      // Switch to 'Đội mình' -> only player visible
      await tester.tap(find.byKey(const Key('dmg_tab_player')));
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('GarenTa'), findsOneWidget);
      expect(find.text('DariusDich'), findsNothing);
    });
  });

  group('v4.3.0 Difficulty combat scaling & AAA VFX/particles', () {
    test('Challenger boosts enemy PvP bot stats over Bronze while PvE remains 100% invariant', () {
      final s1 = _loadSet1();
      final human = PlayerState(
        id: 'p_h',
        name: 'Human',
        isHuman: true,
        avatarColorHex: '#FACC15',
        units: [UnitInstance(id: 'h1', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3)],
      );
      final bot = PlayerState(
        id: 'p_b',
        name: 'Bot',
        isHuman: false,
        avatarColorHex: '#EF4444',
        units: [UnitInstance(id: 'b1', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3)],
      );

      final bronzePvP = CombatEngine(set: s1, player: human, enemyPlayer: bot, rankTier: RankTier.bronze, seed: 1);
      final chalPvP = CombatEngine(set: s1, player: human, enemyPlayer: bot, rankTier: RankTier.challenger, seed: 1);
      final bronzeHuman = bronzePvP.units.firstWhere((u) => u.team == 0);
      final chalHuman = chalPvP.units.firstWhere((u) => u.team == 0);
      expect(chalHuman.maxHp, equals(bronzeHuman.maxHp));
      expect(chalHuman.ad, equals(bronzeHuman.ad));

      final bronzeEnemy = bronzePvP.units.firstWhere((u) => u.team == 1);
      final chalEnemy = chalPvP.units.firstWhere((u) => u.team == 1);
      final pBronze = RankBotProfile.forRank(RankTier.bronze, 5);
      final pChal = RankBotProfile.forRank(RankTier.challenger, 0);
      final expectedRatio =
          (1.0 + pChal.botStatBuffPct) / (1.0 + pBronze.botStatBuffPct);
      expect(chalEnemy.maxHp / bronzeEnemy.maxHp, closeTo(expectedRatio, 0.005));
      expect(chalEnemy.ad / bronzeEnemy.ad, closeTo(expectedRatio, 0.005));

      final bronzePvE = CombatEngine(set: s1, player: human, pveStage: 3, pveRound: 7, rankTier: RankTier.bronze, seed: 1);
      final chalPvE = CombatEngine(set: s1, player: human, pveStage: 3, pveRound: 7, rankTier: RankTier.challenger, seed: 1);
      final bronzePveUnit = bronzePvE.units.firstWhere((u) => u.isPvE);
      final chalPveUnit = chalPvE.units.firstWhere((u) => u.isPvE);
      expect(chalPveUnit.maxHp, equals(bronzePveUnit.maxHp));
      expect(chalPveUnit.ad, equals(bronzePveUnit.ad));
      expect(chalPveUnit.armor, equals(bronzePveUnit.armor));
      expect(chalPveUnit.mr, equals(bronzePveUnit.mr));
      expect(chalPveUnit.ability.power, equals(bronzePveUnit.ability.power));
    });

    test('CombatEngine emits physics particles, screen shake, parabolic arcs, respects particle cap, and finishes cleanly', () {
      final s1 = _loadSet1();
      final p0 = PlayerState(
        id: 'p0',
        name: 'P0',
        isHuman: true,
        avatarColorHex: '#38BDF8',
        units: [
          UnitInstance(id: 'a', championId: 's1_jinx', starLevel: 2, boardRow: 6, boardCol: 1, itemIds: const ['infinity_edge']),
          UnitInstance(id: 'b', championId: 's1_darius', starLevel: 2, boardRow: 4, boardCol: 3),
        ],
      );
      final p1 = PlayerState(
        id: 'p1',
        name: 'P1',
        isHuman: false,
        avatarColorHex: '#EF4444',
        units: [
          UnitInstance(id: 'c', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
          UnitInstance(id: 'd', championId: 's1_ashe', starLevel: 2, boardRow: 6, boardCol: 5),
        ],
      );

      final eng = CombatEngine(set: s1, player: p0, enemyPlayer: p1, seed: 9);
      for (final u in eng.units) {
        u.mana = u.maxMana;
      }

      bool sawParticles = false;
      bool sawShake = false;
      bool sawArc = false;
      int maxParticleCount = 0;

      for (int i = 0; i < 900 && !eng.finished; i++) {
        eng.tick(1 / 30);
        if (eng.particles.isNotEmpty) sawParticles = true;
        if (eng.particles.length > maxParticleCount) maxParticleCount = eng.particles.length;
        if (eng.shakeTrauma > 0.05) sawShake = true;
        if (eng.projectiles.any((p) => p.arcHeight > 0)) sawArc = true;
      }

      expect(eng.finished, isTrue);
      expect(sawParticles, isTrue, reason: 'Combat should spawn physics particles');
      expect(sawShake, isTrue, reason: 'Signature skills/crits/deaths should trigger camera shake');
      expect(sawArc, isTrue, reason: 'Ranged projectiles should travel along parabolic arcs');
      expect(maxParticleCount, lessThanOrEqualTo(CombatEngine.maxParticles));
    });
  });
}
