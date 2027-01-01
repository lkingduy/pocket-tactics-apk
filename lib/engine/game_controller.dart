import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import '../data/anomalies_powerups_data.dart';
import '../data/augments_data.dart';
import '../data/charms_wisps_data.dart';
import '../data/encounters_data.dart';
import '../data/items_data.dart';
import '../data/tacticians_data.dart';
import '../models/augment.dart';
import '../models/carousel_state.dart';
import '../models/combat_state.dart';
import '../models/loot_orb.dart';
import '../models/match_history.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/rank_models.dart';
import '../models/set_definition.dart';
import '../models/tactician.dart';
import '../models/unit_instance.dart';
import '../services/match_history_store.dart';
import '../services/pixel_asset_cache.dart';
import '../services/storage_service.dart';
import 'bot_ai.dart';
import 'carousel_engine.dart';
import 'combat_engine.dart';
import 'hex_grid.dart';
import 'shop_manager.dart';
import 'synergy_calculator.dart';
import 'trait_mechanics.dart';

class GameController extends ChangeNotifier {
  final SetDefinition set;
  final MatchState match;
  final Random _rng = Random();

  CombatEngine? activeCombat;
  CarouselEngine? activeCarousel;
  List<DamageMeterEntry> lastDamageMeter = [];
  MatchHistoryEntry? lastHistoryEntry;
  bool _matchFinalized = false;
  final Map<String, double> _humanUnitTotalDamage = {};

  // Tacticians, Loot Orbs, Damage Bolts & Planning VFX
  late TacticianEntity humanTactician;
  TacticianEntity? enemyTactician;
  final List<LootOrb> lootOrbs = [];
  final List<TacticianDamageBolt> damageBolts = [];
  final List<TacticianDamagePopup> tacticianPopups = [];
  final List<TacticianTapRipple> tapRipples = [];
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
  double _combatUiSyncAccum = 0;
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
    ('KhoaDrag', '#A855F7', BotStyle.vertical),
    ('NamNinja', '#F43F5E', BotStyle.hyperRoll),
    ('VyPopstar', '#EC4899', BotStyle.lossStreak),
  ];

  factory GameController.newMatch(
    SetDefinition set, {
    RankTier rankTier = RankTier.bronze,
    int rankDivision = 5,
    String tacticianId = TacticiansData.defaultTacticianId,
  }) {
    final safeDiv = rankTier.hasDivisions ? rankDivision.clamp(1, 5) : 0;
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
    String? elemType;
    if (set.features.hasElementalHexes) {
      elemType = EncountersData
          .elementalHexes[rng.nextInt(EncountersData.elementalHexes.length)].id;
      final used = <String>{};
      while (spotlights.length < 2) {
        final r = HexGrid.playerMinRow + rng.nextInt(4);
        final c = rng.nextInt(HexGrid.cols);
        if (used.add('$r,$c')) spotlights.add([r, c]);
      }
    } else if (set.mechanic == SetMechanic.headliner || set.features.hasGodsRealm) {
      final used = <String>{};
      final count = set.features.hasGodsRealm ? 2 : 3;
      while (spotlights.length < count) {
        final r = HexGrid.playerMinRow + rng.nextInt(4);
        final c = rng.nextInt(HexGrid.cols);
        if (used.add('$r,$c')) spotlights.add([r, c]);
      }
    }

    // S3 Galaxy roll
    String? galaxyId;
    if (set.features.hasGalaxies) {
      galaxyId = EncountersData.galaxies[rng.nextInt(EncountersData.galaxies.length)].id;
    }

    // S17 Space Gods: pair 2 random gods out of 9
    final pairedGods = <String>[];
    if (set.features.hasGodsRealm) {
      final gPool = List.of(AnomaliesPowerUpsData.spaceGods)..shuffle(rng);
      pairedGods.addAll(gPool.take(2).map((g) => g.id));
    }

    // S19 Collab trait: tag 4 random non-unlockable champions for this match
    final collabIds = <String>[];
    if (set.features.hasCollabTrait) {
      final cPool = set.champions.where((c) => !c.isUnlockable).toList()..shuffle(rng);
      collabIds.addAll(cPool.take(4).map((c) => c.id));
    }

    final match = MatchState(
      setId: set.id,
      rankTier: rankTier,
      rankDivision: safeDiv,
      startedAtMs: DateTime.now().millisecondsSinceEpoch,
      stage: 1,
      round: 1,
      phase: MatchPhase.planning,
      players: players,
      poolCounts: pool,
      spotlightHexes: spotlights,
      activeGalaxyId: galaxyId,
      elementalHexType: elemType,
      pairedGodIds: pairedGods,
      collabChampionIds: collabIds,
      hasCarouselOverride: set.features.hasCarousel,
    );

    // Apply S3 Galaxy starting effects
    if (galaxyId == 'neekoverse') {
      for (final p in players) {
        p.itemBag.addAll(['duplicator', 'duplicator']);
      }
    } else if (galaxyId == 'medium_legends') {
      for (final p in players) {
        p.hp = 125;
      }
    } else if (galaxyId == 'star_cluster') {
      for (final p in players) {
        p.gold += 8;
      }
    } else if (galaxyId == 'galactic_armory') {
      final items = List.of(ItemsData.combinedItems)..shuffle(rng);
      final i1 = items[0].id;
      final i2 = items[1].id;
      for (final p in players) {
        p.itemBag.addAll([i1, i2]);
      }
    }

    // S15 K.O. Coliseum starting Power Snax + Remover
    if (set.features.hasPowerUps) {
      for (final p in players) {
        p.powerSnaxCount += 1;
        p.powerRemoverCount += 2;
      }
    }

    // Authentic TFT opening: everyone starts Stage 1-1 at Level 1!
    for (final p in players) {
      p.shop = ShopManager.rollShop(
        p,
        set,
        match.poolCounts,
        rng,
        currentStage: 1,
      );
    }

    final controller = GameController(set: set, match: match);
    if (galaxyId == 'medium_legends') {
      controller.humanTactician.displayHp = 125;
      controller.humanTactician.maxHp = 125;
    }
    controller._assignRoundOpponent();

    // Opening phase per season:
    // S9: Legend Select -> Portal Select -> 1-1 Carousel
    // S6/S10: Portal Select -> 1-1 Carousel
    // S13/S14/S15/S19: Opening Encounter -> 1-1 Carousel
    // S17: Realm of the Gods offering (NO Carousel!)
    // S1-S5, S7, S8, S11, S12, S16, S18: 1-1 Carousel immediately
    if (set.features.hasLegends) {
      match.offeredLegendIds =
          EncountersData.legends.map((e) => e.id).toList();
      match.phase = MatchPhase.legendSelect;
    } else if (set.features.hasPortals) {
      final portals = List<HextechPortal>.from(
        AugmentsData.portalsForSeason(set.seasonNumber),
      )..shuffle(rng);
      match.offeredPortalIds = portals.take(3).map((e) => e.id).toList();
      match.phase = MatchPhase.portalSelect;
    } else if (set.features.hasGodsRealm) {
      controller._openGodOfferingSelect();
    } else if (set.seasonNumber == 13 ||
        set.seasonNumber == 14 ||
        set.seasonNumber == 15 ||
        set.seasonNumber == 19) {
      final encs = List.of(EncountersData.encountersForSeason(set.seasonNumber))
        ..shuffle(rng);
      if (encs.isNotEmpty) {
        controller._triggerEncounter(encs.first);
      } else {
        controller._openCarousel();
      }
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

  SynergyResult get viewedSynergies => SynergyCalculator.calculate(
        viewedPlayer.boardUnits,
        set,
        collabChampionIds: match.collabChampionIds,
      );

  int get humanUsedSlots => ShopManager.usedTeamSlots(human, set);

  /// Historically accurate: Sets 1-5 have NO Augments; Sets 6-19 have Augments at 2-1, 3-2, 4-2!
  bool get _isAugmentRound =>
      set.features.hasAugments &&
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

  bool get _isArmoryRound =>
      (set.features.hasShadowArmory &&
          ((match.stage == 2 && match.round == 2) ||
              (match.stage == 3 && match.round == 2))) ||
      (set.features.hasRadiantArmory &&
          ((match.stage == 3 && match.round == 6) ||
              (match.stage == 4 && match.round == 2))) ||
      (set.features.hasArtifactArmory &&
          set.seasonNumber == 4 &&
          match.stage == 4 &&
          match.round == 2);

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

  void moveHumanTacticianTo(double nx, double ny, {bool spawnRipple = false}) {
    final cx = nx.clamp(0.06, 0.94);
    final cy = ny.clamp(0.08, 0.94);
    humanTactician.moveTo(cx, cy);
    if (spawnRipple) {
      if (tapRipples.length > 6) tapRipples.removeAt(0);
      tapRipples.add(TacticianTapRipple(x: cx, y: cy));
    }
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
      radiusHex: newStar >= 4 ? 2.4 : (newStar == 3 ? 1.8 : 1.25),
      color: newStar >= 4
          ? const Color(0xFF38BDF8)
          : (newStar == 3 ? const Color(0xFFFACC15) : const Color(0xFFE2E8F0)),
      secondaryColor: newStar >= 4 ? const Color(0xFFE879F9) : null,
      duration: newStar >= 4 ? 1.2 : 0.85,
    ));
    final name = set.getChampion(keeper.championId)?.name ?? 'Tướng';
    if (newStar >= 4) {
      showToast('SIÊU CẤP ★★★★ $name!');
    } else {
      showToast('LÊN ${'★' * newStar} $name!');
    }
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
      human.totalRerolls++;
    }
    final unlockedNow = checkUnlocks(human);
    human.shop = ShopManager.rollShop(
      human,
      set,
      match.poolCounts,
      _rng,
      hackTwoStarEnabled: match.activeHackIds.contains('hack_2star_shop'),
      hackLuckyShop: match.activeHackIds.contains('hack_lucky_shop') &&
          _rng.nextDouble() < 0.28,
      currentStage: match.stage,
      guaranteedUnlockChampId: unlockedNow,
    );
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
      if (match.phase == MatchPhase.combat &&
          activeCombat != null &&
          unit.isOnBoard) {
        activeCombat!.syncUnitItemsMidCombat(unit);
      }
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
    if (itemId == 'lesser_duplicator') return useLesserDuplicatorOn(unit);
    if (itemId == 'masterwork_upgrade') return useMasterworkUpgradeOn(unit);
    if (itemId == 'tome_of_traits') return useTomeOfTraits();
    if (itemId == 'reforger') return useReforgerOn(unit);
    if (itemId == 'remover') return useRemoverOn(unit);
    return equipItemOnUnit(unit, itemId, bagIndex: bagIndex);
  }

  bool unequipItemFromUnit(UnitInstance unit, int itemIndex) {
    if (isScouting) return false;
    if (match.phase == MatchPhase.combat && unit.isOnBoard) return false;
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
    if (isScouting) return false;
    if (match.phase == MatchPhase.combat && unit.isOnBoard) return false;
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
    if (itemId == 'tome_of_traits' && match.phase == MatchPhase.planning) {
      useTomeOfTraits();
      return;
    }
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

  bool useLesserDuplicatorOn(UnitInstance unit) {
    final ok = ShopManager.useLesserDuplicator(
      match,
      human,
      unit,
      set,
      onMerged: _spawnMergeVfx,
    );
    if (ok) _spawnUtilityVfx(unit, const Color(0xFF7DD3FC));
    final cost = set.getChampion(unit.championId)?.cost ?? 1;
    showToast(ok
        ? 'Đã nhân bản ${set.getChampion(unit.championId)?.name ?? ''}!'
        : (cost > 3
            ? 'Máy Nhân Bản Cỡ Nhỏ chỉ dùng cho tướng 1-3 vàng!'
            : 'Hàng chờ đầy hoặc hết Máy Nhân Bản Cỡ Nhỏ!'));
    return ok;
  }

  bool useMasterworkUpgradeOn(UnitInstance unit) {
    final radId = ShopManager.useMasterworkUpgrade(human, unit);
    if (radId != null) {
      _spawnUtilityVfx(unit, const Color(0xFFFEF08A));
      showToast(
          'Nâng cấp tuyệt tác: ${ItemsData.displayNameFor(radId, set)}!');
      return true;
    }
    showToast('Tướng cần cầm ít nhất 1 đồ lớn cơ bản để nâng cấp Ánh Sáng!');
    return false;
  }

  bool useTomeOfTraits() {
    if (match.phase != MatchPhase.planning) return false;
    final idx = human.itemBag.indexOf('tome_of_traits');
    if (idx == -1) return false;
    human.itemBag.removeAt(idx);
    selectedItemId = null;
    final activeTraitIds = <String>{
      for (final u in human.boardUnits)
        ...(set.getChampion(u.championId)?.traits ?? const []),
    };
    final multiTraits = set.traits
        .where((t) => t.tiers.any((tier) => tier.count >= 2))
        .toList();
    final craftedMap = <String, String>{};
    for (final em in ItemsData.emblems) {
      final t = set.emblemTraitFor(em.id);
      if (t != null) craftedMap[t.id] = em.id;
    }
    String emblemIdFor(TraitDefinition t) =>
        craftedMap[t.id] ?? 'emblem_trait_${t.id}';

    final tailored = multiTraits
        .where((t) => activeTraitIds.contains(t.id))
        .toList()
      ..shuffle(_rng);
    final others = multiTraits
        .where((t) => !activeTraitIds.contains(t.id))
        .toList()
      ..shuffle(_rng);
    final pickedIds = <String>[
      for (final t in tailored.take(2)) emblemIdFor(t),
      for (final t in others) emblemIdFor(t),
    ];
    final unique = <String>[];
    for (final id in pickedIds) {
      if (!unique.contains(id)) unique.add(id);
      if (unique.length >= 4) break;
    }
    if (unique.isEmpty) {
      human.itemBag.add('tome_of_traits');
      return false;
    }
    match.armoryTitle = 'SÁCH CHỌN ẤN (CHỌN 1 ẤN)';
    match.armoryItemOptions = unique;
    match.phase = MatchPhase.armorySelect;
    notifyListeners();
    return true;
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
    if (isScouting) return false;
    if (index < 0 || index >= PlayerState.maxBenchSize) return false;

    final occupant = human.unitAtBench(index);
    if (match.phase == MatchPhase.combat &&
        (unit.isOnBoard || (occupant != null && occupant.isOnBoard))) {
      return false;
    }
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
    if (isScouting) return;
    if (match.phase == MatchPhase.combat && unit.isOnBoard) {
      showToast('Không thể bán tướng đang giao tranh trên bàn cờ!');
      return;
    }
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
      lilacNebula: match.activeGalaxyId == 'lilac_nebula',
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

  void setCarouselTarget(double nx, double ny, {bool allowSlotTrack = false}) {
    activeCarousel?.setHumanTarget(nx, ny, allowSlotTrack: allowSlotTrack);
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
          if (!p.isHuman && match.stage >= 2) {
            final prof = RankBotProfile.forRank(match.rankTier, match.rankDivision);
            final needed = BotAI.computeNeededShopTargets(match, p, set);
            p.shop = ShopManager.rollShop(
              p,
              set,
              match.poolCounts,
              _rng,
              currentStage: match.stage,
              botTraitBiasChance: prof.luckyChance,
              botTargetBiasChance: prof.focusedChaseChance,
              preferredTraits: needed.preferredTraits,
              preferredChampionIds: needed.preferredChampionIds,
            );
          } else {
            p.shop = ShopManager.rollShop(p, set, match.poolCounts, _rng);
          }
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
  // Seasonal Mechanics Actions (ALL 19 Seasons!)
  // ==========================================================
  void pickLegend(String legendId) {
    if (match.phase != MatchPhase.legendSelect) return;
    human.selectedLegendId = legendId;
    final leg = EncountersData.legendById(legendId);
    for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
      b.selectedLegendId ??= EncountersData
          .legends[_rng.nextInt(EncountersData.legends.length)].id;
    }
    match.offeredLegendIds.clear();
    // S9 proceeds to Runeterra Region Portal select!
    final portals = List<HextechPortal>.from(
      AugmentsData.portalsForSeason(set.seasonNumber),
    )..shuffle(_rng);
    match.offeredPortalIds = portals.take(3).map((e) => e.id).toList();
    match.phase = MatchPhase.portalSelect;
    showToast('Huyền Thoại ${leg?.name ?? legendId} • Chọn Cổng Vùng Đất!');
  }

  void pickPortal(String portalId) {
    if (match.phase != MatchPhase.portalSelect) return;
    match.activePortalId = portalId;
    final p = AugmentsData.portalById(portalId);
    if (portalId == 'item_portal' || portalId == 'reg_zaun') {
      for (final pl in match.alivePlayers) {
        pl.itemBag.add(ItemsData.standardComponentIds[
            _rng.nextInt(ItemsData.standardComponentIds.length)]);
        if (portalId == 'reg_zaun') {
          pl.itemBag.add(ItemsData.standardComponentIds[
              _rng.nextInt(ItemsData.standardComponentIds.length)]);
          pl.itemBag.add('remover');
        }
      }
    } else if (portalId == 's10_component_anvils') {
      for (final pl in match.alivePlayers) {
        for (int i = 0; i < 3; i++) {
          pl.itemBag.add(ItemsData.standardComponentIds[
              _rng.nextInt(ItemsData.standardComponentIds.length)]);
        }
      }
    } else if (portalId == 'reg_ionia') {
      for (final pl in match.alivePlayers) {
        pl.gold += 10;
      }
    } else if (portalId == 'reg_freljord') {
      for (final pl in match.alivePlayers) {
        pl.itemBag.add(ItemsData.artifactItems[
            _rng.nextInt(ItemsData.artifactItems.length)].id);
      }
    } else if (portalId == 'reg_demacia') {
      for (final pl in match.alivePlayers) {
        pl.itemBag.add(ItemsData.radiantItems[
            _rng.nextInt(ItemsData.radiantItems.length)].id);
      }
    } else if (portalId == 'reg_bilgewater') {
      for (final pl in match.alivePlayers) {
        pl.gold += 15;
        pl.itemBag.add('spatula');
      }
    } else if (portalId == 'reg_piltover' || portalId == 's10_showtime') {
      match.prismaticTourActive = true;
    }
    match.offeredPortalIds.clear();
    _openCarousel();
    showToast('Cổng ${p?.name ?? portalId} • Vào Vòng Đi Chợ 1-1!');
  }

  void pickAugment(String augmentId) {
    if (match.phase != MatchPhase.augmentSelect) return;
    final aug = AugmentsData.byId(augmentId);
    if (aug == null) return;
    _applyAugment(human, aug);
    for (final bot in match.players.where((p) => !p.isHuman && p.alive)) {
      _applyAugment(
        bot,
        BotAI.pickBotAugment(
          aug.tier,
          match.rankTier,
          _rng,
          seasonNumber: set.seasonNumber,
          bot: bot,
          set: set,
          stage: match.stage,
        ),
      );
      BotAI.refreshBoardAndItems(match, bot, set, _rng);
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
    final poolAll = AugmentsData.forSeasonTier(
      set.seasonNumber,
      currentTier,
      legendId: human.selectedLegendId,
    );
    final owned = human.augmentIds.toSet();
    final others = poolAll
        .where((a) =>
            !owned.contains(a.id) && !match.offeredAugmentIds.contains(a.id))
        .toList()
      ..shuffle(_rng);
    if (others.length >= 3) {
      match.offeredAugmentIds = others.take(3).map((a) => a.id).toList();
    } else {
      final unowned = poolAll.where((a) => !owned.contains(a.id)).toList()
        ..shuffle(_rng);
      final all = unowned.length >= 3
          ? unowned
          : (List<AugmentDefinition>.from(poolAll)..shuffle(_rng));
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
        if (aug.id == 's7_astral_gift' || aug.id == 's14_cypher_payout') {
          p.freeRerolls += 2;
        } else if (aug.id == 's12_charm_master' || aug.id == 's18_wisp_caller') {
          p.freeRerolls += 3;
        } else if (aug.id == 's16_quick_unlock') {
          p.freeRerolls += 4;
        } else if (aug.id == 's11_fortune_rain' || aug.id == 's17_celestial_gold') {
          p.hp = (p.hp + 10).clamp(1, 125);
          if (p.isHuman) humanTactician.displayHp = p.hp;
        }
      case AugmentEffectType.xpNow:
        ShopManager.addXp(p, aug.value.round());
      case AugmentEffectType.extraMaxUnits:
        p.bonusMaxUnits += aug.value.round();
        if (aug.id == 'pris_new_recruit') {
          p.gold += 12;
        }
      case AugmentEffectType.bonusComponents:
        for (int i = 0; i < aug.value.round(); i++) {
          p.itemBag.add(ItemsData.standardComponentIds[
              _rng.nextInt(ItemsData.standardComponentIds.length)]);
        }
      case AugmentEffectType.bonusInterestCap:
        p.bonusInterestCap += aug.value.round();
        p.gold += aug.id == 's9_leg_tahm' ? 22 : 16;
      case AugmentEffectType.freeRerollsPerRound:
        p.freeRerolls += aug.value.round();
      case AugmentEffectType.hpRegenPlayer:
        p.hp = (p.hp + aug.value.round()).clamp(1, 125);
        if (p.isHuman) humanTactician.displayHp = p.hp;
      case AugmentEffectType.bonusArtifact:
        p.itemBag.add(ItemsData.artifactItems[
            _rng.nextInt(ItemsData.artifactItems.length)].id);
        if (aug.id == 's16_runeterra_relic') {
          p.itemBag.add(ItemsData.standardComponentIds[
              _rng.nextInt(ItemsData.standardComponentIds.length)]);
        }
      case AugmentEffectType.bonusRadiant:
        p.itemBag.add(ItemsData.radiantItems[
            _rng.nextInt(ItemsData.radiantItems.length)].id);
        if (aug.id == 's9_leg_tf') {
          for (int i = 0; i < 2; i++) {
            p.itemBag.add(ItemsData.standardComponentIds[
                _rng.nextInt(ItemsData.standardComponentIds.length)]);
          }
        } else if (aug.id == 's8_hero_anvil' || aug.id == 's17_cosmic_offering') {
          p.gold += 10;
        }
      case AugmentEffectType.bonusSupport:
        p.itemBag.add(ItemsData.supportItems[
            _rng.nextInt(ItemsData.supportItems.length)].id);
        if (aug.id == 's6_binary_airdrop') {
          p.itemBag.add(ItemsData.standardComponentIds[
              _rng.nextInt(ItemsData.standardComponentIds.length)]);
          p.itemBag.add(ItemsData.standardComponentIds[
              _rng.nextInt(ItemsData.standardComponentIds.length)]);
        }
      case AugmentEffectType.bonusShadow:
        p.itemBag.add(ItemsData.shadowItems[
            _rng.nextInt(ItemsData.shadowItems.length)].id);
      case AugmentEffectType.bonusEmblem:
        final em = ItemsData.emblems[_rng.nextInt(ItemsData.emblems.length)];
        p.itemBag.add(em.id);
        if (aug.id == 's9_leg_urf') {
          p.gold += 8;
        }
      case AugmentEffectType.bonusFryingPan:
        p.itemBag.add('frying_pan');
        if (aug.value >= 2) {
          p.itemBag.add('spatula');
          if (aug.id == 'pris_pan_spatula_duo') {
            p.itemBag.add('reforger');
          }
        } else {
          p.gold += aug.id == 'gold_frying_pan' ? 6 : 8;
        }
      case AugmentEffectType.bonusDuplicator:
        for (int i = 0; i < aug.value.round(); i++) {
          p.itemBag.add('duplicator');
        }
        if (aug.id == 's9_leg_leesin') {
          p.freeRerolls += 3;
        } else if (aug.id == 's10_heartsteel_beat') {
          p.gold += 18;
        } else if (aug.id == 's15_crystal_gambit') {
          p.gold += 20;
        } else {
          p.gold += 16;
        }
      case AugmentEffectType.bonusPowerSnax:
        p.powerSnaxCount += aug.value.round();
        if (aug.value >= 2) p.gold += 12;
      case AugmentEffectType.bonusSeasonalItem:
        final grp = aug.seasonalGroup ?? set.features.seasonalItemGroup;
        final pool = grp != null
            ? ItemsData.seasonalItemsFor(grp)
            : ItemsData.artifactItems;
        if (pool.isNotEmpty) {
          p.itemBag.add(pool[_rng.nextInt(pool.length)].id);
        }
        if (aug.id == 's7_dragon_hoard') {
          p.itemBag.add('duplicator');
        } else if (aug.id == 's11_ink_arsenal') {
          p.itemBag.add(ItemsData.artifactItems[
              _rng.nextInt(ItemsData.artifactItems.length)].id);
        } else if (aug.id == 's13_shimmer_empire') {
          p.gold += 12;
        } else if (aug.id == 's7_shimmer_crown') {
          p.gold += 8;
        }
      case AugmentEffectType.prismaticQuest:
        p.prismaticQuestProgress += 1;
        if (aug.id == 's19_quest_kda' || aug.id == 's19_quest_heartsteel') {
          final matchingEmblems = ItemsData.emblems
              .where((e) => set.emblemTraitFor(e.id)?.id == aug.traitId)
              .toList();
          final pick = matchingEmblems.isNotEmpty
              ? matchingEmblems[_rng.nextInt(matchingEmblems.length)]
              : ItemsData.emblems[_rng.nextInt(ItemsData.emblems.length)];
          p.itemBag.add(pick.id);
          if (aug.id == 's19_quest_heartsteel') {
            p.gold += 25;
          }
        } else if (aug.id == 's19_quest_ionicspark') {
          p.itemBag.add(ItemsData.radiantItems[
              _rng.nextInt(ItemsData.radiantItems.length)].id);
        }
      case AugmentEffectType.hackedDual:
        p.gold += aug.value.round();
      case AugmentEffectType.heroBuff:
        if (p.boardUnits.isNotEmpty) {
          final UnitInstance top;
          if (aug.id == 's8_hero_tank_titan') {
            final sorted = List<UnitInstance>.from(p.boardUnits)
              ..sort((a, b) {
                final ca = set.getChampion(a.championId);
                final cb = set.getChampion(b.championId);
                final sa = ((ca?.range ?? 1) <= 1 ? 1000 : 0) +
                    (ca?.hp ?? 500) +
                    a.starLevel * 200;
                final sb = ((cb?.range ?? 1) <= 1 ? 1000 : 0) +
                    (cb?.hp ?? 500) +
                    b.starLevel * 200;
                return sb.compareTo(sa);
              });
            top = sorted.first;
          } else {
            final sorted = List<UnitInstance>.from(p.boardUnits)
              ..sort((a, b) {
                final sa = (set.getChampion(a.championId)?.cost ?? 1) * 10 +
                    a.itemIds.length * 6 +
                    a.starLevel * 8;
                final sb = (set.getChampion(b.championId)?.cost ?? 1) * 10 +
                    b.itemIds.length * 6 +
                    b.starLevel * 8;
                return sb.compareTo(sa);
              });
            top = sorted.first;
          }
          top.heroAugmentActive = true;
        }
      case AugmentEffectType.combatStats:
        break;
    }
  }

  void _openArmory({required String title, required List<String> poolIds}) {
    final shuffled = List<String>.from(poolIds)..shuffle(_rng);
    match.armoryTitle = title;
    match.armoryItemOptions = shuffled.take(4).toList();
    match.phase = MatchPhase.armorySelect;
  }

  void pickArmoryItem(String itemId) {
    if (match.phase != MatchPhase.armorySelect) return;
    human.itemBag.add(itemId);
    for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
      if (match.armoryItemOptions.isNotEmpty) {
        final pick = BotAI.pickBestArmoryItem(b, set, match.armoryItemOptions, _rng);
        b.itemBag.add(pick);
        BotAI.refreshBoardAndItems(match, b, set, _rng);
      }
    }
    final name = ItemsData.displayNameFor(itemId, set);
    match.armoryItemOptions.clear();
    match.armoryTitle = null;
    match.phase = MatchPhase.planning;
    unawaited(StorageService.saveMatch(match));
    showToast('Đã nhận $name từ Kho Vũ Khí!');
  }

  void _triggerEncounter(EncounterDef enc) {
    match.activeEncounterIds.add(enc.id);
    match.pendingEncounterId = enc.id;
    match.phase = MatchPhase.encounterEvent;
    for (final p in match.alivePlayers) {
      switch (enc.effectType) {
        case 'gold':
          p.gold += enc.value;
        case 'xp':
          ShopManager.addXp(p, enc.value);
        case 'rerolls':
          p.freeRerolls += enc.value;
        case 'item':
          for (int i = 0; i < enc.value; i++) {
            p.itemBag.add(ItemsData.standardComponentIds[
                _rng.nextInt(ItemsData.standardComponentIds.length)]);
          }
        case 'hp':
        case 'heal':
          p.hp = (p.hp + enc.value).clamp(1, 125);
          if (p.isHuman) humanTactician.displayHp = p.hp;
        case 'dupe':
          for (int i = 0; i < enc.value; i++) { p.itemBag.add('duplicator'); }
          p.itemBag.add('remover');
        case 'spatula':
          p.itemBag.add('spatula');
          p.itemBag.add('reforger');
        case 'pan':
          p.itemBag.add('frying_pan');
          p.itemBag.add('spatula');
        case 'crown':
          p.itemBag.add('tacticians_crown');
        case 'support':
          p.itemBag.add(ItemsData.supportItems[
              _rng.nextInt(ItemsData.supportItems.length)].id);
        case 'seasonal':
          final grp = set.features.seasonalItemGroup ?? 'exotech';
          final pool = ItemsData.seasonalItemsFor(grp);
          if (pool.isNotEmpty) {
            p.itemBag.add(pool[_rng.nextInt(pool.length)].id);
          }
        case 'powerSnax':
          p.powerSnaxCount += enc.value;
          p.gold += 6;
        case 'prismaticAll':
          match.prismaticTourActive = true;
          p.gold += 10;
        default:
          break;
      }
    }
  }

  void dismissEncounter() {
    if (match.phase != MatchPhase.encounterEvent) return;
    final enc = EncountersData.encounterById(match.pendingEncounterId);
    match.pendingEncounterId = null;
    if (enc != null && enc.effectType == 'artifact') {
      _openArmory(
        title: 'LÒ RÈN ORNN (${enc.championName})',
        poolIds: ItemsData.artifactItems.map((i) => i.id).toList(),
      );
      notifyListeners();
      return;
    }
    if (enc != null && enc.effectType == 'radiant') {
      _openArmory(
        title: 'KHO ÁNH SÁNG (${enc.championName})',
        poolIds: ItemsData.radiantItems.map((i) => i.id).toList(),
      );
      notifyListeners();
      return;
    }
    if (match.stage == 1 && match.round == 1 && set.features.hasCarousel) {
      _openCarousel();
    } else {
      match.phase = MatchPhase.planning;
    }
    unawaited(StorageService.saveMatch(match));
    notifyListeners();
  }

  // --- Set 12 Charms & Set 18 Forest Wisps ---
  bool buyShopCharm() {
    final cid = human.offeredShopCharmId;
    if (cid == null || human.charmBoughtThisRound) return false;
    final charm = CharmsWispsData.byId(cid);
    if (charm == null) return false;
    if (human.gold < charm.cost) {
      showToast('Cần ${charm.cost} Vàng để mua ${charm.name}!');
      return false;
    }
    human.gold -= charm.cost;
    human.charmBoughtThisRound = true;
    human.offeredShopCharmId = null;
    switch (charm.effectType) {
      case 'buff':
        if (charm.isWisp) {
          human.activeWispId = charm.id;
        } else {
          human.activeCharmId = charm.id;
        }
      case 'gold':
        human.gold += charm.value;
      case 'xp':
        ShopManager.addXp(human, charm.value);
      case 'rerolls':
        human.freeRerolls += charm.value;
      case 'heal':
        human.hp = (human.hp + charm.value).clamp(1, 125);
        humanTactician.displayHp = human.hp;
      case 'item':
        human.itemBag.add(ItemsData.standardComponentIds[
            _rng.nextInt(ItemsData.standardComponentIds.length)]);
      case 'dupe':
        human.itemBag.add('duplicator');
      case 'pan':
        human.itemBag.add('frying_pan');
      case 'artifact':
        human.itemBag.add(ItemsData.artifactItems[
            _rng.nextInt(ItemsData.artifactItems.length)].id);
    }
    showToast('Đã kích hoạt ${charm.name}!');
    notifyListeners();
    return true;
  }

  // --- Set 13 Anomaly (4-6) ---
  void _openAnomalySelect() {
    final pool = List.of(AnomaliesPowerUpsData.anomalies)..shuffle(_rng);
    match.pendingAnomalyOptions = pool.take(3).map((a) => a.id).toList();
    if (human.boardUnits.isNotEmpty) {
      final top = human.boardUnits.reduce((a, b) =>
          (set.getChampion(a.championId)?.cost ?? 1) >=
                  (set.getChampion(b.championId)?.cost ?? 1)
              ? a
              : b);
      match.pendingAnomalyTargetUnitId = top.id;
    }
    match.phase = MatchPhase.anomalySelect;
  }

  void selectAnomalyTarget(String unitId) {
    match.pendingAnomalyTargetUnitId = unitId;
    notifyListeners();
  }

  void rerollAnomaly() {
    if (match.phase != MatchPhase.anomalySelect) return;
    if (human.gold < 1) {
      showToast('Cần 1 Vàng để xoay Dị Thường!');
      return;
    }
    human.gold -= 1;
    final pool = List.of(AnomaliesPowerUpsData.anomalies)..shuffle(_rng);
    match.pendingAnomalyOptions = pool.take(3).map((a) => a.id).toList();
    notifyListeners();
  }

  void pickAnomaly(String anomalyId) {
    if (match.phase != MatchPhase.anomalySelect) return;
    final target = (match.pendingAnomalyTargetUnitId != null
            ? human.findUnitById(match.pendingAnomalyTargetUnitId!)
            : null) ??
        (human.boardUnits.isNotEmpty ? human.boardUnits.first : null);
    if (target != null) {
      target.anomalyId = anomalyId;
    }
    for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
      BotAI.pickBotAnomaly(b, set, _rng);
    }
    final def = AnomaliesPowerUpsData.anomalyById(anomalyId);
    match.pendingAnomalyOptions.clear();
    match.pendingAnomalyTargetUnitId = null;
    match.phase = MatchPhase.planning;
    unawaited(StorageService.saveMatch(match));
    showToast('Dị Thường: ${def?.name ?? anomalyId}!');
  }

  // --- Set 15 Power Snax / Power Ups ---
  void openPowerSnaxFor(UnitInstance unit) {
    if (!set.features.hasPowerUps || human.powerSnaxCount <= 0) {
      showToast('Không có Bánh Power Snax!');
      return;
    }
    final pool = List.of(AnomaliesPowerUpsData.powerUps)..shuffle(_rng);
    match.pendingPowerUpUnitId = unit.id;
    match.pendingPowerUpOptions = pool.take(3).map((p) => p.id).toList();
    match.phase = MatchPhase.powerUpSelect;
    notifyListeners();
  }

  void pickPowerUp(String powerUpId) {
    if (match.phase != MatchPhase.powerUpSelect) return;
    final target = match.pendingPowerUpUnitId != null
        ? human.findUnitById(match.pendingPowerUpUnitId!)
        : null;
    if (target != null && human.powerSnaxCount > 0) {
      target.powerUpId = powerUpId;
      human.powerSnaxCount--;
    }
    final def = AnomaliesPowerUpsData.powerUpById(powerUpId);
    match.pendingPowerUpOptions.clear();
    match.pendingPowerUpUnitId = null;
    match.phase = MatchPhase.planning;
    unawaited(StorageService.saveMatch(match));
    showToast('Thức Tỉnh: ${def?.name ?? powerUpId}!');
  }

  void removePowerUp(UnitInstance unit) {
    if (unit.powerUpId == null || human.powerRemoverCount <= 0) return;
    unit.powerUpId = null;
    human.powerRemoverCount--;
    human.powerSnaxCount++;
    showToast('Đã tháo Thức Tỉnh (+1 Power Snax)!');
  }

  // --- Set 14 Hack Choice (Hacked Egg) ---
  void _openHackEggChoice() {
    match.pendingHackOptions = [
      {'tier': 1, 'rounds': 3, 'label': 'Trứng Nhanh (3 vòng)', 'desc': 'Nở +12 Vàng & 1 Mảnh trang bị.'},
      {'tier': 2, 'rounds': 5, 'label': 'Trứng Vừa (5 vòng)', 'desc': 'Nở +1 Đồ Ánh Sáng & +10 Vàng.'},
      {'tier': 3, 'rounds': 7, 'label': 'Trứng Khủng (7 vòng)', 'desc': 'Nở +1 Vương Miện (+1 ô) & 2 Đồ Lớn!'},
    ];
    match.phase = MatchPhase.hackChoice;
  }

  void pickHackChoice(int index) {
    if (match.phase != MatchPhase.hackChoice) return;
    if (index < 0 || index >= match.pendingHackOptions.length) return;
    final opt = match.pendingHackOptions[index];
    human.hackEggTier = (opt['tier'] as num).toInt();
    human.hackEggRoundsLeft = (opt['rounds'] as num).toInt();
    match.pendingHackOptions.clear();
    match.phase = MatchPhase.planning;
    showToast('Đã ấp ${opt['label']}!');
  }

  // --- Set 17 Realm of the Gods (replaces Carousel!) ---
  void _openGodOfferingSelect() {
    match.pendingGodOfferings.clear();
    for (final gid in match.pairedGodIds) {
      final g = AnomaliesPowerUpsData.godById(gid);
      if (g == null) continue;
      final rewardLabel = switch (gid) {
        'god_ahri' => '+8 Vàng',
        'god_asol' => '+10 XP',
        'god_ekko' => '+3 Roll miễn phí',
        'god_evelynn' => '+1 Mảnh trang bị',
        'god_kayle' => '+1 Mảnh & +4g',
        'god_soraka' => 'Hồi +10 HP',
        'god_thresh' => '+1 Gỡ Đồ & +6g',
        'god_varus' => '+1 Kiếm B.F',
        _ => '+6 Vàng & +4 XP',
      };
      match.pendingGodOfferings.add({
        'godId': gid,
        'name': g.name,
        'domain': g.domain,
        'rewardLabel': rewardLabel,
        'colorValue': g.colorValue,
      });
    }
    match.phase = MatchPhase.godOfferingSelect;
  }

  void pickGodOffering(String godId) {
    if (match.phase != MatchPhase.godOfferingSelect) return;
    human.godVotes[godId] = (human.godVotes[godId] ?? 0) + 1;
    switch (godId) {
      case 'god_ahri':
        human.gold += 8;
      case 'god_asol':
        ShopManager.addXp(human, 10);
      case 'god_ekko':
        human.freeRerolls += 3;
      case 'god_evelynn':
        human.itemBag.add(ItemsData.standardComponentIds[
            _rng.nextInt(ItemsData.standardComponentIds.length)]);
      case 'god_kayle':
        human.itemBag.add(ItemsData.standardComponentIds[
            _rng.nextInt(ItemsData.standardComponentIds.length)]);
        human.gold += 4;
      case 'god_soraka':
        human.hp = (human.hp + 10).clamp(1, 125);
        humanTactician.displayHp = human.hp;
      case 'god_thresh':
        human.itemBag.add('remover');
        human.gold += 6;
      case 'god_varus':
        human.itemBag.add('sword');
      default:
        human.gold += 6;
        ShopManager.addXp(human, 4);
    }

    for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
      BotAI.pickBotGodOffering(b, match.pairedGodIds, _rng);
    }

    // Grant 4-7 God Boon on Stage 4-4!
    if (match.stage == 4 && human.activeGodBoonId == null) {
      String winnerGod = godId;
      int maxVotes = -1;
      human.godVotes.forEach((k, v) {
        if (v > maxVotes) {
          maxVotes = v;
          winnerGod = k;
        }
      });
      human.activeGodBoonId = winnerGod;
      final g = AnomaliesPowerUpsData.godById(winnerGod);
      if (g != null) {
        human.gold += g.boonGold;
        if (winnerGod == 'god_ahri') human.bonusInterestCap += 1;
        if (winnerGod == 'god_asol') ShopManager.addXp(human, 28);
        if (winnerGod == 'god_ekko') human.freeRerolls += 4;
        if (winnerGod == 'god_kayle') {
          human.itemBag.add(ItemsData.radiantItems[
              _rng.nextInt(ItemsData.radiantItems.length)].id);
        }
        if (winnerGod == 'god_soraka') {
          human.hp = (human.hp + 22).clamp(1, 125);
          humanTactician.displayHp = human.hp;
        }
        if (winnerGod == 'god_thresh') human.itemBag.add('duplicator');
        showToast('THẦN ÂN ${g.name.toUpperCase()}: ${g.boonName}!');
      }
    } else {
      final g = AnomaliesPowerUpsData.godById(godId);
      showToast('Đã chọn lễ vật ${g?.name ?? godId}!');
    }

    match.pendingGodOfferings.clear();
    if (match.stage == 1 && match.round == 1) {
      match.round = 2;
      for (final p in match.alivePlayers) {
        p.gold += 2;
        p.shop = ShopManager.rollShop(p, set, match.poolCounts, _rng, currentStage: 1);
      }
      for (final bot in match.players.where((p) => !p.isHuman && p.alive)) {
        BotAI.runPlanningTurn(match, bot, set, _rng);
      }
      _assignRoundOpponent();
    } else if (match.round == 4) {
      match.round++;
    }
    match.phase = MatchPhase.planning;
    unawaited(StorageService.saveMatch(match));
    notifyListeners();
  }

  // --- Sets 16 & 19: Unlockable Champions ---
  String? checkUnlocks(PlayerState p) {
    if (!set.features.hasUnlocks) return null;
    final syn = SynergyCalculator.calculate(
      p.boardUnits,
      set,
      collabChampionIds: match.collabChampionIds,
    );
    final activeTraitCount = syn.traits.where((t) => t.isActive).length;
    final equippedItemsCount =
        p.units.fold<int>(0, (sum, u) => sum + u.itemIds.length);
    String? newlyUnlocked;
    for (final c in set.champions) {
      if (!c.isUnlockable || p.unlockedChampionIds.contains(c.id)) continue;
      bool met = false;
      switch (c.unlockKey) {
        case 'level':
          met = p.level >= c.unlockTarget;
        case 'rerolls':
          met = p.totalRerolls >= c.unlockTarget;
        case 'goldSpent':
          met = p.totalGoldSpent >= c.unlockTarget;
        case 'traits':
          met = activeTraitCount >= c.unlockTarget;
        case 'stage':
          met = match.stage >= c.unlockTarget;
        case 'items':
          met = equippedItemsCount >= c.unlockTarget;
        default:
          met = match.stage >= (c.cost >= 7 ? 5 : (c.cost >= 5 ? 4 : 3));
      }
      if (met) {
        p.unlockedChampionIds.add(c.id);
        newlyUnlocked ??= c.id;
        if (p.isHuman) {
          showToast('🔓 ĐÃ MỞ KHÓA ${c.name.toUpperCase()} (${c.cost}g)!');
        }
      }
    }
    return newlyUnlocked;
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
    final isDupe = _rng.nextDouble() < 0.65;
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
      b.gold += (match.stage >= 4 ? 12 : 8);
      b.itemBag.add(ItemsData.standardComponentIds[
          _rng.nextInt(ItemsData.standardComponentIds.length)]);
      if (_rng.nextDouble() < 0.35) {
        b.itemBag.add('duplicator');
      }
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
            final specialRoll = _rng.nextDouble();
            final cid = specialRoll < 0.20
                ? 'spatula'
                : specialRoll < 0.40
                    ? 'frying_pan'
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
          if (_rng.nextDouble() < 0.25) {
            final specialPool = stage >= 5
                ? const ['frying_pan', 'spatula', 'tacticians_cape', 'tacticians_shield']
                : const ['frying_pan', 'spatula'];
            final sid = specialPool[_rng.nextInt(specialPool.length)];
            items.add(sid);
            dupes = 1;
            label = '+8g, ${ItemsData.byId(sid)?.shortName ?? sid} & Nhân Bản';
          } else {
            final c = ItemsData.combinedItems[_rng.nextInt(ItemsData.combinedItems.length)];
            items.add(c.id);
            dupes = 1;
            label = '+8g, ${c.shortName} & Nhân Bản';
          }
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

    if (match.activeGalaxyId == 'treasure_trove' ||
        match.activePortalId == 's10_scuttle') {
      final extraGold = 4 + _rng.nextInt(3);
      final extraComp = ItemsData.standardComponentIds[
          _rng.nextInt(ItemsData.standardComponentIds.length)];
      lootOrbs.add(LootOrb(
        id: 'orb_${_orbSerial++}',
        tier: OrbTier.gold,
        x: 0.36 + (_rng.nextDouble() - 0.5) * 0.1,
        y: 0.58 + (_rng.nextDouble() - 0.5) * 0.08,
        gold: extraGold,
        summaryLabel: '+${extraGold}g (Kho Báu)',
      ));
      lootOrbs.add(LootOrb(
        id: 'orb_${_orbSerial++}',
        tier: OrbTier.blue,
        x: 0.62 + (_rng.nextDouble() - 0.5) * 0.1,
        y: 0.58 + (_rng.nextDouble() - 0.5) * 0.08,
        itemIds: [extraComp],
        summaryLabel: '${ItemsData.byId(extraComp)?.shortName ?? extraComp} (Kho Báu)',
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
    TraitMechanics.grantThresholdItemsIfNeeded(
      player: human,
      set: set,
      syn: SynergyCalculator.calculate(
        human.boardUnits,
        set,
        collabChampionIds: match.collabChampionIds,
      ),
      onToast: showToast,
    );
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
        activeGalaxyId: match.activeGalaxyId,
        activePortalId: match.activePortalId,
        elementalHexType: match.elementalHexType,
        collabChampionIds: match.collabChampionIds,
      );
    } else {
      final opponent = _getCurrentOpponent();
      if (opponent != null && match.rankTier.index >= RankTier.gold.index) {
        BotAI.repositionAgainstOpponent(match, opponent, human, set);
      }
      activeCombat = CombatEngine(
        set: set,
        player: human,
        enemyPlayer: opponent,
        stage: match.stage,
        spotlightHexes: match.spotlightHexes,
        activeGalaxyId: match.activeGalaxyId,
        activePortalId: match.activePortalId,
        elementalHexType: match.elementalHexType,
        collabChampionIds: match.collabChampionIds,
        rankTier: match.rankTier,
        rankDivision: match.rankDivision,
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
    if (dist > 0.006 && t.animState != TacticianAnimState.eliminated) {
      // Smooth acceleration & braking so repeated taps feel fluid!
      const maxSpeed = 0.50;
      final desiredSpeed = dist < 0.06 ? maxSpeed * (dist / 0.06).clamp(0.28, 1.0) : maxSpeed;
      final desiredVx = (dx / dist) * desiredSpeed;
      final desiredVy = (dy / dist) * desiredSpeed;
      final blend = 1.0 - exp(-dt * 14.0);
      t.vx += (desiredVx - t.vx) * blend;
      t.vy += (desiredVy - t.vy) * blend;
      final stepX = t.vx * dt;
      final stepY = t.vy * dt;
      if (stepX * stepX + stepY * stepY >= dist * dist) {
        t.x = t.targetX;
        t.y = t.targetY;
        t.vx = 0;
        t.vy = 0;
      } else {
        t.x = (t.x + stepX).clamp(0.04, 0.96);
        t.y = (t.y + stepY).clamp(0.06, 0.96);
      }
      t.walkCycle += dt * 12.5;
      if (t.vx.abs() > 0.01) t.facingRight = t.vx >= 0;
    } else {
      t.vx = 0;
      t.vy = 0;
      if (t.animState == TacticianAnimState.walk) {
        t.animState = TacticianAnimState.idle;
      }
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

    // Animate planning effects, tap ripples, tactician damage popups & loot orbs
    for (final fx in planningEffects) {
      fx.age += dt;
    }
    planningEffects.removeWhere((fx) => fx.done);
    for (final r in tapRipples) {
      r.age += dt;
    }
    tapRipples.removeWhere((r) => r.done);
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
      if (d <= 0.098) collectOrb(orb);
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
      bool boltImpacted = false;
      for (final bolt in damageBolts) {
        bolt.progress += dt * 1.15;
        if (bolt.progress >= 1.0 && !bolt.impacted) {
          bolt.impacted = true;
          boltImpacted = true;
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
          _combatUiSyncAccum = 0;
          _advanceToNextPlanningRound();
          return;
        }
        _combatUiSyncAccum += dt;
        if (boltImpacted || _combatUiSyncAccum >= 0.18) {
          _combatUiSyncAccum = 0;
          notifyListeners();
        }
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
        _combatUiSyncAccum = 0;
        return;
      }
      _combatUiSyncAccum += dt;
      if (boltImpacted || _combatUiSyncAccum >= 0.18) {
        _combatUiSyncAccum = 0;
        notifyListeners();
      }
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
    final combat = activeCombat!;
    final res = combat.result!;
    lastDamageMeter = combat.liveDamageMeter;

    // Persist cross-round permanent stacks for human units
    for (final entry in combat.permanentUnitStacks.entries) {
      if (human.findUnitById(entry.key) != null) {
        for (final stat in entry.value.entries) {
          final k = 'unit_stack_${entry.key}_${stat.key}';
          human.traitStacks[k] = (human.traitStacks[k] ?? 0) + stat.value;
        }
      }
    }
    // Track cumulative human champion damage for Match History breakdown
    for (final u in combat.units) {
      if (u.team == 0 && !u.isSummon && u.sourceUnitId != null && u.totalDamageDealt > 0) {
        _humanUnitTotalDamage[u.sourceUnitId!] =
            (_humanUnitTotalDamage[u.sourceUnitId!] ?? 0) + u.totalDamageDealt;
      }
    }

    final isPvE = match.isPvERound;
    final bonusGold0 = combat.combatBonusGold[0] ?? 0;
    final bonusGold1 = combat.combatBonusGold[1] ?? 0;
    if (bonusGold0 > 0) {
      human.gold += bonusGold0;
      showToast('Nhận +$bonusGold0 Vàng từ Trang Bị!');
    }
    if (!isPvE && bonusGold1 > 0) {
      final opp = _getCurrentOpponent();
      if (opp != null) opp.gold += bonusGold1;
    }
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
          opp.lossStreak++;
          opp.winStreak = 0;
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
        if (opp != null) {
          opp.winStreak++;
          opp.lossStreak = 0;
          opp.lastRoundResult = 'W';
          opp.warlordWins++;
          opp.gold += 1;
          if (enemyTactician != null) {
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
          }
          match.roundFeed.add('${opp.name} thắng Bạn (-$totalDmg HP)');
          roundResultBanner = 'THẤT BẠI! Bạn -$totalDmg HP';
        } else {
          humanTactician.displayHp = human.hp;
          roundResultBanner = 'THẤT BẠI! -$totalDmg HP';
        }
        roundResultIsWin = false;
      }

      // Set 7 Starcaller (Soraka) tactician heal in PvP!
      if (res.starcallerHealTeam0 > 0 && human.alive) {
        human.hp = min(100, human.hp + res.starcallerHealTeam0);
        humanTactician.displayHp = human.hp;
        showToast('TINH NỮ! Hồi +${res.starcallerHealTeam0} HP Linh Thú!');
      }

      if (set.mechanic == SetMechanic.headliner) {
        final hsActive = SynergyCalculator.calculate(
          human.boardUnits,
          set,
          collabChampionIds: match.collabChampionIds,
        ).isTraitActive('heartsteel');
        if (hsActive) {
          final base = res.winnerTeam == 0 ? 12 : 26;
          final mult = human.heartsteelRaisedStakes ? 2 : 1;
          human.heartsteelHearts += base * mult;
          human.heartsteelRounds++;
        }
      }

      // Apply all season-accurate PvP economy & stacking traits with real combat telemetry
      TraitMechanics.applyPostPvPRoundEcon(
        player: human,
        syn: SynergyCalculator.calculate(
          human.boardUnits,
          set,
          collabChampionIds: match.collabChampionIds,
        ),
        wonRound: res.winnerTeam == 0,
        stage: match.stage,
        rng: _rng,
        onToast: showToast,
        kills: res.killsTeam0,
        damageDealt: res.totalDamageTeam0,
        casts: res.totalCastsTeam0,
        totalDeaths: res.totalDeaths,
        damageToOpponent: res.winnerTeam == 0 ? res.damageToLoser : 0,
      );
      if (opp != null) {
        TraitMechanics.applyPostPvPRoundEcon(
          player: opp,
          syn: SynergyCalculator.calculate(
            opp.boardUnits,
            set,
            collabChampionIds: match.collabChampionIds,
          ),
          wonRound: res.winnerTeam == 1,
          stage: match.stage,
          rng: _rng,
          onToast: (_) {},
          kills: res.killsTeam1,
          damageDealt: res.totalDamageTeam1,
          casts: res.totalCastsTeam1,
          totalDeaths: res.totalDeaths,
          damageToOpponent: res.winnerTeam == 1 ? res.damageToLoser : 0,
        );
      }
      // S19 Prismatic Quest 3-win milestone reward (human & bot)
      if (res.winnerTeam == 0) {
        _checkPrismaticQuestReward(human);
      } else if (opp != null) {
        _checkPrismaticQuestReward(opp);
      }
    }

    // Resolve ALL bots simultaneously (Ghost Board when odd!)
    if (isPvE) {
      final pveDiffGoldBonus = match.stage < 2
          ? 0
          : switch (match.rankTier) {
              RankTier.bronze ||
              RankTier.silver ||
              RankTier.gold ||
              RankTier.platinum =>
                0,
              RankTier.diamond ||
              RankTier.master ||
              RankTier.grandmaster ||
              RankTier.challenger =>
                1,
            };
      for (final b in match.players.where((p) => !p.isHuman && p.alive)) {
        final sim = CombatEngine(
          set: set,
          player: b,
          pveStage: match.stage,
          pveRound: match.round,
          stage: match.stage,
          spotlightHexes: match.spotlightHexes,
          activePortalId: match.activePortalId,
          collabChampionIds: match.collabChampionIds,
          headless: true,
          seed: _rng.nextInt(1 << 20),
        );
        final simRes = sim.runToCompletion();
        // Realistic PvE Loot Orb parity scaling with stage (no difficulty item bonus!)
        final goldGain = match.stage == 1
            ? (match.round <= 2 ? 3 : 4)
            : (match.stage >= 4 ? 8 : 6);
        b.gold += goldGain + pveDiffGoldBonus;
        b.itemBag.add(ItemsData.standardComponentIds[
            _rng.nextInt(ItemsData.standardComponentIds.length)]);
        if (match.activeGalaxyId == 'treasure_trove' ||
            match.activePortalId == 's10_scuttle') {
          b.gold += 4 + _rng.nextInt(3);
          b.itemBag.add(ItemsData.standardComponentIds[
              _rng.nextInt(ItemsData.standardComponentIds.length)]);
        }
        final baseDupeChance = match.stage >= 5
            ? 0.40
            : (match.stage == 4 ? 0.32 : (match.stage == 3 ? 0.22 : 0.0));
        if (baseDupeChance > 0 && _rng.nextDouble() < baseDupeChance) {
          b.itemBag.add('duplicator');
        }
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
          activePortalId: match.activePortalId,
          collabChampionIds: match.collabChampionIds,
          rankTier: match.rankTier,
          rankDivision: match.rankDivision,
          headless: true,
          seed: _rng.nextInt(1 << 20),
        );
        final simRes = sim.runToCompletion();
        final dmg = simRes.damageToLoser;
        final aWon = simRes.winnerTeam == 0;
        if (aWon) {
          a.winStreak++;
          a.lossStreak = 0;
          a.lastRoundResult = 'W';
          a.warlordWins++;
          a.gold += 1;
          b.lossStreak++;
          b.winStreak = 0;
          _damagePlayer(b, dmg);
          _checkPrismaticQuestReward(a);
          match.roundFeed.add('${a.name} thắng ${b.name} (-$dmg HP)');
        } else {
          b.winStreak++;
          b.lossStreak = 0;
          b.lastRoundResult = 'W';
          b.warlordWins++;
          b.gold += 1;
          a.lossStreak++;
          a.winStreak = 0;
          _damagePlayer(a, dmg);
          _checkPrismaticQuestReward(b);
          match.roundFeed.add('${b.name} thắng ${a.name} (-$dmg HP)');
        }
        TraitMechanics.applyPostPvPRoundEcon(
          player: a,
          syn: SynergyCalculator.calculate(
            a.boardUnits,
            set,
            collabChampionIds: match.collabChampionIds,
          ),
          wonRound: aWon,
          stage: match.stage,
          rng: _rng,
          onToast: (_) {},
          kills: simRes.killsTeam0,
          damageDealt: simRes.totalDamageTeam0,
          casts: simRes.totalCastsTeam0,
          totalDeaths: simRes.totalDeaths,
          damageToOpponent: aWon ? dmg : 0,
        );
        TraitMechanics.applyPostPvPRoundEcon(
          player: b,
          syn: SynergyCalculator.calculate(
            b.boardUnits,
            set,
            collabChampionIds: match.collabChampionIds,
          ),
          wonRound: !aWon,
          stage: match.stage,
          rng: _rng,
          onToast: (_) {},
          kills: simRes.killsTeam1,
          damageDealt: simRes.totalDamageTeam1,
          casts: simRes.totalCastsTeam1,
          totalDeaths: simRes.totalDeaths,
          damageToOpponent: !aWon ? dmg : 0,
        );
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
            activePortalId: match.activePortalId,
            collabChampionIds: match.collabChampionIds,
            rankTier: match.rankTier,
            rankDivision: match.rankDivision,
            headless: true,
            seed: _rng.nextInt(1 << 20),
          );
          final simRes = sim.runToCompletion();
          if (simRes.winnerTeam == 1) {
            loneBot.lossStreak++;
            loneBot.winStreak = 0;
            final dmg = simRes.damageToLoser;
            _damagePlayer(loneBot, dmg);
            match.roundFeed.add('${loneBot.name} thua bóng ma ${ghost.name} (-$dmg HP)');
          } else {
            loneBot.winStreak++;
            loneBot.lossStreak = 0;
            loneBot.warlordWins++;
            loneBot.lastRoundResult = 'W';
            loneBot.gold += 1;
            _checkPrismaticQuestReward(loneBot);
          }
        }
      }
    }

    notifyListeners();
  }

  void _checkPrismaticQuestReward(PlayerState p) {
    if (p.prismaticQuestProgress <= 0) return;
    final wins = (p.traitStacks['prismatic_quest_wins'] ?? 0) + 1;
    p.traitStacks['prismatic_quest_wins'] = wins;
    final claimed = p.traitStacks['prismatic_quest_claimed'] ?? 0;
    final targetWins = (claimed + 1) * 3;
    if (claimed < p.prismaticQuestProgress && wins >= targetWins) {
      p.traitStacks['prismatic_quest_claimed'] = claimed + 1;
      p.gold += 12;
      final rad = ItemsData.radiantItems;
      if (rad.isNotEmpty) {
        p.itemBag.add(rad[_rng.nextInt(rad.length)].id);
      }
      if (p.isHuman) {
        showToast('✨ HOÀN THÀNH NHIỆM VỤ KIM CƯƠNG! +12g & 1 Đồ Ánh Sáng!');
      }
    }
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
      unawaited(finalizeMatchIfNeeded());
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

    // Income, Portals, Galaxies, passive XP (+2 per round), free rerolls, Charms/Wisps reset, shop refresh
    for (final p in match.alivePlayers) {
      final baseIncome = match.stage == 1 ? match.round : 5;
      final portalGold = (match.activePortalId == 'gold_portal' ? 3 : 0) +
          (match.activePortalId == 's10_multi_talent' ? 2 : 0) +
          (match.activeGalaxyId == 'big_bang' ? 2 : 0);
      final winGold = (match.activePortalId == 'reg_noxus' && p.lastRoundResult == 'W') ? 2 : 0;
      p.gold += baseIncome + p.currentInterest + p.streakBonus + portalGold + winGold;

      final xpGain = (match.activePortalId == 'xp_portal' ||
              match.activePortalId == 's10_multi_talent' ||
              match.activeGalaxyId == 'big_bang')
          ? 4
          : (match.activePortalId == 'reg_void' ? 3 : 2);
      ShopManager.addXp(p, xpGain);

      if (enteredNewStage && match.activePortalId == 'item_portal') {
        p.itemBag.add(ItemsData.standardComponentIds[
            _rng.nextInt(ItemsData.standardComponentIds.length)]);
      }
      if (enteredNewStage && match.activePortalId == 'reg_shadow') {
        p.itemBag.add('duplicator');
      }
      if (match.activePortalId == 'reg_bandle' && p.level >= 6 && p.bonusMaxUnits == 0) {
        p.bonusMaxUnits += 1;
      }
      if (match.activePortalId == 'reg_shurima' &&
          ((match.stage == 2 && match.round == 1) || (match.stage == 4 && match.round == 1))) {
        p.gold += 12;
        p.itemBag.add('reforger');
      }
      if (match.activeGalaxyId == 'trade_sector' || match.activePortalId == 'reg_ionia') {
        p.freeRerolls += 1;
      }
      if (match.activeGalaxyId == 'superdense' && match.stage == 3 && match.round == 1) {
        p.bonusMaxUnits += 1;
      }
      // v7.7.0 / v7.8.0: Set 4.5 Lucky Lantern at Stage 3-1!
      if (set.seasonNumber == 4 &&
          match.stage == 3 &&
          match.round == 1 &&
          (p.traitStacks['s45_lantern_claimed'] ?? 0) == 0) {
        p.traitStacks['s45_lantern_claimed'] = 1;
        p.gold += 6;
        p.itemBag.add(ItemsData.standardComponentIds[
            _rng.nextInt(ItemsData.standardComponentIds.length)]);
        const lanternTools = ['duplicator', 'lesser_duplicator', 'reforger', 'tome_of_traits'];
        p.itemBag.add(lanternTools[_rng.nextInt(lanternTools.length)]);
        if (p.isHuman) {
          showToast('🏮 LỒNG ĐÈN MAY MẮN (Mùa 4.5): +6g, +1 Mảnh đồ & +1 Công cụ!');
        }
      }
      // v7.8.0: Fair Stage 4-1 Tome of Traits / Masterwork Upgrade drop
      if (enteredNewStage &&
          match.stage == 4 &&
          (p.traitStacks['s4_tome_claimed'] ?? 0) == 0) {
        p.traitStacks['s4_tome_claimed'] = 1;
        if (p.isHuman) {
          p.itemBag.add('tome_of_traits');
          showToast('📖 Nhận 1 Sách Chọn Ấn! Chạm vào Sách trên kệ đồ để chọn Ấn.');
        } else {
          final multi = set.traits.where((t) => t.tiers.any((x) => x.count >= 2)).toList();
          if (multi.isNotEmpty) {
            final pick = multi[_rng.nextInt(multi.length)];
            p.itemBag.add('emblem_trait_${pick.id}');
          }
        }
      }
      if (enteredNewStage &&
          match.stage == 5 &&
          (p.traitStacks['s5_mw_claimed'] ?? 0) == 0) {
        p.traitStacks['s5_mw_claimed'] = 1;
        p.itemBag.add('masterwork_upgrade');
        if (p.isHuman) {
          showToast('✨ Nhận 1 Nâng Cấp Tuyệt Tác! Kéo lên tướng để nâng 1 đồ lên Ánh Sáng.');
        }
      }
      // v7.7.0: Set 7.5 Dragon (4) authentic +1 Team Size slot sync
      if (set.seasonNumber == 7) {
        final uniqueDragons = p.boardUnits
            .map((u) => set.getChampion(u.championId))
            .where((c) => c != null && c.isDragon)
            .map((c) => c!.id)
            .toSet()
            .length;
        final hasBonus = (p.traitStacks['dragon4_slot'] ?? 0) == 1;
        if (uniqueDragons >= 4 && !hasBonus) {
          p.traitStacks['dragon4_slot'] = 1;
          p.bonusMaxUnits += 1;
          if (p.isHuman) showToast('🐉 4 LONG THẦN: Mở thêm +1 ô đội hình!');
        } else if (uniqueDragons < 4 && hasBonus) {
          p.traitStacks['dragon4_slot'] = 0;
          p.bonusMaxUnits = max(0, p.bonusMaxUnits - 1);
        }
      }
      // S15 Power Snax grants at Stage 3-1 and 4-1!
      if (set.features.hasPowerUps && enteredNewStage && (match.stage == 3 || match.stage == 4)) {
        p.powerSnaxCount += 1;
      }
      // S5.5 Divine Blessing auto-triggers once when HP <= 40!
      if (set.mechanic == SetMechanic.reckoning && !p.divineBlessingClaimed && p.hp <= 40) {
        p.divineBlessingClaimed = true;
        p.gold += 12;
        p.itemBag.add('duplicator');
        p.itemBag.add(ItemsData.radiantItems[_rng.nextInt(ItemsData.radiantItems.length)].id);
        if (p.isHuman) {
          showToast('✨ PHÚC LÀNH THẦN THÁNH (<40 HP): +12g, Nhân Bản & Đồ Ánh Sáng!');
        }
      }
      // S9 Targon Portal: once when HP <= 40, grant +20g & 1 completed item!
      if (match.activePortalId == 'reg_targon' &&
          p.hp <= 40 &&
          (p.traitStacks['reg_targon_claimed'] ?? 0) == 0) {
        p.traitStacks['reg_targon_claimed'] = 1;
        p.gold += 20;
        final combined = ItemsData.combinedItems;
        if (combined.isNotEmpty) {
          p.itemBag.add(combined[_rng.nextInt(combined.length)].id);
        }
        if (p.isHuman) {
          showToast('⛰️ ĐỈNH THIÊN SƠN (≤40 HP): +20g & 1 Đồ Lớn!');
        }
      }
      // S14 Hacked Egg countdown!
      if (p.hackEggRoundsLeft > 0) {
        p.hackEggRoundsLeft--;
        if (p.hackEggRoundsLeft == 0) {
          if (p.hackEggTier == 1) {
            p.gold += 12;
            p.itemBag.add(ItemsData.standardComponentIds[
                _rng.nextInt(ItemsData.standardComponentIds.length)]);
          } else if (p.hackEggTier == 2) {
            p.gold += 10;
            p.itemBag.add(ItemsData.radiantItems[
                _rng.nextInt(ItemsData.radiantItems.length)].id);
          } else {
            p.itemBag.add('tacticians_crown');
            final c = List.of(ItemsData.combinedItems)..shuffle(_rng);
            p.itemBag.addAll([c[0].id, c[1].id]);
          }
          p.hackEggTier = 0;
          if (p.isHuman) showToast('🥚 TRỨNG HACK ĐÃ NỞ KHO BÁU KHỦNG!');
        }
      }

      // Reset S12 Charm / S18 Wisp for the new round
      p.charmBoughtThisRound = false;
      p.activeCharmId = null;
      p.activeWispId = null;

      for (final aid in p.augmentIds) {
        final a = AugmentsData.byId(aid);
        if (a?.effectType == AugmentEffectType.freeRerollsPerRound) {
          p.freeRerolls += a!.value.round();
        }
      }

      final unlockedNow = checkUnlocks(p);
      if (!p.shopLocked) {
        if (!p.isHuman && match.stage >= 2) {
          final prof = RankBotProfile.forRank(match.rankTier, match.rankDivision);
          final needed = BotAI.computeNeededShopTargets(match, p, set);
          p.shop = ShopManager.rollShop(
            p,
            set,
            match.poolCounts,
            _rng,
            hackTwoStarEnabled: match.activeHackIds.contains('hack_2star_shop'),
            hackLuckyShop: match.activeHackIds.contains('hack_lucky_shop') &&
                _rng.nextDouble() < 0.30,
            currentStage: match.stage,
            guaranteedUnlockChampId: unlockedNow,
            botTraitBiasChance: prof.luckyChance,
            botTargetBiasChance: prof.focusedChaseChance,
            preferredTraits: needed.preferredTraits,
            preferredChampionIds: needed.preferredChampionIds,
          );
        } else {
          p.shop = ShopManager.rollShop(
            p,
            set,
            match.poolCounts,
            _rng,
            hackTwoStarEnabled: match.activeHackIds.contains('hack_2star_shop'),
            hackLuckyShop: match.activeHackIds.contains('hack_lucky_shop') &&
                _rng.nextDouble() < 0.30,
            currentStage: match.stage,
            guaranteedUnlockChampId: unlockedNow,
          );
        }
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

    // Trigger seasonal round phases historically accurately!
    if (match.isCarouselRound) {
      if (set.features.hasGodsRealm) {
        _openGodOfferingSelect();
      } else {
        _openCarousel();
      }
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
    } else if (_isAugmentRound) {
      final allPrismatic = match.prismaticTourActive;
      final tier = allPrismatic
          ? AugmentTier.prismatic
          : (match.stage == 2 && match.activePortalId == 'prismatic_portal')
              ? AugmentTier.prismatic
              : match.stage == 2
                  ? AugmentTier.silver
                  : match.stage == 3
                      ? AugmentTier.gold
                      : AugmentTier.prismatic;
      final owned = human.augmentIds.toSet();
      final rawPool = List<AugmentDefinition>.from(
        AugmentsData.forSeasonTier(
          set.seasonNumber,
          tier,
          legendId: human.selectedLegendId,
        ),
      )..shuffle(_rng);
      final unownedPool = rawPool.where((a) => !owned.contains(a.id)).toList();
      final pool = unownedPool.length >= 3 ? unownedPool : rawPool;
      final picks = <String>[];
      // S9 Legend guarantee in slot 0 (only if not already owned)!
      if (human.selectedLegendId != null) {
        final legPool = AugmentsData.legendAugmentsFor(human.selectedLegendId!, tier)
            .where((a) => !owned.contains(a.id))
            .toList();
        if (legPool.isNotEmpty) picks.add(legPool.first.id);
      }
      for (final a in pool) {
        if (picks.length >= 3) break;
        if (!picks.contains(a.id)) picks.add(a.id);
      }
      match.offeredAugmentIds = picks;
      match.augmentRerollUsed = false;
      match.phase = MatchPhase.augmentSelect;
    } else if (_isArmoryRound) {
      if (set.features.hasShadowArmory && match.stage <= 3) {
        _openArmory(
          title: 'KHO VŨ KHÍ HẮC ÁM (MÙA 5)',
          poolIds: ItemsData.shadowItems.map((i) => i.id).toList(),
        );
      } else if (set.features.hasRadiantArmory) {
        _openArmory(
          title: 'KHO VŨ KHÍ ÁNH SÁNG',
          poolIds: ItemsData.radiantItems.map((i) => i.id).toList(),
        );
      } else {
        _openArmory(
          title: 'LÒ RÈN TẠO TÁC ORNN',
          poolIds: ItemsData.artifactItems.map((i) => i.id).toList(),
        );
      }
    } else if (_isSet7TreasureRound) {
      _openTreasureDragon();
    } else if (set.features.hasAnomaly && match.stage == 4 && match.round == 6) {
      _openAnomalySelect();
    } else if (set.features.hasHacks &&
        ((match.stage == 2 && match.round == 5) ||
            (match.stage == 3 && match.round == 5) ||
            (match.stage == 4 && match.round == 1))) {
      if (match.stage == 4 && match.round == 1 && !match.activeHackIds.contains('hack_egg')) {
        match.activeHackIds.add('hack_egg');
        _openHackEggChoice();
      } else {
        final available = AnomaliesPowerUpsData.hacks
            .where((h) => h.id != 'hack_egg' && !match.activeHackIds.contains(h.id))
            .toList()
          ..shuffle(_rng);
        if (available.isNotEmpty) {
          final h = available.first;
          match.activeHackIds.add(h.id);
          if (h.id == 'hack_gold_rain') {
            for (final pl in match.alivePlayers) {
              pl.gold += 10;
            }
          } else if (h.id == 'hack_free_rolls') {
            for (final pl in match.alivePlayers) {
              pl.freeRerolls += 4;
            }
          } else if (h.id == 'hack_hp_orb') {
            for (final pl in match.alivePlayers) {
              pl.hp = (pl.hp + 14).clamp(1, 125);
            }
            humanTactician.displayHp = human.hp;
          } else if (h.id == 'hack_xp_surge') {
            for (final pl in match.alivePlayers) {
              ShopManager.addXp(pl, 16);
            }
          } else if (h.id == 'hack_exotech') {
            final exo = ItemsData.seasonalItemsFor('exotech');
            for (final pl in match.alivePlayers) {
              if (exo.isNotEmpty) pl.itemBag.add(exo[_rng.nextInt(exo.length)].id);
            }
          }
          showToast('💻 BIẾN CỐ HACK: ${h.name}!');
        }
        match.phase = MatchPhase.planning;
      }
    } else if (set.mechanic == SetMechanic.encounters &&
        ((match.stage == 2 && match.round == 3) ||
            (match.stage == 3 && match.round == 3) ||
            (match.stage == 4 && match.round == 5))) {
      final pool = EncountersData.encounters
          .where((e) => e.seasonNumber == null && !match.activeEncounterIds.contains(e.id))
          .toList()
        ..shuffle(_rng);
      if (pool.isNotEmpty) {
        _triggerEncounter(pool.first);
      } else {
        match.phase = MatchPhase.planning;
      }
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

  /// Idempotent post-match finalizer: appends a full TFT-style MatchHistoryEntry
  /// (FIFO 20 per season) recording the selected bot difficulty.
  Future<MatchHistoryEntry?> finalizeMatchIfNeeded() async {
    if (_matchFinalized) return lastHistoryEntry;
    _matchFinalized = true;

    final placement = match.rankOf(human.id);
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final durationSeconds = max(1, ((nowMs - match.startedAtMs) / 1000).round());

    final lobbySummary = match.rankedPlayers
        .map((p) => _buildPlayerSummary(p))
        .toList();
    final humanSummary = lobbySummary.where((s) => s.isHuman).firstOrNull ??
        _buildPlayerSummary(human);

    final entry = MatchHistoryEntry(
      matchId: '${set.id}_$nowMs',
      setId: set.id,
      timestampMs: nowMs,
      placement: placement,
      difficultyTier: match.rankTier,
      difficultyDivision: match.rankDivision,
      stageReached: match.stageLabel,
      durationSeconds: durationSeconds,
      playerLevel: human.level,
      finalBoard: humanSummary.boardUnits,
      activeTraits: humanSummary.activeTraits,
      augments: humanSummary.augmentIds,
      lobbySummary: lobbySummary,
    );
    await MatchHistoryStore.recordMatch(entry);

    lastHistoryEntry = entry;
    notifyListeners();
    return entry;
  }

  MatchPlayerSummary _buildPlayerSummary(PlayerState p) {
    final sortedBoard = List<UnitInstance>.from(p.boardUnits)
      ..sort((a, b) {
        final byStar = b.starLevel.compareTo(a.starLevel);
        if (byStar != 0) return byStar;
        final ca = set.getChampion(a.championId)?.cost ?? 1;
        final cb = set.getChampion(b.championId)?.cost ?? 1;
        final byCost = cb.compareTo(ca);
        if (byCost != 0) return byCost;
        return b.itemIds.length.compareTo(a.itemIds.length);
      });
    final boardSnapshots = sortedBoard
        .map((u) => MatchUnitSnapshot(
              championId: u.championId,
              starLevel: u.starLevel,
              itemIds: List<String>.from(u.itemIds),
              isChosen: u.isChosen,
              totalDamage: p.isHuman ? (_humanUnitTotalDamage[u.id] ?? 0) : 0,
            ))
        .toList();
    final syn = SynergyCalculator.calculate(
      p.boardUnits,
      set,
      collabChampionIds: match.collabChampionIds,
    );
    final activeTraits = syn.traits.where((t) => t.isActive).toList()
      ..sort((a, b) {
        final byTier = b.activeTierIndex.compareTo(a.activeTierIndex);
        if (byTier != 0) return byTier;
        return b.count.compareTo(a.count);
      });
    final traitSnapshots = activeTraits
        .map((t) => MatchTraitSnapshot(
              traitId: t.trait.id,
              count: t.count,
              tier: t.activeTier?.tier ?? 'bronze',
              tierIndex: t.activeTierIndex,
            ))
        .toList();
    return MatchPlayerSummary(
      playerId: p.id,
      name: p.name,
      isHuman: p.isHuman,
      tacticianId: p.tacticianId,
      placement: match.rankOf(p.id),
      level: p.level,
      hpRemaining: p.hp,
      boardUnits: boardSnapshots,
      activeTraits: traitSnapshots,
      augmentIds: List<String>.from(p.augmentIds),
    );
  }

  void _damagePlayer(PlayerState p, int dmg) {
    if (!p.alive) return;
    if (p.hp - dmg <= 0) {
      final hasMel = p.boardUnits.any(
        (u) => set.getChampion(u.championId)?.traits.contains('banished_mage') == true,
      );
      if (hasMel && (p.traitStacks['mel_saved'] ?? 0) == 0) {
        final oldHp = p.hp;
        p.traitStacks['mel_saved'] = 1;
        p.hp = 1;
        p.lastHpDelta = -(oldHp - 1);
        p.lastRoundResult = 'L';
        if (p.isHuman) {
          humanTactician.displayHp = 1;
          showToast('✨ PHÁP SƯ TRỤC XUẤT (Mel): Cứu mạng Linh Thú còn 1 HP!');
        }
        return;
      }
    }
    p.hp = max(0, p.hp - dmg);
    p.lastHpDelta = -dmg;
    p.lastRoundResult = 'L';
    if (p.hp <= 0) {
      p.alive = false;
      match.eliminationCounter++;
      p.eliminationOrder = match.eliminationCounter;
      for (final u in p.units) {
        final copies = u.starLevel >= 4
            ? 27
            : u.starLevel == 3
                ? 9
                : u.starLevel == 2
                    ? 3
                    : 1;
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
