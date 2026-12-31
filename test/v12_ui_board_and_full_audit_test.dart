import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/engine/carousel_engine.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/hex_grid.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/tactician.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/rendering/board_painter.dart';
import 'package:pocket_tactics/rendering/carousel_painter.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:pocket_tactics/screens/home_screen.dart';
import 'package:pocket_tactics/services/set_repository.dart';
import 'package:pocket_tactics/widgets/pixel_widgets.dart';

SetDefinition _loadSet(String filename) => SetDefinition.fromJson(
      jsonDecode(File('assets/sets/$filename').readAsStringSync())
          as Map<String, dynamic>,
    );

List<SetDefinition> _loadAllSets() => [
      for (final path in SetRepository.bundledSetAssets)
        _loadSet(path.split('/').last),
    ];

PlayerState _player(String id, List<UnitInstance> units) => PlayerState(
      id: id,
      name: id,
      isHuman: id == 'p0',
      avatarColorHex: '#38BDF8',
      units: units,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v5.2.0 Button horizontal dash UI bug fix', () {
    testWidgets('Bevel25DSurface and PixelButton render cleanly without thin top overlay bars', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const Bevel25DSurface(child: Text('Surface')),
                PixelButton(
                  label: 'CHIẾN!',
                  icon: Icons.play_arrow,
                  onPressed: () => tapped = true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      final thinOverlayBars = find.byWidgetPredicate((w) {
        if (w is! Positioned) return false;
        final top = w.top;
        if (top == null || top > 2.0) return false;
        final child = w.child;
        if (child is IgnorePointer && child.child is Container) {
          final c = child.child as Container;
          final h = c.constraints?.maxHeight;
          if (h != null && h <= 2.0) return true;
        }
        return false;
      });
      expect(thinOverlayBars, findsNothing);

      await tester.tap(find.text('CHIẾN!'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('HomeScreen and GameScreen render cleanly with no exceptions or thin overlay bars', (tester) async {
      const size = Size(960, 540);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final allSets = _loadAllSets();
      await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      final gc = GameController.newMatch(allSets.first, tacticianId: 'pengu');
      gc.finishCarouselNow();
      await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);

      final thinBars = find.byWidgetPredicate((w) {
        if (w is Positioned && w.top != null && w.top! <= 2.0 && w.child is IgnorePointer) {
          final inner = (w.child as IgnorePointer).child;
          if (inner is Container && inner.constraints?.maxHeight != null && inner.constraints!.maxHeight <= 2.0) {
            return true;
          }
        }
        return false;
      });
      expect(thinBars, findsNothing);
    });
  });

  group('v5.2.0 Single pure 2.5D arena & full corner framing', () {
    test('BoardPainter (with rail safe insets) and CarouselPainter paint cleanly', () {
      final s1 = _loadSet('set_01_classic.json');
      final p0 = _player('p0', [
        UnitInstance(id: 'u0', championId: 's1_garen', starLevel: 3, boardRow: 7, boardCol: 0),
        UnitInstance(id: 'u1', championId: 's1_vayne', starLevel: 3, boardRow: 7, boardCol: 6),
      ]);
      final p1 = _player('p1', [
        UnitInstance(id: 'e0', championId: 's1_darius', starLevel: 2, boardRow: 0, boardCol: 0),
        UnitInstance(id: 'e1', championId: 's1_ashe', starLevel: 2, boardRow: 0, boardCol: 6),
      ]);
      final humanTact = TacticianEntity(
        playerId: 'p0',
        name: 'P',
        tacticianId: 'pengu',
        x: 0.25,
        y: 0.85,
        displayHp: 100,
        maxHp: 100,
      );

      final rec1 = ui.PictureRecorder();
      BoardPainter(
        set: s1,
        viewedPlayer: p0,
        enemyPlayer: p1,
        combat: null,
        isCombat: false,
        isScouting: false,
        hoverHex: const HexCoord(7, 0),
        cursorHex: const HexCoord(7, 6),
        humanTactician: humanTact,
        enemyTactician: null,
        lootOrbs: const [],
        tapRipples: const [],
        leftSafe: 116,
        rightSafe: 124,
      ).paint(ui.Canvas(rec1), const Size(960, 360));
      rec1.endRecording().dispose();

      final carousel = CarouselEngine.create(
        stage: 1,
        round: 1,
        set: s1,
        players: [p0, p1],
        rng: Random(1),
      );
      final rec2 = ui.PictureRecorder();
      CarouselPainter(
        set: s1,
        state: carousel.state,
        animTime: 1.0,
      ).paint(ui.Canvas(rec2), const Size(960, 360));
      rec2.endRecording().dispose();
    });

    test('all 4 corner 3-star champions stay inside safe bounds and all 56 hexes hitTest accurately', () {
      for (final size in const [
        Size(667, 205),
        Size(844, 212),
        Size(960, 360),
        Size(1280, 540),
        Size(640, 320),
      ]) {
        final ls = size.width >= 600 ? 116.0 : size.width * 0.16;
        final rs = size.width >= 600 ? 124.0 : size.width * 0.17;
        final layout = HexGrid.computeLayout(size, leftSafe: ls, rightSafe: rs);

        for (final corner in const [
          HexCoord(0, 0),
          HexCoord(0, 6),
          HexCoord(7, 0),
          HexCoord(7, 6),
        ]) {
          final c = layout.centerOf(corner.row.toDouble(), corner.col.toDouble());
          final sc = layout.perspectiveScaleAt(corner.row.toDouble());
          final r = layout.radius;
          expect(c.dx - 0.85 * r * sc, greaterThanOrEqualTo(ls - 0.01),
              reason: 'Left clip at $corner for $size');
          expect(c.dx + 0.85 * r * sc, lessThanOrEqualTo(size.width - rs + 0.01),
              reason: 'Right clip at $corner for $size');
          expect(c.dy - 2.15 * r * sc, greaterThanOrEqualTo(-0.01),
              reason: 'Top clip at $corner for $size');
          expect(c.dy + 0.65 * r * sc, lessThanOrEqualTo(size.height + 0.01),
              reason: 'Bottom clip at $corner for $size');
        }

        for (int row = 0; row < HexGrid.rows; row++) {
          for (int col = 0; col < HexGrid.cols; col++) {
            final pt = layout.centerOf(row.toDouble(), col.toDouble());
            expect(layout.hitTest(pt), HexCoord(row, col),
                reason: 'hitTest mismatch at ($row,$col) for $size');
          }
        }
      }
    });
  });

  group('v5.2.0 Full 19-set data & trait mechanics audit', () {
    test('19 sets have clean text, zero generic placeholders, and key fixes hold', () {
      final sets = _loadAllSets();
      expect(sets.length, 19);
      int totalChamps = 0;
      int totalTraits = 0;
      final badTokens = ['@', '<br', '%i:', '{', '}', '\u00a0', '(Tổng: )'];

      for (final s in sets) {
        totalChamps += s.champions.length;
        totalTraits += s.traits.length;
        for (final t in s.traits) {
          for (final tok in badTokens) {
            expect(t.description.contains(tok), isFalse,
                reason: '${s.id}:${t.id} desc contains "$tok"');
          }
        }
        for (final c in s.champions) {
          expect(c.ability.name.trim(), isNotEmpty);
          expect(c.ability.name.trim(), isNot('Tuyệt Kỹ ${c.name}'),
              reason: '${s.id}:${c.id} has generic ability name ${c.ability.name}');
          for (final tok in badTokens) {
            expect(c.ability.description.contains(tok), isFalse,
                reason: '${s.id}:${c.id} ability desc contains "$tok"');
          }
        }
      }
      expect(totalChamps, 1210);
      expect(totalTraits, 569);

      final s16 = _loadSet('set_16_lore.json');
      expect(s16.getChampion('s16_teemo')!.range, greaterThanOrEqualTo(3));
      expect(s16.getChampion('s16_brock')!.ad, lessThanOrEqualTo(200));

      // Set 1 Fiora restored ability
      final s1 = _loadSet('set_01_classic.json');
      expect(s1.getChampion('s1_fiora')!.ability.name, 'Phản Đòn');
    });

    test('S15 mentor exact 1/4 rule, S4 exile (2) lifesteal, S4 emperor & S10 illbeats summons', () {
      final s15 = _loadSet('set_15_coliseum.json');
      final mentorIds = ['s15_kobuko', 's15_ryze', 's15_udyr', 's15_yasuo'];
      expect(
        SynergyCalculator.calculate([
          UnitInstance(id: 'm1', championId: mentorIds[0], boardRow: 4, boardCol: 0),
        ], s15).isTraitActive('mentor'),
        isTrue,
      );
      expect(
        SynergyCalculator.calculate([
          UnitInstance(id: 'm1', championId: mentorIds[0], boardRow: 4, boardCol: 0),
          UnitInstance(id: 'm2', championId: mentorIds[1], boardRow: 4, boardCol: 1),
        ], s15).isTraitActive('mentor'),
        isFalse,
      );
      expect(
        SynergyCalculator.calculate([
          UnitInstance(id: 'm1', championId: mentorIds[0], boardRow: 4, boardCol: 0),
          UnitInstance(id: 'm2', championId: mentorIds[1], boardRow: 4, boardCol: 1),
          UnitInstance(id: 'm3', championId: mentorIds[2], boardRow: 4, boardCol: 2),
        ], s15).isTraitActive('mentor'),
        isFalse,
      );
      expect(
        SynergyCalculator.calculate([
          for (int i = 0; i < 4; i++)
            UnitInstance(id: 'm$i', championId: mentorIds[i], boardRow: 4, boardCol: i),
        ], s15).isTraitActive('mentor'),
        isTrue,
      );

      // Set 4 Exile (2) isolated lifesteal vs grouped zero shield/lifesteal
      final s4 = _loadSet('set_04_fates.json');
      final enemy4 = _player('p1', [
        UnitInstance(id: 'e1', championId: 's4_garen', boardRow: 4, boardCol: 3),
      ]);
      final exAlone = _player('p0', [
        UnitInstance(id: 'y1', championId: 's4_yasuo', boardRow: 6, boardCol: 0),
        UnitInstance(id: 'y2', championId: 's4_yone', boardRow: 6, boardCol: 6),
      ]);
      final engEx = CombatEngine(set: s4, player: exAlone, enemyPlayer: enemy4, seed: 1);
      final y1 = engEx.units.firstWhere((u) => u.championId == 's4_yasuo');
      expect(y1.shield, closeTo(275.0, 1.0));
      expect(y1.lifesteal, closeTo(0.50, 0.001));

      final exGrouped = _player('p0', [
        UnitInstance(id: 'y1', championId: 's4_yasuo', boardRow: 6, boardCol: 1),
        UnitInstance(id: 'y2', championId: 's4_yone', boardRow: 6, boardCol: 2),
      ]);
      final engExG = CombatEngine(set: s4, player: exGrouped, enemyPlayer: enemy4, seed: 1);
      final y1g = engExG.units.firstWhere((u) => u.championId == 's4_yasuo');
      expect(y1g.shield, 0);
      expect(y1g.lifesteal, 0);

      // Set 4 Emperor summons 2 Sand Soldiers
      final emp = _player('p0', [
        UnitInstance(id: 'az', championId: 's4_azir', boardRow: 6, boardCol: 3),
      ]);
      final engEmp = CombatEngine(set: s4, player: emp, enemyPlayer: enemy4, seed: 1);
      expect(engEmp.units.where((u) => u.team == 0 && u.isSummon).length, greaterThanOrEqualTo(2));

      // Set 10 ILLBEATS summons 2 Tentacles
      final s10 = _loadSet('set_10_remix.json');
      final ill = _player('p0', [
        UnitInstance(id: 'il', championId: 's10_illaoi', boardRow: 5, boardCol: 3),
      ]);
      final e10 = _player('p1', [
        UnitInstance(id: 'e1', championId: s10.champions.first.id, boardRow: 4, boardCol: 3),
      ]);
      final engIll = CombatEngine(set: s10, player: ill, enemyPlayer: e10, seed: 1);
      expect(engIll.units.where((u) => u.team == 0 && u.isSummon).length, greaterThanOrEqualTo(2));
    });
  });

  group('v5.2.0 Items & combat passives', () {
    test('startMana, Warmogs %HP, Radiant Warmogs regen, Tacticians Shield/Cape, and Shadow self-burn', () {
      final s1 = _loadSet('set_01_classic.json');
      final e = _player('p1', [
        UnitInstance(id: 'e1', championId: 's1_garen', starLevel: 3, boardRow: 4, boardCol: 3),
      ]);

      final baseEng = CombatEngine(
        set: s1,
        player: _player('p0', [
          UnitInstance(id: 'u0', championId: 's1_garen', boardRow: 6, boardCol: 3),
        ]),
        enemyPlayer: e,
        seed: 1,
      );
      final baseG = baseEng.units.firstWhere((u) => u.team == 0);

      final itemEng = CombatEngine(
        set: s1,
        player: _player('p0', [
          UnitInstance(
            id: 'u0',
            championId: 's1_garen',
            boardRow: 6,
            boardCol: 3,
            itemIds: const ['tear', 'warmogs', 'tacticians_shield'],
          ),
          UnitInstance(
            id: 'u1',
            championId: 's1_vayne',
            boardRow: 7,
            boardCol: 0,
            itemIds: const ['blue_buff', 'tacticians_cape'],
          ),
        ]),
        enemyPlayer: e,
        seed: 1,
      );
      final g = itemEng.units.firstWhere((u) => u.championId == 's1_garen' && u.team == 0);
      final v = itemEng.units.firstWhere((u) => u.championId == 's1_vayne' && u.team == 0);

      expect(g.mana, greaterThanOrEqualTo(15));
      expect(v.mana, greaterThanOrEqualTo(20));
      expect(g.maxHp, closeTo((baseG.maxHp + 600) * 1.12, 2.0));
      expect(g.shield, greaterThanOrEqualTo(100));
      expect(v.shield, greaterThanOrEqualTo(100));
      expect(g.hasWarmogs, isTrue);
      expect(v.hasTacticiansCape, isTrue);

      // Tactician's Cape awards bonus gold after 10s
      final capeEng = CombatEngine(
        set: s1,
        player: _player('p0', [
          UnitInstance(id: 'u0', championId: 's1_garen', starLevel: 3, boardRow: 6, boardCol: 0, itemIds: const ['tacticians_cape']),
        ]),
        enemyPlayer: _player('p1', [
          UnitInstance(id: 'e1', championId: 's1_braum', starLevel: 3, boardRow: 4, boardCol: 6, itemIds: const ['rad_warmogs']),
        ]),
        seed: 2,
      );
      final braum = capeEng.units.firstWhere((u) => u.team == 1);
      expect(braum.hasRadiantWarmogs, isTrue);
      for (int i = 0; i < 340 && !capeEng.finished; i++) {
        capeEng.tick(1 / 30);
      }
      expect(capeEng.combatBonusGold[0] ?? 0, greaterThanOrEqualTo(1));

      // Shadow item self-burn flag & non-lethal drain
      final shadowItems = ItemsData.shadowItems.where((it) => it.passiveKey == 'shadow_burn_self');
      expect(shadowItems, isNotEmpty);
      final shEng = CombatEngine(
        set: s1,
        player: _player('p0', [
          UnitInstance(id: 'u0', championId: 's1_garen', boardRow: 6, boardCol: 0, itemIds: [shadowItems.first.id]),
        ]),
        enemyPlayer: _player('p1', [
          UnitInstance(id: 'e1', championId: 's1_braum', boardRow: 4, boardCol: 6),
        ]),
        seed: 3,
      );
      final shG = shEng.units.firstWhere((u) => u.team == 0);
      expect(shG.hasShadowSelfBurn, isTrue);
      final hpBefore = shG.hp;
      shEng.tick(0.5);
      expect(shG.hp, lessThan(hpBefore));
    });

    test('Ornn artifact passives: Snipers, Silvermere, Tricksters clone, Zhonyas, Moguls, Ascension, Gold Collector, Ludens', () {
      final s1 = _loadSet('set_01_classic.json');
      final e = _player('p1', [
        UnitInstance(id: 'e1', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'e2', championId: 's1_fiora', starLevel: 1, boardRow: 4, boardCol: 4),
      ]);
      final eng = CombatEngine(
        set: s1,
        player: _player('p0', [
          UnitInstance(
            id: 'u0',
            championId: 's1_vayne',
            boardRow: 6,
            boardCol: 1,
            itemIds: const ['art_snipers_focus', 'art_tricksters_glass', 'art_gold_collector'],
          ),
          UnitInstance(
            id: 'u1',
            championId: 's1_garen',
            boardRow: 4,
            boardCol: 2,
            itemIds: const ['art_silvermere_dawn', 'art_moguls_mail', 'art_zhonyas'],
          ),
          UnitInstance(
            id: 'u2',
            championId: 's1_ahri',
            boardRow: 7,
            boardCol: 5,
            itemIds: const ['art_talisman_ascension', 'art_ludens'],
          ),
        ]),
        enemyPlayer: e,
        seed: 7,
      );
      final vayne = eng.units.firstWhere((u) => u.championId == 's1_vayne' && !u.isSummon);
      final garen = eng.units.firstWhere((u) => u.championId == 's1_garen' && u.team == 0);
      final ahri = eng.units.firstWhere((u) => u.championId == 's1_ahri');

      expect(vayne.range, s1.getChampion('s1_vayne')!.range + 1);
      expect(vayne.sniperBonusPerHex, greaterThanOrEqualTo(0.09));
      expect(vayne.hasGoldCollector, isTrue);
      expect(eng.units.where((u) => u.team == 0 && u.isSummon).length, greaterThanOrEqualTo(1));
      expect(garen.ccImmuneTimer, greaterThanOrEqualTo(99.0));
      expect(garen.hasMogulsMail, isTrue);
      expect(garen.hasZhonyas, isTrue);
      expect(ahri.hasAscension, isTrue);
      expect(ahri.hasLudens, isTrue);
    });
  });

  group('v5.2.0 Augment exact rewards & Hero Augment single-unit scoping', () {
    test('aligned augments grant exact documented gold, rerolls, items, and interest cap', () {
      final s1 = _loadSet('set_01_classic.json');
      final cases = <(String, void Function(PlayerState p))>[
        ('s7_astral_gift', (p) {
          expect(p.gold, 18);
          expect(p.freeRerolls, 2);
        }),
        ('s9_leg_tahm', (p) {
          expect(p.gold, 22);
          expect(p.bonusInterestCap, 5);
        }),
        ('s9_leg_tf', (p) {
          expect(p.gold, 0);
          expect(p.itemBag.length, 3);
        }),
        ('s9_leg_leesin', (p) {
          expect(p.gold, 0);
          expect(p.freeRerolls, 3);
          expect(p.itemBag, contains('duplicator'));
        }),
        ('s11_ink_arsenal', (p) {
          expect(p.gold, 0);
          expect(p.itemBag.length, 2);
        }),
        ('s13_shimmer_empire', (p) {
          expect(p.gold, 12);
          expect(p.itemBag.length, 1);
        }),
        ('s16_quick_unlock', (p) {
          expect(p.gold, 10);
          expect(p.freeRerolls, 4);
        }),
      ];

      for (final (augId, assertFn) in cases) {
        final gc = GameController.newMatch(s1);
        gc.finishCarouselNow();
        gc.human.gold = 0;
        gc.human.freeRerolls = 0;
        gc.human.bonusInterestCap = 0;
        gc.human.itemBag.clear();
        gc.match.phase = MatchPhase.augmentSelect;
        gc.match.offeredAugmentIds = [augId];
        gc.pickAugment(augId);
        assertFn(gc.human);
      }
    });

    test('Hero Augment s8_hero_carry_blade buffs ONLY the single strongest unit', () {
      final s8 = _loadSet('set_08_monsters.json');
      final gc = GameController.newMatch(s8);
      gc.finishCarouselNow();
      final low = s8.champions.firstWhere((c) => c.cost == 1);
      final high = s8.champions.firstWhere((c) => c.cost >= 4);
      gc.human.units
        ..clear()
        ..add(UnitInstance(id: 'u_low', championId: low.id, boardRow: 6, boardCol: 0))
        ..add(UnitInstance(id: 'u_high', championId: high.id, boardRow: 6, boardCol: 6));
      gc.match.phase = MatchPhase.augmentSelect;
      gc.match.offeredAugmentIds = ['s8_hero_carry_blade'];
      gc.pickAugment('s8_hero_carry_blade');

      final eng = CombatEngine(
        set: s8,
        player: gc.human,
        enemyPlayer: _player('p1', [
          UnitInstance(id: 'e1', championId: low.id, boardRow: 4, boardCol: 3),
        ]),
        seed: 1,
      );
      final uLow = eng.units.firstWhere((u) => u.championId == low.id && u.team == 0);
      final uHigh = eng.units.firstWhere((u) => u.championId == high.id && u.team == 0);

      expect(uHigh.ad, greaterThanOrEqualTo(high.ad + 40));
      expect(uLow.ad, lessThan(low.ad + 25));
    });
  });

  group('v7.0.0 Zero human roll-odds debuff across all 8 RankTiers', () {
    test('ShopManager.rollShop yields identical offers regardless of RankTier', () {
      final s1 = _loadSet('set_01_classic.json');
      final baselinePool = ShopManager.createInitialPool(s1);
      List<String>? firstIds;
      for (final tier in RankTier.values) {
        final gc = GameController.newMatch(s1, rankTier: tier);
        gc.human.level = 7;
        final pool = Map<String, int>.from(baselinePool);
        final slots = ShopManager.rollShop(gc.human, s1, pool, Random(12345));
        final ids = slots.map((s) => s.championId ?? '').toList();
        if (firstIds == null) {
          firstIds = ids;
        } else {
          expect(ids, equals(firstIds),
              reason: 'Roll differed on rankTier $tier');
        }
      }
    });
  });
}
