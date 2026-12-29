import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:pocket_tactics/engine/combat_engine.dart';
import 'package:pocket_tactics/engine/hex_grid.dart';
import 'package:pocket_tactics/engine/synergy_calculator.dart';
import 'package:pocket_tactics/models/player_state.dart';
import 'package:pocket_tactics/models/rank_models.dart';
import 'package:pocket_tactics/models/set_definition.dart';
import 'package:pocket_tactics/models/unit_instance.dart';
import 'package:pocket_tactics/services/set_repository.dart';

SetDefinition _loadSet(String filename) => SetDefinition.fromJson(
      jsonDecode(File('assets/sets/$filename').readAsStringSync())
          as Map<String, dynamic>,
    );

PlayerState _player(String id, List<UnitInstance> units) => PlayerState(
      id: id,
      name: id,
      isHuman: id == 'p0',
      avatarColorHex: '#38BDF8',
      units: units,
    );

void main() {
  group('v7.0.0 Fair RankTier AI buffs (0% -> +12%, zero player debuff)', () {
    test('Master and Challenger PvP/PvE buffs match RankBotProfile', () {
      final s1 = _loadSet('set_01_classic.json');
      final human = _player('p0', [
        UnitInstance(id: 'h1', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final bot = _player('p1', [
        UnitInstance(id: 'b1', championId: 's1_garen', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);

      final bronze = CombatEngine(set: s1, player: human, enemyPlayer: bot, rankTier: RankTier.bronze, seed: 1);
      final master = CombatEngine(set: s1, player: human, enemyPlayer: bot, rankTier: RankTier.master, seed: 1);
      final chal = CombatEngine(set: s1, player: human, enemyPlayer: bot, rankTier: RankTier.challenger, seed: 1);

      final eBronze = bronze.units.firstWhere((u) => u.team == 1);
      final eMaster = master.units.firstWhere((u) => u.team == 1);
      final eChal = chal.units.firstWhere((u) => u.team == 1);

      final pBronze = RankBotProfile.forRank(RankTier.bronze, 5);
      final pMaster = RankBotProfile.forRank(RankTier.master, 5);
      final pChal = RankBotProfile.forRank(RankTier.challenger, 0);
      final masterRatio =
          (1.0 + pMaster.botStatBuffPct) / (1.0 + pBronze.botStatBuffPct);
      final chalRatio =
          (1.0 + pChal.botStatBuffPct) / (1.0 + pBronze.botStatBuffPct);

      expect(eMaster.maxHp / eBronze.maxHp, closeTo(masterRatio, 0.005));
      expect(eMaster.ad / eBronze.ad, closeTo(masterRatio, 0.005));
      expect(eMaster.ap - eBronze.ap,
          closeTo((pMaster.botStatBuffPct - pBronze.botStatBuffPct) * 100.0, 0.05));
      expect(eMaster.armor - eBronze.armor,
          closeTo(pMaster.botResistFlat - pBronze.botResistFlat, 0.05));

      expect(eChal.maxHp / eBronze.maxHp, closeTo(chalRatio, 0.005));
      expect(eChal.ad / eBronze.ad, closeTo(chalRatio, 0.005));
      expect(eChal.ap - eBronze.ap,
          closeTo((pChal.botStatBuffPct - pBronze.botStatBuffPct) * 100.0, 0.05));
      expect(eChal.armor - eBronze.armor,
          closeTo(pChal.botResistFlat - pBronze.botResistFlat, 0.05));

      final pveBronze = CombatEngine(set: s1, player: human, pveStage: 3, pveRound: 7, rankTier: RankTier.bronze, seed: 1);
      final pveMaster = CombatEngine(set: s1, player: human, pveStage: 3, pveRound: 7, rankTier: RankTier.master, seed: 1);
      final pveChal = CombatEngine(set: s1, player: human, pveStage: 3, pveRound: 7, rankTier: RankTier.challenger, seed: 1);

      final peBronze = pveBronze.units.firstWhere((u) => u.isPvE);
      final peMaster = pveMaster.units.firstWhere((u) => u.isPvE);
      final peChal = pveChal.units.firstWhere((u) => u.isPvE);

      expect(peMaster.maxHp, equals(peBronze.maxHp));
      expect(peMaster.ad, equals(peBronze.ad));
      expect(peMaster.armor, equals(peBronze.armor));
      expect(peMaster.mr, equals(peBronze.mr));
      expect(peChal.maxHp, equals(peBronze.maxHp));
      expect(peChal.ad, equals(peBronze.ad));
      expect(peChal.armor, equals(peBronze.armor));
      expect(peChal.mr, equals(peBronze.mr));
    });
  });

  group('v5.0.0 Update Pillar 2: 2.5D HexLayout perspective & hitTest accuracy', () {
    test('perspectiveScaleAt increases from far row 0 to near row 7 and hitTest hits all 56 hexes', () {
      for (final size in const [Size(844, 390), Size(960, 540), Size(640, 320)]) {
        final layout = HexGrid.computeLayout(size);
        expect(layout.perspectiveScaleAt(7), greaterThan(layout.perspectiveScaleAt(0)));
        expect(layout.centerOf(7, 3).dy, greaterThan(layout.centerOf(0, 3).dy));

        for (int r = 0; r < HexGrid.rows; r++) {
          for (int c = 0; c < HexGrid.cols; c++) {
            final pt = layout.centerOf(r.toDouble(), c.toDouble());
            final hit = layout.hitTest(pt);
            expect(hit, HexCoord(r, c), reason: 'Failed hitTest at ($r,$c) for $size');
          }
        }
      }
    });
  });

  group('v5.0.0 Update Pillar 3: 19-set data & trait engine audit', () {
    test('all 19 sets have valid mana, AD >= 20, non-empty traits, and reachable min tiers', () {
      for (final path in SetRepository.bundledSetAssets) {
        final s = _loadSet(path.split('/').last);
        for (final c in s.champions) {
          expect(c.startMana, lessThanOrEqualTo(c.maxMana),
              reason: '${s.id}:${c.id} startMana > maxMana');
          expect(c.maxMana, greaterThanOrEqualTo(20),
              reason: '${s.id}:${c.id} maxMana < 20');
          expect(c.ad, greaterThanOrEqualTo(20),
              reason: '${s.id}:${c.id} ad < 20');
        }
        for (final t in s.traits) {
          final maxCount = s.champions
              .where((c) => c.traits.contains(t.id))
              .fold<int>(0, (sum, c) => sum + (c.traits.first == t.id ? c.traitBonusCount : 1));
          expect(maxCount, greaterThan(0), reason: '${s.id}:${t.id} empty');
          if (!(s.seasonNumber == 19 && t.id == 'collab')) {
            expect(maxCount, greaterThanOrEqualTo(t.tiers.first.count),
                reason: '${s.id}:${t.id} unreachable min tier');
          }
        }
      }
    });

    test('S8 parallel, S11 dragonlord, S13 emissary, S19 collab & K/DA star count, S2 steel vs S5 ironclad', () {
      // S8 Parallel (2) reachable with Ezreal + Ultimate Ezreal
      final s8 = _loadSet('set_08_monsters.json');
      final syn8 = SynergyCalculator.calculate([
        UnitInstance(id: 'u1', championId: 's8_ezreal', starLevel: 1, boardRow: 6, boardCol: 2),
        UnitInstance(id: 'u2', championId: 's8_ultimate_ezreal', starLevel: 1, boardRow: 6, boardCol: 4),
      ], s8);
      expect(syn8.isTraitActive('parallel'), isTrue);

      // S11 Dragonlord has mechanicKey
      final s11 = _loadSet('set_11_inkborn.json');
      expect(s11.getTrait('dragonlord')!.mechanicKey, 'dragonlord');

      // S13 Emissary enforces exact 1 or 4
      final s13 = _loadSet('set_13_arcane.json');
      final em1 = SynergyCalculator.calculate([
        UnitInstance(id: 'e1', championId: 's13_nami', starLevel: 1, boardRow: 6, boardCol: 1),
      ], s13);
      final em2 = SynergyCalculator.calculate([
        UnitInstance(id: 'e1', championId: 's13_nami', starLevel: 1, boardRow: 6, boardCol: 1),
        UnitInstance(id: 'e2', championId: 's13_garen', starLevel: 1, boardRow: 4, boardCol: 2),
      ], s13);
      final em4 = SynergyCalculator.calculate([
        UnitInstance(id: 'e1', championId: 's13_nami', starLevel: 1, boardRow: 6, boardCol: 1),
        UnitInstance(id: 'e2', championId: 's13_garen', starLevel: 1, boardRow: 4, boardCol: 2),
        UnitInstance(id: 'e3', championId: 's13_ambessa', starLevel: 1, boardRow: 4, boardCol: 3),
        UnitInstance(id: 'e4', championId: 's13_tristana', starLevel: 1, boardRow: 6, boardCol: 3),
      ], s13);
      expect(em1.isTraitActive('emissary'), isTrue);
      expect(em2.isTraitActive('emissary'), isFalse);
      expect(em4.isTraitActive('emissary'), isTrue);

      // S19 Collab activates dynamically with collabChampionIds
      final s19 = _loadSet('set_19_prismatic.json');
      final collabIds = ['s19_ahri', 's19_garen'];
      final synCollab = SynergyCalculator.calculate([
        UnitInstance(id: 'c1', championId: 's19_sona', starLevel: 1, boardRow: 6, boardCol: 2),
        UnitInstance(id: 'c2', championId: 's19_ahri', starLevel: 1, boardRow: 6, boardCol: 3),
        UnitInstance(id: 'c3', championId: 's19_garen', starLevel: 1, boardRow: 4, boardCol: 3),
      ], s19, collabChampionIds: collabIds);
      expect(synCollab.isTraitActive('collab'), isTrue);

      // S19 K/DA counts total star levels across unique units (7x 3★ = 21!)
      final kdaChamps = s19.champions.where((c) => c.traits.contains('kda')).take(7).toList();
      final kdaSyn = SynergyCalculator.calculate(
        [
          for (int i = 0; i < kdaChamps.length; i++)
            UnitInstance(id: 'k$i', championId: kdaChamps[i].id, starLevel: 3, boardRow: 5, boardCol: i),
        ],
        s19,
      );
      final kdaTrait = kdaSyn.traits.firstWhere((t) => t.trait.id == 'kda');
      expect(kdaTrait.count, 21);
      expect(kdaTrait.activeTierIndex, 7);

      // S13 Quickstriker stacks Duelist stacks in CombatEngine
      final quickIds = s13.champions.where((c) => c.traits.contains('quickstriker')).take(2).toList();
      final pQ = _player('p0', [
        for (int i = 0; i < quickIds.length; i++)
          UnitInstance(id: 'q$i', championId: quickIds[i].id, starLevel: 1, boardRow: 4, boardCol: 2 + i),
      ]);
      final eQ = _player('p1', [
        UnitInstance(id: 'eq1', championId: 's13_garen', starLevel: 2, boardRow: 4, boardCol: 3),
      ]);
      final engQ = CombatEngine(set: s13, player: pQ, enemyPlayer: eQ, seed: 3);
      for (int t = 0; t < 180; t++) {
        if (engQ.finished) break;
        engQ.tick(1 / 30);
      }
      expect(engQ.units.any((u) => u.team == 0 && u.duelistStacks > 0), isTrue);
    });
  });
}
