import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/data/anomalies_powerups_data.dart';
import 'package:pocket_tactics/data/augments_data.dart';
import 'package:pocket_tactics/data/charms_wisps_data.dart';
import 'package:pocket_tactics/data/encounters_data.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/engine/bot_ai.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/models/augment.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/services/set_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String path) => SetDefinition.fromJson(
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('All 19 TFT Seasons (v4.0)', () {
    test('registers and validates all 19 seasons with valid art & arenas', () {
      expect(SetRepository.bundledSetAssets.length, 19);
      final manifest = jsonDecode(File('assets/art_manifest.json').readAsStringSync())
          as Map<String, dynamic>;

      final seenSeasonNums = <int>{};
      for (final path in SetRepository.bundledSetAssets) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing $path');
        final s = _loadSet(path);
        expect(s.validate(), isEmpty, reason: 'Invalid $path');
        expect(seenSeasonNums.add(s.seasonNumber), isTrue,
            reason: 'Duplicate season number ${s.seasonNumber}');
        expect(File('assets/arenas/${s.id}.webp').existsSync(), isTrue,
            reason: 'Missing arena for ${s.id}');

        for (final c in s.champions) {
          final art = manifest[c.id] as Map<String, dynamic>?;
          expect(art, isNotNull, reason: 'Missing art_manifest for ${c.id}');
          expect(File(art!['portrait'] as String).existsSync(), isTrue,
              reason: 'Missing portrait for ${c.id}');
          expect(File(art['chibi'] as String).existsSync(), isTrue,
              reason: 'Missing chibi for ${c.id}');
        }
      }
      expect(seenSeasonNums.length, 19);
    });

    test('historical accuracy: S1-S5 have NO Augments, S6-S19 have Augments, S17 replaces Carousel', () {
      for (final path in SetRepository.bundledSetAssets) {
        final s = _loadSet(path);
        if (s.seasonNumber <= 5) {
          expect(s.features.hasAugments, isFalse,
              reason: 'S${s.seasonNumber} must NOT have Augments');
        } else {
          expect(s.features.hasAugments, isTrue,
              reason: 'S${s.seasonNumber} MUST have Augments');
        }
        if (s.seasonNumber == 17) {
          expect(s.features.hasCarousel, isFalse);
          expect(s.features.hasGodsRealm, isTrue);
        } else {
          expect(s.features.hasCarousel, isTrue);
        }
        if (s.seasonNumber == 16) {
          expect(s.champions.where((c) => c.isUnlockable).length, 20);
        }
        if (s.seasonNumber == 19) {
          expect(s.champions.where((c) => c.isUnlockable).length, 28);
          expect(s.champions.where((c) => c.cost == 7).length, 4);
        }
      }
    });
  });

  group('Exclusive Items, Augments & Registries', () {
    test('Frying Pan, Radiant, Shadow, Ornn Artifacts, Support, and Seasonal items', () {
      expect(ItemsData.combineItems('spatula', 'frying_pan')?.id, 'tacticians_cape');
      expect(ItemsData.combineItems('frying_pan', 'frying_pan')?.id, 'tacticians_shield');
      expect(ItemsData.combineItems('frying_pan', 'sword')?.id, 'emblem_pan_sword');
      expect(ItemsData.radiantItems.length, 36);
      expect(ItemsData.shadowItems.length, 10);
      expect(ItemsData.artifactItems.length, 22);
      expect(ItemsData.supportItems.length, 12);
      expect(ItemsData.seasonalItemsFor('shimmerscale').length, 9);
      expect(ItemsData.seasonalItemsFor('inkshadow').length, 6);
      expect(ItemsData.seasonalItemsFor('chembaron').length, 6);
      expect(ItemsData.seasonalItemsFor('zaun').length, 6);
      expect(ItemsData.seasonalItemsFor('exotech').length, 7);
    });

    test('Seasonal exclusive augments, Galaxies, Legends, Encounters, Charms, Wisps, Anomalies, PowerUps, Hacks, Space Gods', () {
      for (int sn = 6; sn <= 19; sn++) {
        expect(AugmentsData.exclusiveForSeason(sn).isNotEmpty, isTrue,
            reason: 'Missing exclusive augments for Set $sn');
      }
      expect(AugmentsData.legendAugmentsFor('ornn', AugmentTier.gold).isNotEmpty, isTrue);
      expect(EncountersData.galaxies.length, 10);
      expect(EncountersData.legends.length, 8);
      expect(EncountersData.encounters.length, 24);
      expect(CharmsWispsData.charms.length, 28);
      expect(CharmsWispsData.wisps.length, 24);
      expect(AnomaliesPowerUpsData.anomalies.length, 24);
      expect(AnomaliesPowerUpsData.powerUps.length, 24);
      expect(AnomaliesPowerUpsData.hacks.length, 10);
      expect(AnomaliesPowerUpsData.spaceGods.length, 9);
    });
  });

  group('Master & Challenger Ranked AI (fair escalating tiers)', () {
    test('serializes and migrates legacy difficulty strings to RankTier cleanly', () {
      expect(RankTier.values.length, 8);
      expect(RankTier.fromLegacyDifficulty('nightmare'), RankTier.master);
      expect(RankTier.fromLegacyDifficulty('legendary'), RankTier.challenger);
      expect(RankTier.master.displayName, 'Cao Thủ');
      expect(RankTier.challenger.displayName, 'Thách Đấu');
    });

    test('master & challenger receive halved stage gold, XP, +1 slot, zero bonus items & zero free rerolls', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final expectations = {
        RankTier.master: (stage: 5, minBonusXp: 10, expectedSlot: 1),
        RankTier.challenger: (stage: 4, minBonusXp: 14, expectedSlot: 1),
      };
      for (final entry in expectations.entries) {
        final tier = entry.key;
        final exp = entry.value;
        final gc = GameController.newMatch(s1, rankTier: tier);
        final bot = gc.match.players.firstWhere((p) => !p.isHuman);
        gc.match.stage = exp.stage;
        gc.match.round = 1;
        bot.gold = 0;
        bot.xp = 0;
        bot.level = 5;
        bot.freeRerolls = 0;
        bot.bonusMaxUnits = 0;
        bot.traitStacks.remove('bot_diff_slot');
        bot.itemBag.clear();
        bot.units.clear();
        BotAI.runPlanningTurn(gc.match, bot, s1, Random(42));
        final gainedXp = bot.xp + (bot.level - 5) * 20;
        expect(bot.gold > 0 || bot.units.isNotEmpty || gainedXp > exp.minBonusXp, isTrue,
            reason: '$tier should gain halved stage bonus gold (or spend it on units/XP)');
        expect(gainedXp, greaterThanOrEqualTo(exp.minBonusXp),
            reason: '$tier should gain escalating bonus XP on stage ${exp.stage}-1');
        final totalItems = bot.itemBag.length +
            bot.units.fold<int>(0, (s, u) => s + u.itemIds.length);
        expect(totalItems, 0,
            reason: '$tier must receive ZERO bonus items on stage ${exp.stage}-1');
        expect(bot.freeRerolls, 0,
            reason: '$tier must receive ZERO free rerolls on stage ${exp.stage}-1');
        expect(bot.bonusMaxUnits, exp.expectedSlot,
            reason: '$tier should keep +1 bonus team slot at stage ${exp.stage}-1');
      }
    });

    test('challenger bot crafts BIS completed items from component pairs and transfers from low-cost holder', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final gc = GameController.newMatch(s1, rankTier: RankTier.challenger);
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      final carryDef = s1.champions.firstWhere((c) => c.range >= 3 && !c.ability.isMagic && c.cost >= 2);
      final holderDef = s1.champions.firstWhere((c) => c.cost == 1 && c.id != carryDef.id);
      bot.level = 2;
      bot.units.addAll([
        UnitInstance(
          id: 'u_test_holder',
          championId: holderDef.id,
          starLevel: 1,
          boardRow: 4,
          boardCol: 3,
          itemIds: ['sword'],
        ),
        UnitInstance(
          id: 'u_test_carry',
          championId: carryDef.id,
          starLevel: 2,
          boardRow: 7,
          boardCol: 0,
        ),
      ]);
      bot.itemBag.add('glove'); // should unequip sword from holder & craft Infinity Edge on carry!
      bot.gold = 0;
      BotAI.runPlanningTurn(gc.match, bot, s1, Random(7));
      final carry = bot.units.firstWhere((u) => u.id == 'u_test_carry');
      expect(carry.itemIds.contains('infinity_edge'), isTrue,
          reason: 'Expected Challenger bot to craft IE from holder sword + bag glove onto carry, got ${carry.itemIds}');
    });
  });

  group('Smoke test: All 19 season matches initialize & run cleanly', () {
    test('every season starts cleanly with its authentic opening mechanic', () {
      for (final path in SetRepository.bundledSetAssets) {
        final s = _loadSet(path);
        final gc = GameController.newMatch(s, rankTier: RankTier.challenger);
        if (s.seasonNumber == 9) {
          expect(gc.match.phase, MatchPhase.legendSelect);
          gc.pickLegend('ornn');
          expect(gc.match.phase, MatchPhase.portalSelect);
          gc.pickPortal(gc.match.offeredPortalIds.first);
          expect(gc.match.phase, MatchPhase.carousel);
        } else if (s.seasonNumber == 6 || s.seasonNumber == 10) {
          expect(gc.match.phase, MatchPhase.portalSelect);
          gc.pickPortal(gc.match.offeredPortalIds.first);
          expect(gc.match.phase, MatchPhase.carousel);
        } else if (s.seasonNumber == 17) {
          expect(gc.match.phase, MatchPhase.godOfferingSelect);
          expect(gc.match.pairedGodIds.length, 2);
          gc.pickGodOffering(gc.match.pairedGodIds.first);
          expect(gc.match.phase, MatchPhase.planning);
        } else if (const {13, 14, 15, 19}.contains(s.seasonNumber)) {
          expect(gc.match.phase, MatchPhase.encounterEvent);
          gc.dismissEncounter();
          if (gc.match.phase == MatchPhase.armorySelect) {
            gc.pickArmoryItem(gc.match.armoryItemOptions.first);
          } else {
            expect(gc.match.phase, MatchPhase.carousel);
          }
        } else {
          expect(gc.match.phase, MatchPhase.carousel);
        }
        // Check JSON save/resume round-trip
        final roundTrip = MatchState.fromJson(
          jsonDecode(jsonEncode(gc.match.toJson())) as Map<String, dynamic>,
        );
        expect(roundTrip.setId, s.id);
        expect(roundTrip.rankTier, RankTier.challenger);
      }
    });
  });
}
