import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/data/tacticians_data.dart';
import 'package:pocket_tactics/engine/carousel_engine.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _load(String path) =>
    SetDefinition.fromJson(jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Tactician damage formula matches exact TFT stage + unit values', () {
    expect(CombatEngine.calculateTacticianDamage(1, 3, isPvE: true), 6);
    expect(CombatEngine.calculateTacticianDamage(1, 1), 2);
    expect(CombatEngine.calculateTacticianDamage(2, 1), 4);
    expect(CombatEngine.calculateTacticianDamage(2, 5), 12);
    expect(CombatEngine.calculateTacticianDamage(3, 4), 13);
    expect(CombatEngine.calculateTacticianDamage(4, 6), 18);
    expect(CombatEngine.calculateTacticianDamage(5, 8), 22);
    expect(CombatEngine.calculateTacticianDamage(7, 3), 19);
  });

  test('All 6 Tacticians and 12 PvE/Summon assets exist on disk', () {
    for (final t in TacticiansData.all) {
      expect(File(t.assetPath).existsSync(), isTrue, reason: 'Missing ${t.assetPath}');
    }
    for (final k in const [
      'minion_melee', 'minion_caster', 'krug', 'wolf', 'raptor', 'elder_dragon',
      'jade_statue', 'sand_soldier', 'turret', 'mech_bear', 'ghoul', 'mech_dragon',
    ]) {
      expect(File('assets/pve/$k.png').existsSync(), isTrue, reason: 'Missing pve/$k.png');
    }
  });

  test('Interactive Carousel opens on 1-1 for ALL 5 seasons & releases lowest HP first', () {
    for (final path in const [
      'assets/sets/set_01_classic.json',
      'assets/sets/set_04_fates.json',
      'assets/sets/set_06_hextech.json',
      'assets/sets/set_07_dragons.json',
      'assets/sets/set_10_remix.json',
    ]) {
      final set = _load(path);
      final gc = GameController.newMatch(set, tacticianId: 'choncc');
      if (set.mechanic == SetMechanic.augments) {
        expect(gc.match.phase, MatchPhase.portalSelect);
        gc.pickPortal(gc.match.offeredPortalIds.first);
      }
      expect(gc.match.phase, MatchPhase.carousel, reason: '${set.id} must open 1-1 Carousel');
      expect(gc.activeCarousel!.state.slots.length, 9);
      expect(gc.humanTactician.tacticianId, 'choncc');
      gc.finishCarouselNow();
      expect(gc.match.stageLabel, '1-2');
      expect(gc.match.phase, MatchPhase.planning);
    }

    // Verify Stage 2-4 releases lowest HP pair first
    final set1 = _load('assets/sets/set_01_classic.json');
    final players = List.generate(
      4,
      (i) => PlayerState(
        id: 'p$i',
        name: 'P$i',
        isHuman: i == 0,
        avatarColorHex: '#FFFFFF',
        hp: [90, 25, 60, 15][i],
      ),
    );
    final ce = CarouselEngine.create(
      stage: 2,
      round: 4,
      set: set1,
      players: players,
      rng: Random(42),
    );
    final lowest = ce.state.actors.firstWhere((a) => a.hp == 15);
    final highest = ce.state.actors.firstWhere((a) => a.hp == 90);
    expect(lowest.releaseAt, lessThan(highest.releaseAt));
  });

  test('Level 10 odds, Tactician Crown (+1 slot), Reforger, and Live Craft Preview work', () {
    final set1 = _load('assets/sets/set_01_classic.json');
    expect(PlayerState.maxLevel, 10);
    expect(ShopManager.shopOddsByLevel[10]!.reduce((a, b) => a + b), 100);
    expect(ShopManager.xpNeededFor(9), 84);

    final champ = set1.champions.first;
    final p = PlayerState(
      id: 'p1',
      name: 'Tester',
      isHuman: true,
      avatarColorHex: '#FFFFFF',
      level: 5,
      reforgers: 1,
      itemBag: ['tacticians_crown'],
      units: [
        UnitInstance(
          id: 'u1',
          championId: champ.id,
          starLevel: 1,
          itemIds: ['sword', 'guinsoo'],
          boardRow: 5,
          boardCol: 3,
        ),
      ],
    );
    expect(p.maxTeamSlots, 6); // Level 5 + 1 Crown

    final (preview, canEquip) = ShopManager.previewEquipResult(p.units.first, 'bow');
    expect(canEquip, isTrue);
    expect(preview?.id, 'giantslayer');

    expect(ShopManager.useReforger(p, p.units.first, Random(7)), isTrue);
    expect(p.reforgers, 0);
    expect(p.units.first.itemIds, isEmpty);
    expect(p.itemBag.length, 3); // crown + reforged sword + reforged guinsoo
  });

  test('CombatEngine item passives, trait-scoped bonuses, Thief Gloves, and Damage Meter work', () {
    final set1 = _load('assets/sets/set_01_classic.json');
    final u1 = UnitInstance(
      id: 'u1',
      championId: 's1_garen',
      starLevel: 2,
      itemIds: ['guinsoo', 'titans_resolve', 'sunfire'],
      boardRow: 4,
      boardCol: 3,
    );
    final u2 = UnitInstance(
      id: 'u2',
      championId: 's1_vayne',
      starLevel: 2,
      itemIds: ['thiefs_gloves'],
      boardRow: 7,
      boardCol: 3,
    );
    final p = PlayerState(
      id: 'p1',
      name: 'P1',
      isHuman: true,
      avatarColorHex: '#FFFFFF',
      units: [u1, u2],
    );
    final e = PlayerState(
      id: 'e1',
      name: 'E1',
      isHuman: false,
      avatarColorHex: '#FF0000',
      units: [
        UnitInstance(
          id: 'eu1',
          championId: 's1_braum',
          starLevel: 2,
          itemIds: ['warmogs', 'dragons_claw'],
          boardRow: 4,
          boardCol: 3,
        ),
      ],
    );

    final combat = CombatEngine(set: set1, player: p, enemyPlayer: e, stage: 3, seed: 12);
    final vayne = combat.units.firstWhere((u) => u.championId == 's1_vayne');
    expect(vayne.thiefTempItems.length, 2);

    final res = combat.runToCompletion();
    expect(res.winnerTeam, isIn([0, 1]));
    final garen = combat.units.firstWhere((u) => u.championId == 's1_garen');
    expect(garen.guinsooStacks, greaterThan(0));
    expect(garen.titanStacks, greaterThan(0));
    expect(combat.liveDamageMeter, isNotEmpty);
    expect(combat.liveDamageMeter.first.totalDamage, greaterThan(0));

    // Verify SynergyCalculator scopes trait-only vs team-wide
    final syn = SynergyCalculator.calculate([
      UnitInstance(id: 'a', championId: 's1_vayne', boardRow: 7, boardCol: 0),
      UnitInstance(id: 'b', championId: 's1_varus', boardRow: 7, boardCol: 6),
    ], set1);
    expect(syn.isTraitActive('ranger'), isTrue);
    expect(syn.traitBonuses.containsKey('ranger'), isTrue);
    expect(syn.teamBonus.attackSpeed, 0); // Ranger only buffs Rangers!
  });

  test('Emblem item resolves dynamically per season', () {
    final set1 = _load('assets/sets/set_01_classic.json');
    final set10 = _load('assets/sets/set_10_remix.json');
    expect(ItemsData.combineItems('spatula', 'sword')?.id, 'emblem_sword');
    expect(ItemsData.displayNameFor('emblem_sword', set1), isNotEmpty);
    expect(ItemsData.displayNameFor('emblem_sword', set10), isNotEmpty);
    expect(
      set1.emblemTraitFor('emblem_sword')?.id,
      isNot(equals(set10.emblemTraitFor('emblem_sword')?.id)),
    );
  });
}
