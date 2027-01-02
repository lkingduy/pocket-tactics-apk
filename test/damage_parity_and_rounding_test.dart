import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/widgets/game/champion_card.dart';

SetDefinition _loadSet(String path) {
  final raw = jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  return SetDefinition.fromJson(raw);
}

List<String> _allSetPaths() {
  final dir = Directory('assets/sets');
  final paths = dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith('.json'))
      .map((f) => f.path)
      .toList()
    ..sort();
  return paths;
}

void main() {
  group('v8.1.0 SSOT damage parity & integer rounding', () {
    test('All 19 sets have integer starScaling/power/shieldPower and exact 1-3★ effectivePowerForStar', () {
      final paths = _allSetPaths();
      expect(paths.length, 19);

      int totalChamps = 0;
      final decDshRe = RegExp(
        r'(\d+\.\d+)(?:\s*/\s*\d+(?:\.\d+)?){0,2}\s*(?:tổng\s+)?(?:sát thương|st\b|damage|lá chắn|khiên|shield|máu|hp\b)'
        r'|(?:\d+(?:\.\d+)?\s*/\s*){1,2}(\d+\.\d+)\s*(?:tổng\s+)?(?:sát thương|st\b|damage|lá chắn|khiên|shield|máu|hp\b)',
        caseSensitive: false,
      );

      for (final path in paths) {
        final set = _loadSet(path);
        for (final c in set.champions) {
          totalChamps++;
          final ab = c.ability;
          final ss = ab.starScaling;
          expect(ss, isNotNull, reason: '${set.id}/${c.id} missing starScaling');
          expect(ss!.length, greaterThanOrEqualTo(3),
              reason: '${set.id}/${c.id} starScaling < 3');

          for (var i = 0; i < 3; i++) {
            expect(ss[i], equals(ss[i].roundToDouble()),
                reason: '${set.id}/${c.id} starScaling[$i]=${ss[i]} not integer');
            final eff = ab.effectivePowerForStar(
              i + 1,
              CombatEngine.starSkillMult(i + 1, c.cost, isMagic: ab.isMagic),
              cost: c.cost,
            );
            expect(eff, equals(ss[i]),
                reason: '${set.id}/${c.id} ${i + 1}★ effectivePowerForStar=$eff != starScaling[$i]=${ss[i]}');
          }

          expect(ab.power, equals(ab.power.roundToDouble()),
              reason: '${set.id}/${c.id} power=${ab.power} not integer');
          expect(ab.shieldPower, equals(ab.shieldPower.roundToDouble()),
              reason: '${set.id}/${c.id} shieldPower=${ab.shieldPower} not integer');

          final decMatch = decDshRe.firstMatch(ab.description);
          expect(decMatch, isNull,
              reason: '${set.id}/${c.id} decimal dmg/shield/heal in desc: ${decMatch?.group(0)}');
        }
      }
      expect(totalChamps, greaterThanOrEqualTo(1200));

      // Spot-check Set 1 Yasuo (5g magic): TFT 3★ floor baked into JSON & description, duration 1.25s preserved
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final yasuo = s1.getChampion('s1_yasuo')!;
      expect(yasuo.ability.starScaling, equals([350.0, 543.0, 3675.0]));
      expect(yasuo.ability.description, contains('350 / 543 / 3675'));
      expect(yasuo.ability.description, contains('1.25s'));

      // Spot-check rounding half up (682.5 -> 683) on Draven
      final draven = s1.getChampion('s1_draven')!;
      expect(draven.ability.starScaling, equals([455.0, 683.0, 2093.0]));
      expect(draven.ability.description, contains('455/683/2093'));

      // Spot-check dual shield+damage separation on Set 11 Ornn
      final s11 = _loadSet('assets/sets/set_11_inkborn.json');
      final ornn = s11.getChampion('s11_ornn')!;
      expect(ornn.ability.shieldPower, equals(350.0));
      expect(ornn.ability.starScaling, equals([300.0, 450.0, 1560.0]));
      expect(ornn.ability.description, contains('350/525/788 lá chắn'));
      expect(ornn.ability.description, contains('300/450/1560 sát thương phép'));
    });

    testWidgets('Champion dialog shows matching bare 1-3★ damage without bonus text', (tester) async {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final yasuo = s1.getChampion('s1_yasuo')!;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showChampionDetailDialog(
                  context: ctx,
                  set: s1,
                  champion: yasuo,
                ),
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();

      expect(find.textContaining('350 / 543 / 3675'), findsOneWidget);
      expect(find.text('★ 350', findRichText: true), findsOneWidget);
      expect(find.text('★★ 543', findRichText: true), findsOneWidget);
      expect(find.text('★★★ 3675', findRichText: true), findsOneWidget);
      expect(find.textContaining('(+', findRichText: true), findsNothing);
    });

    testWidgets('Champion dialog keeps base description and shows (+bonus) in 1-3★ row with items', (tester) async {
      final s1 = _loadSet('assets/sets/set_01_classic.json');
      final yasuo = s1.getChampion('s1_yasuo')!;
      final unit = UnitInstance(
        id: 'u_yasuo',
        championId: 's1_yasuo',
        starLevel: 1,
        itemIds: const ['rabadons'], // +65 AP -> 1.65x
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showChampionDetailDialog(
                  context: ctx,
                  set: s1,
                  champion: yasuo,
                  unit: unit,
                ),
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();

      // Base description stays unchanged
      expect(find.textContaining('350 / 543 / 3675'), findsOneWidget);
      // Star pills show total + emerald bonus
      expect(find.text('★ 578 (+228)', findRichText: true), findsOneWidget);
      expect(find.text('★★ 896 (+353)', findRichText: true), findsOneWidget);
      expect(find.text('★★★ 6064 (+2389)', findRichText: true), findsOneWidget);
    });

    testWidgets('Champion dialog hides Sát thương row when dealsDamage == false', (tester) async {
      final s2 = _loadSet('assets/sets/set_02_elements.json');
      final thresh = s2.getChampion('s2_thresh')!;
      expect(thresh.ability.dealsDamage, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showChampionDetailDialog(
                  context: ctx,
                  set: s2,
                  champion: thresh,
                ),
                child: const Text('OPEN'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('OPEN'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Sát thương ('), findsNothing);
      expect(find.text('Tạo khiên:'), findsOneWidget);
    });
  });
}
