import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/augments_data.dart';
import 'package:pocket_tactics/data/champion_combat_profiles.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/engine/trait_mechanics.dart';
import 'package:pocket_tactics/engine/unit_stat_calculator.dart';
import 'package:pocket_tactics/models/combat_state.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String filename) {
  final raw = jsonDecode(File('assets/sets/$filename').readAsStringSync())
      as Map<String, dynamic>;
  return SetDefinition.fromJson(raw);
}

ChampionCombatProfile _resolveProfile(ChampionDefinition c) =>
    ChampionCombatProfile.resolve(
      name: c.name,
      range: c.range,
      spriteArchetype: c.spriteArchetype,
      ability: c.ability,
    );

PlayerState _makePlayer(
  String id,
  List<UnitInstance> units, {
  bool isHuman = true,
  List<String> augmentIds = const [],
}) =>
    PlayerState(
      id: id,
      name: id,
      isHuman: isHuman,
      avatarColorHex: '#38BDF8',
      units: units,
      augmentIds: List<String>.from(augmentIds),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 1 — SSOT Engine Foundation', () {
    test('Set 4.5 Samira 3★ has zero phantom shield, DR, lifesteal, or CC immunity', () {
      final s4 = _loadSet('set_04_fates.json');
      final p0 = _makePlayer('p0', [
        UnitInstance(
          id: 'sam',
          championId: 's4_samira',
          starLevel: 3,
          boardRow: 6,
          boardCol: 3,
        ),
      ]);
      final p1 = _makePlayer(
        'p1',
        [
          UnitInstance(
            id: 'e1',
            championId: 's4_garen',
            starLevel: 2,
            boardRow: 4,
            boardCol: 3,
          ),
        ],
        isHuman: false,
      );

      final eng = CombatEngine(set: s4, player: p0, enemyPlayer: p1, seed: 1);
      final sam = eng.units.firstWhere((u) => u.championId == 's4_samira');
      expect(sam.shield, equals(0.0));
      expect(sam.lifesteal, equals(0.0));
      expect(sam.damageReduction, equals(0.0));
      expect(sam.ccImmuneTimer, equals(0.0));

      sam.mana = sam.maxMana;
      for (int i = 0; i < 15 && !eng.finished; i++) {
        eng.tick(1 / 30);
      }
      expect(sam.shield, equals(0.0),
          reason: 'Inferno Trigger must NOT grant a phantom shield');
    });

    test('SignatureSkill decoupling prevents cross-season hijacking', () {
      final s1 = _loadSet('set_01_classic.json');
      final s2 = _loadSet('set_02_elements.json');
      final s3 = _loadSet('set_03_galaxies.json');
      final s4 = _loadSet('set_04_fates.json');
      final s5 = _loadSet('set_05_reckoning.json');
      final s14 = _loadSet('set_14_cyber.json');

      for (final (s, id) in [
        (s1, 's1_zed'),
        (s3, 's3_zed'),
        (s4, 's4_zed'),
        (s14, 's14_zed'),
      ]) {
        final c = s.getChampion(id)!;
        expect(_resolveProfile(c).signature, equals(SignatureSkill.none),
            reason: '$id should not inherit cross-season signature');
        expect(c.ability.customHandlerKey, isNull,
            reason: '$id should not inherit zed_clone customHandlerKey');
      }

      expect(_resolveProfile(s2.getChampion('s2_zed')!).signature,
          equals(SignatureSkill.zedShadow));
      expect(_resolveProfile(s4.getChampion('s4_diana')!).signature,
          equals(SignatureSkill.dianaOrbs));
      expect(s4.getChampion('s4_diana')!.ability.dealsDamage, isTrue);
      expect(_resolveProfile(s4.getChampion('s4_lee_sin')!).signature,
          equals(SignatureSkill.leeSinKick));
      expect(_resolveProfile(s5.getChampion('s5_lee_sin')!).signature,
          equals(SignatureSkill.none));
    });

    test('Set 4.5 Vanguard has no S12 shield, Brawler has no double-dip, Keeper has no double-shield', () {
      final s4 = _loadSet('set_04_fates.json');

      // Vanguard (2): Garen + Wukong -> zero opening shield
      final vanP = _makePlayer('p0', [
        UnitInstance(id: 'v1', championId: 's4_garen', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'v2', championId: 's4_wukong', starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final foeP = _makePlayer('p1', [
        UnitInstance(id: 'f1', championId: 's4_yasuo', starLevel: 1, boardRow: 4, boardCol: 5),
      ], isHuman: false);
      final vanEng = CombatEngine(set: s4, player: vanP, enemyPlayer: foeP, seed: 2);
      for (final u in vanEng.units.where((x) => x.team == 0)) {
        expect(u.shield, equals(0.0),
            reason: 'Set 4.5 Vanguard must NOT leak Set 12 opening shield');
      }

      // Brawler (2): Tahm Kench + Maokai -> HP equals UnitStatCalculator exactly
      final brawP = _makePlayer('p0', [
        UnitInstance(id: 'b1', championId: 's4_tahm_kench', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'b2', championId: 's4_maokai', starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final brawSyn = SynergyCalculator.calculate(brawP.boardUnits, s4);
      final expectedTk = UnitStatCalculator.calculate(
        champion: s4.getChampion('s4_tahm_kench')!,
        set: s4,
        unit: brawP.boardUnits.first,
        player: brawP,
        synergies: brawSyn,
      );
      final brawEng = CombatEngine(set: s4, player: brawP, enemyPlayer: foeP, seed: 3);
      final tk = brawEng.units.firstWhere((u) => u.championId == 's4_tahm_kench');
      expect(tk.maxHp, closeTo(expectedTk.maxHp.total, 0.5),
          reason: 'Set 4.5 Brawler must NOT double-dip flat HP');

      // Keeper (2): Jarvan IV + Kennen adjacent -> single shield only
      final keepP = _makePlayer('p0', [
        UnitInstance(id: 'k1', championId: 's4_jarvan', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'k2', championId: 's4_kennen', starLevel: 1, boardRow: 4, boardCol: 3),
      ]);
      final keepSyn = SynergyCalculator.calculate(keepP.boardUnits, s4);
      final keepBonusShield = keepSyn.traits
          .firstWhere((t) => t.trait.id == 'keeper')
          .activeTier!
          .bonus
          .shield;
      final keepEng = CombatEngine(set: s4, player: keepP, enemyPlayer: foeP, seed: 4);
      final j4 = keepEng.units.firstWhere((u) => u.championId == 's4_jarvan');
      expect(j4.shield, closeTo(keepBonusShield, 0.5),
          reason: 'Set 4.5 Keeper must NOT double-shield from JSON + hardcoded applyBoardStart');
    });

    test('TraitMechanicSpec tierParams execute in static and combatStart hooks', () {
      final dummyUnit = CombatUnit(
        uid: '0_t1',
        championId: 'test',
        name: 'Test',
        team: 0,
        starLevel: 1,
        isChosen: false,
        cost: 1,
        traits: const ['custom_t'],
        itemIds: const [],
        spriteArchetype: 'sword',
        primaryColor: const Color(0xFFFFFFFF),
        secondaryColor: const Color(0xFF000000),
        accentColor: const Color(0xFF38BDF8),
        ability: const AbilityDefinition(
          name: 'Test',
          description: 'Test',
          type: AbilityType.singleNuke,
          power: 100,
        ),
        row: 4,
        col: 2,
        maxHp: 1000,
        ad: 50,
        ap: 100,
        attackSpeed: 0.7,
        range: 1,
        armor: 20,
        mr: 20,
        mana: 0,
        maxMana: 60,
      );
      final staticTrait = TraitDefinition(
        id: 'custom_t',
        name: 'Custom',
        description: 'Custom',
        colorHex: '#38BDF8',
        isOrigin: false,
        mechanicKey: 'custom_m',
        mechanicSpec: const TraitMechanicSpec(
          trigger: 'static',
          scope: 'trait',
          atom: 'stat_bonus',
          tierParams: [
            {'hp': 250, 'ap': 30},
            {'hp': 500, 'ap': 60},
          ],
        ),
        tiers: const [
          TraitTier(count: 2, tier: 'bronze', label: '2', bonus: StatBonus()),
          TraitTier(count: 4, tier: 'silver', label: '4', bonus: StatBonus()),
        ],
      );
      TraitMechanics.applySpawnStats(
        dummyUnit,
        const {'custom_m': 2},
        isTeamWideWild4: false,
        activeSpecs: [
          ActiveTraitMechanic(
            trait: staticTrait,
            spec: staticTrait.mechanicSpec!,
            tierIndex: 2,
          ),
        ],
      );
      expect(dummyUnit.maxHp, closeTo(1500.0, 0.1));
      expect(dummyUnit.ap, closeTo(160.0, 0.1));
    });
  });

  group('Phase 2A — Augments (100) & Portals (21) Declarative SSOT', () {
    test('All 100 augments execute cleanly via GameController.pickAugment', () {
      final s16 = _loadSet('set_16_lore.json');
      final allAugs = AugmentsData.allWithSeasonal;
      expect(allAugs.length, equals(100));
      for (final aug in allAugs) {
        final gc = GameController.newMatch(s16);
        gc.match.phase = MatchPhase.augmentSelect;
        gc.match.offeredAugmentIds = [aug.id];
        gc.human.units.add(UnitInstance(
          id: 'u1',
          championId: s16.champions.first.id,
          starLevel: 1,
          boardRow: 4,
          boardCol: 3,
        ));
        final goldBefore = gc.human.gold;
        final bagBefore = gc.human.itemBag.length;
        final rerollBefore = gc.human.freeRerolls;
        final hpBefore = gc.human.hp;
        final xpBefore = gc.human.xp;
        final lvlBefore = gc.human.level;
        final snaxBefore = gc.human.powerSnaxCount;
        final unlockBefore = gc.human.unlockedChampionIds.length;
        gc.pickAugment(aug.id);
        expect(gc.human.augmentIds, contains(aug.id));
        if (aug.instantGold > 0) {
          expect(gc.human.gold, greaterThanOrEqualTo(goldBefore + aug.instantGold),
              reason: '${aug.id} gold');
        }
        if (aug.instantFreeRerolls > 0 || aug.freeRerollsPerRound > 0) {
          expect(
            gc.human.freeRerolls,
            greaterThanOrEqualTo(
                rerollBefore + aug.instantFreeRerolls + aug.freeRerollsPerRound),
            reason: '${aug.id} rerolls',
          );
        }
        if (aug.instantPlayerHp > 0 && hpBefore < 125) {
          expect(gc.human.hp, greaterThan(hpBefore), reason: '${aug.id} HP');
        }
        if (aug.instantXp > 0) {
          expect(gc.human.level > lvlBefore || gc.human.xp > xpBefore, isTrue,
              reason: '${aug.id} XP');
        }
        if (aug.bonusPowerSnax > 0) {
          expect(gc.human.powerSnaxCount,
              equals(snaxBefore + aug.bonusPowerSnax));
        }
        if (aug.unlockInstantCount > 0) {
          expect(gc.human.unlockedChampionIds.length,
              equals(unlockBefore + aug.unlockInstantCount),
              reason: '${aug.id} unlockInstantCount');
        }
        final expectedItems = aug.bonusComponents +
            aug.bonusArtifacts +
            aug.bonusRadiants +
            aug.bonusSupports +
            aug.bonusShadows +
            aug.bonusEmblems +
            aug.bonusSeasonalItems +
            aug.bonusDuplicators +
            aug.bonusSpatulas +
            aug.bonusFryingPans +
            aug.bonusReforgers;
        if (expectedItems > 0) {
          expect(gc.human.itemBag.length, equals(bagBefore + expectedItems),
              reason: '${aug.id} item drops');
        }
      }
    });

    test('s7_lagoon_seastone & s9_bilgewater_barrage & S8 Hero Augments match UI == Combat', () {
      final s7 = _loadSet('set_07_dragons.json');
      final s8 = _loadSet('set_08_monsters.json');
      final carry = UnitInstance(
        id: 'c1',
        championId: s8.champions.firstWhere((c) => c.range >= 3).id,
        starLevel: 2,
        boardRow: 6,
        boardCol: 3,
        itemIds: const ['infinity_edge'],
      );
      final tank = UnitInstance(
        id: 't1',
        championId: s8.champions.firstWhere((c) => c.range == 1).id,
        starLevel: 2,
        boardRow: 4,
        boardCol: 3,
      );
      final p0 = _makePlayer(
        'p0',
        [carry, tank],
        augmentIds: const [
          's7_lagoon_seastone',
          's9_bilgewater_barrage',
          's8_hero_carry_blade',
          's8_hero_tank_titan',
        ],
      );
      final p1 = _makePlayer('p1', [
        UnitInstance(id: 'e1', championId: s8.champions.first.id, starLevel: 1, boardRow: 4, boardCol: 2),
      ], isHuman: false);

      final eng = CombatEngine(set: s8, player: p0, enemyPlayer: p1, seed: 5);
      final syn = SynergyCalculator.calculate(p0.boardUnits, s8);
      final cUi = UnitStatCalculator.calculate(
        champion: s8.getChampion(carry.championId)!,
        set: s8,
        unit: carry,
        player: p0,
        synergies: syn,
        augmentBonus: UnitStatCalculator.augmentBonusForUnit(p0, carry, s8),
      );
      final cLive = eng.units.firstWhere((u) => u.sourceUnitId == carry.id);
      expect(cLive.ap, closeTo(cUi.ap.total, 0.5));
      expect(cLive.damageAmp, closeTo(cUi.damageAmp.total, 0.01));
      expect(cLive.ad, closeTo(cUi.ad.total, 0.5));
      expect(cLive.damageAmp, greaterThanOrEqualTo(0.20),
          reason: 's9_bilgewater_barrage +20% amp must apply in combat');
      expect(cLive.ap, greaterThanOrEqualTo(120.0),
          reason: 's7_lagoon_seastone +20 AP must apply in combat');

      final tUi = UnitStatCalculator.calculate(
        champion: s8.getChampion(tank.championId)!,
        set: s8,
        unit: tank,
        player: p0,
        synergies: syn,
        augmentBonus: UnitStatCalculator.augmentBonusForUnit(p0, tank, s8),
      );
      final tLive = eng.units.firstWhere((u) => u.sourceUnitId == tank.id);
      expect(tLive.maxHp, closeTo(tUi.maxHp.total, 0.5));
      expect(s7.seasonNumber, equals(7));
    });

    test('Portal fixes: item_portal gives 2 components, reg_bandle ignores pris_new_recruit, reg_void grants +5 total XP', () {
      final s9 = _loadSet('set_09_runeterra.json');
      final gcItem = GameController.newMatch(s9);
      gcItem.match.phase = MatchPhase.portalSelect;
      gcItem.pickPortal('item_portal');
      expect(gcItem.human.itemBag.length, equals(2));

      final gcBandle = GameController.newMatch(s9);
      gcBandle.match.activePortalId = 'reg_bandle';
      gcBandle.human.bonusMaxUnits = 1; // simulate pris_new_recruit already owned
      gcBandle.human.level = 5;
      gcBandle.human.xp = ShopManager.xpToNextLevel[5]! - 4;
      gcBandle.human.gold = 10;
      gcBandle.buyXp();
      expect(gcBandle.human.level, equals(6));
      expect(gcBandle.human.bonusMaxUnits, equals(2),
          reason: 'reg_bandle must grant +1 slot at Lv6 even with pris_new_recruit');

      final gcVoid = GameController.newMatch(s9);
      gcVoid.match.activePortalId = 'reg_void';
      gcVoid.match.phase = MatchPhase.carousel;
      gcVoid.match.stage = 2;
      gcVoid.match.round = 4;
      gcVoid.human.level = 5;
      gcVoid.human.xp = 0;
      gcVoid.finishCarouselNow();
      expect(gcVoid.human.xp, equals(5),
          reason: 'reg_void gives base 2 + 3 bonus XP per round');
    });
  });

  group('Phase 2B — Emblems (304 across 19 sets)', () {
    test('Duplicate-trait emblem equip (direct & crafted) is blocked and duplicate-copy synergy does not double count', () {
      final s4 = _loadSet('set_04_fates.json');
      final dsTrait = s4.traits.firstWhere((t) => t.id == 'dragonsoul');
      final dsChamp = s4.champions.firstWhere((c) => c.traits.contains('dragonsoul'));
      final u = UnitInstance(id: 'u1', championId: dsChamp.id, starLevel: 1, boardRow: 4, boardCol: 2);

      // Direct emblem blocked
      final (_, canDirect) = ShopManager.previewEquipResult(u, 'emblem_rod', set: s4);
      expect(canDirect, isFalse, reason: '${dsChamp.id} already has ${dsTrait.id}');
      final p = _makePlayer('p0', [u]);
      p.itemBag.add('emblem_rod');
      expect(ShopManager.equipItemOnUnit(p, u, 'emblem_rod', set: s4), isFalse);

      // Crafted spatula + rod -> emblem_rod blocked
      u.itemIds.add('spatula');
      final (_, canCraft) = ShopManager.previewEquipResult(u, 'rod', set: s4);
      expect(canCraft, isFalse);
      p.itemBag.add('rod');
      expect(ShopManager.equipItemOnUnit(p, u, 'rod', set: s4), isFalse);

      // Duplicate copy holding innate-trait emblem must NOT double-count in SynergyCalculator
      final copy1 = UnitInstance(id: 'c1', championId: dsChamp.id, starLevel: 1, boardRow: 4, boardCol: 2);
      final copy2 = UnitInstance(
        id: 'c2',
        championId: dsChamp.id,
        starLevel: 1,
        boardRow: 4,
        boardCol: 3,
        itemIds: const ['emblem_rod'],
      );
      final syn = SynergyCalculator.calculate([copy1, copy2], s4);
      final dsCount = syn.traits.firstWhere((t) => t.trait.id == 'dragonsoul').count;
      expect(dsCount, equals(1),
          reason: 'Duplicate copy wearing innate emblem must not double-count');
    });
  });

  group('Phase 2C — All 185 Items Runtime Parity', () {
    CombatEngine makeDuel(
      SetDefinition s, {
      List<String> heroItems = const [],
      List<String> foeItems = const [],
      int heroCol = 2,
      int foeCol = 3,
      int heroRow = 4,
      int foeRow = 4,
      String? heroChamp,
      String? foeChamp,
      List<UnitInstance> extraAllies = const [],
      List<UnitInstance> extraFoes = const [],
    }) {
      final p0 = _makePlayer('p0', [
        UnitInstance(
          id: 'h',
          championId: heroChamp ?? 's4_garen',
          starLevel: 2,
          boardRow: heroRow,
          boardCol: heroCol,
          itemIds: heroItems,
        ),
        ...extraAllies,
      ]);
      final p1 = _makePlayer(
        'p1',
        [
          UnitInstance(
            id: 'f',
            championId: foeChamp ?? 's4_tahm_kench',
            starLevel: 2,
            boardRow: foeRow,
            boardCol: foeCol,
            itemIds: foeItems,
          ),
          ...extraFoes,
        ],
        isHuman: false,
      );
      return CombatEngine(set: s, player: p0, enemyPlayer: p1, seed: 42);
    }

    test('Newly wired 7 item passives execute in combat', () {
      final s4 = _loadSet('set_04_fates.json');

      // 1. Obsidian Cleaver (sunder + shred)
      final e1 = makeDuel(s4, heroItems: const ['sup_obsidian_cleaver']);
      final f1 = e1.units.firstWhere((u) => u.sourceUnitId == 'f');
      for (int i = 0; i < 60 && f1.sunderTimer == 0; i++) {
        e1.tick(1 / 30);
      }
      expect(f1.sunderTimer, greaterThan(0));
      expect(f1.shredTimer, greaterThan(0));

      // 2. Wit's End (bonus magic damage + heal)
      final e2 = makeDuel(s4, heroItems: const ['art_wits_end']);
      final h2 = e2.units.firstWhere((u) => u.sourceUnitId == 'h');
      h2.hp = h2.maxHp * 0.5;
      for (int i = 0; i < 60 && h2.magicDamageDealt == 0; i++) {
        e2.tick(1 / 30);
      }
      expect(h2.magicDamageDealt, greaterThan(0));
      expect(h2.healingDone, greaterThan(0));

      // 3. Lich Bane (post-cast bonus magic damage)
      final e3 = makeDuel(s4, heroItems: const ['art_lich_bane']);
      final h3 = e3.units.firstWhere((u) => u.sourceUnitId == 'h');
      h3.lichBaneReady = true;
      for (int i = 0; i < 60 && h3.lichBaneReady; i++) {
        e3.tick(1 / 30);
      }
      expect(h3.lichBaneReady, isFalse);
      expect(h3.magicDamageDealt, greaterThan(100));

      // 4. Blighting Jewel (MR shred + mana gain on magic hit)
      final e4 = makeDuel(s4, heroItems: const ['art_blighting_jewel'], heroChamp: 's4_veigar');
      final h4 = e4.units.firstWhere((u) => u.sourceUnitId == 'h');
      final f4 = e4.units.firstWhere((u) => u.sourceUnitId == 'f');
      final startMr = f4.mr;
      h4.mana = h4.maxMana;
      for (int i = 0; i < 60 && f4.mr >= startMr; i++) {
        e4.tick(1 / 30);
      }
      expect(f4.mr, lessThan(startMr));

      // 5. Innervating Locket (on-hit mana + heal)
      final e5 = makeDuel(s4, heroItems: const ['art_innervating_locket']);
      final h5 = e5.units.firstWhere((u) => u.sourceUnitId == 'h');
      h5.hp = h5.maxHp * 0.5;
      for (int i = 0; i < 60 && h5.healingDone == 0; i++) {
        e5.tick(1 / 30);
      }
      expect(h5.healingDone, greaterThan(0));

      // 6. Eternal Winter (chill attacker & freeze every 7th hit)
      final e6 = makeDuel(s4, heroItems: const ['art_eternal_winter']);
      final h6 = e6.units.firstWhere((u) => u.sourceUnitId == 'h');
      final f6 = e6.units.firstWhere((u) => u.sourceUnitId == 'f');
      h6.maxHp = 99999;
      h6.hp = 99999;
      f6.maxHp = 99999;
      f6.hp = 99999;
      f6.attackSpeed = 1.0;
      for (int i = 0; i < 600 && h6.eternalWinterHits < 7; i++) {
        e6.tick(1 / 30);
      }
      expect(h6.eternalWinterHits, greaterThanOrEqualTo(7));
      expect(f6.chillTimer, greaterThan(0));

      // 7. Unending Despair (shield-break AoE) & Unstable Chemtech (death AoE)
      final e7 = makeDuel(s4, heroItems: const ['art_unending_despair']);
      final h7 = e7.units.firstWhere((u) => u.sourceUnitId == 'h');
      final f7 = e7.units.firstWhere((u) => u.sourceUnitId == 'f');
      h7.shield = 200;
      h7.prevShieldAmount = 200;
      f7.ad = 400;
      for (int i = 0; i < 90 && h7.magicDamageDealt == 0; i++) {
        e7.tick(1 / 30);
      }
      expect(h7.magicDamageDealt, greaterThan(0),
          reason: 'Unending Despair must blast AoE magic dmg when shield breaks');

      final e7b = makeDuel(s4, heroItems: const ['zaun_unstable_chemtech']);
      final h7b = e7b.units.firstWhere((u) => u.sourceUnitId == 'h');
      final f7b = e7b.units.firstWhere((u) => u.sourceUnitId == 'f');
      h7b.hp = 10;
      h7b.shield = 0;
      f7b.ad = 500;
      for (int i = 0; i < 60 && h7b.alive; i++) {
        e7b.tick(1 / 30);
      }
      expect(h7b.magicDamageDealt, greaterThan(0),
          reason: 'Unstable Chemtech must explode AoE magic dmg on death');
    });

    test('Fixed mismapped items, scoped %HP passives, and syncUnitItemsMidCombat', () {
      final s4 = _loadSet('set_04_fates.json');

      // Hullcrusher isolated frontline bonus
      final hull = makeDuel(s4, heroItems: const ['art_hullcrusher']);
      final hullHero = hull.units.firstWhere((u) => u.sourceUnitId == 'h');
      final baseDef = s4.getChampion('s4_garen')!;
      expect(hullHero.maxHp,
          greaterThan(baseDef.hp * CombatEngine.starHpMult(2, baseDef.cost) + 1100));

      // Horizon Focus: 20% maxHp true damage on stun
      final hf = makeDuel(s4, heroItems: const ['art_horizon_focus'], heroChamp: 's4_jax');
      final hfHero = hf.units.firstWhere((u) => u.sourceUnitId == 'h');
      final hfFoe = hf.units.firstWhere((u) => u.sourceUnitId == 'f');
      hfFoe.maxHp = 5000;
      hfFoe.hp = 5000;
      hfHero.mana = hfHero.maxMana;
      for (int i = 0; i < 60 && hfHero.trueDamageDealt == 0; i++) {
        hf.tick(1 / 30);
      }
      expect(hfHero.trueDamageDealt, greaterThanOrEqualTo(900.0));

      // Infinity Force pure stats (no HoJ roll)
      expect(ItemsData.byId('art_infinity_force')!.passiveKey, isNull);

      // Exo Chassis 35% shield with NO Crownguard 8s AP
      final exo = makeDuel(s4, heroItems: const ['exo_chassis']);
      final exoHero = exo.units.firstWhere((u) => u.sourceUnitId == 'h');
      expect(exoHero.shield, closeTo(exoHero.maxHp * 0.35, 1.0));
      final startAp = exoHero.ap;
      for (int i = 0; i < 270; i++) {
        exo.tick(1 / 30);
      }
      expect(exoHero.ap, closeTo(startAp, 0.1));

      // Chalice +30 AP / +3 MPS & Moonstone periodic heal
      final sup = makeDuel(s4, heroItems: const ['sup_chalice', 'sup_moonstone']);
      final supHero = sup.units.firstWhere((u) => u.sourceUnitId == 'h');
      expect(supHero.ap, closeTo(160.0, 0.5)); // 100 + 30 item + 30 aura
      expect(supHero.manaPerSec, closeTo(8.0, 0.1)); // 3 item + 3 aura + 2 moonstone
      supHero.hp = supHero.maxHp * 0.4;
      for (int i = 0; i < 150 && supHero.healingDone == 0; i++) {
        sup.tick(1 / 30);
      }
      expect(supHero.healingDone, greaterThanOrEqualTo(100));

      // Shadow Gargoyle periodic heal per targeting enemy
      final sg = makeDuel(s4, heroItems: const ['shd_gargoyle']);
      final sgHero = sg.units.firstWhere((u) => u.sourceUnitId == 'h');
      sgHero.hp = sgHero.maxHp * 0.5;
      for (int i = 0; i < 90 && sgHero.healingDone == 0; i++) {
        sg.tick(1 / 30);
      }
      expect(sgHero.healingDone, greaterThan(0));

      // Prowler's Claw on-kill AS buff + untargetable
      final pc = makeDuel(s4, heroItems: const ['art_prowlers_claw'], extraFoes: [
        UnitInstance(id: 'f2', championId: 's4_yasuo', starLevel: 1, boardRow: 2, boardCol: 5),
      ]);
      final pcHero = pc.units.firstWhere((u) => u.sourceUnitId == 'h');
      final pcFoe = pc.units.firstWhere((u) => u.sourceUnitId == 'f');
      pcFoe.hp = 10;
      pcHero.ad = 200;
      for (int i = 0; i < 60 && pcFoe.alive; i++) {
        pc.tick(1 / 30);
      }
      expect(pcHero.asBuffAmount, greaterThanOrEqualTo(0.40));

      // Scoped %HP: ink_vitality/zaun_hextech_exoskeleton NO +9% HP; chem_pill_armor NO +7% HP
      final base = UnitStatCalculator.calculate(champion: baseDef, set: s4).maxHp.total;
      final inkHp = UnitStatCalculator.calculate(
        champion: baseDef,
        set: s4,
        itemIdsOverride: const ['ink_vitality'],
      ).maxHp.total;
      expect(inkHp, closeTo(base + 480.0, 0.5));
      final chemHp = UnitStatCalculator.calculate(
        champion: baseDef,
        set: s4,
        itemIdsOverride: const ['chem_pill_armor'],
      ).maxHp.total;
      expect(chemHp, closeTo(base + 720.0, 0.5));

      // syncUnitItemsMidCombat syncs Artifact/Radiant flags onto live combat unit
      final mid = makeDuel(s4);
      final src = UnitInstance(
        id: 'h',
        championId: 's4_garen',
        starLevel: 2,
        boardRow: 4,
        boardCol: 2,
        itemIds: const ['art_wits_end', 'rad_guinsoo', 'art_unending_despair'],
      );
      expect(mid.syncUnitItemsMidCombat(src), isTrue);
      final live = mid.units.firstWhere((u) => u.sourceUnitId == 'h');
      expect(live.hasWitsEnd, isTrue);
      expect(live.radiantGuinsooCount, equals(1));
      expect(live.hasUnendingDespair, isTrue);
    });
  });
}
