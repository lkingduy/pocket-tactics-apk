import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/models/match_state.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';

void main() {
  test('MatchState round-trips through JSON cleanly', () {
    final rawSet = File('assets/sets/set_10_remix.json').readAsStringSync();
    final set10 = SetDefinition.fromJson(jsonDecode(rawSet) as Map<String, dynamic>);
    final champ = set10.champions.first;

    final p = PlayerState(
      id: 'p_human',
      name: 'Bạn',
      isHuman: true,
      avatarColorHex: '#FACC15',
      hp: 84,
      gold: 37,
      level: 6,
      xp: 8,
      winStreak: 3,
      itemBag: ['sword', 'tear'],
      augmentIds: ['gold_rich_get_richer'],
      units: [
        UnitInstance(
          id: 'u_1',
          championId: champ.id,
          starLevel: 2,
          isChosen: true,
          bonusTraitId: champ.traits.first,
          itemIds: ['bloodthirster'],
          boardRow: 4,
          boardCol: 3,
        ),
      ],
      shop: [ShopSlot(championId: champ.id, cost: champ.cost)],
      shopLocked: true,
    );

    final match = MatchState(
      setId: set10.id,
      stage: 3,
      round: 2,
      phase: MatchPhase.planning,
      combatSpeed: 2.0,
      players: [p],
      poolCounts: ShopManager.createInitialPool(set10),
      nextUnitSerial: 12,
    );

    final encoded = jsonEncode(match.toJson());
    final restored = MatchState.fromJson(jsonDecode(encoded) as Map<String, dynamic>);

    expect(restored.setId, set10.id);
    expect(restored.stage, 3);
    expect(restored.round, 2);
    expect(restored.combatSpeed, 2.0);
    expect(restored.human.hp, 84);
    expect(restored.human.gold, 37);
    expect(restored.human.shopLocked, isTrue);
    expect(restored.human.units.single.isChosen, isTrue);
    expect(restored.human.units.single.itemIds, ['bloodthirster']);
    expect(restored.human.itemBag, ['sword', 'tear']);
    expect(restored.human.augmentIds, ['gold_rich_get_richer']);
  });
}
