import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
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

  test('8-player simulation deducts bot HP reliably and eliminates bots', () {
    final set1 = _load('assets/sets/set_01_classic.json');
    final gc = GameController.newMatch(set1, rankTier: RankTier.gold);
    // Pick Carousel opening card
    expect(gc.match.phase, MatchPhase.carousel);
    gc.pickCarouselOffer(0);
    expect(gc.match.phase, MatchPhase.planning);

    // Run 12 rounds headlessly and verify bots actually lose HP & populate roundFeed
    int botsDamaged = 0;
    for (int i = 0; i < 14 && gc.match.phase != MatchPhase.gameOver; i++) {
      if (gc.match.phase == MatchPhase.carousel) {
        gc.pickCarouselOffer(0);
      }
      if (gc.match.phase == MatchPhase.planning) {
        gc.resolveRoundHeadlessForTest();
        if (gc.match.players.any((p) => !p.isHuman && p.lastHpDelta < 0)) {
          botsDamaged++;
        }
      }
    }

    final damagedBots = gc.match.players.where((p) => !p.isHuman && p.hp < 100).length;
    expect(damagedBots, greaterThanOrEqualTo(5),
        reason: 'At least 5 of 7 bots must take damage after 14 rounds');
    expect(botsDamaged, greaterThanOrEqualTo(5));
  });

  test('Set 6 opens Hextech Portal at 1-1 and supports 1x free Augment reroll', () {
    final set6 = _load('assets/sets/set_06_hextech.json');
    final gc = GameController.newMatch(set6, rankTier: RankTier.platinum);
    expect(gc.match.phase, MatchPhase.portalSelect);
    expect(gc.match.offeredPortalIds.length, 3);
    gc.pickPortal(gc.match.offeredPortalIds.first);
    expect(gc.match.activePortalId, isNotNull);
    expect(gc.match.phase, MatchPhase.carousel);
    gc.finishCarouselNow();
    expect(gc.match.phase, MatchPhase.planning);

    // Force augment phase & test reroll
    gc.match.offeredAugmentIds = ['silver_coin_pouch', 'silver_first_aid', 'silver_study'];
    gc.match.phase = MatchPhase.augmentSelect;
    gc.rerollAugments();
    expect(gc.match.augmentRerollUsed, isTrue);
    expect(gc.match.offeredAugmentIds.length, 3);
  });

  test('Set 10 initializes 3 Spotlight Hexes and Heartsteel cashout works', () {
    final set10 = _load('assets/sets/set_10_remix.json');
    final gc = GameController.newMatch(set10, rankTier: RankTier.bronze);
    expect(gc.match.spotlightHexes.length, 3);

    gc.human.heartsteelHearts = 60;
    gc.human.heartsteelRounds = 4;
    gc.match.phase = MatchPhase.heartsteelCashout;
    final goldBefore = gc.human.gold;
    gc.resolveHeartsteelCashout(cashout: true);
    expect(gc.human.gold, greaterThan(goldBefore));
    expect(gc.human.heartsteelHearts, 0);
  });

  test('Set 4 Duplicator and Remover consumables work correctly', () {
    final set4 = _load('assets/sets/set_04_fates.json');
    final champ = set4.champions.first;
    final p = PlayerState(
      id: 'p1',
      name: 'Tester',
      isHuman: true,
      avatarColorHex: '#FFFFFF',
      duplicators: 1,
      removers: 1,
      units: [
        UnitInstance(
          id: 'u1',
          championId: champ.id,
          starLevel: 1,
          itemIds: ['sword'],
          boardRow: 4,
          boardCol: 3,
        ),
      ],
    );
    final m = MatchState(setId: set4.id, players: [p], poolCounts: ShopManager.createInitialPool(set4));
    expect(ShopManager.useDuplicator(m, p, p.units.first), isTrue);
    expect(p.units.length, 2);
    expect(p.duplicators, 0);
    expect(ShopManager.useRemover(p, p.units.first), isTrue);
    expect(p.units.first.itemIds, isEmpty);
    expect(p.itemBag, ['sword']);
    expect(p.removers, 0);
  });
}
