import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/engine/ability_pipeline.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/engine/trait_mechanics.dart';
import 'package:pocket_tactics/engine/unit_stat_calculator.dart';
import 'package:pocket_tactics/models/match_history.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/screens/game_screen.dart';
import 'package:pocket_tactics/screens/home_screen.dart';
import 'package:pocket_tactics/screens/match_history_screen.dart';
import 'package:pocket_tactics/screens/season_select_screen.dart';
import 'package:pocket_tactics/services/match_history_store.dart';
import 'package:pocket_tactics/services/season_rank_store.dart';
import 'package:pocket_tactics/services/set_repository.dart';
import 'package:pocket_tactics/widgets/game/champion_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String path) => SetDefinition.fromJson(
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
    );

List<SetDefinition> _loadAllSets() =>
    SetRepository.bundledSetAssets.map(_loadSet).toList();

PlayerState _makePlayer(
  String id,
  List<UnitInstance> units, {
  bool isHuman = true,
}) =>
    PlayerState(
      id: id,
      name: id,
      isHuman: isHuman,
      avatarColorHex: '#38BDF8',
      units: units,
    );

MatchHistoryEntry _fakeEntry(String setId, int idx, {int placement = 1}) {
  final rankBefore = SeasonRankState(
    setId: setId,
    tier: RankTier.gold,
    division: 3,
    lp: 40,
  );
  final rankAfter = SeasonRankState(
    setId: setId,
    tier: RankTier.gold,
    division: 3,
    lp: 85,
    gamesPlayed: idx + 1,
    top4Count: idx + 1,
    winsCount: placement == 1 ? 1 : 0,
  );
  return MatchHistoryEntry(
    matchId: 'm_${setId}_$idx',
    setId: setId,
    timestampMs: 1700000000000 + idx * 1000,
    placement: placement,
    lpDelta: placement <= 4 ? 45 : -20,
    rankBefore: rankBefore,
    rankAfter: rankAfter,
    promotedDivision: idx == 0,
    stageReached: '5-3',
    durationSeconds: 840 + idx,
    playerLevel: 8,
    finalBoard: const [
      MatchUnitSnapshot(
        championId: 's1_garen',
        starLevel: 3,
        itemIds: ['warmogs', 'bramble_vest', 'dragons_claw'],
        totalDamage: 4200,
      ),
      MatchUnitSnapshot(
        championId: 's1_jinx',
        starLevel: 2,
        itemIds: ['infinity_edge', 'guinsoo'],
        totalDamage: 9500,
      ),
    ],
    activeTraits: const [
      MatchTraitSnapshot(
        traitId: 'noble',
        count: 6,
        tier: 'gold',
        tierIndex: 3,
      ),
    ],
    augments: const ['silver_coin_pouch'],
    lobbySummary: [
      for (int p = 1; p <= 8; p++)
        MatchPlayerSummary(
          playerId: p == placement ? 'p_human' : 'p_bot_$p',
          name: p == placement ? 'Bạn' : 'Bot $p',
          isHuman: p == placement,
          tacticianId: 'pengu',
          placement: p,
          level: 8,
          hpRemaining: p == 1 ? 42 : 0,
          boardUnits: const [
            MatchUnitSnapshot(
              championId: 's1_garen',
              starLevel: 2,
              itemIds: ['warmogs'],
            ),
          ],
          activeTraits: const [],
          augmentIds: const [],
        ),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Pillar 1: 569 traits standardized across 19 sets', () {
    test('zero orphan mechanicKeys and zero unregistered atoms across all 569 traits', () {
      final sets = _loadAllSets();
      expect(sets.length, 19);
      int totalTraits = 0;
      for (final s in sets) {
        for (final t in s.traits) {
          totalTraits++;
          if (t.mechanicKey != null && t.mechanicKey!.isNotEmpty) {
            expect(
              TraitMechanics.registeredMechanicKeys.contains(t.mechanicKey),
              isTrue,
              reason: '${s.id}/${t.id} orphan mechanicKey: ${t.mechanicKey}',
            );
          }
          final spec = t.mechanicSpec;
          if (spec != null) {
            expect(
              TraitMechanics.registeredAtoms.contains(spec.atom),
              isTrue,
              reason: '${s.id}/${t.id} unregistered atom: ${spec.atom}',
            );
          }
        }
      }
      expect(totalTraits, 569);
    });

    test('S14 dynamo periodic mana tick grants mana and executioner crit/execute triggers', () {
      final s14 = _loadSet('assets/sets/set_14_cyber.json');
      final p0 = _makePlayer('p0', [
        UnitInstance(id: 'd1', championId: 's14_elise', starLevel: 2, boardRow: 5, boardCol: 2),
        UnitInstance(id: 'd2', championId: 's14_missfortune', starLevel: 2, boardRow: 6, boardCol: 1),
        UnitInstance(id: 'e1', championId: 's14_rengar', starLevel: 2, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'e2', championId: 's14_varus', starLevel: 2, boardRow: 7, boardCol: 4),
      ]);
      final p1 = _makePlayer(
        'p1',
        [
          UnitInstance(id: 't1', championId: 's14_alistar', starLevel: 2, boardRow: 4, boardCol: 3),
          UnitInstance(id: 't2', championId: 's14_mundo', starLevel: 2, boardRow: 4, boardCol: 2),
        ],
        isHuman: false,
      );
      final syn0 = SynergyCalculator.calculate(p0.boardUnits, s14);
      expect(syn0.isTraitActive('dynamo'), isTrue);
      expect(syn0.isTraitActive('executioner'), isTrue);

      final eng = CombatEngine(set: s14, player: p0, enemyPlayer: p1, seed: 11);
      final elise = eng.units.firstWhere((u) => u.championId == 's14_elise');
      final rengar = eng.units.firstWhere((u) => u.championId == 's14_rengar');
      expect(rengar.hasSpellCrit, isTrue);

      final startMana = elise.mana;
      elise.mana = startMana;
      elise.maxMana = 200;
      for (int i = 0; i < 120; i++) {
        eng.tick(1 / 30);
      }
      expect(elise.mana, greaterThan(startMana));
    });

    test('S13 banished_mage (Mel) saves tactician at 1 HP once, second lethal eliminates', () {
      final s13 = _loadSet('assets/sets/set_13_arcane.json');
      final gc = GameController.newMatch(s13);
      gc.match.phase = MatchPhase.planning;
      gc.match.stage = 6;
      gc.match.round = 3;
      gc.human.units
        ..clear()
        ..add(UnitInstance(
          id: 'mel_u',
          championId: 's13_mel',
          starLevel: 1,
          boardRow: 6,
          boardCol: 3,
        ));
      final opp = gc.match.players.firstWhere((p) => !p.isHuman);
      final tank = s13.champions.firstWhere((c) => c.cost >= 4);
      opp.units
        ..clear()
        ..addAll([
          for (int i = 0; i < 6; i++)
            UnitInstance(
              id: 'opp_$i',
              championId: tank.id,
              starLevel: 3,
              boardRow: 4,
              boardCol: i,
              itemIds: const ['warmogs', 'dragons_claw', 'bramble_vest'],
            ),
        ]);
      gc.match.currentOpponentId = opp.id;
      gc.human.hp = 5;

      gc.resolveRoundHeadlessForTest();
      expect(gc.human.traitStacks['mel_saved'], 1);
      expect(gc.human.hp, 1);
      expect(gc.human.alive, isTrue);

      // Second lethal hit must eliminate the player
      gc.match.phase = MatchPhase.planning;
      gc.match.stage = 6;
      gc.match.round = 3;
      gc.match.currentOpponentId = opp.id;
      gc.human.hp = 1;
      gc.resolveRoundHeadlessForTest();
      expect(gc.human.alive, isFalse);
      expect(gc.human.hp, 0);
    });
  });

  group('Pillar 2: 1,209 champion abilities upgraded across 19 sets', () {
    test('all 1,209 champions have valid starScaling and registered customHandlerKeys', () {
      final sets = _loadAllSets();
      int totalChamps = 0;
      for (final s in sets) {
        for (final c in s.champions) {
          totalChamps++;
          final scaling = c.ability.starScaling;
          if (scaling != null && scaling.isNotEmpty) {
            expect(scaling.length, greaterThanOrEqualTo(3), reason: '${s.id}/${c.id} starScaling < 3');
            expect(scaling[1], greaterThanOrEqualTo(scaling[0]), reason: '${s.id}/${c.id} s2 < s1');
            expect(scaling[2], greaterThanOrEqualTo(scaling[1]), reason: '${s.id}/${c.id} s3 < s2');
          }
          expect(c.ability.effectivePowerForStar(1, 1.0, cost: c.cost), greaterThanOrEqualTo(0));
          expect(c.ability.effectivePowerForStar(3, 2.5, cost: c.cost), greaterThanOrEqualTo(0));
          final key = c.ability.customHandlerKey;
          if (key != null && key.isNotEmpty) {
            expect(
              AbilityEffectPipeline.registeredCustomHandlers.contains(key),
              isTrue,
              reason: '${s.id}/${c.id} unknown customHandlerKey: $key',
            );
          }
        }
      }
      expect(totalChamps, 1209);
    });

    test('Blitzcrank pull, Kassadin manaDrain, Yuumi healTeam, and Veigar permanentStack work', () {
      // 1. Blitzcrank pull (team 0 row 5 vs enemy team 1 mirrored from row 7 -> row 0)
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final pBlitz = _makePlayer('p0', [
        UnitInstance(id: 'bz', championId: 's1_blitzcrank', starLevel: 2, boardRow: 5, boardCol: 3),
      ]);
      final pFar = _makePlayer(
        'p1',
        [
          UnitInstance(id: 'fr', championId: 's1_ashe', starLevel: 2, boardRow: 7, boardCol: 0),
        ],
        isHuman: false,
      );
      final blitzEng = CombatEngine(set: s1, player: pBlitz, enemyPlayer: pFar, seed: 1);
      final blitz = blitzEng.units.firstWhere((u) => u.championId == 's1_blitzcrank');
      final ashe = blitzEng.units.firstWhere((u) => u.championId == 's1_ashe');
      blitz.mana = blitz.maxMana;
      for (int i = 0; i < 15 && !blitzEng.finished; i++) {
        blitzEng.tick(1 / 30);
      }
      expect(
        (ashe.row - blitz.row).abs(),
        lessThanOrEqualTo(2),
        reason: 'Blitzcrank hook must pull farthest enemy next to him (blitz=${blitz.row}, ashe=${ashe.row})',
      );

      // 2. Kassadin manaDrain
      final pKas = _makePlayer('p0', [
        UnitInstance(id: 'ks', championId: 's1_kassadin', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final pManaFoe = _makePlayer(
        'p1',
        [
          UnitInstance(id: 'mf', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 2),
        ],
        isHuman: false,
      );
      final kasEng = CombatEngine(set: s1, player: pKas, enemyPlayer: pManaFoe, seed: 2);
      final kas = kasEng.units.firstWhere((u) => u.championId == 's1_kassadin');
      final foe = kasEng.units.firstWhere((u) => u.championId == 's1_garen');
      foe.mana = 50;
      foe.maxMana = 120;
      kas.mana = kas.maxMana;
      for (int i = 0; i < 10 && !kasEng.finished; i++) {
        kasEng.tick(1 / 30);
      }
      expect(foe.mana, lessThan(50), reason: 'Kassadin should drain target mana');

      // 3. Yuumi healTeam
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final pYuu = _makePlayer('p0', [
        UnitInstance(id: 'yu', championId: 's4_yuumi', starLevel: 2, boardRow: 6, boardCol: 2),
        UnitInstance(id: 'al', championId: 's4_garen', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final pDummy = _makePlayer(
        'p1',
        [UnitInstance(id: 'dm', championId: 's4_garen', starLevel: 1, boardRow: 4, boardCol: 2)],
        isHuman: false,
      );
      final yuuEng = CombatEngine(set: s4, player: pYuu, enemyPlayer: pDummy, seed: 3);
      final yuu = yuuEng.units.firstWhere((u) => u.championId == 's4_yuumi');
      final ally = yuuEng.units.firstWhere((u) => u.championId == 's4_garen' && u.team == 0);
      ally.hp = ally.maxHp * 0.4;
      final hpBefore = ally.hp;
      yuu.mana = yuu.maxMana;
      yuuEng.tick(1 / 30);
      expect(ally.hp, greaterThan(hpBefore), reason: 'Yuumi healTeam must restore ally HP');

      // 4. Veigar permanentStack
      final pVei = _makePlayer('p0', [
        UnitInstance(id: 'vg', championId: 's4_veigar', starLevel: 2, boardRow: 6, boardCol: 3),
      ]);
      final pWeak = _makePlayer(
        'p1',
        [UnitInstance(id: 'wk', championId: 's4_garen', starLevel: 1, boardRow: 4, boardCol: 3)],
        isHuman: false,
      );
      final veiEng = CombatEngine(set: s4, player: pVei, enemyPlayer: pWeak, seed: 4);
      final vei = veiEng.units.firstWhere((u) => u.championId == 's4_veigar');
      vei.mana = vei.maxMana;
      veiEng.runToCompletion();
      expect(veiEng.permanentUnitStacks['vg']?['ap'] ?? 0, greaterThan(0));
    });
  });

  group('Pillar 3: UnitStatCalculator parity & live (+Bonus) dialog UI', () {
    test('UnitStatCalculator matches CombatEngine spawn stats across tank/AD/AP items', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final champ = s1.getChampion('s1_garen')!;
      final itemSets = [
        ['warmogs', 'bramble_vest', 'dragons_claw'],
        ['blue_buff', 'adaptive_helm', 'crownguard'],
        ['infinity_edge', 'jeweled_gauntlet', 'adaptive_helm'],
      ];
      for (int i = 0; i < itemSets.length; i++) {
        final items = itemSets[i];
        final row = i == 2 ? 7 : 4;
        final unit = UnitInstance(
          id: 'u_$i',
          championId: champ.id,
          starLevel: 2,
          boardRow: row,
          boardCol: 3,
          itemIds: items,
        );
        final p0 = _makePlayer('p0', [unit]);
        final p1 = _makePlayer(
          'p1',
          [UnitInstance(id: 'e', championId: 's1_ashe', starLevel: 1, boardRow: 6, boardCol: 2)],
          isHuman: false,
        );
        final syn = SynergyCalculator.calculate(p0.boardUnits, s1);
        final bd = UnitStatCalculator.calculate(
          champion: champ,
          set: s1,
          unit: unit,
          player: p0,
          synergies: syn,
        );
        final eng = CombatEngine(set: s1, player: p0, enemyPlayer: p1, seed: 5);
        final live = eng.units.firstWhere((u) => u.team == 0);

        expect(live.maxHp, closeTo(bd.maxHp.total, 0.01));
        expect(live.ad, closeTo(bd.ad.total, 0.01));
        expect(live.ap, closeTo(bd.ap.total, 0.01));
        expect(live.armor, closeTo(bd.armor.total, 0.01));
        expect(live.mr, closeTo(bd.mr.total, 0.01));
        expect(live.effectiveAttackSpeed, closeTo(bd.attackSpeed.total, 0.01));
        expect(live.mana, closeTo(bd.startMana.total, 0.01));
        expect(live.maxMana, closeTo(bd.maxMana.total, 0.01));
        expect(live.critChance, closeTo(bd.critChance.total, 0.01));
        expect(live.lifesteal, closeTo(bd.omnivamp.total, 0.01));
        expect(live.damageAmp, closeTo(bd.damageAmp.total, 0.01));
        expect(live.shield, closeTo(bd.startShield.total, 0.01));
      }
    });

    testWidgets('showChampionDetailDialog shows emerald (+Bonus) and updates live on quick-equip', (tester) async {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final garen = s1.getChampion('s1_garen')!;
      final unit = UnitInstance(
        id: 'u1',
        championId: garen.id,
        starLevel: 2,
        boardRow: 4,
        boardCol: 3,
        itemIds: ['warmogs'],
      );
      final bag = <String>['sword'];
      final player = _makePlayer('p0', [unit])..itemBag.addAll(bag);
      final notifier = ValueNotifier<int>(0);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => showChampionDetailDialog(
                context: ctx,
                set: s1,
                champion: garen,
                unit: unit,
                liveListenable: notifier,
                player: player,
                bagItemIds: bag,
                readOnly: false,
                canModifyItems: true,
                onEquipBagItem: (iid, idx) {
                  unit.itemIds.add(iid);
                  bag.removeAt(idx);
                  notifier.value++;
                  return true;
                },
              ),
              child: const Text('OPEN'),
            ),
          ),
        ),
      ));

      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();

      // Warmog's adds flat + percentage HP -> emerald (+...) must be present
      final hasHpBonus = find.byWidgetPredicate((w) {
        if (w is RichText) {
          final txt = w.text.toPlainText();
          return txt.contains('HP ') && txt.contains('(+');
        }
        return false;
      });
      expect(hasHpBonus, findsOneWidget);

      // Quick-equip B.F. Sword via Key('quick_equip_item_0')
      final qe = find.byKey(const Key('quick_equip_item_0'));
      await tester.ensureVisible(qe);
      await tester.pumpAndSettle();
      await tester.tap(qe);
      await tester.pumpAndSettle();

      final hasAdBonus = find.byWidgetPredicate((w) {
        if (w is RichText) {
          final txt = w.text.toPlainText();
          return txt.contains('SMCK ') && txt.contains('(+10)');
        }
        return false;
      });
      expect(hasAdBonus, findsOneWidget);
    });
  });

  group('Pillar 4: Per-season Ranked mode replacing BotDifficulty', () {
    test('RankCalculator deltas, promotions, floor/division shields, GM->Challenger, and legacy migration', () {
      var st = SeasonRankState.initial('set_01_classic');
      expect(st.displayLabel, 'Đồng V · 0 LP');

      // Standard LP deltas
      const expectedStd = [45, 32, 20, 10, -10, -20, -32, -45];
      for (int p = 1; p <= 8; p++) {
        expect(RankCalculator.lpDeltaForPlacement(RankTier.gold, p), expectedStd[p - 1]);
      }
      // Apex LP deltas
      const expectedApex = [40, 28, 18, 8, -12, -22, -35, -48];
      for (int p = 1; p <= 8; p++) {
        expect(RankCalculator.lpDeltaForPlacement(RankTier.grandmaster, p), expectedApex[p - 1]);
      }

      // Major-tier floor protection at Bronze V 0 LP
      final floorLoss = RankCalculator.applyPlacement(st, 8);
      expect(floorLoss.after.tier, RankTier.bronze);
      expect(floorLoss.after.division, 5);
      expect(floorLoss.after.lp, 0);
      expect(floorLoss.demotionShieldTriggered, isTrue);

      // Division promotion with carryover (Silver I 80 LP + 45 -> Gold V 25 LP)
      final s1 = const SeasonRankState(
        setId: 'set_01_classic',
        tier: RankTier.silver,
        division: 1,
        lp: 80,
      );
      final promo = RankCalculator.applyPlacement(s1, 1);
      expect(promo.promotedTier, isTrue);
      expect(promo.after.tier, RankTier.gold);
      expect(promo.after.division, 5);
      expect(promo.after.lp, 25);

      // Division demotion shield then drop to V 75 LP
      final g4 = const SeasonRankState(
        setId: 'set_01_classic',
        tier: RankTier.gold,
        division: 4,
        lp: 10,
      );
      final shieldRes = RankCalculator.applyPlacement(g4, 7);
      expect(shieldRes.after.division, 4);
      expect(shieldRes.after.lp, 0);
      expect(shieldRes.demotionShieldTriggered, isTrue);

      final demoteRes = RankCalculator.applyPlacement(shieldRes.after, 7);
      expect(demoteRes.after.division, 5);
      expect(demoteRes.after.lp, 75);
      expect(demoteRes.demotedDivision, isTrue);

      // GM 980 + 40 -> Challenger 20; Challenger 990 + 40 -> capped at 1000
      final gm = const SeasonRankState(
        setId: 'set_01_classic',
        tier: RankTier.grandmaster,
        division: 0,
        lp: 980,
      );
      final chPromo = RankCalculator.applyPlacement(gm, 1);
      expect(chPromo.promotedTier, isTrue);
      expect(chPromo.after.tier, RankTier.challenger);
      expect(chPromo.after.lp, 20);

      final chCap = RankCalculator.applyPlacement(
        const SeasonRankState(
          setId: 'set_01_classic',
          tier: RankTier.challenger,
          division: 0,
          lp: 990,
        ),
        1,
      );
      expect(chCap.after.tier, RankTier.challenger);
      expect(chCap.after.lp, 1000);

      // Legacy MatchState migration
      final migrated = MatchState.fromJson({
        'setId': 'set_04_fates',
        'difficulty': 'legendary',
        'players': <dynamic>[],
        'poolCounts': <String, int>{},
      });
      expect(migrated.rankTier, RankTier.challenger);
    });

    test('Fairness: human shop odds & human combat stats identical across all 8 RankTiers', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final basePool = ShopManager.createInitialPool(s1);
      List<String>? refShop;
      double? refHumanHp;
      double? prevBotHp;

      for (final tier in RankTier.values) {
        final gc = GameController.newMatch(s1, rankTier: tier);
        gc.human.level = 8;
        final slots = ShopManager.rollShop(
          gc.human,
          s1,
          Map<String, int>.from(basePool),
          Random(999),
        );
        final ids = slots.map((s) => s.championId ?? '').toList();
        refShop ??= ids;
        expect(ids, equals(refShop));

        final human = _makePlayer('p0', [
          UnitInstance(id: 'h', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
        ]);
        final bot = _makePlayer(
          'p1',
          [UnitInstance(id: 'b', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3)],
          isHuman: false,
        );
        final eng = CombatEngine(set: s1, player: human, enemyPlayer: bot, rankTier: tier, seed: 1);
        final hu = eng.units.firstWhere((u) => u.team == 0);
        final bu = eng.units.firstWhere((u) => u.team == 1);
        refHumanHp ??= hu.maxHp;
        expect(hu.maxHp, equals(refHumanHp));
        if (prevBotHp != null) {
          expect(bu.maxHp, greaterThanOrEqualTo(prevBotHp));
        }
        prevBotHp = bu.maxHp;
      }
      expect(prevBotHp! / refHumanHp!, closeTo(1.12, 0.005));
    });

    test('zero BotDifficulty references remain anywhere under lib/', () {
      final libDir = Directory('lib');
      final hits = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is File && entity.path.endsWith('.dart')) {
          final content = entity.readAsStringSync();
          if (content.contains('BotDifficulty')) {
            hits.add(entity.path);
          }
        }
      }
      expect(hits, isEmpty, reason: 'Found BotDifficulty in: $hits');
    });
  });

  group('Pillar 5: MatchHistoryStore FIFO 20-cap, end-to-end recording, and UI overflow checks', () {
    test('MatchHistoryStore enforces 20-match FIFO cap per season independently', () async {
      for (int i = 0; i < 25; i++) {
        await MatchHistoryStore.recordMatch(_fakeEntry('set_01_classic', i));
      }
      await MatchHistoryStore.recordMatch(_fakeEntry('set_04_fates', 100));
      await MatchHistoryStore.recordMatch(_fakeEntry('set_04_fates', 101));

      final s1Entries = await MatchHistoryStore.loadForSet('set_01_classic');
      final s4Entries = await MatchHistoryStore.loadForSet('set_04_fates');
      expect(s1Entries.length, 20);
      expect(s1Entries.first.matchId, 'm_set_01_classic_24');
      expect(s1Entries.last.matchId, 'm_set_01_classic_5');
      expect(s4Entries.length, 2);
    });

    test('GameController finalizeMatchIfNeeded persists rank and 8-player history entry', () async {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final gc = GameController.newMatch(s1, rankTier: RankTier.bronze);
      gc.match.phase = MatchPhase.gameOver;
      final upd = await gc.finalizeMatchIfNeeded();
      expect(upd, isNotNull);
      expect(gc.lastRankUpdate, isNotNull);

      final savedRank = await SeasonRankStore.getForSet('set_01_classic');
      expect(savedRank.gamesPlayed, 1);
      final hist = await MatchHistoryStore.loadForSet('set_01_classic');
      expect(hist.length, 1);
      expect(hist.first.lobbySummary.length, 8);
    });

    for (final size in const [Size(844, 390), Size(960, 540)]) {
      testWidgets('Zero RenderFlex overflow at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final sets = _loadAllSets();
        final s1 = sets.first;
        await SeasonRankStore.saveForSet(
          const SeasonRankState(
            setId: 'set_01_classic',
            tier: RankTier.gold,
            division: 3,
            lp: 45,
            gamesPlayed: 4,
            top4Count: 3,
            winsCount: 1,
          ),
        );
        await MatchHistoryStore.recordMatch(_fakeEntry('set_01_classic', 1, placement: 1));
        await MatchHistoryStore.recordMatch(_fakeEntry('set_01_classic', 2, placement: 6));

        // 1. HomeScreen (pump frames cleanly; real rootBundle loads asynchronously)
        await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull);

        // 2. SeasonSelectScreen
        await tester.pumpWidget(MaterialApp(
          home: SeasonSelectScreen(
            initialSets: sets,
            onSetsChanged: () async {},
          ),
        ));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byKey(const Key('season_history_btn')), findsOneWidget);
        expect(find.textContaining('ĐỘ KHÓ BOT'), findsNothing);
        expect(tester.takeException(), isNull);

        // 3. MatchHistoryScreen (populated + expanded lobby)
        await tester.pumpWidget(MaterialApp(
          home: MatchHistoryScreen(
            key: const ValueKey('history_set_01'),
            sets: sets,
            initialSetId: 'set_01_classic',
          ),
        ));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.text('#1'), findsWidgets);
        await tester.tap(find.text('#1').first);
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.textContaining('CHI TIẾT SẢNH ĐẤU'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 4. MatchHistoryScreen empty state
        await tester.pumpWidget(MaterialApp(
          home: MatchHistoryScreen(
            key: const ValueKey('history_set_02'),
            sets: sets,
            initialSetId: 'set_02_elements',
          ),
        ));
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump(const Duration(milliseconds: 150));
        expect(find.textContaining('Chưa có trận đấu nào'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // 5. GameScreen Game Over overlay
        final gc = GameController.newMatch(s1, rankTier: RankTier.gold, rankDivision: 3, rankLp: 40);
        gc.match.phase = MatchPhase.gameOver;
        await gc.finalizeMatchIfNeeded();
        await tester.pumpWidget(MaterialApp(home: GameScreen(controller: gc)));
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('Chơi lại'), findsOneWidget);
        expect(find.text('Lịch sử'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
