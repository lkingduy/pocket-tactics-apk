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
import 'package:pocket_tactics/models/player_state.dart';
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
        expect(File('assets/arenas/${s.id}.png').existsSync(), isTrue,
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
          expect(s.champions.where((c) => c.isUnlockable).length, 16);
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
      expect(ItemsData.radiantItems.length, 18);
      expect(ItemsData.shadowItems.length, 10);
      expect(ItemsData.artifactItems.length, 14);
      expect(ItemsData.supportItems.length, 8);
      expect(ItemsData.seasonalItemsFor('shimmerscale').length, 6);
      expect(ItemsData.seasonalItemsFor('inkshadow').length, 6);
      expect(ItemsData.seasonalItemsFor('chembaron').length, 6);
      expect(ItemsData.seasonalItemsFor('exotech').length, 6);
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

  group('Nightmare & Legendary Bot Difficulties (Fair & Smart)', () {
    test('serializes and parses nightmare and legendary cleanly', () {
      expect(BotDifficulty.values.length, 5);
      expect(BotDifficulty.fromString('nightmare'), BotDifficulty.nightmare);
      expect(BotDifficulty.fromString('legendary'), BotDifficulty.legendary);
      expect(BotDifficulty.nightmare.displayName, 'Ác Mộng');
      expect(BotDifficulty.legendary.displayName, 'Huyền Thoại');
    });

    test('nightmare & legendary receive ZERO free gold/XP cheats on planning turn', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      for (final diff in [BotDifficulty.nightmare, BotDifficulty.legendary]) {
        final gc = GameController.newMatch(s1, difficulty: diff);
        final bot = gc.match.players.firstWhere((p) => !p.isHuman);
        gc.match.stage = 3;
        gc.match.round = 1;
        bot.gold = 0;
        bot.xp = 0;
        bot.level = 5;
        bot.freeRerolls = 0;
        BotAI.runPlanningTurn(gc.match, bot, s1, Random(42));
        expect(bot.gold, 0, reason: '$diff must NOT receive free gold');
        expect(bot.xp, 0, reason: '$diff must NOT receive free XP');
        expect(bot.level, 5, reason: '$diff must NOT receive free level');
      }
    });

    test('legendary bot crafts BIS completed items from component pairs', () {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final gc = GameController.newMatch(s1, difficulty: BotDifficulty.legendary);
      final bot = gc.match.players.firstWhere((p) => !p.isHuman);
      final carryDef = s1.champions.firstWhere((c) => c.range >= 3 && !c.ability.isMagic);
      bot.units.add(UnitInstance(
        id: 'u_test_carry',
        championId: carryDef.id,
        starLevel: 2,
        boardRow: 7,
        boardCol: 0,
      ));
      bot.itemBag.addAll(['sword', 'glove']); // should craft Infinity Edge!
      bot.gold = 0;
      BotAI.runPlanningTurn(gc.match, bot, s1, Random(7));
      final equipped = bot.units.first.itemIds;
      expect(equipped.contains('infinity_edge'), isTrue,
          reason: 'Expected Legendary bot to craft IE from sword+glove, got $equipped');
    });
  });

  group('Smoke test: All 19 season matches initialize & run cleanly', () {
    test('every season starts cleanly with its authentic opening mechanic', () {
      for (final path in SetRepository.bundledSetAssets) {
        final s = _loadSet(path);
        final gc = GameController.newMatch(s, difficulty: BotDifficulty.legendary);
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
        expect(roundTrip.difficulty, BotDifficulty.legendary);
      }
    });
  });
}
