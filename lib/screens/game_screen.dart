import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import '../data/augments_data.dart';
import '../data/items_data.dart';
import '../engine/game_controller.dart';
import '../engine/hex_grid.dart';
import '../engine/shop_manager.dart';
import '../engine/synergy_calculator.dart';
import '../input/gamepad_handler.dart';
import '../models/match_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';
import '../rendering/board_painter.dart';
import '../rendering/carousel_painter.dart';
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

  // Touch drag & UI tab state
  UnitInstance? _draggingUnit;
  HexCoord? _hoverHex;
  Offset? _dragPointer;
  Size _boardSize = Size.zero;
  bool _showDamageTab = false;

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

    // D-pad steers Tactician smoothly inside Interactive Carousel!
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
      case GameInputAction.cycleZoneOrSpeed:
        if (gc.match.phase == MatchPhase.combat) {
          gc.toggleSpeed();
        } else {
          final order = FocusZone.values;
          _focusZone = order[(order.indexOf(_focusZone) + 1) % order.length];
          gc.showToast('Khu vực: ${_zoneLabel(_focusZone)}');
        }
      case GameInputAction.cancel:
        gc.selectUnit(null);
        gc.selectItem(null);
        gc.setScout(null);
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
          if (dx > 0) {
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
        _onBoardTap(_cursorRow, _cursorCol);
      case FocusZone.bench:
        _onBenchTap(_benchCursor);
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

  void _onBoardTap(int row, int col, {Offset? localPos}) {
    if (gc.match.phase == MatchPhase.combat || gc.isScouting) {
      final viewed = gc.viewedPlayer.unitAtBoard(row, col);
      if (viewed != null) {
        _showUnitInspector(viewed, readOnly: true);
      } else if (localPos != null && _boardSize.width > 0 && !gc.isScouting) {
        gc.moveHumanTacticianTo(
          localPos.dx / _boardSize.width,
          localPos.dy / _boardSize.height,
        );
      }
      return;
    }

    final targetUnit = gc.human.unitAtBoard(row, col);
    if (gc.selectedItemId != null) {
      if (targetUnit != null) {
        gc.selectUnit(targetUnit.id);
      } else {
        gc.selectItem(null);
      }
      return;
    }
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
    } else if (localPos != null && _boardSize.width > 0) {
      // Walk Tactician freely on empty floor & collect Loot Orbs!
      gc.moveHumanTacticianTo(
        localPos.dx / _boardSize.width,
        localPos.dy / _boardSize.height,
      );
    }
  }

  void _onBenchTap(int index) {
    if (gc.isScouting) return;
    final targetUnit = gc.human.unitAtBench(index);
    if (gc.selectedItemId != null) {
      if (targetUnit != null) {
        gc.selectUnit(targetUnit.id);
      } else {
        gc.selectItem(null);
      }
      return;
    }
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
  }

  // ==========================================================
  // Unit Inspector (Duplicator / Remover / Reforger / Sell)
  // ==========================================================
  void _showUnitInspector(UnitInstance unit, {bool readOnly = false}) {
    final champ = gc.set.getChampion(unit.championId);
    if (champ == null) return;
    final starMult = switch (unit.starLevel) {
      2 => 1.75,
      3 => 3.00,
      _ => 1.0,
    };
    final sellPrice = ShopManager.sellValue(unit, gc.set);

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: PixelTheme.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: PixelTheme.costColor(champ.shopTier), width: 2),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: PixelTheme.bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: PixelTheme.costColor(champ.shopTier), width: 1.8),
                      ),
                      child: PixelUnitIcon(champion: champ, size: 52),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${champ.name} ${'★' * unit.starLevel}${unit.isChosen ? (gc.set.mechanic == SetMechanic.headliner ? ' [SIÊU SAO]' : ' [TINH ANH]') : ''}',
                            style: TextStyle(
                              color: unit.isChosen
                                  ? PixelTheme.gold
                                  : PixelTheme.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (unit.isChosen &&
                              (unit.chosenStatType != null ||
                                  unit.headlinerEffectDesc != null))
                            Text(
                              unit.headlinerEffectDesc ??
                                  'Thưởng Tinh Anh: ${ShopManager.chosenStatLabel(unit.chosenStatType)}',
                              style: const TextStyle(
                                  color: PixelTheme.gold,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold),
                            ),
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 4,
                            children: [
                              for (final tid in SynergyCalculator.effectiveTraitsOf(unit, gc.set))
                                if (gc.set.getTrait(tid) != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: gc.set
                                          .getTrait(tid)!
                                          .color
                                          .withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                    child: Text(
                                      '${gc.set.getTrait(tid)!.name}${unit.bonusTraitId == tid ? ' (+1)' : ''}',
                                      style: TextStyle(
                                        color: gc.set.getTrait(tid)!.color,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(ctx).pop(),
                      icon: const Icon(Icons.close,
                          color: Colors.white70, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Máu: ${(champ.hp * starMult).round()} • SMCK: ${(champ.ad * starMult).round()} • TĐ: ${champ.attackSpeed.toStringAsFixed(2)} • Tầm: ${champ.range} • Mana: ${champ.startMana}/${champ.maxMana}',
                  style: const TextStyle(
                      color: PixelTheme.textMuted, fontSize: 10),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: PixelTheme.bg,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: PixelTheme.border),
                  ),
                  child: Text(
                    'Kỹ năng: ${champ.ability.name}\n${champ.ability.description}',
                    style: const TextStyle(
                        color: PixelTheme.textPrimary, fontSize: 10.5),
                  ),
                ),
                if (unit.itemIds.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final iid in unit.itemIds)
                        if (ItemsData.byId(iid) != null)
                          Chip(
                            backgroundColor: PixelTheme.panelLight,
                            avatar: PixelItemIcon(
                                item: ItemsData.byId(iid)!, size: 18),
                            label: Text(ItemsData.displayNameFor(iid, gc.set),
                                style: const TextStyle(fontSize: 10)),
                            visualDensity: VisualDensity.compact,
                          ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.end,
                  children: [
                    if (!readOnly && gc.human.duplicators > 0)
                      PixelButton(
                        label: 'Nhân Bản (${gc.human.duplicators})',
                        color: PixelTheme.cyan,
                        textColor: Colors.black,
                        fontSize: 9.5,
                        onPressed: () {
                          gc.useDuplicatorOn(unit);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    if (!readOnly &&
                        gc.human.removers > 0 &&
                        unit.itemIds.isNotEmpty)
                      PixelButton(
                        label: 'Gỡ Đồ (${gc.human.removers})',
                        color: PixelTheme.gold,
                        textColor: Colors.black,
                        fontSize: 9.5,
                        onPressed: () {
                          gc.useRemoverOn(unit);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    if (!readOnly &&
                        gc.human.reforgers > 0 &&
                        unit.itemIds.isNotEmpty)
                      PixelButton(
                        label: 'Búa Rèn (${gc.human.reforgers})',
                        color: const Color(0xFFA855F7),
                        textColor: Colors.white,
                        fontSize: 9.5,
                        onPressed: () {
                          gc.useReforgerOn(unit);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    if (!readOnly && gc.match.phase != MatchPhase.combat)
                      PixelButton(
                        label: 'Bán (+${sellPrice}g)',
                        color: PixelTheme.red,
                        icon: Icons.sell,
                        fontSize: 9.5,
                        onPressed: () {
                          gc.sellUnit(unit);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    PixelButton(
                      label: 'Đóng',
                      fontSize: 9.5,
                      onPressed: () => Navigator.of(ctx).pop(),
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

  void _showPauseMenu() {
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Dialog(
          backgroundColor: PixelTheme.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: PixelTheme.gold, width: 1.8),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 330),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'TẠM DỪNG • ${gc.set.name}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: PixelTheme.gold,
                        fontSize: 13,
                        fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 10),
                  PixelButton(
                    label: 'Tiếp tục',
                    icon: Icons.play_arrow,
                    color: PixelTheme.green,
                    textColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                  const SizedBox(height: 6),
                  PixelButton(
                    label: gc.autoTimerEnabled
                        ? 'Hẹn giờ 30s: ĐANG BẬT'
                        : 'Hẹn giờ 30s: TẮT (tự bấm CHIẾN)',
                    icon: Icons.timer_outlined,
                    color: gc.autoTimerEnabled
                        ? PixelTheme.cyan.withValues(alpha: 0.3)
                        : PixelTheme.panelLight,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    fontSize: 10.5,
                    onPressed: () {
                      gc.toggleAutoTimer();
                      setModalState(() {});
                    },
                  ),
                  const SizedBox(height: 6),
                  PixelButton(
                    label: 'Lưu trận offline',
                    icon: Icons.save,
                    color: PixelTheme.cyan,
                    textColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    onPressed: () async {
                      await gc.saveNow();
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                  ),
                  const SizedBox(height: 6),
                  PixelButton(
                    label: 'Bảng ghép trang bị',
                    icon: Icons.auto_fix_high,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      showItemRecipesDialog(context);
                    },
                  ),
                  const SizedBox(height: 6),
                  PixelButton(
                    label: 'Hướng dẫn tay cầm',
                    icon: Icons.gamepad,
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      showControlsDialog(context);
                    },
                  ),
                  const SizedBox(height: 6),
                  PixelButton(
                    label: 'Lưu & Về màn hình chính',
                    icon: Icons.home,
                    color: PixelTheme.red,
                    padding: const EdgeInsets.symmetric(vertical: 8),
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
    );
  }

  // ==========================================================
  // Main Build
  // ==========================================================
  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: Scaffold(
        backgroundColor: PixelTheme.bg,
        body: SafeArea(
          child: Stack(
            children: [
              Column(
                children: [
                  _buildTopBar(),
                  Expanded(
                    child: gc.match.phase == MatchPhase.carousel &&
                            gc.activeCarousel != null
                        ? _buildCarouselArena()
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildLeftColumn(),
                              Expanded(
                                child: Column(
                                  children: [
                                    Expanded(child: _buildBoardArea()),
                                    _buildBenchRow(),
                                  ],
                                ),
                              ),
                              _buildRightPanel(),
                            ],
                          ),
                  ),
                  if (gc.match.phase != MatchPhase.carousel) _buildShopBar(),
                ],
              ),
              if (gc.roundResultBanner != null)
                Positioned(
                  top: 38,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 6),
                        decoration: BoxDecoration(
                          color: gc.roundResultIsWin
                              ? const Color(0xEE0D3B22)
                              : const Color(0xEE4A0E16),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: gc.roundResultIsWin
                                ? PixelTheme.green
                                : PixelTheme.red,
                            width: 2.0,
                          ),
                        ),
                        child: Text(
                          gc.roundResultBanner!,
                          style: TextStyle(
                            color: gc.roundResultIsWin
                                ? const Color(0xFF86EFAC)
                                : const Color(0xFFFCA5A5),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else if (gc.statusToast != null)
                Positioned(
                  top: 38,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xE6111827),
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: PixelTheme.gold, width: 1.4),
                        ),
                        child: Text(
                          gc.statusToast!,
                          style: const TextStyle(
                              color: PixelTheme.gold,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ),
                ),
              if (gc.match.phase == MatchPhase.portalSelect)
                _buildPortalOverlay(),
              if (gc.match.phase == MatchPhase.augmentSelect)
                _buildAugmentOverlay(),
              if (gc.match.phase == MatchPhase.treasureDragon)
                _buildTreasureDragonOverlay(),
              if (gc.match.phase == MatchPhase.heartsteelCashout)
                _buildHeartsteelOverlay(),
              if (gc.match.phase == MatchPhase.gameOver) _buildGameOverOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // Top Bar with Authentic TFT Stage Tracker!
  // ==========================================================
  Widget _buildTopBar() {
    final m = gc.match;
    final oppLabel = m.isCarouselRound
        ? 'Vòng Đi Chợ'
        : m.isPvERound
            ? (m.currentPvEName ?? 'Quái')
            : (m.findPlayer(m.currentOpponentId ?? '')?.name ?? 'Đối thủ');

    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: const BoxDecoration(
        color: PixelTheme.panel,
        border: Border(bottom: BorderSide(color: PixelTheme.border)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: gc.set.primaryColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: gc.set.primaryColor),
            ),
            child: Text(
              gc.set.mechanic.shortBadge,
              style: TextStyle(
                  color: gc.set.primaryColor,
                  fontSize: 8.2,
                  fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            m.stageLabel,
            style: const TextStyle(
                color: PixelTheme.gold,
                fontSize: 12,
                fontWeight: FontWeight.w900),
          ),
          const SizedBox(width: 6),
          // Authentic Stage Tracker pills!
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (int r = 1; r <= m.roundsInStage; r++)
                _buildStagePip(m.stage, r),
            ],
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              m.phase == MatchPhase.combat ? '⚔ $oppLabel' : oppLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: PixelTheme.textMuted,
                  fontSize: 9.5,
                  fontWeight: FontWeight.bold),
            ),
          ),
          if (gc.autoTimerEnabled && m.phase == MatchPhase.planning) ...[
            const SizedBox(width: 5),
            Text(
              '${gc.planningTimer.ceil()}s',
              style: TextStyle(
                color: gc.planningTimer <= 7 ? PixelTheme.red : PixelTheme.cyan,
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
          if (gc.set.mechanic == SetMechanic.headliner &&
              gc.human.heartsteelHearts > 0) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0x44EC4899),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFF472B6)),
              ),
              child: Text(
                '♥${gc.human.heartsteelHearts} (${gc.human.heartsteelRounds}/4)',
                style: const TextStyle(
                    color: Color(0xFFF9A8D4),
                    fontSize: 8.8,
                    fontWeight: FontWeight.w900),
              ),
            ),
          ],
          if (gc.isScouting) ...[
            const SizedBox(width: 5),
            InkWell(
              onTap: () => gc.setScout(null),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: PixelTheme.cyan.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: PixelTheme.cyan),
                ),
                child: Text(
                  'Soi: ${gc.viewedPlayer.name}',
                  style: const TextStyle(
                      color: PixelTheme.cyan,
                      fontSize: 8.5,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
          const Spacer(),
          Text(
            '${gc.humanUsedSlots}/${gc.human.maxTeamSlots}',
            style: TextStyle(
              color: gc.humanUsedSlots < gc.human.maxTeamSlots
                  ? PixelTheme.gold
                  : PixelTheme.green,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 5),
          PixelButton(
            label: '${m.combatSpeed.toInt()}x',
            fontSize: 9.2,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            color: m.combatSpeed > 1
                ? PixelTheme.gold.withValues(alpha: 0.25)
                : PixelTheme.panelLight,
            textColor:
                m.combatSpeed > 1 ? PixelTheme.gold : PixelTheme.textPrimary,
            onPressed: gc.toggleSpeed,
          ),
          const SizedBox(width: 4),
          PixelButton(
            label: 'Đồ',
            icon: Icons.auto_fix_high,
            fontSize: 9.0,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            onPressed: () => showItemRecipesDialog(context),
          ),
          const SizedBox(width: 4),
          PixelButton(
            label: 'Menu',
            icon: Icons.pause,
            fontSize: 9.0,
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            onPressed: _showPauseMenu,
          ),
        ],
      ),
    );
  }

  Widget _buildStagePip(int stage, int r) {
    final isCurrent = r == gc.match.round;
    final key = '$stage-$r';
    final res = gc.match.stageResults[key];
    final isCarousel = (stage == 1 && r == 1) || (stage >= 2 && r == 4);
    final isPvE = (stage == 1 && r >= 2) || (stage >= 2 && r == 7);

    Color bg = PixelTheme.bg;
    if (res == 'W') bg = const Color(0xFF15803D);
    if (res == 'L') bg = const Color(0xFFB91C1C);
    if (isCurrent) bg = PixelTheme.gold.withValues(alpha: 0.28);

    final glyph = isCarousel
        ? '◎'
        : isPvE
            ? '☠'
            : (res ?? '⚔');

    return Container(
      width: 17,
      height: 17,
      margin: const EdgeInsets.symmetric(horizontal: 1),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: isCurrent ? PixelTheme.gold : PixelTheme.border,
          width: isCurrent ? 1.6 : 0.8,
        ),
      ),
      child: Text(
        glyph,
        style: TextStyle(
          color: isCurrent
              ? PixelTheme.gold
              : res != null
                  ? Colors.white
                  : PixelTheme.textMuted,
          fontSize: 8.5,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  // ==========================================================
  // Interactive Rotating Carousel Arena!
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
                  gc.setCarouselTarget(nx, ny);
                },
                onPanUpdate: (d) {
                  final nx = (d.localPosition.dx / c.maxWidth).clamp(0.05, 0.95);
                  final ny = (d.localPosition.dy / c.maxHeight).clamp(0.05, 0.95);
                  gc.setCarouselTarget(nx, ny);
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
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xDD0A0E17),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: PixelTheme.gold, width: 1.4),
                ),
                child: Text(
                  human == null || human.hasPicked
                      ? 'VÒNG ĐI CHỢ ${gc.match.stageLabel} • Đang hoàn tất...'
                      : !human.released
                          ? 'VÒNG ĐI CHỢ ${gc.match.stageLabel} • Mở lồng sau ${rem}s (máu thấp ra trước!)'
                          : 'CHẠY VÀO TƯỚNG ĐANG XOAY ĐỂ NHẶT! (Chạm sàn / D-Pad)',
                  style: const TextStyle(
                    color: PixelTheme.gold,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const Spacer(),
              PixelButton(
                label: 'Chọn nhanh',
                color: PixelTheme.panel,
                fontSize: 9.5,
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                onPressed: gc.finishCarouselNow,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // Left Column: Synergies + Docked TFT Item Bench!
  // ==========================================================
  Widget _buildLeftColumn() {
    final syn = gc.viewedSynergies.traits;
    return Container(
      width: 112,
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: PixelTheme.panel,
        border: Border(right: BorderSide(color: PixelTheme.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'TỘC / HỆ',
            textAlign: TextAlign.center,
            style: TextStyle(
                color: PixelTheme.textMuted,
                fontSize: 8.5,
                fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 3),
          Expanded(
            flex: 6,
            child: syn.isEmpty
                ? const Center(
                    child: Text('Đặt tướng lên\nbàn cờ',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: PixelTheme.textMuted, fontSize: 8.5)),
                  )
                : ListView.separated(
                    itemCount: syn.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 2.5),
                    itemBuilder: (_, idx) => _buildTraitBadge(syn[idx]),
                  ),
          ),
          const Divider(color: PixelTheme.border, height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('KỆ ĐỒ',
                  style: TextStyle(
                      color: PixelTheme.textMuted,
                      fontSize: 8.2,
                      fontWeight: FontWeight.w900)),
              if (gc.human.duplicators > 0)
                Text(' D${gc.human.duplicators}',
                    style: const TextStyle(
                        color: PixelTheme.cyan,
                        fontSize: 8,
                        fontWeight: FontWeight.w900)),
              if (gc.human.removers > 0)
                Text(' G${gc.human.removers}',
                    style: const TextStyle(
                        color: PixelTheme.gold,
                        fontSize: 8,
                        fontWeight: FontWeight.w900)),
              if (gc.human.reforgers > 0)
                Text(' R${gc.human.reforgers}',
                    style: const TextStyle(
                        color: Color(0xFFC084FC),
                        fontSize: 8,
                        fontWeight: FontWeight.w900)),
            ],
          ),
          const SizedBox(height: 2),
          Expanded(
            flex: 3,
            child: gc.human.itemBag.isEmpty
                ? const Center(
                    child: Text('Trống',
                        style: TextStyle(color: Colors.white24, fontSize: 8.5)))
                : GridView.builder(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 2.5,
                      crossAxisSpacing: 2.5,
                    ),
                    itemCount: gc.human.itemBag.length,
                    itemBuilder: (_, idx) {
                      final iid = gc.human.itemBag[idx];
                      final item = ItemsData.byId(iid);
                      if (item == null) return const SizedBox.shrink();
                      final isSel = gc.selectedItemId == iid ||
                          (_gamepadActive &&
                              _focusZone == FocusZone.items &&
                              _itemCursor == idx);
                      final tile = Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isSel
                              ? PixelTheme.green.withValues(alpha: 0.28)
                              : PixelTheme.bg,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: isSel ? PixelTheme.green : PixelTheme.border,
                            width: isSel ? 1.8 : 1,
                          ),
                        ),
                        child: PixelItemIcon(item: item, size: 22),
                      );
                      return Draggable<String>(
                        data: iid,
                        feedback: Material(
                          color: Colors.transparent,
                          child: Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: PixelTheme.panel,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: PixelTheme.gold, width: 1.8),
                            ),
                            child: PixelItemIcon(item: item, size: 28),
                          ),
                        ),
                        onDragStarted: () => setState(() => gc.selectedItemId = iid),
                        onDragEnd: (_) => setState(() => _hoverHex = null),
                        child: InkWell(
                          onTap: () => gc.selectItem(iid),
                          child: tile,
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildTraitBadge(ActiveTrait at) {
    final active = at.isActive;
    final tierColor = switch (at.activeTier?.tier) {
      'prismatic' => const Color(0xFFC084FC),
      'gold' => const Color(0xFFFACC15),
      'silver' => const Color(0xFFCBD5E1),
      'bronze' => const Color(0xFFD97706),
      _ => PixelTheme.textMuted,
    };

    return InkWell(
      onTap: () => _showTraitInfo(at.trait),
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 2.5),
        decoration: BoxDecoration(
          color: active ? tierColor.withValues(alpha: 0.16) : PixelTheme.bg,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
              color: active ? tierColor : PixelTheme.border,
              width: active ? 1.2 : 0.7),
        ),
        child: Row(
          children: [
            Container(
              width: 15,
              height: 15,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? tierColor : PixelTheme.panelLight,
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                '${at.count}',
                style: TextStyle(
                    color: active ? Colors.black : PixelTheme.textMuted,
                    fontSize: 8.8,
                    fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(width: 3.5),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    at.trait.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: active
                            ? PixelTheme.textPrimary
                            : PixelTheme.textMuted,
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800),
                  ),
                  Text(
                    at.trait.tiers.map((t) => '${t.count}').join('/'),
                    style: const TextStyle(
                        color: PixelTheme.textMuted, fontSize: 7.0),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showTraitInfo(TraitDefinition trait) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: PixelTheme.panel,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: trait.color, width: 1.5)),
        title: Text(
          '${trait.name}${trait.teamWide ? ' (Toàn đội)' : ''}',
          style: TextStyle(
              color: trait.color, fontSize: 15, fontWeight: FontWeight.w900),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(trait.description,
                style: const TextStyle(
                    color: PixelTheme.textPrimary, fontSize: 11.5)),
            const SizedBox(height: 8),
            for (final tier in trait.tiers)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('(${tier.count}) ${tier.label}',
                    style:
                        const TextStyle(color: PixelTheme.gold, fontSize: 11)),
              ),
          ],
        ),
        actions: [
          PixelButton(label: 'Đóng', onPressed: () => Navigator.of(ctx).pop())
        ],
      ),
    );
  }

  // ==========================================================
  // Hex Board Area (Unit Drag-Drop + Item Craft Drop + Tactician Walk!)
  // ==========================================================
  Widget _buildBoardArea() {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        _boardSize = constraints.biggest;
        final layout = HexGrid.computeLayout(_boardSize);
        final enemy = gc.match.isPvERound
            ? null
            : gc.match.findPlayer(gc.match.currentOpponentId ?? '');

        return DragTarget<Object>(
          onMove: (details) {
            final box = ctx.findRenderObject() as RenderBox?;
            if (box == null) return;
            final local = box.globalToLocal(details.offset);
            final hex = layout.hitTest(local);
            if (hex != _hoverHex || local != _dragPointer) {
              setState(() {
                _hoverHex = hex;
                _dragPointer = local;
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
            final local = box.globalToLocal(details.offset);
            final hex = layout.hitTest(local);
            final data = details.data;
            if (hex != null && HexGrid.isPlayerSide(hex.row)) {
              if (data is UnitInstance) {
                gc.moveUnitToBoard(data, hex.row, hex.col);
              } else if (data is String) {
                final target = gc.human.unitAtBoard(hex.row, hex.col);
                if (target != null) gc.equipItemOnUnit(target, data);
                gc.selectedItemId = null;
              }
            }
            setState(() {
              _draggingUnit = null;
              _hoverHex = null;
              _dragPointer = null;
            });
          },
          builder: (ctx, _, _) => GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (details) {
              setState(() => _gamepadActive = false);
              final hex = layout.hitTest(details.localPosition);
              if (hex != null) {
                _onBoardTap(hex.row, hex.col, localPos: details.localPosition);
              } else {
                gc.moveHumanTacticianTo(
                  details.localPosition.dx / _boardSize.width,
                  details.localPosition.dy / _boardSize.height,
                );
              }
            },
            onPanStart: (details) {
              if (gc.match.phase == MatchPhase.combat || gc.isScouting) return;
              final hex = layout.hitTest(details.localPosition);
              if (hex != null && HexGrid.isPlayerSide(hex.row)) {
                final u = gc.human.unitAtBoard(hex.row, hex.col);
                if (u != null) {
                  setState(() {
                    _draggingUnit = u;
                    _hoverHex = hex;
                    _dragPointer = details.localPosition;
                    gc.selectedUnitId = u.id;
                  });
                }
              }
            },
            onPanUpdate: (details) {
              if (_draggingUnit == null) return;
              final hex = layout.hitTest(details.localPosition);
              setState(() {
                _hoverHex = hex;
                _dragPointer = details.localPosition;
              });
            },
            onPanEnd: (details) {
              if (_draggingUnit != null) {
                if (_dragPointer != null &&
                    _dragPointer!.dy > _boardSize.height + 46) {
                  gc.sellUnit(_draggingUnit!);
                } else if (_hoverHex != null &&
                    HexGrid.isPlayerSide(_hoverHex!.row)) {
                  gc.moveUnitToBoard(
                      _draggingUnit!, _hoverHex!.row, _hoverHex!.col);
                }
              }
              setState(() {
                _draggingUnit = null;
                _hoverHex = null;
                _dragPointer = null;
              });
            },
            child: Padding(
              padding: const EdgeInsets.fromLTRB(3, 2, 3, 2),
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
                  dragPointer: _dragPointer,
                  draggingUnit: _draggingUnit,
                  spotlightHexes: gc.match.spotlightHexes,
                  humanTactician: gc.humanTactician,
                  enemyTactician: gc.enemyTactician,
                  lootOrbs: gc.lootOrbs,
                  damageBolts: gc.damageBolts,
                  planningEffects: gc.planningEffects,
                  animTime: _animTime,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // ==========================================================
  // 9-Slot Bench (Full Drag-Drop for Units & Items!)
  // ==========================================================
  Widget _buildBenchRow() {
    final bench = gc.viewedPlayer;
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
      decoration: const BoxDecoration(
        color: PixelTheme.panel,
        border: Border(top: BorderSide(color: PixelTheme.border)),
      ),
      child: Row(
        children: [
          for (int i = 0; i < PlayerState.maxBenchSize; i++)
            Expanded(child: _buildBenchSlot(i, bench.unitAtBench(i))),
          if (gc.selectedUnitId != null && !gc.isScouting) ...[
            const SizedBox(width: 4),
            SizedBox(
              width: 52,
              child: PixelButton(
                label: 'BÁN',
                icon: Icons.sell,
                color: PixelTheme.red,
                fontSize: 9.0,
                padding:
                    const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
                onPressed: () {
                  final u = gc.human.findUnitById(gc.selectedUnitId!);
                  if (u != null) gc.sellUnit(u);
                },
              ),
            ),
          ],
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

    Widget content = Container(
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      decoration: BoxDecoration(
        color: isSelected
            ? PixelTheme.gold.withValues(alpha: 0.22)
            : PixelTheme.bg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(
          color: isCursor || isSelected
              ? PixelTheme.gold
              : unit?.isChosen == true
                  ? const Color(0xFFFBBF24)
                  : (champ != null
                      ? PixelTheme.costColor(champ.shopTier)
                      : PixelTheme.border),
          width: (isCursor || isSelected) ? 2.0 : 1.0,
        ),
      ),
      child: champ != null && unit != null
          ? Stack(
              alignment: Alignment.center,
              children: [
                PixelUnitIcon(champion: champ, size: 34),
                Positioned(
                  top: 0,
                  child: Text(
                    '★' * unit.starLevel,
                    style: TextStyle(
                      fontSize: 7.5,
                      shadows: const [Shadow(color: Colors.black, blurRadius: 2)],
                      color: unit.starLevel == 3
                          ? PixelTheme.gold
                          : unit.starLevel == 2
                              ? Colors.white
                              : const Color(0xFFD97706),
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
                            PixelItemIcon(item: ItemsData.byId(iid)!, size: 9.5),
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
        onDragStarted: () => setState(() => _draggingUnit = unit),
        onDragEnd: (_) => setState(() => _draggingUnit = null),
        feedback: Material(
          color: Colors.transparent,
          child: Opacity(
            opacity: 0.9,
            child: PixelUnitIcon(champion: champ, size: 42),
          ),
        ),
        child: content,
      );
    }

    return DragTarget<Object>(
      onAcceptWithDetails: (details) {
        final data = details.data;
        if (data is UnitInstance) {
          gc.moveUnitToBench(data, index);
        } else if (data is String && unit != null) {
          gc.equipItemOnUnit(unit, data);
          gc.selectedItemId = null;
        }
        setState(() => _draggingUnit = null);
      },
      builder: (_, _, _) => GestureDetector(
        onTap: () {
          setState(() => _gamepadActive = false);
          _onBenchTap(index);
        },
        child: content,
      ),
    );
  }

  // ==========================================================
  // Right Panel: 2-Tab Switcher (Xếp Hạng ↔ Sát Thương Meter!)
  // ==========================================================
  Widget _buildRightPanel() {
    return Container(
      width: 132,
      padding: const EdgeInsets.all(4),
      decoration: const BoxDecoration(
        color: PixelTheme.panel,
        border: Border(left: BorderSide(color: PixelTheme.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _showDamageTab = false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    decoration: BoxDecoration(
                      color: !_showDamageTab
                          ? PixelTheme.gold.withValues(alpha: 0.22)
                          : PixelTheme.bg,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: !_showDamageTab
                            ? PixelTheme.gold
                            : PixelTheme.border,
                      ),
                    ),
                    child: Text(
                      'HẠNG',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: !_showDamageTab
                            ? PixelTheme.gold
                            : PixelTheme.textMuted,
                        fontSize: 8.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 3),
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => _showDamageTab = true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    decoration: BoxDecoration(
                      color: _showDamageTab
                          ? PixelTheme.cyan.withValues(alpha: 0.22)
                          : PixelTheme.bg,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: _showDamageTab
                            ? PixelTheme.cyan
                            : PixelTheme.border,
                      ),
                    ),
                    child: Text(
                      'SÁT THƯƠNG',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _showDamageTab
                            ? PixelTheme.cyan
                            : PixelTheme.textMuted,
                        fontSize: 7.8,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Expanded(
            child: _showDamageTab ? _buildDamageMeter() : _buildRankingsList(),
          ),
        ],
      ),
    );
  }

  Widget _buildRankingsList() {
    final ranked = gc.match.rankedPlayers;
    return ListView.separated(
      itemCount: ranked.length,
      separatorBuilder: (_, _) => const SizedBox(height: 2.5),
      itemBuilder: (_, idx) {
        final p = ranked[idx];
        final isViewed = gc.viewedPlayer.id == p.id;
        final isCurrentOpp =
            !gc.match.isPvERound && gc.match.currentOpponentId == p.id;
        final streak = p.winStreak > 1
            ? '🔥${p.winStreak}'
            : p.lossStreak > 1
                ? '❄${p.lossStreak}'
                : '';

        return InkWell(
          onTap: () => gc.setScout(p.id),
          borderRadius: BorderRadius.circular(4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2.5),
            decoration: BoxDecoration(
              color: p.lastHpDelta < 0
                  ? const Color(0x44EF4444)
                  : isViewed
                      ? PixelTheme.cyan.withValues(alpha: 0.18)
                      : PixelTheme.bg,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: p.isHuman
                    ? PixelTheme.gold
                    : isCurrentOpp
                        ? PixelTheme.red
                        : isViewed
                            ? PixelTheme.cyan
                            : PixelTheme.border,
                width: (p.isHuman || isViewed || isCurrentOpp) ? 1.3 : 0.7,
              ),
            ),
            child: Row(
              children: [
                Opacity(
                  opacity: p.alive ? 1.0 : 0.35,
                  child: PixelTacticianIcon(tacticianId: p.tacticianId, size: 18),
                ),
                const SizedBox(width: 3),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${isCurrentOpp ? '⚔' : ''}${p.name}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color:
                              p.alive ? PixelTheme.textPrimary : Colors.white38,
                          fontSize: 8.2,
                          fontWeight:
                              p.isHuman ? FontWeight.w900 : FontWeight.w700,
                          decoration:
                              p.alive ? null : TextDecoration.lineThrough,
                        ),
                      ),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(2),
                        child: LinearProgressIndicator(
                          value: (p.hp / 100.0).clamp(0.0, 1.0),
                          minHeight: 3,
                          backgroundColor: Colors.black54,
                          color: p.hp > 50
                              ? PixelTheme.green
                              : p.hp > 20
                                  ? PixelTheme.gold
                                  : PixelTheme.red,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 2),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${p.hp}',
                      style: TextStyle(
                        color: p.hp > 50
                            ? PixelTheme.green
                            : p.hp > 20
                                ? PixelTheme.gold
                                : PixelTheme.red,
                        fontSize: 9.0,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    if (p.lastHpDelta < 0)
                      Text(
                        '${p.lastHpDelta}',
                        style: const TextStyle(
                            color: Color(0xFFFCA5A5),
                            fontSize: 7.2,
                            fontWeight: FontWeight.w900),
                      )
                    else if (streak.isNotEmpty)
                      Text(streak,
                          style: const TextStyle(fontSize: 7.0)),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDamageMeter() {
    final entries = (gc.activeCombat != null
            ? gc.activeCombat!.liveDamageMeter
            : gc.lastDamageMeter)
        .where((e) => e.team == 0)
        .toList();
    if (entries.isEmpty) {
      return const Center(
        child: Text('Chưa có dữ liệu\ngiao tranh',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white38, fontSize: 9)),
      );
    }
    final maxDmg = entries.fold<double>(
        1, (m, e) => e.totalDamage > m ? e.totalDamage : m);
    return ListView.separated(
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 3.5),
      itemBuilder: (_, i) {
        final e = entries[i];
        final pFrac = (e.physDamage / maxDmg).clamp(0.0, 1.0);
        final mFrac = (e.magicDamage / maxDmg).clamp(0.0, 1.0);
        final tFrac = (e.trueDamage / maxDmg).clamp(0.0, 1.0);
        return Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: PixelTheme.bg,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: PixelTheme.border, width: 0.7),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      e.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: PixelTheme.textPrimary,
                          fontSize: 8.2,
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  Text(
                    '${e.totalDamage.round()}',
                    style: const TextStyle(
                        color: PixelTheme.gold,
                        fontSize: 8.4,
                        fontWeight: FontWeight.w900),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              LayoutBuilder(
                builder: (_, bc) => SizedBox(
                  height: 5,
                  child: Row(
                    children: [
                      if (pFrac > 0)
                        Container(
                          width: bc.maxWidth * pFrac,
                          color: const Color(0xFFFB923C), // Physical orange
                        ),
                      if (mFrac > 0)
                        Container(
                          width: bc.maxWidth * mFrac,
                          color: const Color(0xFF38BDF8), // Magic blue
                        ),
                      if (tFrac > 0)
                        Container(
                          width: bc.maxWidth * tFrac,
                          color: const Color(0xFFFFFFFF), // True white
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ==========================================================
  // Bottom Shop Bar with Shop Odds Strip & Drag-to-Sell Zone!
  // ==========================================================
  Widget _buildShopBar() {
    final h = gc.human;
    final xpNeed = ShopManager.xpNeededFor(h.level);
    final odds = ShopManager.shopOddsByLevel[h.level.clamp(1, PlayerState.maxLevel)]!;
    final sellVal = _draggingUnit != null
        ? ShopManager.sellValue(_draggingUnit!, gc.set)
        : 0;

    return Container(
      height: 94,
      padding: const EdgeInsets.fromLTRB(6, 3, 6, 4),
      decoration: const BoxDecoration(
        color: PixelTheme.panel,
        border: Border(top: BorderSide(color: PixelTheme.gold, width: 1.5)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 112,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text('LV.${h.level}',
                        style: const TextStyle(
                            color: PixelTheme.cyan,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: h.level >= PlayerState.maxLevel
                            ? 1
                            : (h.xp / xpNeed).clamp(0.0, 1.0),
                        backgroundColor: PixelTheme.bg,
                        color: PixelTheme.cyan,
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
                PixelButton(
                  label: h.level >= PlayerState.maxLevel
                      ? 'CẤP TỐI ĐA'
                      : 'Mua XP 4g [L1]',
                  fontSize: 8.8,
                  color: const Color(0xFF1D4ED8),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  onPressed: h.level >= PlayerState.maxLevel ? null : gc.buyXp,
                ),
                PixelButton(
                  label: h.freeRerolls > 0
                      ? 'Đổi FREE (${h.freeRerolls})'
                      : 'Đổi Shop 2g [X]',
                  fontSize: 8.8,
                  color: const Color(0xFFB45309),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  onPressed: gc.rerollShop,
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: _draggingUnit != null
                ? DragTarget<Object>(
                    onAcceptWithDetails: (d) {
                      if (d.data is UnitInstance) {
                        gc.sellUnit(d.data as UnitInstance);
                      }
                      setState(() => _draggingUnit = null);
                    },
                    builder: (_, cand, _) => Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: cand.isNotEmpty
                            ? const Color(0xCCDC2626)
                            : const Color(0x997F1D1D),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                            color: const Color(0xFFFCA5A5), width: 2.2),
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
                      // Authentic Color-Coded Shop Odds Strip!
                      SizedBox(
                        height: 12,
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
                                    fontSize: 8.2,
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
          SizedBox(
            width: 96,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.monetization_on,
                        color: PixelTheme.gold, size: 13),
                    const SizedBox(width: 2),
                    Text('${h.gold}g',
                        style: const TextStyle(
                            color: PixelTheme.gold,
                            fontSize: 13,
                            fontWeight: FontWeight.w900)),
                    const SizedBox(width: 2),
                    Text('+${h.currentInterest}',
                        style: const TextStyle(
                            color: PixelTheme.green,
                            fontSize: 9,
                            fontWeight: FontWeight.bold)),
                    if (h.winStreak > 1)
                      Text(' 🔥${h.winStreak}',
                          style: const TextStyle(fontSize: 8.5))
                    else if (h.lossStreak > 1)
                      Text(' ❄${h.lossStreak}',
                          style: const TextStyle(fontSize: 8.5)),
                  ],
                ),
                PixelButton(
                  label: h.shopLocked ? 'Mở Shop' : 'Khóa',
                  fontSize: 8.8,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  color: h.shopLocked
                      ? PixelTheme.cyan.withValues(alpha: 0.25)
                      : PixelTheme.panelLight,
                  onPressed: gc.toggleShopLock,
                ),
                PixelButton(
                  label: gc.match.phase == MatchPhase.combat
                      ? 'ĐANG ĐÁNH'
                      : 'CHIẾN!',
                  fontSize: 11,
                  color: gc.match.phase == MatchPhase.combat
                      ? PixelTheme.border
                      : PixelTheme.green,
                  textColor: gc.match.phase == MatchPhase.combat
                      ? PixelTheme.textMuted
                      : Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  onPressed: gc.match.phase == MatchPhase.planning
                      ? gc.startCombatNow
                      : null,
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
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: PixelTheme.bg.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
              color: isCursor ? PixelTheme.gold : PixelTheme.border,
              width: isCursor ? 2 : 1),
        ),
        child: const Center(
            child: Text('ĐÃ MUA',
                style: TextStyle(color: Colors.white12, fontSize: 8.5))),
      );
    }

    final champ = gc.set.getChampion(slot.championId!);
    if (champ == null) return const SizedBox.shrink();
    final costColor = PixelTheme.costColor(champ.shopTier);
    final canAfford = gc.human.gold >= slot.cost;
    final mergeStar = ShopManager.predictedMergeStar(gc.human, slot);

    return GestureDetector(
      onTap: () => gc.buyShopSlot(index),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          gradient: PixelTheme.costGradient(champ.shopTier),
          border: Border.all(
            color: isCursor || mergeStar > 0
                ? PixelTheme.gold
                : slot.isChosen
                    ? const Color(0xFFFDE047)
                    : costColor,
            width: (isCursor || mergeStar > 0 || slot.isChosen) ? 2.2 : 1.2,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Opacity(
          opacity: canAfford ? 1.0 : 0.6,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                bottom: 18,
                child: PixelUnitIcon(champion: champ, size: 62),
              ),
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x00000000),
                        Color(0xAA080D16),
                        Color(0xEE080D16)
                      ],
                      stops: [0.35, 0.72, 1.0],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 2,
                left: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (mergeStar > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 3.5, vertical: 1),
                        decoration: BoxDecoration(
                          color: PixelTheme.gold,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          'NÂNG $mergeStar★!',
                          style: const TextStyle(
                              color: Colors.black,
                              fontSize: 6.8,
                              fontWeight: FontWeight.w900),
                        ),
                      )
                    else if (slot.isChosen)
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 3.5, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          gc.set.mechanic == SetMechanic.headliner
                              ? 'SIÊU SAO'
                              : 'TINH ANH',
                          style: const TextStyle(
                              color: Colors.black,
                              fontSize: 6.5,
                              fontWeight: FontWeight.w900),
                        ),
                      ),
                    if (champ.isDragon)
                      Container(
                        margin: const EdgeInsets.only(top: 1),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 3, vertical: 0.5),
                        decoration: BoxDecoration(
                            color: PixelTheme.green,
                            borderRadius: BorderRadius.circular(3)),
                        child: const Text('2 Ô',
                            style: TextStyle(
                                color: Colors.black,
                                fontSize: 6.2,
                                fontWeight: FontWeight.w900)),
                      ),
                  ],
                ),
              ),
              Positioned(
                left: 3,
                right: 3,
                bottom: 18,
                child: Text(
                  champ.traits
                      .take(2)
                      .map((tid) =>
                          '${gc.set.getTrait(tid)?.name ?? tid}${slot.bonusTraitId == tid ? '+' : ''}')
                      .join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFE2E8F0),
                    fontSize: 7.0,
                    fontWeight: FontWeight.bold,
                    shadows: [Shadow(color: Colors.black, blurRadius: 2)],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  height: 17,
                  padding: const EdgeInsets.symmetric(horizontal: 3.5),
                  color: Color.lerp(costColor, Colors.black, 0.65),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          champ.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 8.4,
                              fontWeight: FontWeight.w900),
                        ),
                      ),
                      Text(
                        '${slot.cost}g',
                        style: const TextStyle(
                            color: PixelTheme.gold,
                            fontSize: 8.6,
                            fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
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
              margin: const EdgeInsets.symmetric(horizontal: 5),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: PixelTheme.panel,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: PixelTheme.green, width: 1.8),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (o['type'] == 'item' &&
                      ItemsData.byId(o['id'] as String) != null)
                    PixelItemIcon(
                        item: ItemsData.byId(o['id'] as String)!, size: 34)
                  else if (o['type'] == 'duplicator')
                    Image.asset('assets/items/duplicator.png',
                        width: 34, height: 34, filterQuality: FilterQuality.none)
                  else
                    const Icon(Icons.monetization_on,
                        color: PixelTheme.gold, size: 34),
                  const SizedBox(height: 6),
                  Text(
                    o['label'] as String,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: PixelTheme.textPrimary,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900),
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
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 184,
        height: 158,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: PixelTheme.panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: focused ? PixelTheme.gold : color,
              width: focused ? 3.0 : 2.0),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4)),
              child: Text(badge,
                  style: TextStyle(
                      color: color,
                      fontSize: 9,
                      fontWeight: FontWeight.w900)),
            ),
            const SizedBox(height: 8),
            Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: PixelTheme.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(desc,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: PixelTheme.textMuted, fontSize: 10.5)),
          ],
        ),
      ),
    );
  }

  Widget _buildGameOverOverlay() {
    final rank = gc.match.rankOf(gc.human.id);
    final isWin = rank <= 4;
    return Container(
      color: const Color(0xDD060912),
      alignment: Alignment.center,
      child: Container(
        width: 440,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: PixelTheme.panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: rank == 1
                  ? PixelTheme.gold
                  : (isWin ? PixelTheme.green : PixelTheme.red),
              width: 2.2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              rank == 1 ? 'QUÁN QUÂN • HẠNG 1!' : 'KẾT THÚC • HẠNG #$rank',
              style: TextStyle(
                color: rank == 1
                    ? PixelTheme.gold
                    : (isWin ? PixelTheme.green : PixelTheme.red),
                fontSize: 21,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${gc.set.name} • Độ khó: ${gc.match.difficulty.displayName} • Vòng ${gc.match.stageLabel}',
              style:
                  const TextStyle(color: PixelTheme.textMuted, fontSize: 11),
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
                          Text('#${gc.match.rankOf(p.id)}',
                              style: TextStyle(
                                  color: p.isHuman
                                      ? PixelTheme.gold
                                      : PixelTheme.textMuted,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 11)),
                          const SizedBox(width: 6),
                          PixelTacticianIcon(tacticianId: p.tacticianId, size: 18),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(p.name,
                                style: TextStyle(
                                    color: p.isHuman
                                        ? PixelTheme.gold
                                        : PixelTheme.textPrimary,
                                    fontWeight: p.isHuman
                                        ? FontWeight.w900
                                        : FontWeight.normal,
                                    fontSize: 11.5)),
                          ),
                          Text('${p.hp} HP',
                              style: const TextStyle(
                                  color: PixelTheme.textMuted, fontSize: 11)),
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
                    Navigator.of(context).pushReplacement(MaterialPageRoute(
                        builder: (_) => GameScreen(controller: next)));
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
          Text(title,
              style: const TextStyle(
                  color: PixelTheme.gold,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.8)),
          const SizedBox(height: 4),
          Text(subtitle,
              style: const TextStyle(
                  color: PixelTheme.textMuted, fontSize: 11)),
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
