import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../data/augments_data.dart';
import '../data/items_data.dart';
import '../models/augment.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';
import '../services/storage_service.dart';
import 'bot_ai.dart';
import 'combat_engine.dart';
import 'hex_grid.dart';
import 'shop_manager.dart';
import 'synergy_calculator.dart';

class GameController extends ChangeNotifier {
  final SetDefinition set;
  final MatchState match;
  final Random _rng = Random();

  CombatEngine? activeCombat;
  String? scoutedPlayerId; // null = viewing own board
  String? selectedUnitId;
  String? selectedItemId;
  String? statusToast;
  double _toastTimer = 0;
  double planningTimer = 35.0;
  bool autoTimerEnabled = false;
  bool _postCombatDelay = false;
  double _postCombatTimer = 0;

  GameController({required this.set, required this.match}) {
    scoutedPlayerId = null;
  }

  static const List<(String, String, BotStyle)> _botProfiles = [
    ('LinhKaito', '#EF4444', BotStyle.aggro),
    ('MinhTact', '#38BDF8', BotStyle.econ),
    ('HuyReroll', '#F59E0B', BotStyle.reroll),
    ('AnFlex', '#10B981', BotStyle.flex),
    ('KhoaDrag', '#A855F7', BotStyle.econ),
    ('NamNinja', '#F43F5E', BotStyle.aggro),
    ('VyPopstar', '#EC4899', BotStyle.flex),
  ];

  factory GameController.newMatch(SetDefinition set) {
    final rng = Random();
    final players = <PlayerState>[
      PlayerState(
        id: 'p_human',
        name: 'Bạn',
        isHuman: true,
        avatarColorHex: '#FACC15',
        hp: 100,
        gold: 4,
        level: 2,
        xp: 0,
      ),
    ];
    for (int i = 0; i < _botProfiles.length; i++) {
      final (name, color, style) = _botProfiles[i];
      players.add(PlayerState(
        id: 'p_bot_$i',
        name: name,
        isHuman: false,
        avatarColorHex: color,
        botStyle: style,
        hp: 100,
        gold: 4,
        level: 2,
        xp: 0,
      ));
    }

    final pool = ShopManager.createInitialPool(set);
    final match = MatchState(
      setId: set.id,
      stage: 1,
      round: 1,
      phase: MatchPhase.planning,
      players: players,
      poolCounts: pool,
    );

    // Give each player a starter 1-cost unit + 2 starting item components.
    final starters = set.champions.where((c) => c.cost == 1).toList();
    for (final p in players) {
      if (starters.isNotEmpty) {
        final pick = starters[rng.nextInt(starters.length)];
        match.poolCounts[pick.id] = max(0, (match.poolCounts[pick.id] ?? 1) - 1);
        p.units.add(UnitInstance(
          id: match.allocateUnitId(),
          championId: pick.id,
          starLevel: 1,
          boardRow: HexGrid.playerMinRow,
          boardCol: 3,
        ));
      }
      // Give 1 random component on 1-1 for instant fun.
      p.itemBag.add(
        ItemsData.componentIds[rng.nextInt(ItemsData.componentIds.length)],
      );
      p.shop = ShopManager.rollShop(p, set, match.poolCounts, rng);
    }

    final controller = GameController(set: set, match: match);
    controller._assignRoundOpponent();
    for (final bot in match.players.where((p) => !p.isHuman)) {
      BotAI.runPlanningTurn(match, bot, set, rng);
    }
    unawaited(StorageService.saveMatch(match));
    return controller;
  }

  PlayerState get human => match.human;

  PlayerState get viewedPlayer {
    if (scoutedPlayerId != null) {
      final found = match.findPlayer(scoutedPlayerId!);
      if (found != null) return found;
    }
    return human;
  }

  bool get isScouting => scoutedPlayerId != null && scoutedPlayerId != human.id;

  SynergyResult get viewedSynergies =>
      SynergyCalculator.calculate(viewedPlayer.boardUnits, set);

  int get humanUsedSlots => ShopManager.usedTeamSlots(human, set);

  bool get isAugmentRound =>
      (match.stage == 2 && match.round == 1) ||
      (match.stage == 3 && match.round == 2) ||
      (match.stage == 4 && match.round == 2);

  void showToast(String msg) {
    statusToast = msg;
    _toastTimer = 2.0;
    notifyListeners();
  }

  void setScout(String? playerId) {
    if (playerId == human.id) {
      scoutedPlayerId = null;
    } else {
      scoutedPlayerId = playerId;
    }
    selectedUnitId = null;
    notifyListeners();
  }

  void toggleSpeed() {
    match.combatSpeed = match.combatSpeed >= 1.9 ? 1.0 : 2.0;
    showToast('Tốc độ: ${match.combatSpeed.toInt()}x');
  }

  void toggleShopLock() {
    human.shopLocked = !human.shopLocked;
    notifyListeners();
  }

  bool buyXp() {
    if (human.level >= PlayerState.maxLevel) {
      showToast('Đã đạt cấp tối đa!');
      return false;
    }
    if (human.gold < 4) {
      showToast('Không đủ 4 Vàng!');
      return false;
    }
    human.gold -= 4;
    final gained = ShopManager.addXp(human, 4);
    if (gained > 0) {
      showToast('Lên Cấp ${human.level}!');
    } else {
      notifyListeners();
    }
    return true;
  }

  bool rerollShop() {
    if (human.freeRerolls > 0) {
      human.freeRerolls--;
    } else {
      if (human.gold < 2) {
        showToast('Không đủ 2 Vàng!');
        return false;
      }
      human.gold -= 2;
    }
    human.shop = ShopManager.rollShop(human, set, match.poolCounts, _rng);
    notifyListeners();
    return true;
  }

  bool buyShopSlot(int index) {
    if (isScouting) scoutedPlayerId = null;
    final ok = ShopManager.buySlot(match, human, set, index);
    if (!ok) {
      final slot = (index >= 0 && index < human.shop.length)
          ? human.shop[index]
          : null;
      if (slot == null || slot.isEmpty) return false;
      if (human.gold < slot.cost) {
        showToast('Không đủ vàng (${slot.cost}g)!');
      } else {
        showToast('Hàng chờ đã đầy!');
      }
      return false;
    }
    notifyListeners();
    return true;
  }

  void selectUnit(String? unitId) {
    if (selectedItemId != null && unitId != null) {
      final unit = human.findUnitById(unitId);
      if (unit != null) {
        final itemName = ItemsData.byId(selectedItemId!)?.name ?? 'Trang bị';
        final ok = ShopManager.equipItemOnUnit(human, unit, selectedItemId!);
        selectedItemId = null;
        if (ok) {
          showToast('Đã trang bị $itemName!');
        } else {
          showToast('Tướng đã đầy 3 trang bị!');
        }
        return;
      }
    }
    selectedUnitId = selectedUnitId == unitId ? null : unitId;
    notifyListeners();
  }

  void selectItem(String? itemId) {
    selectedItemId = selectedItemId == itemId ? null : itemId;
    if (selectedItemId != null) {
      selectedUnitId = null;
      final item = ItemsData.byId(selectedItemId!);
      showToast('Chọn tướng để gắn ${item?.shortName ?? ''}');
    } else {
      notifyListeners();
    }
  }

  /// Moves a unit onto board (row, col), swapping with occupant if present.
  bool moveUnitToBoard(UnitInstance unit, int row, int col) {
    if (match.phase == MatchPhase.combat || isScouting) return false;
    if (!HexGrid.isPlayerSide(row) || !HexGrid.inBounds(row, col)) return false;

    final occupant = human.unitAtBoard(row, col);
    if (occupant == unit) {
      selectedUnitId = null;
      notifyListeners();
      return true;
    }

    final unitSlots = set.getChampion(unit.championId)?.slots ?? 1;
    final currentUsed = ShopManager.usedTeamSlots(human, set);

    if (unit.isOnBench && occupant == null) {
      if (currentUsed + unitSlots > human.maxTeamSlots) {
        showToast('Giới hạn đội hình: $currentUsed/${human.maxTeamSlots}!');
        return false;
      }
    } else if (unit.isOnBench && occupant != null) {
      final occSlots = set.getChampion(occupant.championId)?.slots ?? 1;
      if (currentUsed - occSlots + unitSlots > human.maxTeamSlots) {
        showToast('Không đủ ô (tướng chiếm $unitSlots chỗ)!');
        return false;
      }
    }

    final oldRow = unit.boardRow;
    final oldCol = unit.boardCol;
    final oldBench = unit.benchIndex;

    if (occupant != null) {
      occupant.boardRow = oldRow;
      occupant.boardCol = oldCol;
      occupant.benchIndex = oldBench;
    }

    unit.boardRow = row;
    unit.boardCol = col;
    unit.benchIndex = null;
    selectedUnitId = null;
    notifyListeners();
    return true;
  }

  /// Moves a unit onto bench slot [index], swapping with occupant if present.
  bool moveUnitToBench(UnitInstance unit, int index) {
    if (match.phase == MatchPhase.combat || isScouting) return false;
    if (index < 0 || index >= PlayerState.maxBenchSize) return false;

    final occupant = human.unitAtBench(index);
    if (occupant == unit) {
      selectedUnitId = null;
      notifyListeners();
      return true;
    }

    final oldRow = unit.boardRow;
    final oldCol = unit.boardCol;
    final oldBench = unit.benchIndex;

    if (occupant != null && occupant.isOnBoard && unit.isOnBoard) {
      // Swapping bench & board is handled cleanly above; here both bench/board check.
    } else if (occupant != null && unit.isOnBoard) {
      final occSlots = set.getChampion(occupant.championId)?.slots ?? 1;
      final unitSlots = set.getChampion(unit.championId)?.slots ?? 1;
      final used = ShopManager.usedTeamSlots(human, set);
      if (used - unitSlots + occSlots > human.maxTeamSlots) {
        showToast('Không đủ ô để hoán đổi Long Thần!');
        return false;
      }
    }

    if (occupant != null) {
      occupant.boardRow = oldRow;
      occupant.boardCol = oldCol;
      occupant.benchIndex = oldBench;
    }

    unit.boardRow = null;
    unit.boardCol = null;
    unit.benchIndex = index;
    selectedUnitId = null;
    notifyListeners();
    return true;
  }

  void sellUnit(UnitInstance unit) {
    if (match.phase == MatchPhase.combat || isScouting) return;
    final refund = ShopManager.sellValue(unit, set);
    final name = set.getChampion(unit.championId)?.name ?? 'Tướng';
    ShopManager.sellUnit(match, human, set, unit);
    if (selectedUnitId == unit.id) selectedUnitId = null;
    showToast('Bán $name (+${refund}g)');
  }

  void pickAugment(String augmentId) {
    if (match.phase != MatchPhase.augmentSelect) return;
    final aug = AugmentsData.byId(augmentId);
    if (aug == null) return;
    _applyAugment(human, aug);
    // Bots also pick an augment of the same tier.
    for (final bot in match.players.where((p) => !p.isHuman && p.alive)) {
      _applyAugment(bot, BotAI.pickBotAugment(aug.tier, _rng));
    }
    match.offeredAugmentIds.clear();
    match.phase = MatchPhase.planning;
    unawaited(StorageService.saveMatch(match));
    showToast('Đã chọn Lõi: ${aug.name}');
  }

  void _applyAugment(PlayerState p, AugmentDefinition aug) {
    p.augmentIds.add(aug.id);
    switch (aug.effectType) {
      case AugmentEffectType.goldNow:
        p.gold += aug.value.round();
      case AugmentEffectType.xpNow:
        ShopManager.addXp(p, aug.value.round());
      case AugmentEffectType.extraMaxUnits:
        p.bonusMaxUnits += aug.value.round();
        p.gold += 10;
      case AugmentEffectType.bonusComponents:
        for (int i = 0; i < aug.value.round(); i++) {
          p.itemBag.add(
            ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)],
          );
        }
      case AugmentEffectType.bonusInterestCap:
        p.bonusInterestCap += aug.value.round();
        p.gold += 14;
      case AugmentEffectType.freeRerollsPerRound:
        p.freeRerolls += aug.value.round();
      case AugmentEffectType.hpRegenPlayer:
        p.hp = (p.hp + aug.value.round()).clamp(1, 100);
      case AugmentEffectType.combatStats:
        break;
    }
  }

  void startCombatNow() {
    if (match.phase != MatchPhase.planning) return;
    scoutedPlayerId = null;
    selectedUnitId = null;
    selectedItemId = null;

    // Auto-deploy a bench unit if board is completely empty.
    if (human.boardUnits.isEmpty && human.benchUnits.isNotEmpty) {
      moveUnitToBoard(human.benchUnits.first, HexGrid.playerMinRow, 3);
    }

    match.phase = MatchPhase.combat;
    _postCombatDelay = false;

    if (match.isPvERound) {
      activeCombat = CombatEngine(
        set: set,
        player: human,
        pveStage: match.stage,
        pveRound: match.round,
      );
    } else {
      final opponent = _getCurrentOpponent();
      activeCombat = CombatEngine(
        set: set,
        player: human,
        enemyPlayer: opponent,
      );
    }
    notifyListeners();
  }

  void stepFrame(double rawDt) {
    final dt = rawDt.clamp(0.0, 0.05);
    if (_toastTimer > 0) {
      _toastTimer -= dt;
      if (_toastTimer <= 0) {
        statusToast = null;
        notifyListeners();
      }
    }

    if (match.phase == MatchPhase.planning && autoTimerEnabled) {
      planningTimer -= dt;
      if (planningTimer <= 0) {
        startCombatNow();
      }
      return;
    }

    if (match.phase == MatchPhase.combat && activeCombat != null) {
      if (_postCombatDelay) {
        _postCombatTimer -= dt;
        if (_postCombatTimer <= 0) {
          _finishRoundAndAdvance();
        }
        return;
      }

      activeCombat!.tick(dt * match.combatSpeed);
      if (activeCombat!.finished) {
        _postCombatDelay = true;
        _postCombatTimer = 1.05;
        final res = activeCombat!.result!;
        if (res.winnerTeam == 0) {
          showToast(match.isPvERound ? 'Thắng quái! Nhận báu vật!' : 'CHIẾN THẮNG!');
        } else {
          showToast('Thất bại (-${res.damageToLoser} HP)');
        }
      }
      notifyListeners();
    }
  }

  void _finishRoundAndAdvance() {
    final res = activeCombat!.result!;
    final isPvE = match.isPvERound;

    // Resolve human outcome.
    if (isPvE) {
      // PvE loot orbs!
      final goldDrop = match.stage == 1 ? 3 : 5;
      human.gold += goldDrop;
      final itemDrops = (match.stage == 1 && match.round == 1)
          ? 1
          : (match.stage >= 2 ? 2 : 1);
      for (int i = 0; i < itemDrops; i++) {
        human.itemBag.add(
          ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)],
        );
      }
      if (res.winnerTeam == 1) {
        _damagePlayer(human, max(2, res.damageToLoser ~/ 2));
      }
    } else {
      final opp = _getCurrentOpponent();
      if (res.winnerTeam == 0) {
        human.winStreak++;
        human.lossStreak = 0;
        human.gold += 1; // Win bonus gold
        if (opp != null) _damagePlayer(opp, res.damageToLoser + match.stage);
      } else {
        human.lossStreak++;
        human.winStreak = 0;
        _damagePlayer(human, res.damageToLoser + match.stage);
        if (opp != null) {
          opp.winStreak++;
          opp.lossStreak = 0;
        }
      }
    }

    // Resolve bot-vs-bot (or bot PvE) headlessly.
    final bots = match.players
        .where((p) => !p.isHuman && p.alive && p.id != match.currentOpponentId)
        .toList();
    if (isPvE) {
      for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
        b.gold += match.stage == 1 ? 3 : 5;
        b.itemBag.add(
          ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)],
        );
      }
    } else {
      bots.shuffle(_rng);
      for (int i = 0; i + 1 < bots.length; i += 2) {
        final a = bots[i];
        final b = bots[i + 1];
        final sim = CombatEngine(
          set: set,
          player: a,
          enemyPlayer: b,
          seed: _rng.nextInt(1 << 20),
        );
        final simRes = sim.runToCompletion();
        if (simRes.winnerTeam == 0) {
          a.winStreak++;
          a.lossStreak = 0;
          a.gold += 1;
          _damagePlayer(b, simRes.damageToLoser + match.stage);
        } else {
          b.winStreak++;
          b.lossStreak = 0;
          b.gold += 1;
          _damagePlayer(a, simRes.damageToLoser + match.stage);
        }
      }
    }

    activeCombat = null;

    // Check game over conditions.
    if (!human.alive || match.alivePlayers.length <= 1) {
      match.phase = MatchPhase.gameOver;
      unawaited(StorageService.clearSavedMatch());
      notifyListeners();
      return;
    }

    // Advance stage & round.
    match.roundCounter++;
    if (match.round >= match.roundsInStage) {
      match.stage++;
      match.round = 1;
    } else {
      match.round++;
    }

    // Income, passive +2 XP, free rerolls from augments, shop refresh.
    for (final p in match.alivePlayers) {
      final baseIncome = match.stage == 1 && match.round <= 2 ? 3 : 5;
      final totalGold = baseIncome + p.currentInterest + p.streakBonus;
      p.gold += totalGold;
      ShopManager.addXp(p, 2);

      // Free reroll augment check.
      for (final aid in p.augmentIds) {
        final a = AugmentsData.byId(aid);
        if (a?.effectType == AugmentEffectType.freeRerollsPerRound) {
          p.freeRerolls += a!.value.round();
        }
      }

      if (!p.shopLocked) {
        p.shop = ShopManager.rollShop(p, set, match.poolCounts, _rng);
      } else {
        p.shopLocked = false;
      }
    }

    // Run Bot AI planning turns.
    for (final bot in match.players.where((p) => !p.isHuman && p.alive)) {
      BotAI.runPlanningTurn(match, bot, set, _rng);
    }

    _assignRoundOpponent();
    planningTimer = 35.0;

    // Offer Augments at 2-1, 3-2, 4-2.
    if (isAugmentRound) {
      final tier = match.stage == 2
          ? AugmentTier.silver
          : match.stage == 3
              ? AugmentTier.gold
              : AugmentTier.prismatic;
      final pool = List<AugmentDefinition>.from(AugmentsData.byTier(tier))
        ..shuffle(_rng);
      match.offeredAugmentIds = pool.take(3).map((a) => a.id).toList();
      match.phase = MatchPhase.augmentSelect;
    } else {
      match.phase = MatchPhase.planning;
    }

    unawaited(StorageService.saveMatch(match));
    notifyListeners();
  }

  void _damagePlayer(PlayerState p, int dmg) {
    if (!p.alive) return;
    p.hp = max(0, p.hp - dmg);
    if (p.hp <= 0) {
      p.alive = false;
      match.eliminationCounter++;
      p.eliminationOrder = match.eliminationCounter;
      // Return units back to pool.
      for (final u in p.units) {
        final copies = u.starLevel == 3 ? 9 : u.starLevel == 2 ? 3 : 1;
        match.poolCounts[u.championId] =
            (match.poolCounts[u.championId] ?? 0) + copies;
      }
    }
  }

  PlayerState? _getCurrentOpponent() {
    if (match.currentOpponentId == null) return null;
    final found = match.findPlayer(match.currentOpponentId!);
    if (found != null && found.alive && !found.isHuman) return found;
    final aliveBots = match.players.where((p) => !p.isHuman && p.alive).toList();
    return aliveBots.isEmpty ? null : aliveBots.first;
  }

  void _assignRoundOpponent() {
    if (match.isPvERound) {
      match.currentOpponentId = null;
      match.currentPvEName = match.stage == 1
          ? 'Quái Vòng ${match.stage}-${match.round}'
          : match.stage == 2
              ? 'Bãi Đá Krugs'
              : match.stage == 3
                  ? 'Bầy Sói Hắc Ám'
                  : match.stage == 4
                      ? 'Chim Biến Dị'
                      : 'Rồng Ngàn Tuổi';
    } else {
      final aliveBots =
          match.players.where((p) => !p.isHuman && p.alive).toList();
      if (aliveBots.isNotEmpty) {
        final pick = aliveBots[_rng.nextInt(aliveBots.length)];
        match.currentOpponentId = pick.id;
        match.currentPvEName = null;
      }
    }
  }

  Future<void> saveNow() async {
    await StorageService.saveMatch(match);
    showToast('Đã lưu trận offline!');
  }
}
