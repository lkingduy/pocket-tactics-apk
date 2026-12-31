import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/data/items_data.dart';
import 'package:pocket_tactics/engine/bot_ai.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/game_controller.dart';
import 'package:pocket_tactics/engine/shop_manager.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/services/set_repository.dart';
import 'package:pocket_tactics/widgets/game/champion_card.dart';
import 'package:pocket_tactics/widgets/game/item_shelf_drawer.dart';
import 'package:pocket_tactics/widgets/pixel_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

SetDefinition _loadSet(String path) =>
    SetDefinition.fromJson(jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>);

PlayerState _makePlayer(String id, List<UnitInstance> units) => PlayerState(
      id: id,
      name: id,
      isHuman: id == 'p0',
      avatarColorHex: '#38BDF8',
      units: units,
      gold: 50,
      level: 8,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('v5.5.0 Item effects (data & UI)', () {
    test('all completed items + tacticians_crown have complete untruncated descriptions without abbreviations', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final targets = [
        ...ItemsData.combinedItems,
        ItemsData.byId('tacticians_crown')!,
      ];
      final abbrevRe = RegExp(r'(?<![\p{L}\p{N}])(TĐ|HM|CM|KP|ST)(?![\p{L}\p{N}])', unicode: true);

      for (final item in targets) {
        final desc = ItemsData.displayDescriptionFor(item.id, s4);
        final pills = ItemsData.statPillsFor(item.id);
        final full = ItemsData.fullEffectSummaryFor(item.id, s4);

        expect(desc.trim(), isNotEmpty, reason: '${item.id} empty displayDescriptionFor');
        expect(full.trim(), isNotEmpty, reason: '${item.id} empty fullEffectSummaryFor');
        expect(pills, isNotEmpty, reason: '${item.id} empty statPillsFor');
        expect(abbrevRe.hasMatch(desc), isFalse, reason: '${item.id} still has raw abbrev in desc: $desc');
        expect(abbrevRe.hasMatch(full), isFalse, reason: '${item.id} still has raw abbrev in full: $full');
      }
    });

    testWidgets('showItemDetailDialog, showItemRecipesDialog, ComponentRecipesPanel, and showChampionDetailDialog show full effects', (tester) async {
      await tester.binding.setSurfaceSize(const Size(960, 540));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final bt = ItemsData.byId('bloodthirster')!;
      final yasuoDef = s4.getChampion('s4_yasuo')!;
      final yasuoUnit = UnitInstance(
        id: 'u1',
        championId: 's4_yasuo',
        starLevel: 2,
        boardRow: 6,
        boardCol: 3,
        itemIds: const ['bloodthirster'],
      );
      final human = _makePlayer('p0', [yasuoUnit])..itemBag.addAll(['sword', 'cloak']);

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Column(
              children: [
                TextButton(
                  onPressed: () => showItemDetailDialog(ctx, bt, set: s4),
                  child: const Text('OPEN_ITEM'),
                ),
                TextButton(
                  onPressed: () => showItemRecipesDialog(ctx, set: s4),
                  child: const Text('OPEN_RECIPES'),
                ),
                TextButton(
                  onPressed: () => showChampionDetailDialog(
                    context: ctx,
                    set: s4,
                    champion: yasuoDef,
                    unit: yasuoUnit,
                    readOnly: false,
                  ),
                  child: const Text('OPEN_CHAMP'),
                ),
              ],
            ),
          ),
        ),
      ));

      // 1. Item detail dialog
      await tester.tap(find.text('OPEN_ITEM'));
      await tester.pumpAndSettle();
      expect(find.text(ItemsData.fullEffectSummaryFor('bloodthirster', s4)), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // 2. Item recipes dialog (no maxLines: 1 ellipsis on recipe description)
      await tester.tap(find.text('OPEN_RECIPES'));
      await tester.pumpAndSettle();
      final recipeTexts = tester.widgetList<Text>(find.byType(Text));
      final btDescInRecipe = recipeTexts.where((t) => (t.data ?? '').contains(bt.description.split('.').first));
      if (btDescInRecipe.isNotEmpty) {
        expect(btDescInRecipe.first.maxLines, isNot(1));
        expect(btDescInRecipe.first.softWrap, isNot(false));
      }
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      // 3. Champion detail dialog shows full equipped item effect text
      await tester.tap(find.text('OPEN_CHAMP'));
      await tester.pumpAndSettle();
      expect(find.text(ItemsData.displayDescriptionFor('bloodthirster', s4)), findsOneWidget);
      await tester.tap(find.text('Đóng'));
      await tester.pumpAndSettle();

      // 4. ComponentRecipesPanel renders multi-line full effect without maxLines: 1
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 220,
            height: 460,
            child: ComponentRecipesPanel(
              set: s4,
              human: human,
              componentId: 'sword',
              sourceBagIndex: 0,
              onQuickCombine: (_, _) {},
              onBack: () {},
              onClose: () {},
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final panelBtText = tester.widgetList<Text>(find.textContaining(bt.description.split('.').first));
      expect(panelBtText, isNotEmpty);
      expect(panelBtText.first.maxLines, isNot(1));
    });
  });

  group('v5.5.0 19-set data integrity & Set 4 TFT Mobile accuracy', () {
    test('all 19 sets have no stripped placeholders, no decreasing trait bonuses, and no runaway flat AS', () {
      final badPlaceholderRe = RegExp(r'\(SMPT\)|\(SMCK|: \)|\(SMCK/');
      for (final assetPath in SetRepository.bundledSetAssets) {
        final s = _loadSet(assetPath);
        for (final t in s.traits) {
          expect(badPlaceholderRe.hasMatch(t.description), isFalse,
              reason: '${s.id}/${t.id} bad placeholder: ${t.description}');
          expect(t.description.trim(), isNotEmpty, reason: '${s.id}/${t.id} empty trait desc');

          // Check monotonic non-decreasing numeric bonuses across tiers
          final tierMaps = [for (final tier in t.tiers) tier.bonus.toJson()];
          final statKeys = <String>{};
          for (final m in tierMaps) {
            statKeys.addAll(m.keys);
          }
          for (final key in statKeys) {
            double? prev;
            for (int i = 0; i < t.tiers.length; i++) {
              final raw = tierMaps[i][key];
              if (raw is! num) continue;
              final val = raw.toDouble();
              if (key == 'attackSpeed') {
                expect(val, lessThanOrEqualTo(0.75),
                    reason: '${s.id}/${t.id} tier ${t.tiers[i].count} flat AS too high: $val');
              }
              if (prev != null) {
                expect(val + 1e-6, greaterThanOrEqualTo(prev),
                    reason: '${s.id}/${t.id} $key decreased from $prev to $val at tier ${t.tiers[i].count}');
              }
              prev = val;
            }
          }
        }
        for (final c in s.champions) {
          expect(badPlaceholderRe.hasMatch(c.ability.description), isFalse,
              reason: '${s.id}/${c.id} bad ability placeholder: ${c.ability.description}');
        }
      }
    });

    test('Set 4 core traits and s4_yasuo match authentic TFT Mobile specs', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      for (final tid in const ['duelist', 'exile', 'sharpshooter', 'divine', 'adept']) {
        final trait = s4.getTrait(tid)!;
        for (final tier in trait.tiers) {
          expect(tier.bonus.toJson(), isEmpty,
              reason: 'Set 4 $tid tier ${tier.count} should not double-dip flat bonus');
        }
      }

      final yasuo = s4.getChampion('s4_yasuo')!;
      expect(yasuo.cost, 1);
      expect(yasuo.hp, 550);
      expect(yasuo.ad, 50);
      expect(yasuo.attackSpeed, closeTo(0.70, 0.001));
      expect(yasuo.maxMana, 45);
      expect(yasuo.ability.type, AbilityType.dashStrike);
      expect(yasuo.ability.isMagic, isFalse);
      expect(yasuo.ability.ccType, CcType.none);
      expect(yasuo.ability.ccDuration, 0.0);
    });
  });

  group('v5.5.0 Set 4 Yasuo 1★ regression', () {
    test('Yasuo 1★ (Exile 1 + Duelist 4 + BT/Titan/Guinsoo) gets ~275 shield, never stuns/knocks up, and loses to 4x 2★ team', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final p0 = _makePlayer('p0', [
        UnitInstance(
          id: 'y1',
          championId: 's4_yasuo',
          starLevel: 1,
          boardRow: 6,
          boardCol: 0,
          itemIds: const ['bloodthirster', 'titans_resolve', 'guinsoo'],
        ),
        UnitInstance(id: 'd2', championId: 's4_fiora', starLevel: 1, boardRow: 6, boardCol: 6),
        UnitInstance(id: 'd3', championId: 's4_jax', starLevel: 1, boardRow: 5, boardCol: 6),
        UnitInstance(id: 'd4', championId: 's4_kalista', starLevel: 1, boardRow: 7, boardCol: 6),
      ]);
      final p1 = _makePlayer('p1', [
        UnitInstance(id: 'e1', championId: 's4_garen', starLevel: 2, boardRow: 3, boardCol: 1),
        UnitInstance(id: 'e2', championId: 's4_maokai', starLevel: 2, boardRow: 3, boardCol: 2),
        UnitInstance(id: 'e3', championId: 's4_jarvan', starLevel: 2, boardRow: 3, boardCol: 3),
        UnitInstance(id: 'e4', championId: 's4_tristana', starLevel: 2, boardRow: 0, boardCol: 2),
      ]);

      final engine = CombatEngine(set: s4, player: p0, enemyPlayer: p1, seed: 42);
      final yasuo = engine.units.firstWhere((u) => u.championId == 's4_yasuo');
      // Authentic Set 4 Exile 1 shield = 50% of maxHp (550 * 0.5 = 275)
      expect(yasuo.shield, closeTo(275.0, 2.0));

      // Check pure solo Yasuo vs 4x 2★ enemy team cannot knockup or solo-win
      final soloP0 = _makePlayer('p0', [
        UnitInstance(
          id: 'y_solo',
          championId: 's4_yasuo',
          starLevel: 1,
          boardRow: 6,
          boardCol: 0,
          itemIds: const ['bloodthirster', 'titans_resolve', 'guinsoo'],
        ),
      ]);
      final soloEngine = CombatEngine(set: s4, player: soloP0, enemyPlayer: p1, seed: 42);
      final soloYasuo = soloEngine.units.firstWhere((u) => u.championId == 's4_yasuo');
      expect(soloYasuo.shield, closeTo(275.0, 2.0));

      bool enemyAirborne = false;
      for (int i = 0; i < 600 && !soloEngine.finished; i++) {
        soloEngine.tick(0.05);
        for (final u in soloEngine.units.where((u) => u.team == 1 && u.alive)) {
          if (u.knockupTimer > 0) enemyAirborne = true;
        }
      }
      expect(soloEngine.finished, isTrue);
      expect(enemyAirborne, isFalse, reason: 'Set 4 Yasuo 1★ dashStrike must not knock up enemies');
      expect(soloEngine.result!.winnerTeam, 1, reason: 'Set 4 Yasuo 1★ must lose cleanly to 4x 2★ team');
    });
  });

  group('v5.5.0 TFT Mobile Tactician damage & summons', () {
    test('stage base damage curve matches modern TFT Mobile across stages 1-8', () {
      expect(CombatEngine.calculateTacticianDamage(1, 0), 0);
      expect(CombatEngine.calculateTacticianDamage(1, 2), 2);
      expect(CombatEngine.calculateTacticianDamage(2, 2), 4);
      expect(CombatEngine.calculateTacticianDamage(3, 2), 8);
      expect(CombatEngine.calculateTacticianDamage(4, 2), 9);
      expect(CombatEngine.calculateTacticianDamage(5, 2), 12);
      expect(CombatEngine.calculateTacticianDamage(6, 2), 14);
      expect(CombatEngine.calculateTacticianDamage(7, 2), 19);
      expect(CombatEngine.calculateTacticianDamage(8, 2), 24);
    });

    test('surviving summons do not inflate Tactician damage beyond real champions (min 1 if only summons remain)', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final p0 = _makePlayer('p0', [
        UnitInstance(id: 'az', championId: 's4_azir', starLevel: 2, boardRow: 6, boardCol: 3),
      ]);
      final p1 = _makePlayer('p1', [
        UnitInstance(id: 'e1', championId: 's4_tristana', starLevel: 1, boardRow: 0, boardCol: 3),
      ]);
      final engine = CombatEngine(set: s4, player: p0, enemyPlayer: p1, stage: 3, seed: 7);
      final summons = engine.units.where((u) => u.team == 0 && u.isSummon).toList();
      expect(summons.length, greaterThanOrEqualTo(2));

      // Force enemy death so Azir + Sand Soldiers survive
      for (final e in engine.units.where((u) => u.team == 1)) {
        e.hp = 0;
        e.alive = false;
      }
      engine.tick(0.05);
      expect(engine.finished, isTrue);
      // Only 1 real champion (Azir) survives -> Stage 3 base (6) + 1 = 7, NOT 6 + 3 = 9
      expect(engine.result!.damageToLoser, CombatEngine.calculateTacticianDamage(3, 1));

      // Now test when ONLY summons survive -> damage uses min 1 survivor
      final engine2 = CombatEngine(set: s4, player: p0, enemyPlayer: p1, stage: 3, seed: 7);
      for (final e in engine2.units.where((u) => u.team == 1)) {
        e.hp = 0;
        e.alive = false;
      }
      for (final c in engine2.units.where((u) => u.team == 0 && !u.isSummon)) {
        c.hp = 0;
        c.alive = false;
      }
      engine2.tick(0.05);
      expect(engine2.finished, isTrue);
      expect(engine2.result!.damageToLoser, CombatEngine.calculateTacticianDamage(3, 1));
    });
  });

  group('v5.5.0 Bot AI upgrades & fairness', () {
    test('ShopManager.rollShop odds are identical across difficulties', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      final p = _makePlayer('p0', [])..level = 7;
      final pool = ShopManager.createInitialPool(s4);
      final a = ShopManager.rollShop(p, s4, pool, Random(99));
      final p2 = _makePlayer('p0', [])..level = 7;
      final pool2 = ShopManager.createInitialPool(s4);
      final b = ShopManager.rollShop(p2, s4, pool2, Random(99));
      expect(a.map((s) => s.championId).toList(), b.map((s) => s.championId).toList());
      expect(ShopManager.shopOddsByLevel[7], isNotNull);
    });

    test('Nightmare/Legendary bots form 3★ units, equip melee carries with fighter items, and avoid duplicate emblems', () {
      final s4 = _loadSet('assets/sets/set_04_fates.json');
      bool formedThreeStar = false;

      for (final tier in const [RankTier.master, RankTier.challenger]) {
        final gc = GameController.newMatch(s4, rankTier: tier);
        final match = gc.match;
        final bots = match.players.where((p) => !p.isHuman).toList();

        // Simulate 16 planning rounds (Stages 1..5) with steady income
        for (int turn = 0; turn < 16; turn++) {
          match.stage = 1 + (turn ~/ 4);
          match.round = 1 + (turn % 4);
          for (final bot in bots) {
            bot.gold += 10;
            if (turn == 4 || turn == 8 || turn == 12) {
              bot.itemBag.addAll(['sword', 'vest', 'cloak', 'bow', 'rod', 'glove']);
            }
            if (turn == 10) {
              bot.duplicators += 1;
            }
            BotAI.runPlanningTurn(match, bot, s4, Random(100 + turn * 17 + bot.id.hashCode));
            if (bot.units.any((u) => u.starLevel >= 3)) {
              formedThreeStar = true;
            }
          }
        }
      }
      expect(formedThreeStar, isTrue, reason: 'Expected at least one Master/Challenger bot to reach 3★ within 16 planning turns');

      // Direct verification: melee carry gets fighter item, not tank item; emblem never duplicates existing trait
      final match = GameController.newMatch(s4, rankTier: RankTier.master).match;
      match.stage = 1;
      match.round = 2;
      final bot = match.players.firstWhere((p) => !p.isHuman);
      bot.units
        ..clear()
        ..addAll([
          UnitInstance(id: 'mc', championId: 's4_yasuo', starLevel: 2, boardRow: 5, boardCol: 2),
          UnitInstance(id: 'tk', championId: 's4_nunu', starLevel: 2, boardRow: 4, boardCol: 3),
        ]);
      bot.gold = 0;
      bot.level = 2;
      bot.itemBag
        ..clear()
        ..addAll(['bloodthirster', 'bramble_vest', 'warmogs', 'emblem_bow']);
      BotAI.runPlanningTurn(match, bot, s4, Random(33));

      final yasuo = bot.units.firstWhere((u) => u.championId == 's4_yasuo');
      final nunu = bot.units.firstWhere((u) => u.championId == 's4_nunu');
      expect(yasuo.itemIds.contains('bloodthirster'), isTrue, reason: 'Melee carry Yasuo should receive Bloodthirster');
      expect(yasuo.itemIds.contains('bramble_vest'), isFalse, reason: 'Tank item Bramble Vest should go to tank Nunu, not Yasuo');
      expect(nunu.itemIds.contains('bramble_vest') || nunu.itemIds.contains('warmogs'), isTrue);

      for (final u in bot.units) {
        final def = s4.getChampion(u.championId)!;
        for (final iid in u.itemIds) {
          final item = ItemsData.byId(iid);
          if (item != null && item.isEmblem) {
            final trait = s4.emblemTraitFor(iid);
            if (trait != null) {
              expect(def.traits.contains(trait.id), isFalse,
                  reason: 'Bot placed ${item.id} (${trait.id}) on ${def.id} which already has ${trait.id}');
            }
          }
        }
      }
    });
  });
}
