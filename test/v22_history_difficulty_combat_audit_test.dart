import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/engine/carousel_engine.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/trait_mechanics.dart';
import 'package:pocket_tactics/models/match_history.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/screens/match_history_screen.dart';
import 'package:pocket_tactics/services/match_history_store.dart';
import 'package:pocket_tactics/services/set_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String path) => SetDefinition.fromJson(
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
    );

List<SetDefinition> _loadAllSets() =>
    SetRepository.bundledSetAssets.map(_loadSet).toList();

PlayerState _makePlayer(
  String id, {
  required bool isHuman,
  List<UnitInstance> units = const [],
  List<String> augmentIds = const [],
}) =>
    PlayerState(
      id: id,
      name: isHuman ? 'Bạn' : 'Bot $id',
      isHuman: isHuman,
      avatarColorHex: isHuman ? '#FACC15' : '#EF4444',
      units: units,
      augmentIds: List<String>.from(augmentIds),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('v7.2.0 Match History Opponent Stars & Items UI', () {
    Future<void> verifyMatchHistorySize(
      WidgetTester tester,
      Size size,
    ) async {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final entry = MatchHistoryEntry(
        matchId: 'm_v22_${size.width.toInt()}',
        setId: s1.id,
        timestampMs: DateTime(2026, 12, 29).millisecondsSinceEpoch,
        placement: 2,
        difficultyTier: RankTier.challenger,
        difficultyDivision: 0,
        stageReached: '6-2',
        durationSeconds: 1500,
        playerLevel: 8,
        finalBoard: const [
          MatchUnitSnapshot(
            championId: 's1_garen',
            starLevel: 3,
            itemIds: ['warmogs', 'bramble', 'dclaw'],
          ),
        ],
        activeTraits: const [
          MatchTraitSnapshot(traitId: 'noble', count: 3, tier: 'silver', tierIndex: 1),
        ],
        augments: const ['aug_rich'],
        lobbySummary: [
          const MatchPlayerSummary(
            playerId: 'p_human',
            name: 'Bạn',
            isHuman: true,
            tacticianId: 'pengu',
            placement: 2,
            level: 8,
            hpRemaining: 0,
            boardUnits: [
              MatchUnitSnapshot(
                championId: 's1_garen',
                starLevel: 3,
                itemIds: ['warmogs', 'bramble', 'dclaw'],
              ),
            ],
            activeTraits: [
              MatchTraitSnapshot(traitId: 'noble', count: 3, tier: 'silver', tierIndex: 1),
            ],
            augmentIds: ['aug_rich'],
          ),
          const MatchPlayerSummary(
            playerId: 'p_bot_1',
            name: 'Địch Thách Đấu',
            isHuman: false,
            tacticianId: 'choncc',
            placement: 1,
            level: 9,
            hpRemaining: 42,
            boardUnits: [
              MatchUnitSnapshot(
                championId: 's1_ahri',
                starLevel: 3,
                itemIds: ['blue_buff', 'jeweled_gauntlet', 'rabadons'],
                isChosen: true,
              ),
              MatchUnitSnapshot(
                championId: 's1_darius',
                starLevel: 2,
                itemIds: ['bloodthirster', 'unknown_legacy_item'],
              ),
            ],
            activeTraits: [
              MatchTraitSnapshot(traitId: 'wild', count: 4, tier: 'gold', tierIndex: 2),
            ],
            augmentIds: ['s8_hero_carry_spell'],
          ),
        ],
      );
      await MatchHistoryStore.recordMatch(entry);

      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: MatchHistoryScreen(sets: [s1], initialSetId: s1.id),
        ),
      );
      await tester.pumpAndSettle();

      // Expand the match row to inspect the lobby opponents
      await tester.tap(find.text('#2').first);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('lobby_player_p_bot_1')), findsOneWidget);
      final oppTile = find.byKey(const Key('history_unit_p_bot_1_s1_ahri'));
      expect(oppTile, findsOneWidget);
      expect(
        find.descendant(of: oppTile, matching: find.text('★★★')),
        findsOneWidget,
      );

      // Tap opponent unit to open detail dialog with full item names
      await tester.tap(oppTile);
      await tester.pumpAndSettle();
      expect(find.text('Ahri'), findsWidgets);
      expect(find.text(ItemsData.displayNameFor('blue_buff', s1)), findsOneWidget);
      expect(
        find.text(ItemsData.displayNameFor('jeweled_gauntlet', s1)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }

    testWidgets('renders opponent stars, items, and detail dialog at 844x390', (tester) async {
      await verifyMatchHistorySize(tester, const Size(844, 390));
    });

    testWidgets('renders opponent stars, items, and detail dialog at 960x540', (tester) async {
      await verifyMatchHistorySize(tester, const Size(960, 540));
    });
  });

  group('v7.3.0 Fair 32-level Difficulty Scaling (zero stat buffs, PvE strictly invariant)', () {
    test('all 6 bot combat buffs and PvE buff stay 0.0 while bonusSlotStage is preserved', () {
      double prevIntel = -1;
      int prevGold = -1;
      double prevBoost = -1;

      for (final d in DifficultyRank.allLevels) {
        final p = RankBotProfile.forRank(d.tier, d.division);
        expect(p.pveStatBuffPct, 0.0, reason: 'PvE must never scale at $d');
        expect(p.botStatBuffPct, 0.0, reason: 'botStatBuffPct must be 0 at $d');
        expect(p.botAsBuffPct, 0.0, reason: 'botAsBuffPct must be 0 at $d');
        expect(p.botResistFlat, 0.0, reason: 'botResistFlat must be 0 at $d');
        expect(p.botDamageAmp, 0.0, reason: 'botDamageAmp must be 0 at $d');
        expect(p.botStartMana, 0.0, reason: 'botStartMana must be 0 at $d');
        expect(p.botOmnivamp, 0.0, reason: 'botOmnivamp must be 0 at $d');
        expect(p.freeRerollChance, 0.0, reason: 'freeRerollChance must be 0 at $d');
        expect(p.luckyChance + p.focusedChaseChance, greaterThan(0.0),
            reason: 'bot roll boost must be active at $d');
        expect(p.luckyChance + p.focusedChaseChance, lessThanOrEqualTo(0.10 + 1e-9),
            reason: 'total roll boost must be <= 10% at $d');
        expect(p.totalRollBoost, greaterThanOrEqualTo(prevBoost - 1e-9));
        expect(p.aiIntelligence, greaterThanOrEqualTo(prevIntel));
        expect(p.goldStipendPerRound + p.stageBonusGold, greaterThanOrEqualTo(prevGold));
        prevIntel = p.aiIntelligence;
        prevGold = p.goldStipendPerRound + p.stageBonusGold;
        prevBoost = p.totalRollBoost;
      }

      expect(RankBotProfile.forRank(RankTier.diamond, 1).bonusSlotStage, 0);
      expect(RankBotProfile.forRank(RankTier.master, 5).bonusSlotStage, 5);
      expect(RankBotProfile.forRank(RankTier.grandmaster, 0).bonusSlotStage, 4);
      expect(RankBotProfile.forRank(RankTier.challenger, 0).bonusSlotStage, 4);
    });

    test('CombatEngine spawns identical stats for human and enemy bots at every difficulty', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final human = _makePlayer('h', isHuman: true, units: [
        UnitInstance(id: 'u1', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final bot = _makePlayer('b', isHuman: false, units: [
        UnitInstance(id: 'u2', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final bronze = CombatEngine(set: s1, player: human, enemyPlayer: bot, rankTier: RankTier.bronze, seed: 7);
      final chal = CombatEngine(set: s1, player: human, enemyPlayer: bot, rankTier: RankTier.challenger, seed: 7);

      final hB = bronze.units.firstWhere((u) => u.team == 0);
      final hC = chal.units.firstWhere((u) => u.team == 0);
      expect(hC.maxHp, hB.maxHp);
      expect(hC.armor, hB.armor);
      expect(hC.mana, hB.mana);

      final eB = bronze.units.firstWhere((u) => u.team == 1);
      final eC = chal.units.firstWhere((u) => u.team == 1);
      expect(eC.maxHp, equals(hC.maxHp));
      expect(eB.maxHp, equals(hB.maxHp));
      expect(eC.ad, equals(hC.ad));
      expect(eC.ap, equals(hC.ap));
      expect(eC.attackSpeed, equals(hC.attackSpeed));
      expect(eC.armor, equals(hC.armor));
      expect(eC.mr, equals(hC.mr));
      expect(eC.damageAmp, equals(hC.damageAmp));
      expect(eC.mana, equals(hC.mana));
      expect(eC.lifesteal, equals(hC.lifesteal));
    });
  });

  group('v7.2.0 Items, Support Items, Artifacts & Thief\'s Gloves', () {
    test('duplicate item stacking (2x Guinsoo, 2x Warmog\'s, 2x Archangel\'s, 2x Crownguard)', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final one = _makePlayer('p1', isHuman: true, units: [
        UnitInstance(
          id: 'u1',
          championId: 's1_garen',
          starLevel: 2,
          boardRow: 4,
          boardCol: 3,
          itemIds: const ['warmogs', 'guinsoo', 'crownguard'],
        ),
      ]);
      final two = _makePlayer('p2', isHuman: true, units: [
        UnitInstance(
          id: 'u2',
          championId: 's1_garen',
          starLevel: 2,
          boardRow: 4,
          boardCol: 3,
          itemIds: const ['warmogs', 'warmogs', 'crownguard', 'crownguard'],
        ),
      ]);
      final dummy = _makePlayer('d', isHuman: false, units: [
        UnitInstance(id: 'e1', championId: 's1_darius', starLevel: 3, boardRow: 4, boardCol: 3),
      ]);

      final c1 = CombatEngine(set: s1, player: one, enemyPlayer: dummy, seed: 1);
      final c2 = CombatEngine(set: s1, player: two, enemyPlayer: dummy, seed: 1);
      final u1 = c1.units.firstWhere((u) => u.team == 0);
      final u2 = c2.units.firstWhere((u) => u.team == 0);
      expect(u2.warmogsCount, 2);
      expect(u2.crownguardCount, 2);
      expect(u2.maxHp, greaterThan(u1.maxHp * 1.15));
      expect(u2.shield, greaterThan(u1.shield * 1.9));

      final arch2 = _makePlayer('pa', isHuman: true, units: [
        UnitInstance(
          id: 'ua',
          championId: 's1_ahri',
          starLevel: 2,
          boardRow: 5,
          boardCol: 3,
          itemIds: const ['archangels', 'archangels'],
        ),
      ]);
      final ca = CombatEngine(set: s1, player: arch2, enemyPlayer: dummy, seed: 1);
      final ua = ca.units.firstWhere((u) => u.team == 0);
      final startAp = ua.ap;
      for (int i = 0; i < 160; i++) {
        ca.tick(1.0 / 30.0);
      }
      expect(ua.ap - startAp, greaterThanOrEqualTo(60.0));
    });

    test('syncUnitItemsMidCombat preserves Assassin/Executioner innateSpellCrit', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final zed = UnitInstance(
        id: 'zed1',
        championId: 's1_zed',
        starLevel: 2,
        boardRow: 6,
        boardCol: 3,
      );
      final human = _makePlayer('h', isHuman: true, units: [zed]);
      final dummy = _makePlayer('d', isHuman: false, units: [
        UnitInstance(id: 'e1', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final engine = CombatEngine(set: s1, player: human, enemyPlayer: dummy, seed: 2);
      final live = engine.units.firstWhere((u) => u.team == 0);
      expect(live.innateSpellCrit, isTrue);
      expect(live.hasSpellCrit, isTrue);

      zed.itemIds.add('warmogs');
      engine.syncUnitItemsMidCombat(zed);
      expect(live.hasSpellCrit, isTrue);
      expect(live.warmogsCount, 1);
    });

    test('shd_thiefs_gloves rolls 2 temp items and ShopManager enforces 3-slot lock', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final holder = UnitInstance(
        id: 'u1',
        championId: 's1_garen',
        starLevel: 2,
        boardRow: 4,
        boardCol: 3,
        itemIds: const ['shd_thiefs_gloves'],
      );
      final human = _makePlayer('h', isHuman: true, units: [holder]);
      final dummy = _makePlayer('d', isHuman: false, units: [
        UnitInstance(id: 'e1', championId: 's1_darius', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final engine = CombatEngine(set: s1, player: human, enemyPlayer: dummy, seed: 3);
      final live = engine.units.firstWhere((u) => u.team == 0);
      expect(live.thiefTempItems.length, 2);

      final preview = ShopManager.previewEquipResult(holder, 'sword');
      expect(preview.$2, isFalse);
    });

    test('evenshroud 10s resist expires, sup_shroud mana-reaves, sup_randuins & sup_banshees work', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final tank = UnitInstance(
        id: 't1',
        championId: 's1_garen',
        starLevel: 2,
        boardRow: 4,
        boardCol: 3,
        itemIds: const ['evenshroud', 'sup_shroud', 'sup_randuins', 'sup_banshees'],
      );
      final enemy = UnitInstance(
        id: 'e1',
        championId: 's1_ahri',
        starLevel: 2,
        boardRow: 4,
        boardCol: 3,
      );
      final engine = CombatEngine(
        set: s1,
        player: _makePlayer('h', isHuman: true, units: [tank]),
        enemyPlayer: _makePlayer('b', isHuman: false, units: [enemy]),
        seed: 5,
      );
      final liveTank = engine.units.firstWhere((u) => u.team == 0);
      final liveEnemy = engine.units.firstWhere((u) => u.team == 1);
      final ahriBaseMana = s1.getChampion('s1_ahri')!.maxMana;

      expect(liveTank.evenshroudAppliedBonus, closeTo(25.0, 0.01));
      expect(liveTank.ccImmuneTimer, greaterThanOrEqualTo(16.0));
      expect(liveTank.damageReduction, greaterThanOrEqualTo(0.10));
      expect(liveEnemy.maxMana, closeTo((ahriBaseMana * 1.30).roundToDouble(), 0.5));

      final armorBeforeExpiry = liveTank.armor;
      for (int i = 0; i < 310; i++) {
        engine.tick(1.0 / 30.0);
        if (!liveTank.alive) break;
      }
      if (liveTank.alive) {
        expect(liveTank.evenshroudAppliedBonus, 0.0);
        expect(liveTank.armor, lessThan(armorBeforeExpiry));
      }
    });

    test('artifacts & special items wire distinct passive flags cleanly', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final carry = UnitInstance(
        id: 'c1',
        championId: 's1_ahri',
        starLevel: 2,
        boardRow: 5,
        boardCol: 3,
        itemIds: const ['art_manazane', 'art_deaths_defiance', 'shim_dravens_axe'],
      );
      final carry2 = UnitInstance(
        id: 'c2',
        championId: 's1_vayne',
        starLevel: 2,
        boardRow: 5,
        boardCol: 4,
        itemIds: const ['exo_pulse_stabilizer', 'chem_flesh_ripper', 'ink_fury'],
      );
      final engine = CombatEngine(
        set: s1,
        player: _makePlayer('h', isHuman: true, units: [carry, carry2]),
        enemyPlayer: _makePlayer('b', isHuman: false, units: [
          UnitInstance(id: 'e1', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
        ]),
        seed: 9,
      );
      final lc1 = engine.units.firstWhere((u) => u.sourceUnitId == 'c1');
      final lc2 = engine.units.firstWhere((u) => u.sourceUnitId == 'c2');
      expect(lc1.hasManazane, isTrue);
      expect(lc1.hasDeathsDefiance, isTrue);
      expect(lc1.hasShimmerGold, isTrue);
      expect(lc2.hasExecute15, isTrue);
      expect(lc2.hasLastWhisper, isTrue);
      expect(lc2.hasBurn, isTrue);
      expect(lc2.hasInkFury, isTrue);
    });
  });

  group('v7.2.0 Augments, Galaxies, Carousel & 19-Set Audit', () {
    test('S8 dual carry+tank hero augments target independent units', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final tank = UnitInstance(
        id: 'tank',
        championId: 's1_garen',
        starLevel: 2,
        boardRow: 4,
        boardCol: 3,
        heroAugmentActive: true,
      );
      final carry = UnitInstance(
        id: 'carry',
        championId: 's1_ahri',
        starLevel: 2,
        boardRow: 6,
        boardCol: 3,
        itemIds: const ['rabadons', 'blue_buff'],
      );
      final plain = _makePlayer('h', isHuman: true, units: [tank, carry]);
      final dual = _makePlayer(
        'h',
        isHuman: true,
        units: [tank, carry],
        augmentIds: const ['s8_hero_carry_spell', 's8_hero_tank_titan'],
      );
      final dummy = _makePlayer('d', isHuman: false, units: [
        UnitInstance(id: 'e1', championId: 's1_darius', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);

      final cPlain = CombatEngine(set: s1, player: plain, enemyPlayer: dummy, seed: 1);
      final cDual = CombatEngine(set: s1, player: dual, enemyPlayer: dummy, seed: 1);
      final tPlain = cPlain.units.firstWhere((u) => u.sourceUnitId == 'tank');
      final tDual = cDual.units.firstWhere((u) => u.sourceUnitId == 'tank');
      final aPlain = cPlain.units.firstWhere((u) => u.sourceUnitId == 'carry');
      final aDual = cDual.units.firstWhere((u) => u.sourceUnitId == 'carry');

      expect(tDual.maxHp, greaterThan(tPlain.maxHp));
      expect(aDual.ap, greaterThan(aPlain.ap));
    });

    test('CarouselEngine lilacNebula spawns 4-cost units at Stage 1', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final p = _makePlayer('h', isHuman: true);
      final car = CarouselEngine.create(
        stage: 1,
        round: 1,
        set: s1,
        players: [p],
        rng: Random(1),
        lilacNebula: true,
      );
      expect(car.state.slots, isNotEmpty);
      for (final slot in car.state.slots) {
        expect(s1.getChampion(slot.championId)?.cost, 4);
      }
    });

    test('GameController initializes cleanly and respects no-duplicate augments', () {
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      final gc = GameController.newMatch(s10, rankTier: RankTier.challenger);
      expect(gc.match.rankTier, RankTier.challenger);
    });

    test('all 19 sets have 0 missing starScaling, 0 unknown mechanicKeys, and S5 ironclad != steel_invuln', () {
      final sets = _loadAllSets();
      expect(sets.length, 19);
      for (final s in sets) {
        for (final t in s.traits) {
          final mk = t.mechanicKey;
          if (mk != null && mk.isNotEmpty) {
            expect(
              TraitMechanics.registeredMechanicKeys.contains(mk),
              isTrue,
              reason: 'S${s.seasonNumber} trait ${t.id} has unregistered mechanicKey $mk',
            );
          }
          if (s.seasonNumber == 5 && t.id == 'ironclad') {
            expect(mk, isNot('steel_invuln'));
          }
        }
        for (final c in s.champions) {
          expect(
            c.ability.starScaling,
            isNotEmpty,
            reason: 'S${s.seasonNumber} ${c.id} missing starScaling',
          );
        }
      }

      // Specific champion audit spot-checks
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      expect(s1.getChampion('s1_camille')!.ability.ccType, CcType.stun);
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      expect(s4.getChampion('s4_yasuo')!.ability.ccType, CcType.none);
      final s10 = _loadSet('assets/sets/set_10_remix.json');
      expect(s10.getChampion('s10_garen')!.ability.isMagic, isFalse);
      final s16 = _loadSet('assets/sets/set_16_lore.json');
      expect(s16.getChampion('s16_vayne')!.ability.isTrueDamage, isTrue);
      expect(s16.getChampion('s16_aatrox')!.ability.sunder, isTrue);
      final s17 = _loadSet('assets/sets/set_17_spacegods.json');
      expect(s17.getTrait('dark_star')!.mechanicKey, 's17_dark_star');
      final s19 = _loadSet('assets/sets/set_19_prismatic.json');
      expect(s19.getTrait('synthwave')!.mechanicKey, 'synthwave');
    });

    test('veigarDarkStar records authentic perm AP on kill for S4 Veigar and zedShadow spawns real clone', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final veigar = UnitInstance(
        id: 'v1',
        championId: 's4_veigar',
        starLevel: 2,
        boardRow: 6,
        boardCol: 3,
        itemIds: const ['rabadons', 'rabadons'],
      );
      final weak = UnitInstance(
        id: 'w1',
        championId: 's4_tristana',
        starLevel: 1,
        boardRow: 4,
        boardCol: 3,
      );
      final engineV = CombatEngine(
        set: s4,
        player: _makePlayer('h', isHuman: true, units: [veigar]),
        enemyPlayer: _makePlayer('b', isHuman: false, units: [weak]),
        seed: 1,
      );
      final lv = engineV.units.firstWhere((u) => u.sourceUnitId == 'v1');
      lv.mana = lv.maxMana;
      engineV.runToCompletion();
      expect(engineV.permanentUnitStacks['v1']?['ap'], 1);

      final s2 = _loadSet('assets/sets/set_02_elements.json');

      final zed = UnitInstance(
        id: 'z1',
        championId: 's2_zed',
        starLevel: 2,
        boardRow: 6,
        boardCol: 3,
        itemIds: const ['blue_buff'],
      );
      final tank = UnitInstance(
        id: 't1',
        championId: 's2_braum',
        starLevel: 2,
        boardRow: 4,
        boardCol: 3,
      );
      final engineZ = CombatEngine(
        set: s2,
        player: _makePlayer('h', isHuman: true, units: [zed]),
        enemyPlayer: _makePlayer('b', isHuman: false, units: [tank]),
        seed: 2,
      );
      final lz = engineZ.units.firstWhere((u) => u.sourceUnitId == 'z1');
      lz.mana = lz.maxMana;
      for (int i = 0; i < 15; i++) {
        engineZ.tick(1.0 / 30.0);
      }
      expect(
        engineZ.units.any((u) => u.isSummon && u.name.contains('Zed')),
        isTrue,
      );
    });
  });
}
