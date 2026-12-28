import 'dart:math' as math;
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import '../data/augments_data.dart';
import '../data/charms_wisps_data.dart';
import '../data/items_data.dart';
import '../engine/game_controller.dart';
import '../engine/hex_grid.dart';
import '../engine/shop_manager.dart';
import '../engine/synergy_calculator.dart';
import '../engine/trait_mechanics.dart';
import '../input/gamepad_handler.dart';
import '../models/augment.dart';
import '../models/combat_state.dart';
import '../models/item.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';
import '../rendering/board_painter.dart';
import '../rendering/carousel_painter.dart';
import 'match_history_screen.dart';
import '../widgets/game/augment_bar.dart';
import '../widgets/game/board_camera.dart';
import '../widgets/game/champion_card.dart';
import '../widgets/game/right_player_rail.dart';
import '../widgets/game/seasonal_overlays.dart';
import '../widgets/game/tft_corner_controls.dart';
import '../widgets/game/tft_shop_overlay.dart';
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
  final ValueNotifier<double> _animNotifier = ValueNotifier<double>(0.0);
  int _lastTimerSec = -1;
  bool _shopExpanded = true;
  late MatchPhase _lastPhase;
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
  final GlobalKey _sellZoneLeftKey = GlobalKey();
  final GlobalKey _sellZoneRightKey = GlobalKey();

  UnitInstance? _draggingUnit;
  bool _draggingFromBoard = false;
  Offset? _boardPointerDownLocal;
  Offset? _dragGlobalPos;
  int? _hoverBenchIndex;
  bool _hoverSellZone = false;
  HexCoord? _hoverHex;
  String? _hoverItemUnitId;
  Offset? _dragPointer; // in board space
  Size _boardSize = Size.zero;
  LeftRailTab _leftTab = LeftRailTab.traits;
  RightDrawerMode _rightDrawer = RightDrawerMode.none;

  GameController get gc => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastPhase = gc.match.phase;
    _shopExpanded = gc.match.phase == MatchPhase.planning;
    gc.addListener(_onChanged);
    _ticker = createTicker((elapsed) {
      final dt = _lastElapsed == Duration.zero
          ? 0.016
          : (elapsed - _lastElapsed).inMicroseconds / 1e6;
      _lastElapsed = elapsed;
      _animTime += dt.clamp(0.0, 0.05);
      gc.stepFrame(dt);
      // Drive ONLY BoardPainter / CarouselPainter repaints without rebuilding the whole widget tree.
      _animNotifier.value = _animTime;
      if (gc.match.phase == MatchPhase.planning &&
          gc.autoTimerEnabled &&
          mounted) {
        final sec = gc.planningTimer.ceil();
        if (sec != _lastTimerSec) {
          _lastTimerSec = sec;
          setState(() {});
        }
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
    _animNotifier.dispose();
    gc.removeListener(_onChanged);
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    if (gc.match.phase != _lastPhase) {
      _lastPhase = gc.match.phase;
      if (gc.match.phase == MatchPhase.combat) {
        _shopExpanded = false;
      } else if (gc.match.phase == MatchPhase.planning) {
        _shopExpanded = true;
      }
    }
    setState(() {});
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
        _shopExpanded = true;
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
            _leftTab = LeftRailTab.items;
          }
          gc.showToast('Khu vực: ${_zoneLabel(_focusZone)}');
        }
      case GameInputAction.cancel:
        gc.selectUnit(null);
        gc.selectItem(null);
        gc.setScout(null);
        _leftTab = LeftRailTab.traits;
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
            _shopExpanded = true;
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

  (double, double) _boardInsets(Size size) {
    if (size.width <= 0) return (0.0, 0.0);
    final leftSafe =
        size.width >= 680 ? 112.0 : (size.width * 0.16).clamp(0.0, 112.0);
    final rightSafe =
        size.width >= 680 ? 70.0 : (size.width * 0.11).clamp(0.0, 70.0);
    return (leftSafe, rightSafe);
  }

  (double topSafe, double bottomSafe, double benchH, double benchBottom)
      _boardVerticalMetrics(Size size) {
    final isCompact = size.height < 430;
    final topHudH = isCompact ? 30.0 : 34.0;
    final benchH = isCompact ? 50.0 : 58.0;
    final benchBottom = isCompact ? 26.0 : 34.0;
    return (topHudH + 4.0, benchH + benchBottom + 10.0, benchH, benchBottom);
  }

  HexLayout _boardLayout(Size size) {
    final (leftSafe, rightSafe) = _boardInsets(size);
    final (topSafe, bottomSafe, _, _) = _boardVerticalMetrics(size);
    return HexGrid.computeLayout(
      size,
      leftSafe: leftSafe,
      rightSafe: rightSafe,
      topSafe: topSafe,
      bottomSafe: bottomSafe,
    );
  }

  void _onBoardTap(
    int row,
    int col, {
    Offset? boardPos,
    bool fromGamepad = false,
  }) {
    if (gc.match.phase == MatchPhase.combat && gc.activeCombat != null) {
      if (gc.selectedItemId != null && !gc.isScouting && boardPos != null && _boardSize.width > 0) {
        final layout = _boardLayout(_boardSize);
        final ownedTarget = _findPlayerUnitAtBoardPos(boardPos, layout);
        if (ownedTarget != null) {
          gc.applyBagItemOnUnit(ownedTarget, gc.selectedItemId!);
        }
        gc.selectItem(null);
        return;
      }
      if (boardPos != null && _boardSize.width > 0) {
        final layout = _boardLayout(_boardSize);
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

  /// Resolves a board-space pointer position to an owned player unit during
  /// BOTH planning and combat, checking both hex center and raised sprite torso.
  UnitInstance? _findPlayerUnitAtBoardPos(Offset boardPos, HexLayout layout) {
    if (gc.match.phase == MatchPhase.combat && gc.activeCombat != null) {
      CombatUnit? bestLive;
      double bestDist = double.infinity;
      for (final u in gc.activeCombat!.units) {
        if (!u.alive || u.team != 0 || !u.uid.startsWith('0_')) continue;
        final sc = layout.perspectiveScaleAt(u.visualRow);
        final c = layout.centerOfFloat(u.visualRow, u.visualCol);
        final spriteC = c + Offset(0, -layout.radius * sc * 0.36);
        final d = math.min((boardPos - c).distance, (boardPos - spriteC).distance);
        final threshold = layout.radius * sc * 1.35;
        if (d <= threshold && d < bestDist) {
          bestDist = d;
          bestLive = u;
        }
      }
      if (bestLive != null) {
        return gc.human.findUnitById(bestLive.uid.substring(2));
      }
      return null;
    }

    // Planning: check exact hex first
    final hitHex = layout.hitTest(boardPos);
    if (hitHex != null && HexGrid.isPlayerSide(hitHex.row)) {
      final onHex = gc.human.unitAtBoard(hitHex.row, hitHex.col);
      if (onHex != null) return onHex;
    }

    // Fallback: check raised sprite torso/head/HP bar area across all player board units
    UnitInstance? bestUnit;
    double bestDist = double.infinity;
    for (final u in gc.human.boardUnits) {
      final rowD = u.boardRow!.toDouble();
      final colD = u.boardCol!.toDouble();
      final sc = layout.perspectiveScaleAt(rowD);
      final hexCenter = layout.centerOf(rowD, colD);
      final spriteCenter = hexCenter + Offset(0, -layout.radius * sc * 0.42);
      final d = math.min(
        (boardPos - hexCenter).distance,
        (boardPos - spriteCenter).distance,
      );
      final threshold = layout.radius * sc * 1.35;
      if (d <= threshold && d < bestDist) {
        bestDist = d;
        bestUnit = u;
      }
    }
    return bestUnit;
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
    final ownedUnit = (!gc.isScouting &&
            liveUnit.team == 0 &&
            liveUnit.uid.startsWith('0_'))
        ? gc.human.findUnitById(liveUnit.uid.substring(2))
        : null;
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
      unit: ownedUnit,
      liveUnit: liveUnit,
      liveListenable: gc,
      player: liveUnit.team == 0 ? gc.human : null,
      synergies: liveUnit.team == 0 ? gc.viewedSynergies : null,
      spotlightHexes: gc.match.spotlightHexes,
      elementalHexType: gc.match.elementalHexType,
      bagItemIds: gc.human.itemBag,
      collabChampionIds: gc.match.collabChampionIds,
      readOnly: ownedUnit == null,
      canSell: false,
      canModifyItems: false,
      onEquipBagItem: ownedUnit != null
          ? (iid, idx) => gc.applyBagItemOnUnit(ownedUnit, iid, bagIndex: idx)
          : null,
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
    // Touch / Mouse: tap bench unit opens inspector (editable/sellable even during combat!).
    if (targetUnit != null) {
      _showUnitInspector(targetUnit, readOnly: false);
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
    final lockedInCombat =
        gc.match.phase == MatchPhase.combat && unit.isOnBoard;
    final canEdit = !readOnly && !gc.isScouting && !lockedInCombat;
    showChampionDetailDialog(
      context: context,
      set: gc.set,
      champion: champ,
      unit: unit,
      liveListenable: gc,
      player: gc.viewedPlayer,
      synergies: gc.viewedSynergies,
      spotlightHexes: gc.match.spotlightHexes,
      elementalHexType: gc.match.elementalHexType,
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
      onEquipBagItem: (!readOnly && !gc.isScouting)
          ? (iid, idx) => gc.applyBagItemOnUnit(unit, iid, bagIndex: idx)
          : null,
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
  // Official TFT Mobile Full-Viewport Landscape Layout
  // ==========================================================
  void _clearDragState() {
    setState(() {
      _draggingUnit = null;
      _draggingFromBoard = false;
      _boardPointerDownLocal = null;
      _dragGlobalPos = null;
      _hoverBenchIndex = null;
      _hoverSellZone = false;
      _hoverHex = null;
      _hoverItemUnitId = null;
      _dragPointer = null;
    });
  }

  void _handleSellDrop(Object data) {
    if (data is UnitInstance) {
      gc.sellUnit(data);
    }
    _clearDragState();
  }

  @override
  Widget build(BuildContext context) {
    final isCarousel =
        gc.match.phase == MatchPhase.carousel && gc.activeCarousel != null;
    final h = gc.human;
    final xpNeed = ShopManager.xpNeededFor(h.level);
    final isMaxLv = h.level >= PlayerState.maxLevel;
    final canBuyXp = !isMaxLv && h.gold >= 4;
    final hasFreeRoll = h.freeRerolls > 0;
    final canReroll = hasFreeRoll || h.gold >= 2;
    final odds =
        ShopManager.shopOddsByLevel[h.level.clamp(1, PlayerState.maxLevel)]!;
    final sellVal = _draggingUnit != null
        ? ShopManager.sellValue(_draggingUnit!, gc.set)
        : 0;

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: const Color(0xFF04070E),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final screenW = constraints.maxWidth;
              final screenH = constraints.maxHeight;
              final isCompact = screenH < 430;
              final topHudH = isCompact ? 30.0 : 34.0;
              final benchH = isCompact ? 50.0 : 58.0;
              final benchBottomOffset = isCompact ? 26.0 : 34.0;
              final medallionSize = isCompact ? 66.0 : 76.0;
              final sellZoneSize = isCompact ? 96.0 : 114.0;
              final cornerPad = medallionSize + 22.0;

              final enemyPlayer = gc.match.isPvERound
                  ? null
                  : gc.match.findPlayer(gc.match.currentOpponentId ?? '');
              ActiveTrait? hudTrackerTrait;
              TraitTrackerInfo? hudTrackerInfo;
              for (final at in gc.viewedSynergies.traits) {
                if (!at.isActive) continue;
                final info = TraitMechanics.getTraitTrackerInfo(
                  gc.viewedPlayer,
                  gc.set,
                  at.trait,
                  activeTrait: at,
                );
                if (info != null) {
                  hudTrackerTrait = at;
                  hudTrackerInfo = info;
                  break;
                }
              }

              return Stack(
                key: _stackKey,
                children: [
                  // 1. Base Full-Viewport Edge-to-Edge Layer: 2.5D Arena (or Carousel)
                  Positioned.fill(
                    child: isCarousel
                        ? Padding(
                            padding: EdgeInsets.only(top: topHudH),
                            child: RepaintBoundary(
                              child: _buildCarouselArena(),
                            ),
                          )
                        : RepaintBoundary(
                            child: _buildBoardArea(),
                          ),
                  ),

                  // 1b. Raised Floating 9-Slot Bench (positioned cleanly above bottom edge to prevent accidental touches)
                  if (!isCarousel)
                    Positioned(
                      left: cornerPad,
                      right: cornerPad,
                      bottom: benchBottomOffset,
                      height: benchH,
                      child: RepaintBoundary(
                        child: _buildBenchRow(
                          height: benchH,
                          cornerPad: 0,
                        ),
                      ),
                    ),

                  // 2. Ultra-Slim Floating TFT Mobile Top HUD
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: RepaintBoundary(
                      child: TopHud(
                        match: gc.match,
                        set: gc.set,
                        usedSlots: gc.humanUsedSlots,
                        maxSlots: gc.human.maxTeamSlots,
                        gold: h.gold,
                        interest: h.currentInterest,
                        shopExpanded: _shopExpanded,
                        cameraScale: _camera.scale,
                        autoTimerEnabled: gc.autoTimerEnabled,
                        planningTimer: gc.planningTimer,
                        isScouting: gc.isScouting,
                        viewedPlayerName: gc.viewedPlayer.name,
                        heartsteelHearts: gc.human.heartsteelHearts,
                        heartsteelRounds: gc.human.heartsteelRounds,
                        activeTraitTracker: hudTrackerInfo,
                        onTapTraitTracker: hudTrackerTrait == null
                            ? null
                            : () => _openTraitDetail(
                                  hudTrackerTrait!.trait,
                                  activeTrait: hudTrackerTrait,
                                ),
                        isCameraZoomed: !_camera.isDefault,
                        onExitScout: () => gc.setScout(null),
                        onToggleSpeed: gc.toggleSpeed,
                        onToggleShop: () =>
                            setState(() => _shopExpanded = !_shopExpanded),
                        onZoomIn: () => _zoomByFactor(1.25),
                        onZoomOut: () => _zoomByFactor(0.8),
                        onResetCamera: _resetCamera,
                        onOpenGearMenu: _showPauseMenu,
                      ),
                    ),
                  ),

                  if (!isCarousel) ...[
                    // 3. Floating Top-Center Collapsible TFT Shop Overlay + Tier Odds Pill
                    Positioned(
                      top: topHudH + 2,
                      left: 0,
                      right: 0,
                      child: RepaintBoundary(
                        child: TftShopOverlay(
                          expanded: _shopExpanded,
                          screenWidth: screenW,
                          screenHeight: screenH,
                          set: gc.set,
                          human: h,
                          odds: odds,
                          gamepadShopActive:
                              _gamepadActive && _focusZone == FocusZone.shop,
                          shopCursor: _shopCursor,
                          onBuySlot: gc.buyShopSlot,
                          onInspectChampion: (champ) => showChampionDetailDialog(
                            context: context,
                            set: gc.set,
                            champion: champ,
                            readOnly: true,
                            onTraitTap: (t) => _openTraitDetail(t),
                          ),
                          onToggleLock: gc.toggleShopLock,
                        ),
                      ),
                    ),

                    // 4. Merged Left Rail (Traits | Item Shelf drawer + embedded zero-overlap Augment bar)
                    Positioned(
                      top: topHudH + 2,
                      bottom: medallionSize + 20,
                      left: 4,
                      child: RepaintBoundary(
                        child: LeftTftRail(
                          traits: gc.viewedSynergies.traits,
                          onTraitTap: (at) => _openTraitDetail(
                            at.trait,
                            activeTrait: at,
                          ),
                          activeTab: _leftTab,
                          onSelectTab: (tab) => setState(() => _leftTab = tab),
                          set: gc.set,
                          human: gc.human,
                          viewedPlayer: gc.viewedPlayer,
                          opponentPlayer: enemyPlayer,
                          isCombat: gc.match.phase == MatchPhase.combat,
                          isScouting: gc.isScouting,
                          charmOfferBanner: ((gc.set.features.hasCharms ||
                                      gc.set.features.hasWisps) &&
                                  gc.match.phase == MatchPhase.planning &&
                                  gc.human.offeredShopCharmId != null &&
                                  !gc.human.charmBoughtThisRound)
                              ? _buildCompactCharmOfferBanner()
                              : null,
                          selectedItemId: gc.selectedItemId,
                          gamepadItemsActive: _gamepadActive &&
                              _focusZone == FocusZone.items,
                          itemCursor: _itemCursor,
                          onSelectItem: (iid) => gc.selectItem(iid),
                          onItemDragStart: (data) =>
                              setState(() => gc.selectedItemId = data.itemId),
                          onItemDragEnd: () => setState(() {
                            _hoverHex = null;
                            _hoverItemUnitId = null;
                            gc.selectedItemId = null;
                          }),
                          onCombineBagItems: (fromIdx, toIdx) =>
                              gc.combineBagItems(fromIdx, toIdx),
                          onOpenRecipes: () => showItemRecipesDialog(
                            context,
                            set: gc.set,
                          ),
                        ),
                      ),
                    ),

                    // 5. Right Floating Player HP Strip (64dp, with embedded enemy Augment mini-bar at top during combat) + Damage Meter Drawer
                    Positioned(
                      top: topHudH + 2,
                      bottom: benchH + benchBottomOffset + 2,
                      right: 0,
                      child: RepaintBoundary(
                        child: RightPlayerRail(
                          match: gc.match,
                          viewedPlayer: gc.viewedPlayer,
                          enemyPlayer: enemyPlayer,
                          isCombat: gc.match.phase == MatchPhase.combat,
                          damageEntries: gc.activeCombat != null
                              ? gc.activeCombat!.liveDamageMeter
                              : gc.lastDamageMeter,
                          drawerMode: _rightDrawer,
                          onScout: (pid) => gc.setScout(pid),
                          onToggleDrawer: (mode) =>
                              setState(() => _rightDrawer = mode),
                        ),
                      ),
                    ),

                    // 6. Corner Circular Medallions (Buy XP bottom-left, circular CHIẾN! bottom-right, Reroll above CHIẾN!) OR Dual Curved Sell Zones
                    if (_draggingUnit == null) ...[
                      Positioned(
                        left: 8,
                        bottom: 6,
                        child: RepaintBoundary(
                          child: TftBuyXpMedallion(
                            key: const Key('btn_buy_xp'),
                            level: h.level,
                            xp: h.xp,
                            xpNeeded: xpNeed,
                            isMaxLevel: isMaxLv,
                            enabled: canBuyXp,
                            size: medallionSize,
                            onTap: isMaxLv ? null : gc.buyXp,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 8,
                        bottom: 6,
                        child: RepaintBoundary(
                          child: TftCombatActionButton(
                            key: const Key('btn_start_combat'),
                            inCombat: gc.match.phase == MatchPhase.combat,
                            size: medallionSize,
                            onTap: gc.match.phase == MatchPhase.planning
                                ? gc.startCombatNow
                                : null,
                          ),
                        ),
                      ),
                      Positioned(
                        right: 8,
                        bottom: medallionSize + 14,
                        child: RepaintBoundary(
                          child: TftRerollMedallion(
                            key: const Key('btn_reroll_shop'),
                            freeRerolls: h.freeRerolls,
                            enabled: canReroll,
                            size: medallionSize,
                            onTap: () {
                              gc.rerollShop();
                              if (!_shopExpanded) {
                                setState(() => _shopExpanded = true);
                              }
                            },
                          ),
                        ),
                      ),
                    ] else ...[
                      Positioned(
                        left: 0,
                        bottom: 0,
                        child: TftCurvedSellZone(
                          key: _sellZoneLeftKey,
                          isLeft: true,
                          sellValue: sellVal,
                          isHovered: _hoverSellZone,
                          size: sellZoneSize,
                          onAcceptData: _handleSellDrop,
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: TftCurvedSellZone(
                          key: _sellZoneRightKey,
                          isLeft: false,
                          sellValue: sellVal,
                          isHovered: _hoverSellZone,
                          size: sellZoneSize,
                          onAcceptData: _handleSellDrop,
                        ),
                      ),
                    ],
                  ],

                  // 7. Round Result Banner / Status Toast
                  if (gc.roundResultBanner != null)
                    Positioned(
                      top: _shopExpanded && !isCarousel
                          ? topHudH + (isCompact ? 114 : 140)
                          : topHudH + 10,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 18, vertical: 6),
                            decoration: PixelTheme.tftPanel(
                              base: gc.roundResultIsWin
                                  ? const Color(0xF00D3B22)
                                  : const Color(0xF04A0E16),
                              borderColor: gc.roundResultIsWin
                                  ? PixelTheme.green
                                  : PixelTheme.red,
                              borderWidth: 1.6,
                              radius: 8,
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
                                fontSize: 13.0,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    )
                  else if (gc.statusToast != null)
                    Positioned(
                      top: _shopExpanded && !isCarousel
                          ? topHudH + (isCompact ? 114 : 140)
                          : topHudH + 10,
                      left: 0,
                      right: 0,
                      child: IgnorePointer(
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 13, vertical: 4.5),
                            decoration: PixelTheme.tftPanel(
                              base: const Color(0xEE0B101B),
                              borderColor: PixelTheme.tftGold,
                              borderWidth: 1.2,
                              radius: 10,
                            ),
                            child: Text(
                              gc.statusToast!,
                              style: const TextStyle(
                                color: PixelTheme.tftGoldBright,
                                fontSize: 11.0,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),

                  // 8. Seasonal Charm / Wisp offer pill (kept cleanly above bench & clear of corners)
                  if ((gc.set.features.hasCharms || gc.set.features.hasWisps) &&
                      gc.match.phase == MatchPhase.planning &&
                      gc.human.offeredShopCharmId != null &&
                      !gc.human.charmBoughtThisRound)
                    Positioned(
                      left: (gc.viewedPlayer.augmentIds.isNotEmpty ||
                              gc.set.features.hasAugments)
                          ? 258
                          : 118,
                      bottom: benchH + benchBottomOffset + 8,
                      child: Builder(builder: (_) {
                        final charm =
                            CharmsWispsData.byId(gc.human.offeredShopCharmId);
                        if (charm == null) return const SizedBox.shrink();
                        final col = Color(charm.colorValue);
                        return InkWell(
                          onTap: gc.buyShopCharm,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 5),
                            decoration: PixelTheme.tftPanel(
                              base: const Color(0xEE0C1320),
                              borderColor: col,
                              borderWidth: 1.4,
                              radius: 8,
                              glowColor: col,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  charm.isWisp ? '🌿' : '🔮',
                                  style: const TextStyle(fontSize: 12.5),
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
                                        fontSize: 9.8,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      charm.description,
                                      style: const TextStyle(
                                        color: PixelTheme.textMuted,
                                        fontSize: 8.2,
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
                  if (gc.match.phase == MatchPhase.gameOver)
                    _buildGameOverOverlay(),
                ],
              );
            },
          ),
        ),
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
                    animNotifier: _animNotifier,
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
    final overSell = _hitTestKey(_sellZoneLeftKey, globalPos) ||
        _hitTestKey(_sellZoneRightKey, globalPos);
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
    if (data is BagItemDragData) return Offset.zero;
    if (data is String) return const Offset(21, 21);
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
        final (leftSafe, rightSafe) = _boardInsets(_boardSize);
        final (topSafe, bottomSafe, benchH, benchBottom) =
            _boardVerticalMetrics(_boardSize);
        final layout = _boardLayout(_boardSize);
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
            if (details.data is BagItemDragData || details.data is String) {
              final target = _findPlayerUnitAtBoardPos(boardLocal, layout);
              final targetHex = (target != null && target.isOnBoard)
                  ? HexCoord(target.boardRow!, target.boardCol!)
                  : hex;
              if (targetHex != _hoverHex ||
                  target?.id != _hoverItemUnitId ||
                  boardLocal != _dragPointer) {
                setState(() {
                  _hoverHex = targetHex;
                  _hoverItemUnitId = target?.id;
                  _dragPointer = boardLocal;
                });
              }
            } else if (hex != _hoverHex || boardLocal != _dragPointer) {
              setState(() {
                _hoverHex = hex;
                _hoverItemUnitId = null;
                _dragPointer = boardLocal;
              });
            }
          },
          onLeave: (_) => setState(() {
            _hoverHex = null;
            _hoverItemUnitId = null;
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
            if (data is UnitInstance) {
              if (hex != null && HexGrid.isPlayerSide(hex.row)) {
                gc.moveUnitToBoard(data, hex.row, hex.col);
              }
            } else if (data is BagItemDragData) {
              final target = _findPlayerUnitAtBoardPos(boardLocal, layout);
              if (target != null) {
                gc.applyBagItemOnUnit(
                  target,
                  data.itemId,
                  bagIndex: data.bagIndex,
                );
              }
              gc.selectedItemId = null;
            } else if (data is String) {
              final target = _findPlayerUnitAtBoardPos(boardLocal, layout);
              if (target != null) {
                gc.applyBagItemOnUnit(target, data);
              }
              gc.selectedItemId = null;
            }
            setState(() {
              _draggingUnit = null;
              _draggingFromBoard = false;
              _dragGlobalPos = null;
              _hoverBenchIndex = null;
              _hoverSellZone = false;
              _hoverHex = null;
              _hoverItemUnitId = null;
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
                // Priority 0: if an item is selected, apply directly to owned unit body (planning OR combat!)
                if (gc.selectedItemId != null && !gc.isScouting) {
                  final target = _findPlayerUnitAtBoardPos(boardPos, layout);
                  if (target != null) {
                    gc.applyBagItemOnUnit(target, gc.selectedItemId!);
                  }
                  gc.selectItem(null);
                  return;
                }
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
                hoverItemUnitId: _hoverItemUnitId,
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
                animNotifier: _animNotifier,
                camera: _camera,
                leftSafe: leftSafe,
                rightSafe: rightSafe,
                topSafe: topSafe,
                bottomSafe: bottomSafe,
                benchHeight: benchH,
                benchBottomMargin: benchBottom,
                benchCornerPad: (_boardSize.height < 430 ? 66.0 : 76.0) + 22.0,
                viewedAugmentIds: gc.viewedPlayer.augmentIds,
                enemyAugmentIds: gc.match.phase == MatchPhase.combat
                    ? (enemy?.augmentIds ?? const [])
                    : const [],
              ),
            ),
          ),
          ),
        );
      },
    );
  }

  // ==========================================================
  // Compact seasonal Charm / Wisp banner embedded in LeftTftRail
  // ==========================================================
  Widget _buildCompactCharmOfferBanner() {
    final charm = CharmsWispsData.byId(gc.human.offeredShopCharmId);
    if (charm == null) return const SizedBox.shrink();
    final col = Color(charm.colorValue);
    return Tooltip(
      message: '${charm.name} (${charm.cost}g): ${charm.description}',
      child: InkWell(
        onTap: gc.buyShopCharm,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3.5),
          decoration: BoxDecoration(
            color: const Color(0xE60C1320),
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: col.withValues(alpha: 0.85), width: 1.0),
          ),
          child: Row(
            children: [
              Text(
                charm.isWisp ? '🌿' : '🔮',
                style: const TextStyle(fontSize: 10.5),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  charm.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: col,
                    fontSize: 8.2,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Text(
                '${charm.cost}g',
                style: const TextStyle(
                  color: PixelTheme.tftGoldBright,
                  fontSize: 8.0,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // Raised TFT 3D 9-Slot Bench sitting cleanly on sculpted stone pedestals
  // ==========================================================
  Widget _buildBenchRow({
    required double height,
    required double cornerPad,
  }) {
    final bench = gc.viewedPlayer;
    return Container(
      key: const Key('raised_bench_row'),
      height: height,
      color: Colors.transparent,
      child: CustomPaint(
        painter: _BenchTray3DPainter(
          primaryColor: gc.set.primaryColor,
          goldTrim: PixelTheme.tftGold,
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(cornerPad + 4, 3, cornerPad + 4, 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < PlayerState.maxBenchSize; i++)
                Expanded(
                  child: _buildBenchSlot(i, bench.unitAtBench(i), height),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBenchSlot(int index, UnitInstance? unit, double benchHeight) {
    final champ = unit != null ? gc.set.getChampion(unit.championId) : null;
    final isSelected = unit != null && unit.id == gc.selectedUnitId;
    final isCursor = _gamepadActive &&
        _focusZone == FocusZone.bench &&
        _benchCursor == index;

    final isBoardHover = _draggingFromBoard && _hoverBenchIndex == index;
    final iconSize = benchHeight >= 56 ? 42.0 : 37.0;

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
        final costCol = champ != null
            ? PixelTheme.tftCostColor(champ.shopTier)
            : Colors.transparent;
        final borderCol = highlighted || isCursor || isSelected
            ? const Color(0xFFFFF3B0)
            : unit?.isChosen == true
                ? const Color(0xFFFBBF24)
                : (champ != null
                    ? costCol.withValues(alpha: 0.72)
                    : Colors.transparent);

        Widget content = Container(
          key: _benchSlotKeys[index],
          margin: const EdgeInsets.symmetric(horizontal: 2.0),
          decoration: BoxDecoration(
            color: highlighted
                ? const Color(0x55FACC15)
                : isSelected
                    ? const Color(0x38FACC15)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
            border: (highlighted || isCursor || isSelected || champ != null)
                ? Border.all(
                    color: borderCol,
                    width: (highlighted || isCursor || isSelected) ? 1.8 : 1.0,
                  )
                : null,
            boxShadow: (highlighted || isSelected)
                ? [
                    BoxShadow(
                      color: PixelTheme.gold.withValues(alpha: 0.40),
                      blurRadius: 7,
                    ),
                  ]
                : null,
          ),
          child: champ != null && unit != null
              ? Stack(
                  alignment: Alignment.center,
                  clipBehavior: Clip.none,
                  children: [
                    // Subtle cost-tier bottom pedestal glow bar
                    Positioned(
                      left: 5,
                      right: 5,
                      bottom: 2,
                      height: 2.5,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: costCol.withValues(alpha: 0.85),
                          borderRadius: BorderRadius.circular(2),
                          boxShadow: [
                            BoxShadow(
                              color: costCol.withValues(alpha: 0.55),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Crisp champion artwork standing directly on the 3D stone pedestal
                    Padding(
                      padding: const EdgeInsets.only(top: 5, bottom: 3),
                      child: PixelUnitIcon(champion: champ, size: iconSize),
                    ),
                    // Floating star level pill cleanly above champion
                    Positioned(
                      top: -2,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 3.5, vertical: 0.5),
                        decoration: BoxDecoration(
                          color: const Color(0xDD070B14),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: unit.starLevel >= 3
                                ? PixelTheme.gold
                                : const Color(0x66FFFFFF),
                            width: 0.6,
                          ),
                        ),
                        child: Text(
                          '★' * unit.starLevel,
                          style: TextStyle(
                            fontSize: 8.0,
                            fontWeight: FontWeight.w900,
                            height: 1.05,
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
                        bottom: 4,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final iid in unit.itemIds.take(3))
                              if (ItemsData.byId(iid) != null)
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 0.5),
                                  child: PixelItemIcon(
                                    item: ItemsData.byId(iid)!,
                                    size: 12,
                                  ),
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
    final picked = gc.human.augmentIds
        .map(AugmentsData.byId)
        .whereType<AugmentDefinition>()
        .toList();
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (picked.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 4,
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Lõi đã chọn:',
                  style: TextStyle(
                    color: PixelTheme.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                for (final p in picked)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
                    decoration: BoxDecoration(
                      color: TftAugmentBar.tierFillColor(p.tier),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: TftAugmentBar.tierPrimaryColor(p.tier),
                        width: 1.0,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          TftAugmentBar.iconForEffect(p.effectType),
                          size: 11.5,
                          color: TftAugmentBar.tierPrimaryColor(p.tier),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          p.name,
                          style: TextStyle(
                            color: TftAugmentBar.tierPrimaryColor(p.tier),
                            fontSize: 9.8,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          Row(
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
    final upd = gc.lastRankUpdate;
    final afterRank = upd?.after;
    final beforeRatio = upd?.before.progressRatio ?? (gc.match.rankLp / gc.match.rankTier.maxLp).clamp(0.0, 1.0);
    final afterRatio = afterRank?.progressRatio ?? beforeRatio;
    final lpDelta = upd?.lpDelta;
    final lpColor = (lpDelta ?? 0) >= 0 ? const Color(0xFF34D399) : const Color(0xFFF87171);

    return Container(
      color: const Color(0xDD060912),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 468, maxHeight: 365),
        child: Container(
          padding: const EdgeInsets.fromLTRB(15, 12, 15, 12),
          decoration: PixelTheme.raised25D(
            base: PixelTheme.panel,
            borderColor: accent,
            borderWidth: 2.2,
            radius: 12,
            depth: 5.5,
            glowColor: accent,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  rank == 1 ? 'QUÁN QUÂN • HẠNG 1!' : 'KẾT THÚC • HẠNG #$rank',
                  style: TextStyle(
                    color: accent,
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                    shadows: const [Shadow(color: Colors.black, offset: Offset(0, 2), blurRadius: 3)],
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${gc.set.name} • ${afterRank?.displayLabel ?? gc.match.rankDisplayShort} • Vòng ${gc.match.stageLabel}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: PixelTheme.textMuted, fontSize: 10.5),
                ),
                const SizedBox(height: 8),
                // Animated Post-Match Rank & LP Bar
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0C1424),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: (afterRank?.tier ?? gc.match.rankTier).borderColor.withValues(alpha: 0.75),
                      width: 1.2,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.military_tech_rounded,
                            color: (afterRank?.tier ?? gc.match.rankTier).color,
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              afterRank?.displayLabel ?? gc.match.rankDisplayShort,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: (afterRank?.tier ?? gc.match.rankTier).color,
                                fontSize: 11.2,
                                fontWeight: FontWeight.w900,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ),
                          if (lpDelta != null)
                            Text(
                              lpDelta >= 0 ? '+$lpDelta LP' : '$lpDelta LP',
                              style: TextStyle(
                                color: lpColor,
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(begin: beforeRatio, end: afterRatio),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        builder: (_, val, _) => ClipRRect(
                          borderRadius: BorderRadius.circular(3.5),
                          child: LinearProgressIndicator(
                            value: val.clamp(0.0, 1.0),
                            minHeight: 7,
                            backgroundColor: const Color(0xFF1E293B),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              (afterRank?.tier ?? gc.match.rankTier).color,
                            ),
                          ),
                        ),
                      ),
                      if (upd != null &&
                          (upd.promotedTier ||
                              upd.promotedDivision ||
                              upd.demotionShieldTriggered ||
                              upd.demotedDivision)) ...[
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                          decoration: BoxDecoration(
                            color: upd.demotionShieldTriggered
                                ? const Color(0x33FDE047)
                                : upd.demotedDivision
                                    ? const Color(0x33EF4444)
                                    : const Color(0x3334D399),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            upd.statusMessage,
                            style: TextStyle(
                              color: upd.demotionShieldTriggered
                                  ? const Color(0xFFFDE047)
                                  : upd.demotedDivision
                                      ? const Color(0xFFFCA5A5)
                                      : const Color(0xFF34D399),
                              fontSize: 9.2,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  height: 112,
                  child: ListView(
                    children: [
                      for (final p in gc.match.rankedPlayers)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 1.5),
                          child: Row(
                            children: [
                              Text(
                                '#${gc.match.rankOf(p.id)}',
                                style: TextStyle(
                                  color: p.isHuman
                                      ? PixelTheme.gold
                                      : PixelTheme.textMuted,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                              const SizedBox(width: 6),
                              PixelTacticianIcon(tacticianId: p.tacticianId, size: 17),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  p.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: p.isHuman
                                        ? PixelTheme.gold
                                        : PixelTheme.textPrimary,
                                    fontWeight: p.isHuman
                                        ? FontWeight.w900
                                        : FontWeight.normal,
                                    fontSize: 11.2,
                                  ),
                                ),
                              ),
                              Text(
                                '${p.hp} HP',
                                style: const TextStyle(
                                  color: PixelTheme.textMuted,
                                  fontSize: 10.8,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  alignment: WrapAlignment.center,
                  children: [
                    PixelButton(
                      label: 'Chơi lại',
                      color: PixelTheme.gold,
                      textColor: Colors.black,
                      icon: Icons.replay,
                      fontSize: 10.5,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      onPressed: () {
                        final nextRank = gc.lastRankUpdate?.after;
                        final next = GameController.newMatch(
                          gc.set,
                          rankTier: nextRank?.tier ?? gc.match.rankTier,
                          rankDivision: nextRank?.division ?? gc.match.rankDivision,
                          rankLp: nextRank?.lp ?? gc.match.rankLp,
                          tacticianId: gc.human.tacticianId,
                        );
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute(
                            builder: (_) => GameScreen(controller: next),
                          ),
                        );
                      },
                    ),
                    PixelButton(
                      label: 'Lịch sử',
                      icon: Icons.history_rounded,
                      color: const Color(0xFF17263C),
                      fontSize: 10.5,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => MatchHistoryScreen(
                              sets: [gc.set],
                              initialSetId: gc.set.id,
                            ),
                          ),
                        );
                      },
                    ),
                    PixelButton(
                      label: 'Về màn hình chính',
                      icon: Icons.home,
                      fontSize: 10.5,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ],
                ),
              ],
            ),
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

/// Sculpted 3D TFT stone bench tray & 9 beveled obsidian pedestals drawn in
/// fixed screen space directly inside [raised_bench_row] so zooming or panning
/// the 3D arena never shifts or misaligns bench champions.
class _BenchTray3DPainter extends CustomPainter {
  final Color primaryColor;
  final Color goldTrim;

  const _BenchTray3DPainter({
    required this.primaryColor,
    required this.goldTrim,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < 90 || size.height < 20) return;
    final accentTone = Color.lerp(primaryColor, const Color(0xFF60A5FA), 0.30)!;
    final cliffMid = Color.lerp(primaryColor, const Color(0xFF1E293B), 0.72)!;
    final cliffDark = const Color(0xFF090D18);

    final apronRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(-4, -3, size.width + 4, size.height + 3),
      const Radius.circular(10),
    );

    // Soft grounded drop shadow separating raised bench from bottom edge
    canvas.drawRRect(
      apronRect.shift(const Offset(0, 6)),
      Paint()
        ..color = const Color(0xAA02040A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );

    // Extruded 3D stone front thickness lip
    final lipRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(-3, 2, size.width + 3, size.height + 8),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      lipRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [cliffMid, const Color(0xFF050811)],
        ).createShader(lipRect.outerRect),
    );

    // Main sculpted dark obsidian stone tray
    canvas.drawRRect(
      apronRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(cliffMid, const Color(0xFF334155), 0.35)!,
            Color.lerp(cliffDark, const Color(0xFF0F172A), 0.65)!,
          ],
        ).createShader(apronRect.outerRect),
    );
    canvas.drawRRect(
      apronRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = goldTrim.withValues(alpha: 0.70),
    );

    // Subtle top molding glow line linking visually to the 3D arena above
    canvas.drawLine(
      const Offset(10, -2.5),
      Offset(size.width - 10, -2.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = Color.lerp(goldTrim, accentTone, 0.30)!.withValues(alpha: 0.55),
    );

    // 9 beveled obsidian pedestals aligned pixel-for-pixel with _buildBenchSlot
    const padX = 4.0;
    const padY = 3.0;
    const slotMarginX = 2.0;
    final innerW = size.width - padX * 2;
    final slotW = innerW / PlayerState.maxBenchSize;
    final sh = size.height - padY * 2;

    for (int i = 0; i < PlayerState.maxBenchSize; i++) {
      final t = (i - 4.0) / 4.0; // -1 (left) .. 0 (center) .. +1 (right)
      final sx = padX + i * slotW + slotMarginX;
      final sw = slotW - slotMarginX * 2;
      const sy = padY;
      final skewTop = -t * 1.8;

      final pedestal = Path()
        ..moveTo(sx + skewTop + 1.2, sy)
        ..lineTo(sx + sw + skewTop - 1.2, sy)
        ..lineTo(sx + sw, sy + sh)
        ..lineTo(sx, sy + sh)
        ..close();

      canvas.drawPath(
        pedestal,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xCC1E293B),
              Color(0xDD0F172A),
              Color(0xEE090E1A),
            ],
          ).createShader(Rect.fromLTWH(sx, sy, sw, sh)),
      );
      canvas.drawPath(
        pedestal,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = goldTrim.withValues(alpha: 0.36),
      );

      // Subtle inner floor oval shadow where the bench champion stands
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(sx + sw * 0.5, sy + sh * 0.72),
          width: math.max(12.0, sw * 0.68),
          height: math.max(6.0, sh * 0.24),
        ),
        Paint()..color = const Color(0x55000000),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BenchTray3DPainter old) =>
      old.primaryColor != primaryColor || old.goldTrim != goldTrim;
}
