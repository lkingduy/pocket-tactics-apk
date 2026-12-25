import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import '../data/augments_data.dart';
import '../data/charms_wisps_data.dart';
import '../data/items_data.dart';
import '../engine/game_controller.dart';
import '../engine/hex_grid.dart';
import '../engine/shop_manager.dart';
import '../engine/synergy_calculator.dart';
import '../input/gamepad_handler.dart';
import '../models/combat_state.dart';
import '../models/item.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';
import '../rendering/board_painter.dart';
import '../rendering/carousel_painter.dart';
import '../widgets/game/board_camera.dart';
import '../widgets/game/champion_card.dart';
import '../widgets/game/right_player_rail.dart';
import '../widgets/game/seasonal_overlays.dart';
import '../widgets/game/top_hud.dart';
import '../widgets/game/trait_detail_dialog.dart';
import '../widgets/game/trait_rail.dart';
import '../widgets/pixel_widgets.dart';

class GameScreen extends StatefulWidget {
  final GameController controller;
  const GameScreen({super.key, required this.controller});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _animTime = 0;
  final FocusNode _focusNode = FocusNode();

  // Gamepad cursor state
  bool _gamepadActive = false;
  FocusZone _focusZone = FocusZone.board;
  int _cursorRow = 5;
  int _cursorCol = 3;
  int _benchCursor = 0;
  int _shopCursor = 0;
  int _itemCursor = 0;

  // Touch drag, camera & drawer state
  final BoardCamera _camera = BoardCamera();
  double _scaleStartZoom = 1.0;
  Offset _scaleStartFocal = Offset.zero;
  Offset _scaleStartOffset = Offset.zero;
  bool _isPanningCamera = false;
  bool _steeringTactician = false;

  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _boardKey = GlobalKey();
  final List<GlobalKey> _benchSlotKeys =
      List.generate(PlayerState.maxBenchSize, (_) => GlobalKey());
  final GlobalKey _sellZoneKey = GlobalKey();

  UnitInstance? _draggingUnit;
  bool _draggingFromBoard = false;
  Offset? _boardPointerDownLocal;
  Offset? _dragGlobalPos;
  int? _hoverBenchIndex;
  bool _hoverSellZone = false;
  HexCoord? _hoverHex;
  Offset? _dragPointer; // in board space
  Size _boardSize = Size.zero;
  RightDrawerMode _rightDrawer = RightDrawerMode.none;

  GameController get gc => widget.controller;

  @override
  void initState() {
    super.initState();
    gc.addListener(_onChanged);
    _ticker = createTicker((elapsed) {
      final dt = _lastElapsed == Duration.zero
          ? 0.016
          : (elapsed - _lastElapsed).inMicroseconds / 1e6;
      _lastElapsed = elapsed;
      _animTime += dt.clamp(0.0, 0.05);
      gc.stepFrame(dt);
      if (gc.match.phase == MatchPhase.planning && mounted) {
        setState(() {});
      }
    });
    _ticker.start();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    gc.removeListener(_onChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _resetCamera() {
    setState(() => _camera.reset());
  }

  void _zoomByFactor(double factor) {
    final center = Offset(_boardSize.width / 2, _boardSize.height / 2);
    setState(() => _camera.zoomBy(factor, center, _boardSize));
  }

  // ==========================================================
  // Gamepad / Keyboard Handler
  // ==========================================================
  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    final action = GamepadHandler.mapKeyEvent(event);
    if (action == null) return KeyEventResult.ignored;

    if (gc.match.phase == MatchPhase.augmentSelect) {
      if (action == GameInputAction.moveLeft) {
        setState(() => _shopCursor =
            (_shopCursor - 1).clamp(0, gc.match.offeredAugmentIds.length - 1));
      } else if (action == GameInputAction.moveRight) {
        setState(() => _shopCursor =
            (_shopCursor + 1).clamp(0, gc.match.offeredAugmentIds.length - 1));
      } else if (action == GameInputAction.confirm &&
          gc.match.offeredAugmentIds.isNotEmpty) {
        gc.pickAugment(gc.match.offeredAugmentIds[
            _shopCursor.clamp(0, gc.match.offeredAugmentIds.length - 1)]);
      } else if (action == GameInputAction.reroll) {
        gc.rerollAugments();
      }
      return KeyEventResult.handled;
    }

    if (gc.match.phase == MatchPhase.portalSelect &&
        gc.match.offeredPortalIds.isNotEmpty) {
      if (action == GameInputAction.moveLeft) {
        setState(() => _shopCursor =
            (_shopCursor - 1).clamp(0, gc.match.offeredPortalIds.length - 1));
      } else if (action == GameInputAction.moveRight) {
        setState(() => _shopCursor =
            (_shopCursor + 1).clamp(0, gc.match.offeredPortalIds.length - 1));
      } else if (action == GameInputAction.confirm) {
        gc.pickPortal(gc.match.offeredPortalIds[
            _shopCursor.clamp(0, gc.match.offeredPortalIds.length - 1)]);
      }
      return KeyEventResult.handled;
    }

    if (gc.match.phase == MatchPhase.carousel) {
      switch (action) {
        case GameInputAction.moveLeft:
          gc.steerCarousel(-1, 0);
        case GameInputAction.moveRight:
          gc.steerCarousel(1, 0);
        case GameInputAction.moveUp:
          gc.steerCarousel(0, -1);
        case GameInputAction.moveDown:
          gc.steerCarousel(0, 1);
        case GameInputAction.confirm:
          gc.finishCarouselNow();
        default:
          break;
      }
      return KeyEventResult.handled;
    }

    if (gc.match.phase == MatchPhase.treasureDragon) {
      if (action == GameInputAction.reroll) gc.rerollTreasureDragon();
      if (action == GameInputAction.confirm) gc.claimTreasureDragon();
      return KeyEventResult.handled;
    }

    if (gc.match.phase == MatchPhase.gameOver) {
      if (action == GameInputAction.confirm ||
          action == GameInputAction.cancel) {
        Navigator.of(context).pop();
      }
      return KeyEventResult.handled;
    }

    setState(() => _gamepadActive = true);
    switch (action) {
      case GameInputAction.pauseMenu:
        _showPauseMenu();
      case GameInputAction.buyXp:
        gc.buyXp();
      case GameInputAction.reroll:
        gc.rerollShop();
      case GameInputAction.startCombat:
        gc.startCombatNow();
      case GameInputAction.zoomIn:
        _zoomByFactor(1.25);
      case GameInputAction.zoomOut:
        _zoomByFactor(0.8);
      case GameInputAction.resetCamera:
        _resetCamera();
      case GameInputAction.cycleZoneOrSpeed:
        if (gc.match.phase == MatchPhase.combat) {
          gc.toggleSpeed();
        } else {
          final order = FocusZone.values;
          _focusZone = order[(order.indexOf(_focusZone) + 1) % order.length];
          if (_focusZone == FocusZone.items) {
            _rightDrawer = RightDrawerMode.items;
          }
          gc.showToast('Khu vực: ${_zoneLabel(_focusZone)}');
        }
      case GameInputAction.cancel:
        gc.selectUnit(null);
        gc.selectItem(null);
        gc.setScout(null);
        _rightDrawer = RightDrawerMode.none;
      case GameInputAction.sellOrInspect:
        _handleSellOrInspectAtCursor();
      case GameInputAction.confirm:
        _handleConfirmAtCursor();
      case GameInputAction.moveUp:
        _moveCursor(0, -1);
      case GameInputAction.moveDown:
        _moveCursor(0, 1);
      case GameInputAction.moveLeft:
        _moveCursor(-1, 0);
      case GameInputAction.moveRight:
        _moveCursor(1, 0);
    }
    return KeyEventResult.handled;
  }

  String _zoneLabel(FocusZone z) => switch (z) {
        FocusZone.board => 'Bàn cờ',
        FocusZone.bench => 'Hàng chờ',
        FocusZone.shop => 'Cửa hàng',
        FocusZone.items => 'Kệ đồ',
      };

  void _moveCursor(int dx, int dy) {
    setState(() {
      switch (_focusZone) {
        case FocusZone.board:
          final nr = _cursorRow + dy;
          if (nr > HexGrid.playerMaxRow) {
            _focusZone = FocusZone.bench;
            _benchCursor = _cursorCol.clamp(0, PlayerState.maxBenchSize - 1);
          } else {
            _cursorRow = nr.clamp(HexGrid.playerMinRow, HexGrid.playerMaxRow);
            _cursorCol = (_cursorCol + dx).clamp(0, HexGrid.cols - 1);
          }
        case FocusZone.bench:
          if (dy < 0) {
            _focusZone = FocusZone.board;
            _cursorRow = HexGrid.playerMaxRow;
            _cursorCol = _benchCursor.clamp(0, HexGrid.cols - 1);
          } else if (dy > 0) {
            _focusZone = FocusZone.shop;
            _shopCursor = (_benchCursor ~/ 2).clamp(0, 4);
          } else {
            _benchCursor =
                (_benchCursor + dx).clamp(0, PlayerState.maxBenchSize - 1);
          }
        case FocusZone.shop:
          if (dy < 0) {
            _focusZone = FocusZone.bench;
          } else {
            _shopCursor = (_shopCursor + dx).clamp(0, 4);
          }
        case FocusZone.items:
          final maxIdx =
              gc.human.itemBag.isEmpty ? 0 : gc.human.itemBag.length - 1;
          if (dx < 0) {
            _focusZone = FocusZone.board;
          } else {
            _itemCursor = (_itemCursor + dy).clamp(0, maxIdx);
          }
      }
    });
  }

  void _handleConfirmAtCursor() {
    switch (_focusZone) {
      case FocusZone.board:
        _onBoardTap(_cursorRow, _cursorCol, fromGamepad: true);
      case FocusZone.bench:
        _onBenchTap(_benchCursor, fromGamepad: true);
      case FocusZone.shop:
        gc.buyShopSlot(_shopCursor);
      case FocusZone.items:
        if (_itemCursor >= 0 && _itemCursor < gc.human.itemBag.length) {
          gc.selectItem(gc.human.itemBag[_itemCursor]);
          setState(() => _focusZone = FocusZone.board);
        }
    }
  }

  void _handleSellOrInspectAtCursor() {
    UnitInstance? unit;
    if (_focusZone == FocusZone.board) {
      unit = gc.human.unitAtBoard(_cursorRow, _cursorCol);
    } else if (_focusZone == FocusZone.bench) {
      unit = gc.human.unitAtBench(_benchCursor);
    } else if (gc.selectedUnitId != null) {
      unit = gc.human.findUnitById(gc.selectedUnitId!);
    }
    if (unit != null) _showUnitInspector(unit);
  }

  void _onBoardTap(
    int row,
    int col, {
    Offset? boardPos,
    bool fromGamepad = false,
  }) {
    if (gc.match.phase == MatchPhase.combat && gc.activeCombat != null) {
      if (boardPos != null && _boardSize.width > 0) {
        final layout = HexGrid.computeLayout(_boardSize);
        final hitUnit = _findCombatUnitAt(boardPos, layout);
        if (hitUnit != null) {
          _showCombatUnitInspector(hitUnit);
          return;
        }
        if (!gc.isScouting) {
          gc.moveHumanTacticianTo(
            (boardPos.dx / _boardSize.width).clamp(0.04, 0.96),
            (boardPos.dy / _boardSize.height).clamp(0.04, 0.96),
            spawnRipple: true,
          );
        }
        return;
      }
      final fallback = gc.activeCombat!.units
          .where((u) => u.alive && u.row == row && u.col == col)
          .firstOrNull;
      if (fallback != null) {
        _showCombatUnitInspector(fallback);
      }
      return;
    }

    if (gc.isScouting) {
      final viewed = gc.viewedPlayer.unitAtBoard(row, col);
      if (viewed != null) {
        _showUnitInspector(viewed, readOnly: true);
      }
      return;
    }

    final targetUnit = gc.human.unitAtBoard(row, col);
    if (gc.selectedItemId != null) {
      if (targetUnit != null) {
        gc.applyBagItemOnUnit(targetUnit, gc.selectedItemId!);
        gc.selectItem(null);
      } else {
        gc.selectItem(null);
      }
      return;
    }

    if (fromGamepad) {
      if (gc.selectedUnitId != null) {
        final sel = gc.human.findUnitById(gc.selectedUnitId!);
        if (sel != null) {
          if (sel == targetUnit) {
            _showUnitInspector(sel);
          } else if (HexGrid.isPlayerSide(row)) {
            gc.moveUnitToBoard(sel, row, col);
          } else {
            gc.selectUnit(null);
          }
          return;
        }
      }
      if (targetUnit != null) {
        gc.selectUnit(targetUnit.id);
      }
      return;
    }

    // Touch / Mouse: tap unit directly opens inspector; drag-and-drop moves units!
    if (targetUnit != null) {
      _showUnitInspector(targetUnit);
    } else if (boardPos != null && _boardSize.width > 0) {
      gc.moveHumanTacticianTo(
        (boardPos.dx / _boardSize.width).clamp(0.04, 0.96),
        (boardPos.dy / _boardSize.height).clamp(0.04, 0.96),
        spawnRipple: true,
      );
    }
  }

  CombatUnit? _findCombatUnitAt(Offset boardPos, HexLayout layout) {
    final eng = gc.activeCombat;
    if (eng == null) return null;
    CombatUnit? best;
    double bestDist = layout.radius * 1.18;
    for (final u in eng.units) {
      if (!u.alive) continue;
      final c = layout.centerOfFloat(u.visualRow, u.visualCol);
      final d = (c - boardPos).distance;
      if (d <= bestDist) {
        bestDist = d;
        best = u;
      }
    }
    return best;
  }

  void _showCombatUnitInspector(CombatUnit liveUnit) {
    final champ = gc.set.getChampion(liveUnit.championId) ??
        ChampionDefinition(
          id: liveUnit.championId,
          name: liveUnit.name,
          cost: liveUnit.cost,
          traits: liveUnit.traits,
          hp: liveUnit.maxHp.round(),
          ad: liveUnit.ad.round(),
          attackSpeed: liveUnit.baseAttackSpeed,
          range: liveUnit.range,
          armor: liveUnit.armor.round(),
          mr: liveUnit.mr.round(),
          startMana: liveUnit.mana.round(),
          maxMana: liveUnit.maxMana.round(),
          primaryColor: '#38BDF8',
          secondaryColor: '#1E293B',
          accentColor: '#FACC15',
          spriteArchetype: liveUnit.spriteArchetype,
          ability: liveUnit.ability,
        );
    showChampionDetailDialog(
      context: context,
      set: gc.set,
      champion: champ,
      liveUnit: liveUnit,
      liveListenable: gc,
      bagItemIds: gc.human.itemBag,
      readOnly: true,
      onTraitTap: (t) => _openTraitDetail(t),
    );
  }

  void _onBenchTap(int index, {bool fromGamepad = false}) {
    final targetUnit = gc.viewedPlayer.unitAtBench(index);
    if (gc.isScouting) {
      if (targetUnit != null) _showUnitInspector(targetUnit, readOnly: true);
      return;
    }
    if (gc.selectedItemId != null) {
      if (targetUnit != null) {
        gc.applyBagItemOnUnit(targetUnit, gc.selectedItemId!);
        gc.selectItem(null);
      } else {
        gc.selectItem(null);
      }
      return;
    }
    if (fromGamepad) {
      if (gc.selectedUnitId != null) {
        final sel = gc.human.findUnitById(gc.selectedUnitId!);
        if (sel != null) {
          if (sel == targetUnit) {
            _showUnitInspector(sel);
          } else {
            gc.moveUnitToBench(sel, index);
          }
          return;
        }
      }
      if (targetUnit != null) gc.selectUnit(targetUnit.id);
      return;
    }
    // Touch / Mouse: tap bench unit opens inspector directly.
    if (targetUnit != null) {
      _showUnitInspector(
        targetUnit,
        readOnly: gc.match.phase == MatchPhase.combat,
      );
    }
  }

  void _openTraitDetail(TraitDefinition trait, {ActiveTrait? activeTrait}) {
    final effectiveActive = activeTrait ??
        gc.viewedSynergies.traits
            .where((t) => t.trait.id == trait.id)
            .firstOrNull;
    showTraitDetailDialog(
      context: context,
      set: gc.set,
      trait: trait,
      player: gc.viewedPlayer,
      activeTrait: effectiveActive,
      collabChampionIds: gc.match.collabChampionIds,
    );
  }

  void _showUnitInspector(UnitInstance unit, {bool readOnly = false}) {
    final champ = gc.set.getChampion(unit.championId);
    if (champ == null) return;
    final canEdit =
        !readOnly && gc.match.phase != MatchPhase.combat && !gc.isScouting;
    showChampionDetailDialog(
      context: context,
      set: gc.set,
      champion: champ,
      unit: unit,
      bagItemIds: gc.human.itemBag,
      collabChampionIds: gc.match.collabChampionIds,
      readOnly: readOnly,
      duplicators: gc.human.duplicatorCount,
      removers: gc.human.removerCount,
      reforgers: gc.human.reforgerCount,
      canSell: canEdit,
      canModifyItems: canEdit,
      onDuplicate: () => gc.useDuplicatorOn(unit),
      onRemoveItems: () => gc.useRemoverOn(unit),
      onReforgeItems: () => gc.useReforgerOn(unit),
      onUnequipItem: (idx) => gc.unequipItemFromUnit(unit, idx),
      onUnequipAllItems: () => gc.unequipAllItemsFromUnit(unit),
      onSell: () => gc.sellUnit(unit),
      onTraitTap: (t) => _openTraitDetail(t),
    );
  }

  void _showPauseMenu() {
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 350),
            child: Container(
              decoration: PixelTheme.raised25D(
                base: PixelTheme.panel,
                borderColor: PixelTheme.gold,
                borderWidth: 1.8,
                radius: 12,
                depth: 5.5,
              ),
              child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'MENU • ${gc.set.name}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: PixelTheme.gold,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  PixelButton(
                    label: 'Tiếp tục',
                    icon: Icons.play_arrow,
                    color: PixelTheme.green,
                    textColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: PixelButton(
                          label: 'Tốc độ ${gc.match.combatSpeed.toInt()}×',
                          icon: Icons.speed,
                          color: gc.match.combatSpeed > 1
                              ? PixelTheme.gold.withValues(alpha: 0.25)
                              : PixelTheme.panelLight,
                          fontSize: 11,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          onPressed: () {
                            gc.toggleSpeed();
                            setModalState(() {});
                          },
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: PixelButton(
                          label: 'Reset Zoom',
                          icon: Icons.center_focus_strong,
                          fontSize: 11,
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          onPressed: () {
                            _resetCamera();
                            Navigator.of(ctx).pop();
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  PixelButton(
                    label: gc.autoTimerEnabled
                        ? 'Hẹn giờ 30s: BẬT'
                        : 'Hẹn giờ 30s: TẮT (tự bấm CHIẾN)',
                    icon: Icons.timer_outlined,
                    color: gc.autoTimerEnabled
                        ? PixelTheme.cyan.withValues(alpha: 0.28)
                        : PixelTheme.panelLight,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    fontSize: 11,
                    onPressed: () {
                      gc.toggleAutoTimer();
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 6),
                  PixelButton(
                    label: 'Bảng ghép trang bị',
                    icon: Icons.auto_fix_high,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      showItemRecipesDialog(context, set: gc.set);
                    },
                  ),
                  const SizedBox(height: 6),
                  PixelButton(
                    label: 'Hướng dẫn tay cầm & Zoom',
                    icon: Icons.gamepad,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      showControlsDialog(context);
                    },
                  ),
                  const SizedBox(height: 6),
                  PixelButton(
                    label: 'Lưu trận offline',
                    icon: Icons.save,
                    color: PixelTheme.cyan,
                    textColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    onPressed: () async {
                      await gc.saveNow();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                  const SizedBox(height: 6),
                  PixelButton(
                    label: 'Lưu & Về màn hình chính',
                    icon: Icons.home,
                    color: PixelTheme.red,
                    padding: const EdgeInsets.symmetric(vertical: 9),
                    onPressed: () async {
                      await gc.saveNow();
                      if (!ctx.mounted) return;
                      Navigator.of(ctx).pop();
                      if (mounted) Navigator.of(context).pop();
                    },
                  ),
                ],
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // Main TFT-Proportioned Landscape Layout
  // ==========================================================
  @override
  Widget build(BuildContext context) {
    final isCarousel =
        gc.match.phase == MatchPhase.carousel && gc.activeCarousel != null;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: PixelTheme.bg,
        body: SafeArea(
          child: Stack(
            key: _stackKey,
            children: [
              Column(
                children: [
                  TopHud(
                    match: gc.match,
                    set: gc.set,
                    usedSlots: gc.humanUsedSlots,
                    maxSlots: gc.human.maxTeamSlots,
                    autoTimerEnabled: gc.autoTimerEnabled,
                    planningTimer: gc.planningTimer,
                    isScouting: gc.isScouting,
                    viewedPlayerName: gc.viewedPlayer.name,
                    heartsteelHearts: gc.human.heartsteelHearts,
                    heartsteelRounds: gc.human.heartsteelRounds,
                    isCameraZoomed: _camera.isZoomed,
                    onExitScout: () => gc.setScout(null),
                    onToggleSpeed: gc.toggleSpeed,
                    onResetCamera: _resetCamera,
                    onOpenGearMenu: _showPauseMenu,
                  ),
                  Expanded(
                    child: isCarousel
                        ? _buildCarouselArena()
                        : Stack(
                            children: [
                              // Full-bleed Board Arena + slim bench directly underneath
                              Positioned.fill(
                                child: Column(
                                  children: [
                                    Expanded(child: _buildBoardArea()),
                                    _buildBenchRow(),
                                  ],
                                ),
                              ),
                              // Floating compact Trait Rail on left edge (doesn't shrink arena!)
                              Positioned(
                                top: 2,
                                bottom: 48,
                                left: 2,
                                child: TraitRail(
                                  traits: gc.viewedSynergies.traits,
                                  onTraitTap: (at) => _openTraitDetail(
                                    at.trait,
                                    activeTrait: at,
                                  ),
                                ),
                              ),
                              // Floating compact Player HP strip + Collapsible Item / Damage drawers on right
                              Positioned(
                                top: 0,
                                bottom: 46,
                                right: 0,
                                child: RightPlayerRail(
                                  set: gc.set,
                                  match: gc.match,
                                  human: gc.human,
                                  viewedPlayer: gc.viewedPlayer,
                                  damageEntries: gc.activeCombat != null
                                      ? gc.activeCombat!.liveDamageMeter
                                      : gc.lastDamageMeter,
                                  drawerMode: _rightDrawer,
                                  selectedItemId: gc.selectedItemId,
                                  gamepadItemsActive: _gamepadActive &&
                                      _focusZone == FocusZone.items,
                                  itemCursor: _itemCursor,
                                  onScout: (pid) => gc.setScout(pid),
                                  onToggleDrawer: (mode) =>
                                      setState(() => _rightDrawer = mode),
                                  onSelectItem: (iid) => gc.selectItem(iid),
                                  onItemDragStart: (data) => setState(
                                      () => gc.selectedItemId = data.itemId),
                                  onItemDragEnd: () =>
                                      setState(() => _hoverHex = null),
                                  onCombineBagItems: (fromIdx, toIdx) =>
                                      gc.combineBagItems(fromIdx, toIdx),
                                  onOpenRecipes: () => showItemRecipesDialog(
                                    context,
                                    set: gc.set,
                                  ),
                                ),
                              ),
                              // Compact Zoom Controls (bottom-left above bench, subtle)
                              Positioned(
                                left: 122,
                                bottom: 52,
                                child: _buildZoomControls(),
                              ),
                            ],
                          ),
                  ),
                  if (!isCarousel) _buildShopBar(),
                ],
              ),
              if (gc.roundResultBanner != null)
                Positioned(
                  top: 42,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 7),
                        decoration: PixelTheme.raised25D(
                          base: gc.roundResultIsWin
                              ? const Color(0xF00D3B22)
                              : const Color(0xF04A0E16),
                          borderColor: gc.roundResultIsWin
                              ? PixelTheme.green
                              : PixelTheme.red,
                          borderWidth: 2.0,
                          radius: 10,
                          depth: 3.5,
                          glowColor: gc.roundResultIsWin
                              ? PixelTheme.green
                              : PixelTheme.red,
                        ),
                        child: Text(
                          gc.roundResultBanner!,
                          style: TextStyle(
                            color: gc.roundResultIsWin
                                ? const Color(0xFF86EFAC)
                                : const Color(0xFFFCA5A5),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else if (gc.statusToast != null)
                Positioned(
                  top: 42,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 5),
                        decoration: PixelTheme.raised25D(
                          base: const Color(0xEE141E30),
                          borderColor: PixelTheme.gold,
                          borderWidth: 1.4,
                          radius: 12,
                          depth: 2.8,
                        ),
                        child: Text(
                          gc.statusToast!,
                          style: const TextStyle(
                            color: PixelTheme.gold,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              if ((gc.set.features.hasCharms || gc.set.features.hasWisps) &&
                  gc.match.phase == MatchPhase.planning &&
                  gc.human.offeredShopCharmId != null &&
                  !gc.human.charmBoughtThisRound)
                Positioned(
                  right: 136,
                  bottom: 152,
                  child: Builder(builder: (_) {
                    final charm = CharmsWispsData.byId(gc.human.offeredShopCharmId);
                    if (charm == null) return const SizedBox.shrink();
                    final col = Color(charm.colorValue);
                    return InkWell(
                      onTap: gc.buyShopCharm,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: PixelTheme.raised25D(
                          base: const Color(0xF2121C2E),
                          borderColor: col,
                          borderWidth: 1.8,
                          radius: 8,
                          depth: 3.0,
                          glowColor: col,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              charm.isWisp ? '🌿' : '🔮',
                              style: const TextStyle(fontSize: 13),
                            ),
                            const SizedBox(width: 5),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${charm.name} (${charm.cost}g)',
                                  style: TextStyle(
                                    color: col,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                Text(
                                  charm.description,
                                  style: const TextStyle(
                                    color: PixelTheme.textMuted,
                                    fontSize: 8.5,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
                ),
              if (gc.match.phase == MatchPhase.legendSelect)
                SeasonalOverlays.legendSelect(gc),
              if (_draggingFromBoard &&
                  _draggingUnit != null &&
                  _dragGlobalPos != null)
                _buildBoardDragGhostOverlay(),
              if (gc.match.phase == MatchPhase.portalSelect)
                _buildPortalOverlay(),
              if (gc.match.phase == MatchPhase.augmentSelect)
                _buildAugmentOverlay(),
              if (gc.match.phase == MatchPhase.armorySelect)
                SeasonalOverlays.armorySelect(gc),
              if (gc.match.phase == MatchPhase.encounterEvent)
                SeasonalOverlays.encounterEvent(gc),
              if (gc.match.phase == MatchPhase.treasureDragon)
                _buildTreasureDragonOverlay(),
              if (gc.match.phase == MatchPhase.heartsteelCashout)
                _buildHeartsteelOverlay(),
              if (gc.match.phase == MatchPhase.anomalySelect)
                SeasonalOverlays.anomalySelect(gc),
              if (gc.match.phase == MatchPhase.powerUpSelect)
                SeasonalOverlays.powerUpSelect(gc),
              if (gc.match.phase == MatchPhase.hackChoice)
                SeasonalOverlays.hackChoice(gc),
              if (gc.match.phase == MatchPhase.godOfferingSelect)
                SeasonalOverlays.godOfferingSelect(gc),
              if (gc.match.phase == MatchPhase.gameOver) _buildGameOverOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildZoomControls() {
    return Container(
      decoration: PixelTheme.raised25D(
        base: const Color(0xE0111A2B),
        borderColor: PixelTheme.border,
        borderWidth: 1.1,
        radius: 8,
        depth: 2.2,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _miniZoomBtn(Icons.remove, () => _zoomByFactor(0.8)),
          if (!_camera.isDefault)
            InkWell(
              onTap: _resetCamera,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: Text(
                  '${_camera.scale.toStringAsFixed(1)}×',
                  style: const TextStyle(
                    color: PixelTheme.cyan,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
          _miniZoomBtn(Icons.add, () => _zoomByFactor(1.25)),
        ],
      ),
    );
  }

  Widget _miniZoomBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 28,
        height: 28,
        child: Icon(icon, size: 15, color: PixelTheme.textPrimary),
      ),
    );
  }

  // ==========================================================
  // Interactive Rotating Carousel Arena
  // ==========================================================
  Widget _buildCarouselArena() {
    final eng = gc.activeCarousel!;
    final human = eng.state.humanActor;
    final rem = human != null && !human.released
        ? (human.releaseAt - eng.state.elapsed).clamp(0.0, 99.0).ceil()
        : 0;

    return Stack(
      children: [
        Positioned.fill(
          child: LayoutBuilder(
            builder: (ctx, c) {
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) {
                  final nx = (d.localPosition.dx / c.maxWidth).clamp(0.05, 0.95);
                  final ny = (d.localPosition.dy / c.maxHeight).clamp(0.05, 0.95);
                  gc.setCarouselTarget(nx, ny, allowSlotTrack: true);
                },
                onPanUpdate: (d) {
                  final nx = (d.localPosition.dx / c.maxWidth).clamp(0.05, 0.95);
                  final ny = (d.localPosition.dy / c.maxHeight).clamp(0.05, 0.95);
                  gc.setCarouselTarget(nx, ny, allowSlotTrack: false);
                },
                child: CustomPaint(
                  size: Size.infinite,
                  painter: CarouselPainter(
                    set: gc.set,
                    state: eng.state,
                    animTime: _animTime,
                  ),
                ),
              );
            },
          ),
        ),
        Positioned(
          top: 8,
          left: 12,
          right: 12,
          child: Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xDD0A0E17),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: PixelTheme.gold, width: 1.5),
                ),
                child: Text(
                  human == null || human.hasPicked
                      ? 'VÒNG ĐI CHỢ ${gc.match.stageLabel} • Đang hoàn tất...'
                      : !human.released
                          ? 'VÒNG ĐI CHỢ ${gc.match.stageLabel} • Mở lồng sau ${rem}s'
                          : 'CHẠY VÀO TƯỚNG ĐANG XOAY ĐỂ NHẶT!',
                  style: const TextStyle(
                    color: PixelTheme.gold,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const Spacer(),
              PixelButton(
                label: 'Chọn nhanh',
                color: PixelTheme.panel,
                fontSize: 11.5,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                onPressed: gc.finishCarouselNow,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // Hex Board Area with Camera Zoom/Pan + Unit/Item Drag-Drop
  // ==========================================================
  bool _hitTestKey(GlobalKey key, Offset globalPos) {
    final ctx = key.currentContext;
    if (ctx == null) return false;
    final box = ctx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return false;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return rect.contains(globalPos);
  }

  void _updateBoardDragHover(Offset globalPos, HexLayout layout) {
    final overSell = _hitTestKey(_sellZoneKey, globalPos);
    int? benchIdx;
    if (!overSell) {
      for (int i = 0; i < PlayerState.maxBenchSize; i++) {
        if (_hitTestKey(_benchSlotKeys[i], globalPos)) {
          benchIdx = i;
          break;
        }
      }
    }
    HexCoord? hex;
    Offset? boardPos;
    if (!overSell && benchIdx == null) {
      final boardBox =
          _boardKey.currentContext?.findRenderObject() as RenderBox?;
      if (boardBox != null) {
        final localInBoard = boardBox.globalToLocal(globalPos);
        boardPos = _camera.screenToBoard(localInBoard);
        final hit = layout.hitTest(boardPos);
        if (hit != null && HexGrid.isPlayerSide(hit.row)) {
          hex = hit;
        }
      }
    }
    setState(() {
      _dragGlobalPos = globalPos;
      _hoverSellZone = overSell;
      _hoverBenchIndex = benchIdx;
      _hoverHex = hex;
      _dragPointer = boardPos;
    });
  }

  Offset _dragCenterOffsetFor(Object data) {
    if (data is UnitInstance) return const Offset(24, 24);
    if (data is BagItemDragData || data is String) return const Offset(21, 21);
    return Offset.zero;
  }

  Widget _buildBoardDragGhostOverlay() {
    final unit = _draggingUnit!;
    final champ = gc.set.getChampion(unit.championId);
    if (champ == null) return const SizedBox.shrink();
    final stackBox = _stackKey.currentContext?.findRenderObject() as RenderBox?;
    final local = stackBox != null
        ? stackBox.globalToLocal(_dragGlobalPos!)
        : _dragGlobalPos!;
    final costColor = PixelTheme.costColor(champ.shopTier);

    return Positioned(
      left: local.dx - 28,
      top: local.dy - 28,
      child: IgnorePointer(
        child: SizedBox(
          width: 56,
          height: 56,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _hoverSellZone ? PixelTheme.red : costColor,
                    width: 2.6,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: (_hoverSellZone ? PixelTheme.red : costColor)
                          .withValues(alpha: 0.55),
                      blurRadius: 10,
                    ),
                  ],
                ),
                clipBehavior: Clip.antiAlias,
                child: PixelUnitIcon(champion: champ, size: 52),
              ),
              Positioned(
                top: 0,
                child: Text(
                  '★' * unit.starLevel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    color: unit.starLevel >= 4
                        ? PixelTheme.cyan
                        : unit.starLevel == 3
                            ? PixelTheme.gold
                            : unit.starLevel == 2
                                ? Colors.white
                                : const Color(0xFFD97706),
                    shadows: const [Shadow(color: Colors.black, blurRadius: 3)],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBoardArea() {
    return LayoutBuilder(
      key: _boardKey,
      builder: (ctx, constraints) {
        _boardSize = constraints.biggest;
        _camera.clamp(_boardSize);
        final layout = HexGrid.computeLayout(_boardSize);
        final enemy = gc.match.isPvERound
            ? null
            : gc.match.findPlayer(gc.match.currentOpponentId ?? '');

        return DragTarget<Object>(
          onMove: (details) {
            final box = ctx.findRenderObject() as RenderBox?;
            if (box == null) return;
            final centeredGlobal =
                details.offset + _dragCenterOffsetFor(details.data);
            final screenLocal = box.globalToLocal(centeredGlobal);
            final boardLocal = _camera.screenToBoard(screenLocal);
            final hex = layout.hitTest(boardLocal);
            if (hex != _hoverHex || boardLocal != _dragPointer) {
              setState(() {
                _hoverHex = hex;
                _dragPointer = boardLocal;
              });
            }
          },
          onLeave: (_) => setState(() {
            _hoverHex = null;
            _dragPointer = null;
          }),
          onAcceptWithDetails: (details) {
            final box = ctx.findRenderObject() as RenderBox?;
            if (box == null) return;
            final centeredGlobal =
                details.offset + _dragCenterOffsetFor(details.data);
            final screenLocal = box.globalToLocal(centeredGlobal);
            final boardLocal = _camera.screenToBoard(screenLocal);
            final hex = layout.hitTest(boardLocal);
            final data = details.data;
            if (hex != null && HexGrid.isPlayerSide(hex.row)) {
              if (data is UnitInstance) {
                gc.moveUnitToBoard(data, hex.row, hex.col);
              } else if (data is BagItemDragData) {
                final target = gc.human.unitAtBoard(hex.row, hex.col);
                if (target != null) {
                  gc.applyBagItemOnUnit(
                    target,
                    data.itemId,
                    bagIndex: data.bagIndex,
                  );
                }
                gc.selectedItemId = null;
              } else if (data is String) {
                final target = gc.human.unitAtBoard(hex.row, hex.col);
                if (target != null) {
                  gc.applyBagItemOnUnit(target, data);
                }
                gc.selectedItemId = null;
              }
            }
            setState(() {
              _draggingUnit = null;
              _draggingFromBoard = false;
              _dragGlobalPos = null;
              _hoverBenchIndex = null;
              _hoverSellZone = false;
              _hoverHex = null;
              _dragPointer = null;
            });
          },
          builder: (ctx, _, _) => Listener(
            onPointerDown: (e) {
              if (!_draggingFromBoard) {
                _boardPointerDownLocal = e.localPosition;
              }
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (details) {
                setState(() => _gamepadActive = false);
                final boardPos = _camera.screenToBoard(details.localPosition);
                // Priority 1: uncollected Loot Orb tap anywhere on board!
                if (!gc.isScouting && _boardSize.width > 0 && _boardSize.height > 0) {
                  final nx = (boardPos.dx / _boardSize.width).clamp(0.0, 1.0);
                  final ny = (boardPos.dy / _boardSize.height).clamp(0.0, 1.0);
                  for (final orb in gc.lootOrbs) {
                    if (orb.collected) continue;
                    final dx = orb.x - nx;
                    final dy = orb.y - ny;
                    if (dx * dx + dy * dy <= 0.08 * 0.08) {
                      gc.moveHumanTacticianTo(orb.x, orb.y, spawnRipple: true);
                      return;
                    }
                  }
                }
                final hex = layout.hitTest(boardPos);
                if (hex != null) {
                  _onBoardTap(hex.row, hex.col, boardPos: boardPos);
                } else if (_boardSize.width > 0 && !gc.isScouting) {
                  gc.moveHumanTacticianTo(
                    (boardPos.dx / _boardSize.width).clamp(0.04, 0.96),
                    (boardPos.dy / _boardSize.height).clamp(0.04, 0.96),
                    spawnRipple: true,
                  );
                }
              },
              onScaleStart: (details) {
                _scaleStartZoom = _camera.scale;
                _scaleStartFocal = details.localFocalPoint;
                _scaleStartOffset = _camera.offset;
                _isPanningCamera = false;
                _steeringTactician = false;

                if (details.pointerCount >= 2) {
                  // Multi-touch always pinches/pans camera
                  _isPanningCamera = true;
                  _draggingUnit = null;
                  _draggingFromBoard = false;
                  _boardPointerDownLocal = null;
                  _dragGlobalPos = null;
                  _hoverBenchIndex = null;
                  _hoverSellZone = false;
                  return;
                }

                // Single finger: drag unit if touching one during planning
                if (gc.match.phase != MatchPhase.combat && !gc.isScouting) {
                  final startLocal =
                      _boardPointerDownLocal ?? details.localFocalPoint;
                  final boardPos = _camera.screenToBoard(startLocal);
                  final hex = layout.hitTest(boardPos);
                  if (hex != null && HexGrid.isPlayerSide(hex.row)) {
                    final u = gc.human.unitAtBoard(hex.row, hex.col);
                    if (u != null) {
                      _draggingUnit = u;
                      _draggingFromBoard = true;
                      _updateBoardDragHover(details.focalPoint, layout);
                      return;
                    }
                  }
                }

                // Single finger on empty space while zoomed pans the camera
                if (_camera.isZoomed) {
                  _isPanningCamera = true;
                } else if (!gc.isScouting) {
                  // Touch-and-drag smoothly steers the tactician when not zoomed
                  _steeringTactician = true;
                }
              },
              onScaleUpdate: (details) {
                if (details.pointerCount >= 2 || _isPanningCamera) {
                  setState(() {
                    _draggingUnit = null;
                    _draggingFromBoard = false;
                    _steeringTactician = false;
                    _isPanningCamera = true;
                    if (details.scale != 1.0) {
                      final targetScale = _scaleStartZoom * details.scale;
                      final focalBoard =
                          (_scaleStartFocal - _scaleStartOffset) /
                              _scaleStartZoom;
                      _camera.scale = targetScale.clamp(
                          BoardCamera.minScale, BoardCamera.maxScale);
                      _camera.offset =
                          details.localFocalPoint - focalBoard * _camera.scale;
                    } else {
                      _camera.offset = _camera.offset + details.focalPointDelta;
                    }
                    _camera.clamp(_boardSize);
                  });
                  return;
                }

                if (_draggingFromBoard && _draggingUnit != null) {
                  _updateBoardDragHover(details.focalPoint, layout);
                } else if (_steeringTactician && _boardSize.width > 0 && !gc.isScouting) {
                  final boardPos = _camera.screenToBoard(details.localFocalPoint);
                  gc.moveHumanTacticianTo(
                    (boardPos.dx / _boardSize.width).clamp(0.04, 0.96),
                    (boardPos.dy / _boardSize.height).clamp(0.04, 0.96),
                  );
                }
              },
              onScaleEnd: (_) {
                if (_draggingFromBoard && _draggingUnit != null) {
                  if (_hoverSellZone) {
                    gc.sellUnit(_draggingUnit!);
                  } else if (_hoverBenchIndex != null) {
                    gc.moveUnitToBench(_draggingUnit!, _hoverBenchIndex!);
                  } else if (_hoverHex != null &&
                      HexGrid.isPlayerSide(_hoverHex!.row)) {
                    gc.moveUnitToBoard(
                      _draggingUnit!,
                      _hoverHex!.row,
                      _hoverHex!.col,
                    );
                  }
                }
                setState(() {
                  _draggingUnit = null;
                  _draggingFromBoard = false;
                  _boardPointerDownLocal = null;
                  _dragGlobalPos = null;
                  _hoverBenchIndex = null;
                  _hoverSellZone = false;
                  _hoverHex = null;
                  _dragPointer = null;
                  _isPanningCamera = false;
                  _steeringTactician = false;
                });
              },
            child: CustomPaint(
              size: Size.infinite,
              painter: BoardPainter(
                set: gc.set,
                viewedPlayer: gc.viewedPlayer,
                enemyPlayer: enemy,
                combat: gc.activeCombat,
                isCombat: gc.match.phase == MatchPhase.combat,
                isScouting: gc.isScouting,
                selectedUnitId: gc.selectedUnitId,
                selectedItemId: gc.selectedItemId,
                itemEquipMode: gc.selectedItemId != null,
                cursorHex: _gamepadActive && _focusZone == FocusZone.board
                    ? HexCoord(_cursorRow, _cursorCol)
                    : null,
                hoverHex: _hoverHex,
                dragPointer: _draggingFromBoard ? null : _dragPointer,
                draggingUnit: _draggingUnit,
                spotlightHexes: gc.match.spotlightHexes,
                humanTactician: gc.humanTactician,
                enemyTactician: gc.enemyTactician,
                lootOrbs: gc.lootOrbs,
                damageBolts: gc.damageBolts,
                tacticianPopups: gc.tacticianPopups,
                tapRipples: gc.tapRipples,
                planningEffects: gc.planningEffects,
                animTime: _animTime,
                camera: _camera,
              ),
            ),
          ),
          ),
        );
      },
    );
  }

  // ==========================================================
  // Sleek 9-Slot Bench (Full Drag-Drop for Units & Items)
  // ==========================================================
  Widget _buildBenchRow() {
    final bench = gc.viewedPlayer;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xEE182235), Color(0xEE0D1320), Color(0xF5070A12)],
        ),
        border: Border(
          top: BorderSide(color: Color(0x40FFFFFF), width: 1.0),
          bottom: BorderSide(color: Color(0xAA020408), width: 1.2),
        ),
      ),
      child: Row(
        children: [
          for (int i = 0; i < PlayerState.maxBenchSize; i++)
            Expanded(child: _buildBenchSlot(i, bench.unitAtBench(i))),
        ],
      ),
    );
  }

  Widget _buildBenchSlot(int index, UnitInstance? unit) {
    final champ = unit != null ? gc.set.getChampion(unit.championId) : null;
    final isSelected = unit != null && unit.id == gc.selectedUnitId;
    final isCursor = _gamepadActive &&
        _focusZone == FocusZone.bench &&
        _benchCursor == index;

    final isBoardHover = _draggingFromBoard && _hoverBenchIndex == index;

    return DragTarget<Object>(
      onAcceptWithDetails: (details) {
        final data = details.data;
        if (data is UnitInstance) {
          gc.moveUnitToBench(data, index);
        } else if (data is BagItemDragData && unit != null) {
          gc.applyBagItemOnUnit(unit, data.itemId, bagIndex: data.bagIndex);
          gc.selectedItemId = null;
        } else if (data is String && unit != null) {
          gc.applyBagItemOnUnit(unit, data);
          gc.selectedItemId = null;
        }
        setState(() {
          _draggingUnit = null;
          _draggingFromBoard = false;
          _dragGlobalPos = null;
          _hoverBenchIndex = null;
          _hoverSellZone = false;
        });
      },
      builder: (_, cand, _) {
        final highlighted = isBoardHover || cand.isNotEmpty;
        final borderCol = highlighted || isCursor || isSelected
            ? PixelTheme.gold
            : unit?.isChosen == true
                ? const Color(0xFFFBBF24)
                : (champ != null
                    ? PixelTheme.costColor(champ.shopTier)
                    : PixelTheme.border.withValues(alpha: 0.70));

        Widget content = Container(
          key: _benchSlotKeys[index],
          margin: const EdgeInsets.fromLTRB(2, 0, 2, 2.5),
          decoration: (champ != null && unit != null) || highlighted
              ? PixelTheme.raised25D(
                  base: highlighted
                      ? const Color(0xFF47370A)
                      : isSelected
                          ? const Color(0xFF3E310B)
                          : const Color(0xFF141E30),
                  borderColor: borderCol,
                  radius: 6,
                  borderWidth: (highlighted || isCursor || isSelected) ? 2.2 : 1.3,
                  depth: 2.4,
                  glowColor: (highlighted || isSelected) ? PixelTheme.gold : null,
                )
              : PixelTheme.recessed25D(
                  base: const Color(0xCC090E18),
                  borderColor: borderCol,
                  radius: 6,
                  borderWidth: (highlighted || isCursor) ? 2.0 : 1.0,
                ),
          child: champ != null && unit != null
              ? Stack(
                  alignment: Alignment.center,
                  children: [
                    PixelUnitIcon(champion: champ, size: 34),
                    Positioned(
                      top: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 2.5),
                        decoration: BoxDecoration(
                          color: const Color(0xCC080D16),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          '★' * unit.starLevel,
                          style: TextStyle(
                            fontSize: 8.2,
                            fontWeight: FontWeight.w900,
                            color: unit.starLevel >= 4
                                ? PixelTheme.cyan
                                : unit.starLevel == 3
                                    ? PixelTheme.gold
                                    : unit.starLevel == 2
                                        ? Colors.white
                                        : const Color(0xFFD97706),
                          ),
                        ),
                      ),
                    ),
                    if (unit.itemIds.isNotEmpty)
                      Positioned(
                        bottom: 1,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final iid in unit.itemIds.take(3))
                              if (ItemsData.byId(iid) != null)
                                PixelItemIcon(
                                  item: ItemsData.byId(iid)!,
                                  size: 11,
                                ),
                          ],
                        ),
                      ),
                  ],
                )
              : null,
        );

        if (unit != null && champ != null && !gc.isScouting) {
          content = Draggable<Object>(
            data: unit,
            onDragStarted: () => setState(() {
              _draggingUnit = unit;
              _draggingFromBoard = false;
            }),
            onDragEnd: (_) => setState(() {
              _draggingUnit = null;
              _draggingFromBoard = false;
              _hoverHex = null;
              _dragPointer = null;
            }),
            feedback: Material(
              color: Colors.transparent,
              child: Opacity(
                opacity: 0.92,
                child: PixelUnitIcon(champion: champ, size: 48),
              ),
            ),
            child: content,
          );
        }

        return GestureDetector(
          onTap: () {
            setState(() => _gamepadActive = false);
            _onBenchTap(index);
          },
          child: content,
        );
      },
    );
  }

  // ==========================================================
  // Bottom TFT Shop Bar (Buy XP & Reroll on LEFT, Gold & CHIẾN! on RIGHT)
  // ==========================================================
  Widget _buildShopBar() {
    final h = gc.human;
    final xpNeed = ShopManager.xpNeededFor(h.level);
    final odds =
        ShopManager.shopOddsByLevel[h.level.clamp(1, PlayerState.maxLevel)]!;
    final sellVal = _draggingUnit != null
        ? ShopManager.sellValue(_draggingUnit!, gc.set)
        : 0;
    final isMaxLv = h.level >= PlayerState.maxLevel;
    final canBuyXp = !isMaxLv && h.gold >= 4;
    final hasFreeRoll = h.freeRerolls > 0;
    final canReroll = hasFreeRoll || h.gold >= 2;

    return Container(
      height: 100,
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 4),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A253A), Color(0xFF111827), Color(0xFF0A0F1A)],
          stops: [0.0, 0.35, 1.0],
        ),
        border: Border(
          top: BorderSide(color: PixelTheme.gold, width: 1.8),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0xAA000000),
            offset: Offset(0, -3),
            blurRadius: 8,
          ),
        ],
      ),
      child: Row(
        children: [
          // Left Column: Lv/XP progress bar + BOTH Mua XP & Đổi Shop big & clearly separated!
          SizedBox(
            width: 192,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 18,
                  child: Row(
                    children: [
                      Text(
                        'Lv.${h.level}',
                        style: const TextStyle(
                          color: PixelTheme.cyan,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Container(
                          height: 8,
                          decoration: PixelTheme.recessed25D(radius: 4, borderWidth: 0.9),
                          clipBehavior: Clip.antiAlias,
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: isMaxLv ? 1.0 : (h.xp / xpNeed).clamp(0.0, 1.0),
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Color(0xFFBAE6FD), Color(0xFF38BDF8), Color(0xFF0369A1)],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isMaxLv ? 'MAX' : '${h.xp}/$xpNeed',
                        style: const TextStyle(
                          color: PixelTheme.textMuted,
                          fontSize: 9.2,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 5),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _Tactile25DShopButton(
                          key: const Key('btn_buy_xp'),
                          icon: Icons.upgrade_rounded,
                          title: isMaxLv ? 'MAX LV' : 'Mua XP',
                          costText: isMaxLv ? 'Cấp 10' : '4g',
                          enabled: canBuyXp,
                          topColor: const Color(0xFF3B82F6),
                          bottomColor: const Color(0xFF1E3A8A),
                          borderColor: const Color(0xFF93C5FD),
                          onTap: isMaxLv ? null : gc.buyXp,
                        ),
                      ),
                      SizedBox(
                        width: 14,
                        child: Center(
                          child: Container(
                            width: 1.5,
                            height: 44,
                            decoration: BoxDecoration(
                              color: PixelTheme.border,
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: _Tactile25DShopButton(
                          key: const Key('btn_reroll_shop'),
                          icon: Icons.refresh_rounded,
                          title: 'Đổi Shop',
                          costText: hasFreeRoll ? 'FREE (${h.freeRerolls})' : '2g',
                          enabled: canReroll,
                          topColor: hasFreeRoll
                              ? const Color(0xFF22C55E)
                              : const Color(0xFFF59E0B),
                          bottomColor: hasFreeRoll
                              ? const Color(0xFF14532D)
                              : const Color(0xFF92400E),
                          borderColor: hasFreeRoll
                              ? const Color(0xFF86EFAC)
                              : const Color(0xFFFDE047),
                          onTap: gc.rerollShop,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // Center: 5 Large TFT Champion Cards (or Drop-to-Sell Zone)
          Expanded(
            child: _draggingUnit != null
                ? DragTarget<Object>(
                    onAcceptWithDetails: (d) {
                      if (d.data is UnitInstance) {
                        gc.sellUnit(d.data as UnitInstance);
                      }
                      setState(() {
                        _draggingUnit = null;
                        _draggingFromBoard = false;
                        _dragGlobalPos = null;
                        _hoverSellZone = false;
                        _hoverBenchIndex = null;
                      });
                    },
                    builder: (_, cand, _) => Container(
                      key: _sellZoneKey,
                      margin: const EdgeInsets.only(bottom: 3.5),
                      alignment: Alignment.center,
                      decoration: PixelTheme.raised25D(
                        base: (_hoverSellZone || cand.isNotEmpty)
                            ? const Color(0xFFEF4444)
                            : const Color(0xFF991B1B),
                        borderColor: const Color(0xFFFCA5A5),
                        radius: 8,
                        borderWidth: (_hoverSellZone || cand.isNotEmpty) ? 3.0 : 2.2,
                        depth: 3.5,
                        glowColor: PixelTheme.red,
                      ),
                      child: Text(
                        'THẢ ĐỂ BÁN (+${sellVal}g)',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ),
                  )
                : Column(
                    children: [
                      SizedBox(
                        height: 14,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            for (int i = 0; i < 5; i++)
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 5),
                                child: Text(
                                  '${odds[i]}%',
                                  style: TextStyle(
                                    color: PixelTheme.costColor(i + 1),
                                    fontSize: 9.2,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Row(
                          children: [
                            for (int i = 0; i < 5; i++)
                              Expanded(child: _buildShopCard(i, h.shop[i])),
                          ],
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(width: 5),
          // Right Column: Gold + Lock + Big CHIẾN! button
          SizedBox(
            width: 96,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 26,
                  child: Row(
                    children: [
                      Expanded(
                        child: Container(
                          height: 24,
                          margin: const EdgeInsets.only(right: 4),
                          decoration: PixelTheme.recessed25D(
                            borderColor: PixelTheme.gold.withValues(alpha: 0.55),
                            radius: 6,
                            borderWidth: 1.0,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.monetization_on,
                                  color: PixelTheme.gold, size: 13),
                              const SizedBox(width: 2),
                              Text(
                                '${h.gold}',
                                style: const TextStyle(
                                  color: PixelTheme.gold,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(width: 2),
                              Text(
                                '+${h.currentInterest}',
                                style: const TextStyle(
                                  color: PixelTheme.green,
                                  fontSize: 9.2,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: gc.toggleShopLock,
                        child: Container(
                          width: 28,
                          height: 24,
                          margin: const EdgeInsets.only(bottom: 2),
                          alignment: Alignment.center,
                          decoration: PixelTheme.raised25D(
                            base: h.shopLocked
                                ? const Color(0xFF0E4563)
                                : PixelTheme.panelLight,
                            borderColor: h.shopLocked
                                ? PixelTheme.cyan
                                : PixelTheme.border,
                            radius: 6,
                            borderWidth: 1.2,
                            depth: 2.0,
                          ),
                          child: Icon(
                            h.shopLocked ? Icons.lock : Icons.lock_open,
                            size: 14,
                            color: h.shopLocked
                                ? PixelTheme.cyan
                                : PixelTheme.textMuted,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: PixelButton(
                    key: const Key('btn_start_combat'),
                    label: gc.match.phase == MatchPhase.combat
                        ? 'ĐANG ĐÁNH'
                        : 'CHIẾN!',
                    icon: gc.match.phase == MatchPhase.combat
                        ? Icons.hourglass_top
                        : Icons.sports_mma,
                    fontSize: gc.match.phase == MatchPhase.combat ? 9.5 : 12.0,
                    color: gc.match.phase == MatchPhase.combat
                        ? PixelTheme.border
                        : PixelTheme.green,
                    textColor: gc.match.phase == MatchPhase.combat
                        ? PixelTheme.textMuted
                        : Colors.black,
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    onPressed: gc.match.phase == MatchPhase.planning
                        ? gc.startCombatNow
                        : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShopCard(int index, ShopSlot slot) {
    final isCursor =
        _gamepadActive && _focusZone == FocusZone.shop && _shopCursor == index;
    if (slot.isEmpty) {
      return Container(
        margin: const EdgeInsets.fromLTRB(2.5, 0, 2.5, 3.5),
        decoration: PixelTheme.recessed25D(
          base: const Color(0x99070B14),
          borderColor: isCursor ? PixelTheme.gold : PixelTheme.border.withValues(alpha: 0.7),
          radius: 7,
          borderWidth: isCursor ? 2 : 1,
        ),
        child: const Center(
          child: Text(
            'ĐÃ MUA',
            style: TextStyle(color: Colors.white24, fontSize: 10, fontWeight: FontWeight.w800),
          ),
        ),
      );
    }

    final champ = gc.set.getChampion(slot.championId!);
    if (champ == null) return const SizedBox.shrink();
    final canAfford = gc.human.gold >= slot.cost;
    final mergeStar = ShopManager.predictedMergeStar(gc.human, slot);

    return ChampionShopCard(
      champion: champ,
      set: gc.set,
      cost: slot.cost,
      canAfford: canAfford,
      isFocused: isCursor,
      isChosen: slot.isChosen,
      bonusTraitId: slot.bonusTraitId,
      mergeStar: mergeStar,
      onTap: () => gc.buyShopSlot(index),
      onLongPress: () => showChampionDetailDialog(
        context: context,
        set: gc.set,
        champion: champ,
        readOnly: true,
        onTraitTap: (t) => _openTraitDetail(t),
      ),
    );
  }

  // ==========================================================
  // Seasonal Event Overlays & Game Over
  // ==========================================================
  Widget _buildPortalOverlay() {
    final ids = gc.match.offeredPortalIds;
    return _ModalBackdrop(
      title: 'CỔNG DỊCH CHUYỂN HEXTECH (MÙA 6)',
      subtitle: 'Chọn 1 luật chơi đặc biệt trước khi vào Vòng Đi Chợ 1-1',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < ids.length; i++)
            if (AugmentsData.portalById(ids[i]) != null) ...[
              _buildChoiceCard(
                badge: AugmentsData.portalById(ids[i])!.badge,
                title: AugmentsData.portalById(ids[i])!.name,
                desc: AugmentsData.portalById(ids[i])!.description,
                color: Color(AugmentsData.portalById(ids[i])!.colorValue),
                focused: _gamepadActive && _shopCursor == i,
                onTap: () => gc.pickPortal(ids[i]),
              ),
              if (i < ids.length - 1) const SizedBox(width: 10),
            ],
        ],
      ),
    );
  }

  Widget _buildAugmentOverlay() {
    final ids = gc.match.offeredAugmentIds;
    return _ModalBackdrop(
      title: 'LÕI CÔNG NGHỆ • VÒNG ${gc.match.stageLabel}',
      subtitle: 'Chọn 1 Lõi nâng cấp cho toàn đội',
      footer: PixelButton(
        label: gc.match.augmentRerollUsed
            ? 'Đã hết lượt đổi'
            : 'Đổi 3 Lõi mới (1 lần FREE) [X]',
        color:
            gc.match.augmentRerollUsed ? PixelTheme.border : PixelTheme.cyan,
        textColor:
            gc.match.augmentRerollUsed ? PixelTheme.textMuted : Colors.black,
        onPressed: gc.match.augmentRerollUsed ? null : gc.rerollAugments,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < ids.length; i++)
            if (AugmentsData.byId(ids[i]) != null) ...[
              _buildChoiceCard(
                badge: AugmentsData.byId(ids[i])!
                    .tier
                    .displayName
                    .toUpperCase(),
                title: AugmentsData.byId(ids[i])!.name,
                desc: AugmentsData.byId(ids[i])!.description,
                color: AugmentsData.byId(ids[i])!.tier.color,
                focused: _gamepadActive && _shopCursor == i,
                onTap: () => gc.pickAugment(ids[i]),
              ),
              if (i < ids.length - 1) const SizedBox(width: 10),
            ],
        ],
      ),
    );
  }

  Widget _buildTreasureDragonOverlay() {
    return _ModalBackdrop(
      title: 'ĐỀN RỒNG KHO BÁU • MÙA 7 (${gc.match.stageLabel})',
      subtitle: 'Xoay rương (1g) bao nhiêu lần tùy thích rồi Nhận Tất Cả!',
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          PixelButton(
            label: 'Xoay Rương (1g) [X]',
            color: const Color(0xFFB45309),
            onPressed: gc.rerollTreasureDragon,
          ),
          const SizedBox(width: 12),
          PixelButton(
            label: 'NHẬN TẤT CẢ [A]',
            color: PixelTheme.green,
            textColor: Colors.black,
            onPressed: gc.claimTreasureDragon,
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (final o in gc.match.treasureOffers)
            Container(
              width: 132,
              margin: const EdgeInsets.fromLTRB(5, 0, 5, 4),
              padding: const EdgeInsets.all(10),
              decoration: PixelTheme.raised25D(
                base: PixelTheme.panel,
                borderColor: PixelTheme.green,
                borderWidth: 1.8,
                radius: 10,
                depth: 3.5,
                glowColor: PixelTheme.green,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (o['type'] == 'item' &&
                      ItemsData.byId(o['id'] as String) != null)
                    PixelItemIcon(
                      item: ItemsData.byId(o['id'] as String)!,
                      size: 34,
                    )
                  else if (o['type'] == 'duplicator')
                    Image.asset(
                      'assets/items/duplicator.png',
                      width: 34,
                      height: 34,
                      filterQuality: FilterQuality.none,
                    )
                  else
                    const Icon(Icons.monetization_on,
                        color: PixelTheme.gold, size: 34),
                  const SizedBox(height: 6),
                  Text(
                    o['label'] as String,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: PixelTheme.textPrimary,
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeartsteelOverlay() {
    final hearts = gc.human.heartsteelHearts;
    final estGold = (hearts ~/ 4).clamp(6, 55);
    return _ModalBackdrop(
      title: 'NỔ HŨ HEARTSTEEL • MÙA 10!',
      subtitle: 'Bạn đang tích lũy $hearts Trái Tim ♥',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildChoiceCard(
            badge: 'AN TOÀN',
            title: 'Nhận Thưởng Ngay',
            desc:
                'Đổi $hearts ♥ lấy ~${estGold}g Vàng${hearts >= 35 ? ' + Trang bị lớn!' : '!'}',
            color: PixelTheme.green,
            focused: false,
            onTap: () => gc.resolveHeartsteelCashout(cashout: true),
          ),
          const SizedBox(width: 14),
          _buildChoiceCard(
            badge: 'MẠO HIỂM',
            title: 'Cược Gấp Đôi!',
            desc:
                'Giữ lại $hearts ♥ và nhân 2× Trái Tim kiếm được trong 4 vòng tới!',
            color: const Color(0xFFEC4899),
            focused: false,
            onTap: () => gc.resolveHeartsteelCashout(cashout: false),
          ),
        ],
      ),
    );
  }

  Widget _buildChoiceCard({
    required String badge,
    required String title,
    required String desc,
    required Color color,
    required bool focused,
    required VoidCallback onTap,
  }) {
    final borderCol = focused ? PixelTheme.gold : color;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 184,
        height: 158,
        margin: const EdgeInsets.only(bottom: 4.5),
        padding: const EdgeInsets.all(12),
        decoration: PixelTheme.raised25D(
          base: PixelTheme.panel,
          borderColor: borderCol,
          borderWidth: focused ? 3.0 : 2.0,
          radius: 10,
          depth: 4.2,
          glowColor: borderCol,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: PixelTheme.recessed25D(
                base: color.withValues(alpha: 0.22),
                borderColor: color.withValues(alpha: 0.65),
                radius: 4,
                borderWidth: 0.9,
              ),
              child: Text(
                badge,
                style: TextStyle(
                  color: color,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: PixelTheme.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              desc,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: PixelTheme.textMuted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    final rank = gc.match.rankOf(gc.human.id);
    final isWin = rank <= 4;
    final accent = rank == 1
        ? PixelTheme.gold
        : (isWin ? PixelTheme.green : PixelTheme.red);
    return Container(
      color: const Color(0xDD060912),
      alignment: Alignment.center,
      child: Container(
        width: 440,
        padding: const EdgeInsets.all(16),
        decoration: PixelTheme.raised25D(
          base: PixelTheme.panel,
          borderColor: accent,
          borderWidth: 2.2,
          radius: 12,
          depth: 5.5,
          glowColor: accent,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              rank == 1 ? 'QUÁN QUÂN • HẠNG 1!' : 'KẾT THÚC • HẠNG #$rank',
              style: TextStyle(
                color: accent,
                fontSize: 21,
                fontWeight: FontWeight.w900,
                shadows: const [Shadow(color: Colors.black, offset: Offset(0, 2), blurRadius: 3)],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${gc.set.name} • Độ khó: ${gc.match.difficulty.displayName} • Vòng ${gc.match.stageLabel}',
              style: const TextStyle(color: PixelTheme.textMuted, fontSize: 11),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 132,
              child: ListView(
                children: [
                  for (final p in gc.match.rankedPlayers)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          Text(
                            '#${gc.match.rankOf(p.id)}',
                            style: TextStyle(
                              color: p.isHuman
                                  ? PixelTheme.gold
                                  : PixelTheme.textMuted,
                              fontWeight: FontWeight.w900,
                              fontSize: 11.5,
                            ),
                          ),
                          const SizedBox(width: 6),
                          PixelTacticianIcon(tacticianId: p.tacticianId, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              p.name,
                              style: TextStyle(
                                color: p.isHuman
                                    ? PixelTheme.gold
                                    : PixelTheme.textPrimary,
                                fontWeight: p.isHuman
                                    ? FontWeight.w900
                                    : FontWeight.normal,
                                fontSize: 12,
                              ),
                            ),
                          ),
                          Text(
                            '${p.hp} HP',
                            style: const TextStyle(
                              color: PixelTheme.textMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PixelButton(
                  label: 'Chơi lại',
                  color: PixelTheme.gold,
                  textColor: Colors.black,
                  icon: Icons.replay,
                  onPressed: () {
                    final next = GameController.newMatch(
                      gc.set,
                      difficulty: gc.match.difficulty,
                      tacticianId: gc.human.tacticianId,
                    );
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => GameScreen(controller: next),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 10),
                PixelButton(
                  label: 'Về màn hình chính',
                  icon: Icons.home,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Tactile25DShopButton extends StatefulWidget {
  final IconData icon;
  final String title;
  final String costText;
  final bool enabled;
  final Color topColor;
  final Color bottomColor;
  final Color borderColor;
  final VoidCallback? onTap;

  const _Tactile25DShopButton({
    super.key,
    required this.icon,
    required this.title,
    required this.costText,
    required this.enabled,
    required this.topColor,
    required this.bottomColor,
    required this.borderColor,
    required this.onTap,
  });

  @override
  State<_Tactile25DShopButton> createState() => _Tactile25DShopButtonState();
}

class _Tactile25DShopButtonState extends State<_Tactile25DShopButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && widget.onTap != null;
    final lipDepth = enabled ? (_pressed ? 1.2 : 3.5) : 1.5;
    final pressOffset = enabled && _pressed ? 2.0 : 0.0;
    final lipColor = Color.lerp(widget.bottomColor, Colors.black, 0.52)!;

    return Opacity(
      opacity: widget.enabled ? 1.0 : 0.48,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _pressed = false);
                widget.onTap?.call();
              }
            : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 60),
          curve: Curves.easeOut,
          margin: const EdgeInsets.only(bottom: 3.5),
          transform: Matrix4.translationValues(0, pressOffset, 0),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [widget.topColor, widget.bottomColor],
            ),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: widget.enabled ? widget.borderColor : PixelTheme.border,
              width: widget.enabled ? 1.7 : 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: lipColor,
                offset: Offset(0, lipDepth),
                blurRadius: 0,
              ),
              if (widget.enabled)
                BoxShadow(
                  color: const Color(0x88000000),
                  offset: Offset(0, lipDepth + 2.5),
                  blurRadius: 6,
                ),
            ],
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Crisp top glass specular sheen
              Positioned(
                top: 1.5,
                left: 8,
                right: 8,
                child: IgnorePointer(
                  child: Container(
                    height: 1.8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(1),
                      color: const Color(0x55FFFFFF),
                    ),
                  ),
                ),
              ),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(widget.icon, size: 19, color: Colors.white),
                  const SizedBox(height: 1),
                  Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.6,
                      fontWeight: FontWeight.w900,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: PixelTheme.recessed25D(
                      base: const Color(0x88000000),
                      borderColor: const Color(0x33FFFFFF),
                      radius: 6,
                      borderWidth: 0.7,
                    ),
                    child: Text(
                      widget.costText,
                      maxLines: 1,
                      style: const TextStyle(
                        color: PixelTheme.gold,
                        fontSize: 9.0,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModalBackdrop extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;
  final Widget? footer;

  const _ModalBackdrop({
    required this.title,
    required this.subtitle,
    required this.child,
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xD9050811),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: PixelTheme.gold,
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
              shadows: [Shadow(color: Colors.black, offset: Offset(0, 2), blurRadius: 3)],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: const TextStyle(color: PixelTheme.textMuted, fontSize: 11.5),
          ),
          const SizedBox(height: 12),
          child,
          if (footer != null) ...[
            const SizedBox(height: 12),
            footer!,
          ],
        ],
      ),
    );
  }
}
