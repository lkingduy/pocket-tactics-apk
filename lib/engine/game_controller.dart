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
import '../services/pixel_asset_cache.dart';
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
  String? roundResultBanner;
  bool roundResultIsWin = false;
  double _toastTimer = 0;
  double planningTimer = 35.0;
  bool autoTimerEnabled = false;
  bool _postCombatDelay = false;
  bool _roundResolved = false;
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

  factory GameController.newMatch(
    SetDefinition set, {
    BotDifficulty difficulty = BotDifficulty.hard,
  }) {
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
    // Set 10: Generate 3 glowing Spotlight Hexes on player half (rows 4..7)
    final spotlights = <List<int>>[];
    if (set.mechanic == SetMechanic.headliner) {
      final used = <String>{};
      while (spotlights.length < 3) {
        final r = HexGrid.playerMinRow + rng.nextInt(4);
        final c = rng.nextInt(HexGrid.cols);
        final k = '$r,$c';
        if (used.add(k)) spotlights.add([r, c]);
      }
    }

    final match = MatchState(
      setId: set.id,
      difficulty: difficulty,
      stage: 1,
      round: 1,
      phase: MatchPhase.planning,
      players: players,
      poolCounts: pool,
      spotlightHexes: spotlights,
    );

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

    // Trigger opening seasonal event!
    if (set.mechanic == SetMechanic.classic) {
      controller._openCarousel();
    } else if (set.mechanic == SetMechanic.augments) {
      final portals = List<HextechPortal>.from(AugmentsData.hextechPortals)
        ..shuffle(rng);
      match.offeredPortalIds = portals.take(3).map((e) => e.id).toList();
      match.phase = MatchPhase.portalSelect;
    }

    unawaited(PixelAssetCache.instance.preloadForSet(set));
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

  bool get _isSet6AugmentRound =>
      set.mechanic == SetMechanic.augments &&
      ((match.stage == 2 && match.round == 1) ||
          (match.stage == 3 && match.round == 2) ||
          (match.stage == 4 && match.round == 2));

  bool get _isSet1CarouselRound =>
      set.mechanic == SetMechanic.classic &&
      ((match.stage == 2 && match.round == 4) ||
          (match.stage == 3 && match.round == 4) ||
          (match.stage == 4 && match.round == 4));

  bool get _isSet4LanternRound =>
      set.mechanic == SetMechanic.chosen &&
      ((match.stage == 2 && match.round == 5) ||
          (match.stage == 3 && match.round == 5));

  bool get _isSet7TreasureRound =>
      set.mechanic == SetMechanic.dragons &&
      ((match.stage == 2 && match.round == 7) ||
          (match.stage == 4 && match.round == 7));

  void showToast(String msg) {
    statusToast = msg;
    _toastTimer = 2.4;
    notifyListeners();
  }

  void setScout(String? playerId) {
    scoutedPlayerId = (playerId == human.id) ? null : playerId;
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
    showToast(gained > 0 ? 'Lên Cấp ${human.level}!' : '+4 XP');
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
      if (slot.isChosen && human.hasChosenUnit && set.mechanic == SetMechanic.chosen) {
        showToast('Bán tướng Tinh Anh cũ trước khi mua mới!');
      } else if (human.gold < slot.cost) {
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
        showToast(ok ? 'Đã trang bị $itemName!' : 'Tướng đã đầy 3 trang bị!');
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

  void useDuplicatorOn(UnitInstance unit) {
    final ok = ShopManager.useDuplicator(match, human, unit);
    showToast(ok ? 'Đã nhân bản ${set.getChampion(unit.championId)?.name ?? ''}!' : 'Hàng chờ đầy hoặc hết Máy Nhân Bản!');
  }

  void useRemoverOn(UnitInstance unit) {
    final ok = ShopManager.useRemover(human, unit);
    showToast(ok ? 'Đã gỡ toàn bộ trang bị về túi!' : 'Không thể gỡ đồ!');
  }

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

    if (occupant != null && unit.isOnBoard) {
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

  // ==========================================================
  // Seasonal Mechanics Actions
  // ==========================================================

  // Set 6: Hextech Portal Select
  void pickPortal(String portalId) {
    if (match.phase != MatchPhase.portalSelect) return;
    match.activePortalId = portalId;
    final p = AugmentsData.portalById(portalId);
    if (portalId == 'item_portal') {
      for (final pl in match.alivePlayers) {
        pl.itemBag.add(ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)]);
        pl.itemBag.add(ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)]);
      }
    }
    match.offeredPortalIds.clear();
    match.phase = MatchPhase.planning;
    unawaited(StorageService.saveMatch(match));
    showToast('Đã mở cổng: ${p?.name ?? portalId}');
  }

  // Set 6: Augment Select + 1x Free Reroll
  void pickAugment(String augmentId) {
    if (match.phase != MatchPhase.augmentSelect) return;
    final aug = AugmentsData.byId(augmentId);
    if (aug == null) return;
    _applyAugment(human, aug);
    for (final bot in match.players.where((p) => !p.isHuman && p.alive)) {
      _applyAugment(bot, BotAI.pickBotAugment(aug.tier, match.difficulty, _rng));
    }
    match.offeredAugmentIds.clear();
    match.augmentRerollUsed = false;
    match.phase = MatchPhase.planning;
    unawaited(StorageService.saveMatch(match));
    showToast('Đã chọn Lõi: ${aug.name}');
  }

  void rerollAugments() {
    if (match.phase != MatchPhase.augmentSelect || match.augmentRerollUsed) return;
    final currentTier = AugmentsData.byId(match.offeredAugmentIds.first)?.tier ??
        AugmentTier.gold;
    final others = AugmentsData.byTier(currentTier)
        .where((a) => !match.offeredAugmentIds.contains(a.id))
        .toList()
      ..shuffle(_rng);
    if (others.length >= 3) {
      match.offeredAugmentIds = others.take(3).map((a) => a.id).toList();
    } else {
      final all = List<AugmentDefinition>.from(AugmentsData.byTier(currentTier))
        ..shuffle(_rng);
      match.offeredAugmentIds = all.take(3).map((a) => a.id).toList();
    }
    match.augmentRerollUsed = true;
    showToast('Đã đổi 3 Lõi mới!');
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
        p.gold += 12;
      case AugmentEffectType.bonusComponents:
        for (int i = 0; i < aug.value.round(); i++) {
          p.itemBag.add(
            ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)],
          );
        }
      case AugmentEffectType.bonusInterestCap:
        p.bonusInterestCap += aug.value.round();
        p.gold += 16;
      case AugmentEffectType.freeRerollsPerRound:
        p.freeRerolls += aug.value.round();
      case AugmentEffectType.hpRegenPlayer:
        p.hp = (p.hp + aug.value.round()).clamp(1, 100);
      case AugmentEffectType.combatStats:
        break;
    }
  }

  // Set 1: Carousel Draft
  void _openCarousel() {
    final targetCost = match.stage == 1
        ? 2
        : match.stage == 2
            ? 3
            : match.stage == 3
                ? 4
                : 5;
    final pool = set.champions.where((c) => c.cost <= targetCost && c.cost >= max(1, targetCost - 2)).toList()
      ..shuffle(_rng);
    match.carouselOffers = List.generate(6, (i) {
      final champ = pool[i % pool.length];
      final item = ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)];
      return {
        'championId': champ.id,
        'itemId': item,
        'taken': false,
        'takenBy': null,
      };
    });
    match.phase = MatchPhase.carousel;
  }

  void pickCarouselOffer(int index) {
    if (match.phase != MatchPhase.carousel) return;
    if (index < 0 || index >= match.carouselOffers.length) return;
    final offer = match.carouselOffers[index];
    if (offer['taken'] == true) return;

    final cid = offer['championId'] as String;
    final iid = offer['itemId'] as String;
    offer['taken'] = true;
    offer['takenBy'] = human.name;

    final bench = human.firstEmptyBenchSlot();
    final unit = UnitInstance(
      id: match.allocateUnitId(),
      championId: cid,
      starLevel: 1,
      itemIds: [iid],
      benchIndex: bench,
    );
    human.units.add(unit);
    ShopManager.tryAutoCombine(human, cid);
    if (bench == null) human.itemBag.add(iid);

    // Bots pick remaining items randomly.
    final remaining = match.carouselOffers.where((o) => o['taken'] != true).toList();
    final bots = match.players.where((p) => !p.isHuman && p.alive).toList()
      ..sort((a, b) => a.hp.compareTo(b.hp));
    for (int i = 0; i < remaining.length && i < bots.length; i++) {
      final o = remaining[i];
      o['taken'] = true;
      o['takenBy'] = bots[i].name;
      bots[i].itemBag.add(o['itemId'] as String);
    }

    match.carouselOffers.clear();
    match.phase = MatchPhase.planning;
    showToast('Đã chọn ${set.getChampion(cid)?.name ?? ''} từ Đi Chợ!');
  }

  // Set 7: Treasure Dragon (Xoay Rương 1g)
  void _openTreasureDragon() {
    _rollTreasureOffers();
    match.phase = MatchPhase.treasureDragon;
  }

  void _rollTreasureOffers() {
    final completed = ItemsData.combinedItems..shuffle(_rng);
    final c1 = ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)];
    final c2 = ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)];
    final goldAmt = match.stage >= 4 ? 14 : 9;
    final isDupe = _rng.nextBool();
    match.treasureOffers = [
      {
        'type': 'item',
        'id': completed.first.id,
        'value': 1,
        'label': completed.first.name,
      },
      {
        'type': 'item',
        'id': c1,
        'value': 1,
        'label': ItemsData.byId(c1)?.name ?? c1,
      },
      {
        'type': 'item',
        'id': c2,
        'value': 1,
        'label': ItemsData.byId(c2)?.name ?? c2,
      },
      {
        'type': isDupe ? 'duplicator' : 'gold',
        'id': isDupe ? 'duplicator' : 'gold',
        'value': isDupe ? 1 : goldAmt,
        'label': isDupe ? 'Máy Nhân Bản x1' : '+${goldAmt}g Vàng',
      },
    ];
  }

  void rerollTreasureDragon() {
    if (match.phase != MatchPhase.treasureDragon) return;
    if (human.gold < 1) {
      showToast('Cần 1 Vàng để xoay rương!');
      return;
    }
    human.gold -= 1;
    _rollTreasureOffers();
    notifyListeners();
  }

  void claimTreasureDragon() {
    if (match.phase != MatchPhase.treasureDragon) return;
    for (final offer in match.treasureOffers) {
      final type = offer['type'] as String;
      if (type == 'item') {
        human.itemBag.add(offer['id'] as String);
      } else if (type == 'gold') {
        human.gold += (offer['value'] as num).toInt();
      } else if (type == 'duplicator') {
        human.duplicators += 1;
      }
    }
    // Give bots comparable Treasure Dragon loot so difficulty stays authentic.
    for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
      b.gold += match.stage >= 4 ? 10 : 6;
      b.itemBag.add(ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)]);
    }
    match.treasureOffers.clear();
    match.phase = MatchPhase.planning;
    showToast('Đã nhận trọn bộ báu vật Rồng Kho Báu!');
  }

  // Set 10: Heartsteel Cashout / Raise the Stakes
  void resolveHeartsteelCashout({required bool cashout}) {
    if (match.phase != MatchPhase.heartsteelCashout) return;
    if (cashout) {
      final hearts = human.heartsteelHearts;
      final goldReward = (hearts ~/ 4).clamp(6, 55);
      final itemsReward = hearts >= 80 ? 2 : (hearts >= 35 ? 1 : 0);
      human.gold += goldReward;
      final combined = List.of(ItemsData.combinedItems)..shuffle(_rng);
      for (int i = 0; i < itemsReward; i++) {
        human.itemBag.add(combined[i].id);
      }
      human.heartsteelHearts = 0;
      human.heartsteelRounds = 0;
      human.heartsteelRaisedStakes = false;
      showToast('NỔ HŨ HEARTSTEEL: +${goldReward}g${itemsReward > 0 ? ' & $itemsReward đồ lớn!' : '!'}');
    } else {
      human.heartsteelRaisedStakes = true;
      human.heartsteelRounds = 0;
      showToast('CƯỢC GẤP ĐÔI: 2× Trái Tim trong 4 vòng tới!');
    }
    match.phase = MatchPhase.planning;
    unawaited(StorageService.saveMatch(match));
  }

  // ==========================================================
  // Combat Loop & IMMEDIATE Bot HP Deduction
  // ==========================================================
  void startCombatNow() {
    if (match.phase != MatchPhase.planning) return;
    scoutedPlayerId = null;
    selectedUnitId = null;
    selectedItemId = null;

    if (human.boardUnits.isEmpty && human.benchUnits.isNotEmpty) {
      moveUnitToBoard(human.benchUnits.first, HexGrid.playerMinRow, 3);
    }

    match.phase = MatchPhase.combat;
    _postCombatDelay = false;
    _roundResolved = false;
    roundResultBanner = null;

    if (match.isPvERound) {
      activeCombat = CombatEngine(
        set: set,
        player: human,
        pveStage: match.stage,
        pveRound: match.round,
        spotlightHexes: match.spotlightHexes,
      );
    } else {
      final opponent = _getCurrentOpponent();
      activeCombat = CombatEngine(
        set: set,
        player: human,
        enemyPlayer: opponent,
        spotlightHexes: match.spotlightHexes,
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
          _advanceToNextPlanningRound();
        }
        return;
      }

      activeCombat!.tick(dt * match.combatSpeed);
      if (activeCombat!.finished && !_roundResolved) {
        _roundResolved = true;
        _resolveRoundDamageImmediately();
        _postCombatDelay = true;
        _postCombatTimer = 1.45;
      }
      notifyListeners();
    }
  }

  /// IMMEDIATELY deducts HP from BOTH human and ALL bots right when combat ends!
  void _resolveRoundDamageImmediately() {
    final res = activeCombat!.result!;
    final isPvE = match.isPvERound;
    match.roundFeed.clear();

    // Reset previous round delta flags.
    for (final p in match.players) {
      p.lastHpDelta = 0;
      p.lastRoundResult = null;
    }

    // 1. Resolve human outcome.
    if (isPvE) {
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
        final dmg = max(2, res.damageToLoser ~/ 2);
        _damagePlayer(human, dmg);
        roundResultBanner = 'THẤT BẠI PvE! Bạn -$dmg HP';
        roundResultIsWin = false;
      } else {
        human.lastRoundResult = 'W';
        roundResultBanner = 'THẮNG QUÁI! +${goldDrop}g & Trang bị';
        roundResultIsWin = true;
      }
    } else {
      final opp = _getCurrentOpponent();
      final totalDmg = res.damageToLoser + match.stage;
      if (res.winnerTeam == 0) {
        human.winStreak++;
        human.lossStreak = 0;
        human.lastRoundResult = 'W';
        human.gold += 1;
        if (opp != null) {
          _damagePlayer(opp, totalDmg);
          match.roundFeed.add('Bạn thắng ${opp.name} (-$totalDmg HP)');
          roundResultBanner = 'CHIẾN THẮNG! ${opp.name} -$totalDmg HP';
        } else {
          roundResultBanner = 'CHIẾN THẮNG!';
        }
        roundResultIsWin = true;
      } else {
        human.lossStreak++;
        human.winStreak = 0;
        _damagePlayer(human, totalDmg);
        if (opp != null) {
          opp.winStreak++;
          opp.lossStreak = 0;
          opp.lastRoundResult = 'W';
          match.roundFeed.add('${opp.name} thắng Bạn (-$totalDmg HP)');
          roundResultBanner = 'THẤT BẠI! Bạn -$totalDmg HP';
        } else {
          roundResultBanner = 'THẤT BẠI! -$totalDmg HP';
        }
        roundResultIsWin = false;
      }

      // Set 10 Heartsteel stacking!
      if (set.mechanic == SetMechanic.headliner) {
        final hsActive = SynergyCalculator.calculate(human.boardUnits, set)
            .traits
            .any((t) => t.trait.id == 'heartsteel' && t.isActive);
        if (hsActive) {
          final base = res.winnerTeam == 0 ? 12 : 26;
          final mult = human.heartsteelRaisedStakes ? 2 : 1;
          human.heartsteelHearts += base * mult;
          human.heartsteelRounds++;
        }
      }
    }

    // 2. Resolve ALL bots simultaneously (with Ghost Board if odd count!)
    if (isPvE) {
      for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
        final sim = CombatEngine(
          set: set,
          player: b,
          pveStage: match.stage,
          pveRound: match.round,
          spotlightHexes: match.spotlightHexes,
          seed: _rng.nextInt(1 << 20),
        );
        final simRes = sim.runToCompletion();
        b.gold += match.stage == 1 ? 3 : 5;
        b.itemBag.add(
          ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)],
        );
        if (simRes.winnerTeam == 1) {
          final dmg = max(2, simRes.damageToLoser ~/ 2);
          _damagePlayer(b, dmg);
          match.roundFeed.add('${b.name} thua quái (-$dmg HP)');
        }
      }
    } else {
      final bots = match.players
          .where((p) => !p.isHuman && p.alive && p.id != match.currentOpponentId)
          .toList()
        ..shuffle(_rng);

      for (int i = 0; i + 1 < bots.length; i += 2) {
        final a = bots[i];
        final b = bots[i + 1];
        final sim = CombatEngine(
          set: set,
          player: a,
          enemyPlayer: b,
          spotlightHexes: match.spotlightHexes,
          seed: _rng.nextInt(1 << 20),
        );
        final simRes = sim.runToCompletion();
        final dmg = simRes.damageToLoser + match.stage;
        if (simRes.winnerTeam == 0) {
          a.winStreak++;
          a.lossStreak = 0;
          a.lastRoundResult = 'W';
          a.gold += 1;
          _damagePlayer(b, dmg);
          match.roundFeed.add('${a.name} thắng ${b.name} (-$dmg HP)');
        } else {
          b.winStreak++;
          b.lossStreak = 0;
          b.lastRoundResult = 'W';
          b.gold += 1;
          _damagePlayer(a, dmg);
          match.roundFeed.add('${b.name} thắng ${a.name} (-$dmg HP)');
        }
      }

      // Ghost Board for the odd remaining bot so NO alive bot skips a round!
      if (bots.length.isOdd) {
        final loneBot = bots.last;
        final ghostPool = match.alivePlayers.where((p) => p.id != loneBot.id).toList();
        if (ghostPool.isNotEmpty) {
          final ghost = ghostPool[_rng.nextInt(ghostPool.length)];
          final sim = CombatEngine(
            set: set,
            player: loneBot,
            enemyPlayer: ghost,
            spotlightHexes: match.spotlightHexes,
            seed: _rng.nextInt(1 << 20),
          );
          final simRes = sim.runToCompletion();
          if (simRes.winnerTeam == 1) {
            final dmg = simRes.damageToLoser + match.stage;
            _damagePlayer(loneBot, dmg);
            match.roundFeed.add('${loneBot.name} thua bóng ma ${ghost.name} (-$dmg HP)');
          } else {
            loneBot.lastRoundResult = 'W';
            loneBot.gold += 1;
          }
        }
      }
    }

    notifyListeners();
  }

  /// Headless full round helper used by automated tests to verify 8-player simulation.
  void resolveRoundHeadlessForTest() {
    if (match.phase != MatchPhase.planning) return;
    startCombatNow();
    activeCombat!.runToCompletion();
    _roundResolved = true;
    _resolveRoundDamageImmediately();
    _advanceToNextPlanningRound();
  }

  void _advanceToNextPlanningRound() {
    activeCombat = null;
    roundResultBanner = null;

    if (!human.alive || match.alivePlayers.length <= 1) {
      match.phase = MatchPhase.gameOver;
      unawaited(StorageService.clearSavedMatch());
      notifyListeners();
      return;
    }

    final prevStage = match.stage;
    match.roundCounter++;
    if (match.round >= match.roundsInStage) {
      match.stage++;
      match.round = 1;
    } else {
      match.round++;
    }
    final enteredNewStage = match.stage > prevStage;

    // Income, Portal bonuses, passive XP, free rerolls, shop refresh.
    for (final p in match.alivePlayers) {
      final baseIncome = match.stage == 1 && match.round <= 2 ? 3 : 5;
      final portalGold = match.activePortalId == 'gold_portal' ? 3 : 0;
      p.gold += baseIncome + p.currentInterest + p.streakBonus + portalGold;
      ShopManager.addXp(p, match.activePortalId == 'xp_portal' ? 4 : 2);

      if (enteredNewStage && match.activePortalId == 'item_portal') {
        p.itemBag.add(
          ItemsData.componentIds[_rng.nextInt(ItemsData.componentIds.length)],
        );
      }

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

    // Bot AI planning turns using match.difficulty!
    for (final bot in match.players.where((p) => !p.isHuman && p.alive)) {
      BotAI.runPlanningTurn(match, bot, set, _rng);
    }

    _assignRoundOpponent();
    planningTimer = 35.0;

    // Trigger seasonal event overlays cleanly!
    if (_isSet1CarouselRound) {
      _openCarousel();
    } else if (_isSet4LanternRound) {
      human.gold += 5;
      human.duplicators += 1;
      human.removers += 1;
      for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
        b.gold += 5;
        b.duplicators += 1;
      }
      match.phase = MatchPhase.planning;
      showToast('LỒNG ĐÈN MAY MẮN! +5g, +1 Máy Nhân Bản & +1 Nam Châm Gỡ Đồ!');
    } else if (_isSet6AugmentRound) {
      final tier = (match.stage == 2 && match.activePortalId == 'prismatic_portal')
          ? AugmentTier.prismatic
          : match.stage == 2
              ? AugmentTier.silver
              : match.stage == 3
                  ? AugmentTier.gold
                  : AugmentTier.prismatic;
      final pool = List<AugmentDefinition>.from(AugmentsData.byTier(tier))
        ..shuffle(_rng);
      match.offeredAugmentIds = pool.take(3).map((a) => a.id).toList();
      match.augmentRerollUsed = false;
      match.phase = MatchPhase.augmentSelect;
    } else if (_isSet7TreasureRound) {
      _openTreasureDragon();
    } else if (set.mechanic == SetMechanic.headliner &&
        human.heartsteelRounds >= 4 &&
        human.heartsteelHearts > 0) {
      match.phase = MatchPhase.heartsteelCashout;
    } else {
      match.phase = MatchPhase.planning;
    }

    unawaited(StorageService.saveMatch(match));
    notifyListeners();
  }

  void _damagePlayer(PlayerState p, int dmg) {
    if (!p.alive) return;
    p.hp = max(0, p.hp - dmg);
    p.lastHpDelta = -dmg;
    p.lastRoundResult = 'L';
    if (p.hp <= 0) {
      p.alive = false;
      match.eliminationCounter++;
      p.eliminationOrder = match.eliminationCounter;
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
