import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import '../data/augments_data.dart';
import '../data/items_data.dart';
import '../data/tacticians_data.dart';
import '../models/augment.dart';
import '../models/carousel_state.dart';
import '../models/combat_state.dart';
import '../models/loot_orb.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/tactician.dart';
import '../models/unit_instance.dart';
import '../services/pixel_asset_cache.dart';
import '../services/storage_service.dart';
import 'bot_ai.dart';
import 'carousel_engine.dart';
import 'combat_engine.dart';
import 'hex_grid.dart';
import 'shop_manager.dart';
import 'synergy_calculator.dart';

class GameController extends ChangeNotifier {
  final SetDefinition set;
  final MatchState match;
  final Random _rng = Random();

  CombatEngine? activeCombat;
  CarouselEngine? activeCarousel;
  List<DamageMeterEntry> lastDamageMeter = [];

  // Tacticians, Loot Orbs, Damage Bolts & Planning VFX
  late TacticianEntity humanTactician;
  TacticianEntity? enemyTactician;
  final List<LootOrb> lootOrbs = [];
  final List<TacticianDamageBolt> damageBolts = [];
  final List<TacticianDamagePopup> tacticianPopups = [];
  final List<VisualEffect> planningEffects = [];

  String? scoutedPlayerId; // null = viewing own board
  String? selectedUnitId;
  String? selectedItemId;
  String? statusToast;
  String? roundResultBanner;
  bool roundResultIsWin = false;
  double _toastTimer = 0;
  double planningTimer = 30.0;
  bool autoTimerEnabled = false; // Manual CHIẾN! default per user preference
  bool _postCombatDelay = false;
  bool _roundResolved = false;
  double _postCombatTimer = 0;
  int _boltSerial = 1;
  int _orbSerial = 1;

  GameController({required this.set, required this.match}) {
    scoutedPlayerId = null;
    humanTactician = TacticianEntity(
      playerId: match.human.id,
      tacticianId: match.human.tacticianId,
      name: match.human.name,
      x: 0.22,
      y: 0.85,
      displayHp: match.human.hp,
      maxHp: 100,
    );
    _syncEnemyTactician();
    if (match.phase == MatchPhase.carousel) {
      _openCarousel();
    }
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
    String tacticianId = TacticiansData.defaultTacticianId,
  }) {
    final rng = Random();
    final players = <PlayerState>[
      PlayerState(
        id: 'p_human',
        name: 'Bạn',
        isHuman: true,
        avatarColorHex: '#FACC15',
        tacticianId: tacticianId,
        hp: 100,
        gold: 0,
        level: 1,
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
        tacticianId: TacticiansData.botTacticianFor(i, tacticianId),
        hp: 100,
        gold: 0,
        level: 1,
        xp: 0,
      ));
    }

    final pool = ShopManager.createInitialPool(set);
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

    // Authentic TFT opening: everyone starts Stage 1-1 at Level 1 before Carousel!
    for (final p in players) {
      p.shop = ShopManager.rollShop(p, set, match.poolCounts, rng);
    }

    final controller = GameController(set: set, match: match);
    controller._assignRoundOpponent();

    // Set 6 picks Hextech Portal first, then enters 1-1 Carousel.
    // All other seasons open 1-1 Interactive Carousel immediately!
    if (set.mechanic == SetMechanic.augments) {
      final portals = List<HextechPortal>.from(AugmentsData.hextechPortals)
        ..shuffle(rng);
      match.offeredPortalIds = portals.take(3).map((e) => e.id).toList();
      match.phase = MatchPhase.portalSelect;
    } else {
      controller._openCarousel();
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

  void toggleAutoTimer() {
    autoTimerEnabled = !autoTimerEnabled;
    planningTimer = 30.0;
    showToast(autoTimerEnabled ? 'Bật hẹn giờ 30s/vòng' : 'Tắt hẹn giờ (tự bấm CHIẾN)');
  }

  void toggleShopLock() {
    human.shopLocked = !human.shopLocked;
    notifyListeners();
  }

  void moveHumanTacticianTo(double nx, double ny) {
    humanTactician.moveTo(nx, ny);
    notifyListeners();
  }

  void _syncEnemyTactician() {
    final opp = match.isPvERound ? null : _getCurrentOpponent();
    if (opp != null) {
      enemyTactician = TacticianEntity(
        playerId: opp.id,
        tacticianId: opp.tacticianId,
        name: opp.name,
        x: 0.76,
        y: 0.14,
        facingRight: false,
        displayHp: opp.hp,
        maxHp: 100,
      );
    } else {
      enemyTactician = null;
    }
  }

  void _spawnMergeVfx(UnitInstance keeper, int newStar) {
    final r = (keeper.boardRow ?? 5).toDouble();
    final c = (keeper.boardCol ?? 3).toDouble();
    planningEffects.add(VisualEffect(
      type: VfxType.starMerge,
      row: r,
      col: c,
      radiusHex: newStar == 3 ? 1.8 : 1.25,
      color: newStar == 3 ? const Color(0xFFFACC15) : const Color(0xFFE2E8F0),
      duration: 0.85,
    ));
    final name = set.getChampion(keeper.championId)?.name ?? 'Tướng';
    showToast('LÊN ${'★' * newStar} $name!');
  }

  // ==========================================================
  // Shop, Leveling, Unit & Item Management
  // ==========================================================
  bool buyXp() {
    if (human.level >= PlayerState.maxLevel) {
      showToast('Đã đạt cấp tối đa (Lv.10)!');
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
    // Set 7 Astral bonus every 5 rolls
    if (set.mechanic == SetMechanic.dragons) {
      human.astralRolls++;
      final astralActive = SynergyCalculator.calculate(human.boardUnits, set)
          .isTraitActive('astral');
      if (astralActive && human.astralRolls % 5 == 0) {
        human.gold += 3;
        showToast('THƯỢNG LONG! +3 Vàng thưởng');
      }
    }
    notifyListeners();
    return true;
  }

  bool buyShopSlot(int index) {
    if (isScouting) scoutedPlayerId = null;
    final ok = ShopManager.buySlot(
      match,
      human,
      set,
      index,
      onMerged: _spawnMergeVfx,
    );
    if (!ok) {
      final slot = (index >= 0 && index < human.shop.length)
          ? human.shop[index]
          : null;
      if (slot == null || slot.isEmpty) return false;
      if (slot.isChosen &&
          human.hasChosenUnit &&
          set.mechanic == SetMechanic.chosen) {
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
        applyBagItemOnUnit(unit, selectedItemId!);
        selectedItemId = null;
        return;
      }
    }
    selectedUnitId = selectedUnitId == unitId ? null : unitId;
    notifyListeners();
  }

  bool equipItemOnUnit(UnitInstance unit, String itemId, {int? bagIndex}) {
    final (preview, canEquip) = ShopManager.previewEquipResult(unit, itemId);
    final ok = ShopManager.equipItemOnUnit(
      human,
      unit,
      itemId,
      bagIndex: bagIndex,
    );
    if (ok && preview != null) {
      showToast('Đã trang bị ${ItemsData.displayNameFor(preview.id, set)}!');
    } else if (!canEquip) {
      showToast('Tướng đã đầy 3 trang bị!');
    }
    notifyListeners();
    return ok;
  }

  bool applyBagItemOnUnit(
    UnitInstance unit,
    String itemId, {
    int? bagIndex,
  }) {
    if (itemId == 'duplicator') return useDuplicatorOn(unit);
    if (itemId == 'reforger') return useReforgerOn(unit);
    if (itemId == 'remover') return useRemoverOn(unit);
    return equipItemOnUnit(unit, itemId, bagIndex: bagIndex);
  }

  bool unequipItemFromUnit(UnitInstance unit, int itemIndex) {
    if (match.phase == MatchPhase.combat || isScouting) return false;
    if (itemIndex < 0 || itemIndex >= unit.itemIds.length) return false;
    final itemId = unit.itemIds[itemIndex];
    final ok = ShopManager.unequipItemFromUnit(human, unit, itemIndex);
    if (ok) {
      showToast('Đã tháo ${ItemsData.displayNameFor(itemId, set)} về Kệ Đồ!');
    }
    notifyListeners();
    return ok;
  }

  bool unequipAllItemsFromUnit(UnitInstance unit) {
    if (match.phase == MatchPhase.combat || isScouting) return false;
    final ok = ShopManager.unequipAllItemsFromUnit(human, unit);
    if (ok) {
      showToast('Đã tháo toàn bộ trang bị về Kệ Đồ!');
    }
    notifyListeners();
    return ok;
  }

  bool combineBagItems(int fromIndex, int toIndex) {
    if (isScouting) return false;
    final combined = ShopManager.combineInBag(human, fromIndex, toIndex);
    if (combined == null) return false;
    selectedItemId = null;
    showToast('Đã ghép ${ItemsData.displayNameFor(combined.id, set)}!');
    return true;
  }

  void selectItem(String? itemId) {
    selectedItemId = selectedItemId == itemId ? null : itemId;
    if (selectedItemId != null) {
      selectedUnitId = null;
      final name = ItemsData.displayNameFor(selectedItemId!, set);
      showToast('Chọn/kéo lên tướng để dùng $name');
    } else {
      notifyListeners();
    }
  }

  void _spawnUtilityVfx(UnitInstance unit, Color color) {
    if (!unit.isOnBoard) return;
    planningEffects.add(VisualEffect(
      type: VfxType.orbPop,
      row: unit.boardRow!.toDouble(),
      col: unit.boardCol!.toDouble(),
      radiusHex: 1.0,
      color: color,
      duration: 0.55,
    ));
  }

  bool useDuplicatorOn(UnitInstance unit) {
    final ok = ShopManager.useDuplicator(
      match,
      human,
      unit,
      onMerged: _spawnMergeVfx,
    );
    if (ok) _spawnUtilityVfx(unit, const Color(0xFF38BDF8));
    showToast(ok
        ? 'Đã nhân bản ${set.getChampion(unit.championId)?.name ?? ''}!'
        : 'Hàng chờ đầy hoặc hết Máy Nhân Bản!');
    return ok;
  }

  bool useRemoverOn(UnitInstance unit) {
    final ok = ShopManager.useRemover(human, unit);
    if (ok) _spawnUtilityVfx(unit, const Color(0xFFFACC15));
    showToast(ok ? 'Đã gỡ toàn bộ trang bị về kệ!' : 'Không thể gỡ đồ!');
    return ok;
  }

  bool useReforgerOn(UnitInstance unit) {
    final ok = ShopManager.useReforger(human, unit, _rng);
    if (ok) _spawnUtilityVfx(unit, const Color(0xFFA855F7));
    showToast(ok ? 'Đã rèn lại toàn bộ trang bị!' : 'Không thể rèn lại!');
    return ok;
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
        showToast('Không đủ ô để hoán đổi tướng 2 ô!');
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
  // Interactive Rotating Carousel (ALL 5 Seasons!)
  // ==========================================================
  void _openCarousel() {
    activeCarousel = CarouselEngine.create(
      stage: match.stage,
      round: match.round,
      set: set,
      players: match.players,
      rng: _rng,
      onPick: _onCarouselActorPicked,
    );
    match.phase = MatchPhase.carousel;
    notifyListeners();
  }

  void _onCarouselActorPicked(CarouselActor actor, CarouselSlot slot) {
    final p = match.findPlayer(actor.playerId);
    if (p == null) return;
    final cid = slot.championId;
    final iid = slot.itemId;
    match.poolCounts[cid] = max(0, (match.poolCounts[cid] ?? 1) - 1);

    if (p.boardUnits.isEmpty && match.stage == 1) {
      // Stage 1-1 opening pick deploys directly to player's board like TFT!
      p.units.add(UnitInstance(
        id: match.allocateUnitId(),
        championId: cid,
        starLevel: 1,
        itemIds: [iid],
        boardRow: HexGrid.playerMinRow + 1,
        boardCol: 3,
      ));
    } else {
      final bench = p.firstEmptyBenchSlot();
      p.units.add(UnitInstance(
        id: match.allocateUnitId(),
        championId: cid,
        starLevel: 1,
        itemIds: [iid],
        benchIndex: bench,
      ));
      if (bench == null) {
        p.itemBag.add(iid);
      }
      final (merged, keeper) = ShopManager.tryAutoCombineWithKeeper(p, cid);
      if (p.isHuman && merged >= 2 && keeper != null) {
        _spawnMergeVfx(keeper, merged);
      }
    }

    if (p.isHuman) {
      final cName = set.getChampion(cid)?.name ?? cid;
      final iName = ItemsData.displayNameFor(iid, set);
      showToast('Đã chọn $cName + $iName từ Vòng Đi Chợ!');
    }
  }

  void setCarouselTarget(double nx, double ny) {
    activeCarousel?.setHumanTarget(nx, ny);
    notifyListeners();
  }

  void steerCarousel(double dx, double dy) {
    activeCarousel?.steerHumanByVector(dx, dy, 0.05);
    notifyListeners();
  }

  void targetCarouselSlot(int slotIndex) {
    activeCarousel?.targetSlotForHuman(slotIndex);
    notifyListeners();
  }

  /// Instantly finishes the active Carousel (used by skip button or headless tests).
  void finishCarouselNow() {
    if (match.phase != MatchPhase.carousel) return;
    activeCarousel?.forceFinish();
    _exitCarouselToPlanning();
  }

  /// Legacy test/fallback helper: picks a specific carousel slot index directly.
  void pickCarouselOffer(int index) {
    if (match.phase != MatchPhase.carousel) return;
    if (activeCarousel != null) {
      final h = activeCarousel!.state.humanActor;
      final slot = activeCarousel!.state.slots
          .where((s) => s.index == index && !s.isTaken)
          .firstOrNull;
      if (h != null && slot != null && !h.hasPicked) {
        slot.takenByPlayerId = h.playerId;
        h.pickedSlotIndex = slot.index;
        h.pickedChampionId = slot.championId;
        h.pickedItemId = slot.itemId;
        _onCarouselActorPicked(h, slot);
      }
      activeCarousel!.forceFinish();
    }
    _exitCarouselToPlanning();
  }

  void _exitCarouselToPlanning() {
    activeCarousel = null;
    match.carouselOffers.clear();
    if (match.stage == 1 && match.round == 1) {
      // Transition cleanly from 1-1 Carousel -> 1-2 PvE Minions!
      match.round = 2;
      for (final p in match.alivePlayers) {
        p.gold += 2;
        p.shop = ShopManager.rollShop(p, set, match.poolCounts, _rng);
      }
      for (final bot in match.players.where((p) => !p.isHuman && p.alive)) {
        BotAI.runPlanningTurn(match, bot, set, _rng);
      }
      _assignRoundOpponent();
      match.phase = MatchPhase.planning;
      unawaited(StorageService.saveMatch(match));
      notifyListeners();
    } else {
      // Mid-game X-4 Carousel completed -> advance directly to X-5 PvP!
      match.round++;
      for (final p in match.alivePlayers) {
        final baseIncome = 5;
        final portalGold = match.activePortalId == 'gold_portal' ? 3 : 0;
        p.gold += baseIncome + p.currentInterest + p.streakBonus + portalGold;
        ShopManager.addXp(p, match.activePortalId == 'xp_portal' ? 4 : 2);
        if (!p.shopLocked) {
          p.shop = ShopManager.rollShop(p, set, match.poolCounts, _rng);
        } else {
          p.shopLocked = false;
        }
      }
      for (final bot in match.players.where((p) => !p.isHuman && p.alive)) {
        BotAI.runPlanningTurn(match, bot, set, _rng);
      }
      _assignRoundOpponent();
      match.phase = MatchPhase.planning;
      unawaited(StorageService.saveMatch(match));
      notifyListeners();
    }
  }

  // ==========================================================
  // Seasonal Mechanics Actions
  // ==========================================================
  void pickPortal(String portalId) {
    if (match.phase != MatchPhase.portalSelect) return;
    match.activePortalId = portalId;
    final p = AugmentsData.portalById(portalId);
    if (portalId == 'item_portal') {
      for (final pl in match.alivePlayers) {
        pl.itemBag.add(
            ItemsData.standardComponentIds[_rng.nextInt(ItemsData.standardComponentIds.length)]);
      }
    }
    match.offeredPortalIds.clear();
    // Authentic TFT Set 6: Portal Select -> 1-1 Carousel!
    _openCarousel();
    showToast('Cổng ${p?.name ?? portalId} • Vào Vòng Đi Chợ 1-1!');
  }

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
          p.itemBag.add(ItemsData.standardComponentIds[
              _rng.nextInt(ItemsData.standardComponentIds.length)]);
        }
      case AugmentEffectType.bonusInterestCap:
        p.bonusInterestCap += aug.value.round();
        p.gold += 16;
      case AugmentEffectType.freeRerollsPerRound:
        p.freeRerolls += aug.value.round();
      case AugmentEffectType.hpRegenPlayer:
        p.hp = (p.hp + aug.value.round()).clamp(1, 100);
        if (p.isHuman) humanTactician.displayHp = p.hp;
      case AugmentEffectType.combatStats:
        break;
    }
  }

  void _openTreasureDragon() {
    _rollTreasureOffers();
    match.phase = MatchPhase.treasureDragon;
  }

  void _rollTreasureOffers() {
    final completed = List.of(ItemsData.combinedItems)..shuffle(_rng);
    final c1 = ItemsData.standardComponentIds[_rng.nextInt(ItemsData.standardComponentIds.length)];
    final c2 = ItemsData.standardComponentIds[_rng.nextInt(ItemsData.standardComponentIds.length)];
    final goldAmt = match.stage >= 4 ? 14 : 9;
    final isDupe = _rng.nextBool();
    match.treasureOffers = [
      {'type': 'item', 'id': completed.first.id, 'value': 1, 'label': completed.first.name},
      {'type': 'item', 'id': c1, 'value': 1, 'label': ItemsData.byId(c1)?.name ?? c1},
      {'type': 'item', 'id': c2, 'value': 1, 'label': ItemsData.byId(c2)?.name ?? c2},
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
        human.itemBag.add('duplicator');
      }
    }
    for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
      b.gold += match.stage >= 4 ? 10 : 6;
      b.itemBag.add(ItemsData.standardComponentIds[
          _rng.nextInt(ItemsData.standardComponentIds.length)]);
    }
    match.treasureOffers.clear();
    match.phase = MatchPhase.planning;
    showToast('Đã nhận trọn bộ báu vật Rồng Kho Báu!');
  }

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
  // Loot Orbs (PvE drops collected by Tactician!)
  // ==========================================================
  void _spawnPvELootOrbs() {
    final stage = match.stage;
    final round = match.round;
    final orbsCount = stage == 1
        ? (round <= 2 ? 1 : 2)
        : (stage >= 4 ? 3 : 2);
    for (int i = 0; i < orbsCount; i++) {
      final roll = _rng.nextDouble();
      final tier = stage >= 4 && roll > 0.72
          ? OrbTier.prismatic
          : roll > 0.55
              ? OrbTier.gold
              : roll > 0.25
                  ? OrbTier.blue
                  : OrbTier.gray;
      int gold = 0;
      final items = <String>[];
      int dupes = 0;
      int removers = 0;
      int reforgers = 0;
      String label;

      switch (tier) {
        case OrbTier.gray:
          if (_rng.nextBool()) {
            gold = 2 + _rng.nextInt(3);
            label = '+${gold}g';
          } else {
            final cid = ItemsData.standardComponentIds[_rng.nextInt(ItemsData.standardComponentIds.length)];
            items.add(cid);
            label = ItemsData.byId(cid)?.shortName ?? cid;
          }
        case OrbTier.blue:
          gold = 3;
          final cid = ItemsData.standardComponentIds[_rng.nextInt(ItemsData.standardComponentIds.length)];
          items.add(cid);
          if (_rng.nextDouble() < 0.35) removers = 1;
          label = '+${gold}g & ${ItemsData.byId(cid)?.shortName ?? ''}';
        case OrbTier.gold:
          gold = 6;
          if (_rng.nextDouble() < 0.55) {
            final cid = _rng.nextDouble() < 0.25
                ? 'spatula'
                : ItemsData.standardComponentIds[_rng.nextInt(ItemsData.standardComponentIds.length)];
            items.add(cid);
            label = '+6g & ${ItemsData.byId(cid)?.shortName ?? ''}';
          } else {
            dupes = 1;
            reforgers = 1;
            label = '+6g, Nhân Bản & Búa Rèn';
          }
        case OrbTier.prismatic:
          gold = 8;
          final c = ItemsData.combinedItems[_rng.nextInt(ItemsData.combinedItems.length)];
          items.add(c.id);
          dupes = 1;
          label = '+8g, ${c.shortName} & Nhân Bản';
      }

      lootOrbs.add(LootOrb(
        id: 'orb_${_orbSerial++}',
        tier: tier,
        x: 0.28 + (i * 0.22) + (_rng.nextDouble() - 0.5) * 0.08,
        y: 0.42 + (_rng.nextDouble() - 0.5) * 0.14,
        gold: gold,
        itemIds: items,
        duplicators: dupes,
        removers: removers,
        reforgers: reforgers,
        summaryLabel: label,
      ));
    }
  }

  void collectOrb(LootOrb orb) {
    if (orb.collected) return;
    orb.collected = true;
    human.gold += orb.gold;
    human.itemBag.addAll(orb.itemIds);
    for (int i = 0; i < orb.duplicators; i++) {
      human.itemBag.add('duplicator');
    }
    for (int i = 0; i < orb.removers; i++) {
      human.itemBag.add('remover');
    }
    for (int i = 0; i < orb.reforgers; i++) {
      human.itemBag.add('reforger');
    }
    planningEffects.add(VisualEffect(
      type: VfxType.orbPop,
      row: (orb.y * HexGrid.rows).clamp(0.5, 7.5),
      col: (orb.x * HexGrid.cols).clamp(0.5, 6.5),
      radiusHex: 0.9,
      color: switch (orb.tier) {
        OrbTier.gray => const Color(0xFFCBD5E1),
        OrbTier.blue => const Color(0xFF38BDF8),
        OrbTier.gold => const Color(0xFFFACC15),
        OrbTier.prismatic => const Color(0xFFE879F9),
      },
      duration: 0.5,
    ));
    showToast('Nhặt Hộp Kho Báu: ${orb.summaryLabel}');
  }

  void _autoCollectAllOrbs() {
    for (final orb in lootOrbs) {
      if (!orb.collected) collectOrb(orb);
    }
    lootOrbs.removeWhere((o) => o.collected);
  }

  // ==========================================================
  // Combat Loop, Auto-Deploy & Tactician Damage Bolts!
  // ==========================================================
  void _autoDeployIfUnderCap() {
    while (ShopManager.usedTeamSlots(human, set) < human.maxTeamSlots &&
        human.benchUnits.isNotEmpty) {
      final candidate = human.benchUnits.first;
      final slots = set.getChampion(candidate.championId)?.slots ?? 1;
      if (ShopManager.usedTeamSlots(human, set) + slots > human.maxTeamSlots) {
        break;
      }
      HexCoord? free;
      outer:
      for (int r = HexGrid.playerMinRow; r <= HexGrid.playerMaxRow; r++) {
        for (int c = 0; c < HexGrid.cols; c++) {
          if (human.unitAtBoard(r, c) == null) {
            free = HexCoord(r, c);
            break outer;
          }
        }
      }
      if (free == null) break;
      candidate.boardRow = free.row;
      candidate.boardCol = free.col;
      candidate.benchIndex = null;
    }
  }

  void startCombatNow() {
    if (match.phase != MatchPhase.planning) return;
    _autoCollectAllOrbs();
    _autoDeployIfUnderCap();
    scoutedPlayerId = null;
    selectedUnitId = null;
    selectedItemId = null;
    damageBolts.clear();

    match.phase = MatchPhase.combat;
    _postCombatDelay = false;
    _roundResolved = false;
    roundResultBanner = null;
    _syncEnemyTactician();

    if (match.isPvERound) {
      activeCombat = CombatEngine(
        set: set,
        player: human,
        pveStage: match.stage,
        pveRound: match.round,
        stage: match.stage,
        spotlightHexes: match.spotlightHexes,
      );
    } else {
      final opponent = _getCurrentOpponent();
      activeCombat = CombatEngine(
        set: set,
        player: human,
        enemyPlayer: opponent,
        stage: match.stage,
        spotlightHexes: match.spotlightHexes,
      );
    }
    notifyListeners();
  }

  void _stepTacticianEntity(TacticianEntity t, double dt) {
    if (t.hitFlash > 0) t.hitFlash = max(0, t.hitFlash - dt * 3.5);
    if (t.attackAnim > 0) t.attackAnim = max(0, t.attackAnim - dt * 1.6);
    if (t.recoilX.abs() > 0.0005 || t.recoilY.abs() > 0.0005) {
      final decay = max(0.0, 1.0 - dt * 7.5);
      t.recoilX *= decay;
      t.recoilY *= decay;
    } else {
      t.recoilX = 0;
      t.recoilY = 0;
    }
    if (t.stateTimer > 0) {
      t.stateTimer -= dt;
      if (t.stateTimer <= 0 && t.animState != TacticianAnimState.eliminated) {
        t.animState = TacticianAnimState.idle;
      }
    }
    final dx = t.targetX - t.x;
    final dy = t.targetY - t.y;
    final dist = sqrt(dx * dx + dy * dy);
    if (dist > 0.008 && t.animState != TacticianAnimState.eliminated) {
      final step = min(dist, 0.36 * dt);
      t.x += (dx / dist) * step;
      t.y += (dy / dist) * step;
      t.walkCycle += dt * 11.0;
      t.facingRight = dx >= 0;
    } else if (t.animState == TacticianAnimState.walk) {
      t.animState = TacticianAnimState.idle;
    }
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

    // Animate planning effects, tactician damage popups & loot orbs
    for (final fx in planningEffects) {
      fx.age += dt;
    }
    planningEffects.removeWhere((fx) => fx.done);
    for (final pop in tacticianPopups) {
      pop.age += dt;
    }
    tacticianPopups.removeWhere((pop) => pop.done);
    for (final orb in lootOrbs) {
      orb.age += dt;
    }

    // Update Tacticians & check Loot Orb collection!
    _stepTacticianEntity(humanTactician, dt);
    if (enemyTactician != null) _stepTacticianEntity(enemyTactician!, dt);
    for (final orb in lootOrbs) {
      if (orb.collected) continue;
      final d = sqrt(pow(orb.x - humanTactician.x, 2) + pow(orb.y - humanTactician.y, 2));
      if (d <= 0.088) collectOrb(orb);
    }

    // Interactive Carousel tick!
    if (match.phase == MatchPhase.carousel && activeCarousel != null) {
      activeCarousel!.tick(dt);
      if (activeCarousel!.state.finished) {
        _exitCarouselToPlanning();
      } else {
        notifyListeners();
      }
      return;
    }

    if (match.phase == MatchPhase.planning && autoTimerEnabled) {
      planningTimer -= dt;
      if (planningTimer <= 0) {
        startCombatNow();
      }
      return;
    }

    if (match.phase == MatchPhase.combat && activeCombat != null) {
      // Animate flying Tactician damage bolts!
      for (final bolt in damageBolts) {
        bolt.progress += dt * 1.15;
        if (bolt.progress >= 1.0 && !bolt.impacted) {
          bolt.impacted = true;
          final tgt = (bolt.targetPlayerId == human.id)
              ? humanTactician
              : enemyTactician;
          if (tgt != null) {
            tgt.displayHp = max(0, tgt.displayHp - bolt.damage);
            tgt.hitFlash = 1.0;
            final rx = tgt.x - bolt.fromX;
            final ry = tgt.y - bolt.fromY;
            final rLen = sqrt(rx * rx + ry * ry);
            if (rLen > 0.001) {
              final push = bolt.isTacticianBolt ? 0.028 : 0.016;
              tgt.recoilX = (rx / rLen) * push;
              tgt.recoilY = (ry / rLen) * push;
            }
            tgt.animState = tgt.displayHp <= 0
                ? TacticianAnimState.eliminated
                : TacticianAnimState.hurt;
            tgt.stateTimer = 0.7;
            tacticianPopups.add(TacticianDamagePopup(
              x: tgt.x + (_rng.nextDouble() - 0.5) * 0.04,
              y: tgt.y - 0.06,
              damage: bolt.damage,
              color: bolt.isTacticianBolt
                  ? const Color(0xFFFACC15)
                  : const Color(0xFFF87171),
            ));
            planningEffects.add(VisualEffect(
              type: tgt.displayHp <= 0 ? VfxType.eliminationBoom : VfxType.burst,
              row: tgt.y * HexGrid.rows,
              col: tgt.x * HexGrid.cols,
              radiusHex: tgt.displayHp <= 0 ? 1.8 : 0.9,
              color: bolt.color,
              duration: tgt.displayHp <= 0 ? 0.95 : 0.4,
            ));
          }
        }
      }
      damageBolts.removeWhere((b) => b.done);

      if (_postCombatDelay) {
        _postCombatTimer -= dt;
        if (_postCombatTimer <= 0 && damageBolts.isEmpty) {
          _advanceToNextPlanningRound();
        }
        notifyListeners();
        return;
      }

      activeCombat!.tick(dt * match.combatSpeed);
      if (activeCombat!.finished && !_roundResolved) {
        _roundResolved = true;
        _resolveRoundDamageImmediately();
        _postCombatDelay = true;
        _postCombatTimer = damageBolts.isNotEmpty
            ? max(1.9, damageBolts.length * 0.12 + 1.15)
            : 1.15;
      }
      notifyListeners();
    }
  }

  void _spawnTacticianDamageBolts({
    required int winnerTeam,
    required int totalDamage,
    required PlayerState loser,
    required TacticianEntity winnerTact,
    required TacticianEntity loserTact,
  }) {
    if (totalDamage <= 0 || activeCombat == null) return;
    final survivors = activeCombat!.units
        .where((u) => u.alive && u.team == winnerTeam && u.pveSpriteKey != 'jade_statue')
        .toList();
    final sources = <(double, double, bool)>[
      for (final s in survivors)
        ((s.visualCol + 0.5) / HexGrid.cols, (s.visualRow + 0.5) / HexGrid.rows, false),
      (winnerTact.x, winnerTact.y, true),
    ];

    int remaining = totalDamage;
    for (int i = 0; i < sources.length && remaining > 0; i++) {
      final (fx, fy, isTact) = sources[i];
      final chunk = (i == sources.length - 1)
          ? remaining
          : max(1, totalDamage ~/ sources.length);
      remaining -= chunk;
      final mx = (fx + loserTact.x) * 0.5;
      final my = min(fy, loserTact.y) - 0.14 - (i % 3) * 0.04;
      damageBolts.add(TacticianDamageBolt(
        id: 'bolt_${_boltSerial++}',
        fromX: fx,
        fromY: fy,
        toX: loserTact.x,
        toY: loserTact.y,
        ctrlX: mx,
        ctrlY: my,
        delay: i * 0.11,
        damage: chunk,
        targetPlayerId: loser.id,
        color: winnerTeam == 0
            ? (isTact ? const Color(0xFFFACC15) : const Color(0xFF38BDF8))
            : (isTact ? const Color(0xFFEF4444) : const Color(0xFFFB923C)),
        isTacticianBolt: isTact,
      ));
    }
  }

  void _resolveRoundDamageImmediately() {
    final res = activeCombat!.result!;
    lastDamageMeter = activeCombat!.liveDamageMeter;
    final isPvE = match.isPvERound;
    match.roundFeed.clear();
    tacticianPopups.clear();

    for (final p in match.players) {
      p.lastHpDelta = 0;
      p.lastRoundResult = null;
    }

    if (isPvE) {
      _spawnPvELootOrbs();
      if (res.winnerTeam == 1) {
        final dmg = res.damageToLoser;
        _damagePlayer(human, dmg);
        match.stageResults[match.stageLabel] = 'L';
        human.roundHistory.add('L');
        humanTactician.animState = TacticianAnimState.hurt;
        humanTactician.hitFlash = 1.0;
        humanTactician.displayHp = human.hp;
        roundResultBanner = 'THẤT BẠI PvE! Bạn -$dmg HP';
        roundResultIsWin = false;
      } else {
        human.lastRoundResult = 'W';
        match.stageResults[match.stageLabel] = 'W';
        human.roundHistory.add('W');
        humanTactician.animState = TacticianAnimState.celebrate;
        humanTactician.stateTimer = 1.4;
        roundResultBanner = 'THẮNG QUÁI! Nhặt Hộp Kho Báu!';
        roundResultIsWin = true;
      }
    } else {
      final opp = _getCurrentOpponent();
      final totalDmg = res.damageToLoser;
      if (res.winnerTeam == 0) {
        human.winStreak++;
        human.lossStreak = 0;
        human.lastRoundResult = 'W';
        human.warlordWins++;
        human.gold += 1;
        match.stageResults[match.stageLabel] = 'W';
        human.roundHistory.add('W');
        if (opp != null) {
          _damagePlayer(opp, totalDmg);
          if (enemyTactician != null) {
            humanTactician.animState = TacticianAnimState.attack;
            humanTactician.attackAnim = 1.0;
            humanTactician.stateTimer = 1.0;
            humanTactician.facingRight = enemyTactician!.x >= humanTactician.x;
            _spawnTacticianDamageBolts(
              winnerTeam: 0,
              totalDamage: totalDmg,
              loser: opp,
              winnerTact: humanTactician,
              loserTact: enemyTactician!,
            );
          } else {
            humanTactician.animState = TacticianAnimState.celebrate;
            humanTactician.stateTimer = 1.4;
          }
          match.roundFeed.add('Bạn thắng ${opp.name} (-$totalDmg HP)');
          roundResultBanner = 'CHIẾN THẮNG! ${opp.name} -$totalDmg HP';
        } else {
          humanTactician.animState = TacticianAnimState.celebrate;
          humanTactician.stateTimer = 1.4;
          roundResultBanner = 'CHIẾN THẮNG!';
        }
        roundResultIsWin = true;
      } else {
        human.lossStreak++;
        human.winStreak = 0;
        match.stageResults[match.stageLabel] = 'L';
        human.roundHistory.add('L');
        _damagePlayer(human, totalDmg);
        if (opp != null && enemyTactician != null) {
          enemyTactician!.animState = TacticianAnimState.attack;
          enemyTactician!.attackAnim = 1.0;
          enemyTactician!.stateTimer = 1.0;
          enemyTactician!.facingRight = humanTactician.x >= enemyTactician!.x;
          _spawnTacticianDamageBolts(
            winnerTeam: 1,
            totalDamage: totalDmg,
            loser: human,
            winnerTact: enemyTactician!,
            loserTact: humanTactician,
          );
          opp.winStreak++;
          opp.lossStreak = 0;
          opp.lastRoundResult = 'W';
          opp.warlordWins++;
          match.roundFeed.add('${opp.name} thắng Bạn (-$totalDmg HP)');
          roundResultBanner = 'THẤT BẠI! Bạn -$totalDmg HP';
        } else {
          humanTactician.displayHp = human.hp;
          roundResultBanner = 'THẤT BẠI! -$totalDmg HP';
        }
        roundResultIsWin = false;
      }

      if (set.mechanic == SetMechanic.headliner) {
        final hsActive = SynergyCalculator.calculate(human.boardUnits, set)
            .isTraitActive('heartsteel');
        if (hsActive) {
          final base = res.winnerTeam == 0 ? 12 : 26;
          final mult = human.heartsteelRaisedStakes ? 2 : 1;
          human.heartsteelHearts += base * mult;
          human.heartsteelRounds++;
        }
      }
    }

    // Resolve ALL bots simultaneously (Ghost Board when odd!)
    if (isPvE) {
      for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
        final sim = CombatEngine(
          set: set,
          player: b,
          pveStage: match.stage,
          pveRound: match.round,
          stage: match.stage,
          spotlightHexes: match.spotlightHexes,
          seed: _rng.nextInt(1 << 20),
        );
        final simRes = sim.runToCompletion();
        b.gold += match.stage == 1 ? 3 : 5;
        b.itemBag.add(ItemsData.standardComponentIds[
            _rng.nextInt(ItemsData.standardComponentIds.length)]);
        if (simRes.winnerTeam == 1) {
          _damagePlayer(b, simRes.damageToLoser);
          match.roundFeed.add('${b.name} thua quái (-${simRes.damageToLoser} HP)');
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
          stage: match.stage,
          spotlightHexes: match.spotlightHexes,
          seed: _rng.nextInt(1 << 20),
        );
        final simRes = sim.runToCompletion();
        final dmg = simRes.damageToLoser;
        if (simRes.winnerTeam == 0) {
          a.winStreak++;
          a.lossStreak = 0;
          a.lastRoundResult = 'W';
          a.warlordWins++;
          a.gold += 1;
          _damagePlayer(b, dmg);
          match.roundFeed.add('${a.name} thắng ${b.name} (-$dmg HP)');
        } else {
          b.winStreak++;
          b.lossStreak = 0;
          b.lastRoundResult = 'W';
          b.warlordWins++;
          b.gold += 1;
          _damagePlayer(a, dmg);
          match.roundFeed.add('${b.name} thắng ${a.name} (-$dmg HP)');
        }
      }

      if (bots.length.isOdd) {
        final loneBot = bots.last;
        final ghostPool =
            match.alivePlayers.where((p) => p.id != loneBot.id).toList();
        if (ghostPool.isNotEmpty) {
          final ghost = ghostPool[_rng.nextInt(ghostPool.length)];
          final sim = CombatEngine(
            set: set,
            player: loneBot,
            enemyPlayer: ghost,
            stage: match.stage,
            spotlightHexes: match.spotlightHexes,
            seed: _rng.nextInt(1 << 20),
          );
          final simRes = sim.runToCompletion();
          if (simRes.winnerTeam == 1) {
            final dmg = simRes.damageToLoser;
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

  /// Headless full round helper used by automated tests.
  void resolveRoundHeadlessForTest() {
    if (match.phase == MatchPhase.carousel) {
      finishCarouselNow();
      return;
    }
    if (match.phase != MatchPhase.planning) return;
    startCombatNow();
    activeCombat!.runToCompletion();
    _roundResolved = true;
    _resolveRoundDamageImmediately();
    damageBolts.clear();
    humanTactician.displayHp = human.hp;
    _autoCollectAllOrbs();
    _advanceToNextPlanningRound();
  }

  void _advanceToNextPlanningRound() {
    activeCombat = null;
    roundResultBanner = null;
    humanTactician.displayHp = human.hp;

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

    // Income, Portals, passive XP (+2 per round), free rerolls, shop refresh
    for (final p in match.alivePlayers) {
      final baseIncome = match.stage == 1 ? match.round : 5;
      final portalGold = match.activePortalId == 'gold_portal' ? 3 : 0;
      p.gold += baseIncome + p.currentInterest + p.streakBonus + portalGold;
      ShopManager.addXp(p, match.activePortalId == 'xp_portal' ? 4 : 2);

      if (enteredNewStage && match.activePortalId == 'item_portal') {
        p.itemBag.add(ItemsData.standardComponentIds[
            _rng.nextInt(ItemsData.standardComponentIds.length)]);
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

    for (final bot in match.players.where((p) => !p.isHuman && p.alive)) {
      BotAI.runPlanningTurn(match, bot, set, _rng);
    }

    _assignRoundOpponent();
    _syncEnemyTactician();
    planningTimer = 30.0;

    // ALL 5 SEASONS get interactive Carousel at X-4!
    if (match.isCarouselRound) {
      _openCarousel();
    } else if (_isSet4LanternRound) {
      human.gold += 5;
      human.itemBag.add('duplicator');
      human.itemBag.add('remover');
      human.itemBag.add('reforger');
      for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
        b.gold += 5;
        b.itemBag.add('duplicator');
      }
      match.phase = MatchPhase.planning;
      showToast('LỒNG ĐÈN MAY MẮN! +5g, +1 Nhân Bản, Gỡ Đồ & Búa Rèn!');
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
          ? 'Quái ${match.stageLabel}'
          : match.stage == 2
              ? 'Bãi Đá Krugs'
              : match.stage == 3
                  ? 'Bầy Sói Hắc Ám'
                  : match.stage == 4
                      ? 'Chim Biến Dị'
                      : 'Rồng Ngàn Tuổi';
    } else {
      final aliveBots = match.players.where((p) => !p.isHuman && p.alive).toList();
      if (aliveBots.isNotEmpty) {
        // Avoid repeating recent 2 opponents when enough bots are alive
        var pool = aliveBots
            .where((b) => !match.recentOpponentIds.contains(b.id))
            .toList();
        if (pool.isEmpty) pool = aliveBots;
        final pick = pool[_rng.nextInt(pool.length)];
        match.currentOpponentId = pick.id;
        match.currentPvEName = null;
        match.recentOpponentIds.add(pick.id);
        while (match.recentOpponentIds.length > 2) {
          match.recentOpponentIds.removeAt(0);
        }
      }
    }
  }

  Future<void> saveNow() async {
    await StorageService.saveMatch(match);
    showToast('Đã lưu trận offline!');
  }
}
