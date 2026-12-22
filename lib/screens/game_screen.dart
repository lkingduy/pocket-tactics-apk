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

  // Touch drag state
  UnitInstance? _draggingUnit;
  HexCoord? _hoverHex;
  Size _boardSize = Size.zero;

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
      // Repaint ambient particles & breathing smoothly even during planning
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
        setState(() {
          _gamepadActive = true;
          _shopCursor = (_shopCursor - 1).clamp(0, gc.match.offeredAugmentIds.length - 1);
        });
      } else if (action == GameInputAction.moveRight) {
        setState(() {
          _gamepadActive = true;
          _shopCursor = (_shopCursor + 1).clamp(0, gc.match.offeredAugmentIds.length - 1);
        });
      } else if (action == GameInputAction.confirm && gc.match.offeredAugmentIds.isNotEmpty) {
        final idx = _shopCursor.clamp(0, gc.match.offeredAugmentIds.length - 1);
        gc.pickAugment(gc.match.offeredAugmentIds[idx]);
      } else if (action == GameInputAction.reroll) {
        gc.rerollAugments();
      }
      return KeyEventResult.handled;
    }

    if (gc.match.phase == MatchPhase.portalSelect && gc.match.offeredPortalIds.isNotEmpty) {
      if (action == GameInputAction.moveLeft) {
        setState(() => _shopCursor = (_shopCursor - 1).clamp(0, gc.match.offeredPortalIds.length - 1));
      } else if (action == GameInputAction.moveRight) {
        setState(() => _shopCursor = (_shopCursor + 1).clamp(0, gc.match.offeredPortalIds.length - 1));
      } else if (action == GameInputAction.confirm) {
        gc.pickPortal(gc.match.offeredPortalIds[_shopCursor.clamp(0, gc.match.offeredPortalIds.length - 1)]);
      }
      return KeyEventResult.handled;
    }

    if (gc.match.phase == MatchPhase.carousel && gc.match.carouselOffers.isNotEmpty) {
      if (action == GameInputAction.moveLeft) {
        setState(() => _shopCursor = (_shopCursor - 1).clamp(0, gc.match.carouselOffers.length - 1));
      } else if (action == GameInputAction.moveRight) {
        setState(() => _shopCursor = (_shopCursor + 1).clamp(0, gc.match.carouselOffers.length - 1));
      } else if (action == GameInputAction.confirm) {
        gc.pickCarouselOffer(_shopCursor.clamp(0, gc.match.carouselOffers.length - 1));
      }
      return KeyEventResult.handled;
    }

    if (gc.match.phase == MatchPhase.treasureDragon) {
      if (action == GameInputAction.reroll) gc.rerollTreasureDragon();
      if (action == GameInputAction.confirm) gc.claimTreasureDragon();
      return KeyEventResult.handled;
    }

    if (gc.match.phase == MatchPhase.gameOver) {
      if (action == GameInputAction.confirm || action == GameInputAction.cancel) {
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
        FocusZone.items => 'Túi trang bị',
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
            _benchCursor = (_benchCursor + dx).clamp(0, PlayerState.maxBenchSize - 1);
          }
        case FocusZone.shop:
          if (dy < 0) {
            _focusZone = FocusZone.bench;
          } else {
            _shopCursor = (_shopCursor + dx).clamp(0, 4);
          }
        case FocusZone.items:
          final maxIdx = gc.human.itemBag.isEmpty ? 0 : gc.human.itemBag.length - 1;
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

  void _onBoardTap(int row, int col) {
    if (gc.match.phase == MatchPhase.combat || gc.isScouting) {
      final viewed = gc.viewedPlayer.unitAtBoard(row, col);
      if (viewed != null) _showUnitInspector(viewed, readOnly: true);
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
    if (targetUnit != null) gc.selectUnit(targetUnit.id);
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
  // Unit Inspector (with Duplicator / Remover / Sell)
  // ==========================================================
  void _showUnitInspector(UnitInstance unit, {bool readOnly = false}) {
    final champ = gc.set.getChampion(unit.championId);
    if (champ == null) return;
    final starMult = switch (unit.starLevel) {
      2 => 1.72,
      3 => 2.95,
      _ => 1.0,
    };
    final sellPrice = ShopManager.sellValue(unit, gc.set);

    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: PixelTheme.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: PixelTheme.costColor(champ.cost), width: 2),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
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
                        border: Border.all(color: PixelTheme.costColor(champ.cost), width: 1.8),
                      ),
                      child: PixelUnitIcon(champion: champ, size: 54),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${champ.name} ${'★' * unit.starLevel}${unit.isChosen ? (gc.set.mechanic == SetMechanic.headliner ? ' [SIÊU SAO]' : ' [TINH ANH]') : ''}',
                            style: TextStyle(
                              color: unit.isChosen ? PixelTheme.gold : PixelTheme.textPrimary,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          if (unit.isChosen && (unit.chosenStatType != null || unit.headlinerEffectDesc != null))
                            Text(
                              unit.headlinerEffectDesc ??
                                  'Thưởng Tinh Anh: ${ShopManager.chosenStatLabel(unit.chosenStatType)}',
                              style: const TextStyle(color: PixelTheme.gold, fontSize: 10, fontWeight: FontWeight.bold),
                            ),
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 4,
                            children: [
                              for (final tid in champ.traits)
                                if (gc.set.getTrait(tid) != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: gc.set.getTrait(tid)!.color.withValues(alpha: 0.2),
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
                      icon: const Icon(Icons.close, color: Colors.white70, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  'Máu: ${(champ.hp * starMult).round()}  •  SMCK: ${(champ.ad * starMult).round()}  •  TĐ: ${champ.attackSpeed.toStringAsFixed(2)}  •  Tầm: ${champ.range}  •  Mana: ${champ.startMana}/${champ.maxMana}',
                  style: const TextStyle(color: PixelTheme.textMuted, fontSize: 10.5),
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
                    style: const TextStyle(color: PixelTheme.textPrimary, fontSize: 10.5),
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
                            avatar: PixelItemIcon(item: ItemsData.byId(iid)!, size: 18),
                            label: Text(ItemsData.byId(iid)!.name, style: const TextStyle(fontSize: 10)),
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
                        fontSize: 10,
                        onPressed: () {
                          gc.useDuplicatorOn(unit);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    if (!readOnly && gc.human.removers > 0 && unit.itemIds.isNotEmpty)
                      PixelButton(
                        label: 'Gỡ Đồ (${gc.human.removers})',
                        color: PixelTheme.gold,
                        textColor: Colors.black,
                        fontSize: 10,
                        onPressed: () {
                          gc.useRemoverOn(unit);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    if (!readOnly && gc.match.phase != MatchPhase.combat)
                      PixelButton(
                        label: 'Bán (+${sellPrice}g)',
                        color: PixelTheme.red,
                        icon: Icons.sell,
                        fontSize: 10,
                        onPressed: () {
                          gc.sellUnit(unit);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    PixelButton(
                      label: 'Đóng',
                      fontSize: 10,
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
      builder: (ctx) => Dialog(
        backgroundColor: PixelTheme.panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: const BorderSide(color: PixelTheme.gold, width: 1.8),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'TẠM DỪNG • ${gc.set.name}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: PixelTheme.gold, fontSize: 13, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 12),
                PixelButton(
                  label: 'Tiếp tục',
                  icon: Icons.play_arrow,
                  color: PixelTheme.green,
                  textColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  onPressed: () => Navigator.of(ctx).pop(),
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
                  label: 'Bảng ghép trang bị',
                  icon: Icons.auto_fix_high,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    showItemRecipesDialog(context);
                  },
                ),
                const SizedBox(height: 6),
                PixelButton(
                  label: 'Hướng dẫn tay cầm',
                  icon: Icons.gamepad,
                  padding: const EdgeInsets.symmetric(vertical: 9),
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
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSynergiesPanel(),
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
                  _buildShopBar(),
                ],
              ),
              if (gc.roundResultBanner != null)
                Positioned(
                  top: 44,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
                        decoration: BoxDecoration(
                          color: gc.roundResultIsWin
                              ? const Color(0xEE0D3B22)
                              : const Color(0xEE4A0E16),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: gc.roundResultIsWin ? PixelTheme.green : PixelTheme.red,
                            width: 2.2,
                          ),
                          boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 8)],
                        ),
                        child: Text(
                          gc.roundResultBanner!,
                          style: TextStyle(
                            color: gc.roundResultIsWin ? const Color(0xFF86EFAC) : const Color(0xFFFCA5A5),
                            fontSize: 13.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6,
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
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xE6111827),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: PixelTheme.gold, width: 1.5),
                        ),
                        child: Text(
                          gc.statusToast!,
                          style: const TextStyle(color: PixelTheme.gold, fontSize: 11, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ),
                ),
              if (gc.match.phase == MatchPhase.portalSelect) _buildPortalOverlay(),
              if (gc.match.phase == MatchPhase.carousel) _buildCarouselOverlay(),
              if (gc.match.phase == MatchPhase.augmentSelect) _buildAugmentOverlay(),
              if (gc.match.phase == MatchPhase.treasureDragon) _buildTreasureDragonOverlay(),
              if (gc.match.phase == MatchPhase.heartsteelCashout) _buildHeartsteelOverlay(),
              if (gc.match.phase == MatchPhase.gameOver) _buildGameOverOverlay(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    final m = gc.match;
    final oppLabel = m.isPvERound
        ? (m.currentPvEName ?? 'Quái')
        : (m.findPlayer(m.currentOpponentId ?? '')?.name ?? 'Đối thủ');
    final diffColor = switch (m.difficulty) {
      BotDifficulty.easy => PixelTheme.green,
      BotDifficulty.hard => PixelTheme.gold,
      BotDifficulty.veryHard => PixelTheme.red,
    };

    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: const BoxDecoration(
        color: PixelTheme.panel,
        border: Border(bottom: BorderSide(color: PixelTheme.border)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: gc.set.primaryColor.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: gc.set.primaryColor),
            ),
            child: Text(
              gc.set.mechanic.shortBadge,
              style: TextStyle(color: gc.set.primaryColor, fontSize: 9, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            decoration: BoxDecoration(
              color: diffColor.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: diffColor, width: 1),
            ),
            child: Text(
              m.difficulty.shortLabel,
              style: TextStyle(color: diffColor, fontSize: 8.5, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'VÒNG ${m.stageLabel}',
            style: const TextStyle(color: PixelTheme.gold, fontSize: 11.5, fontWeight: FontWeight.w900),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              m.phase == MatchPhase.combat ? '⚔️ vs $oppLabel' : 'Kế tiếp: $oppLabel',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: PixelTheme.textMuted, fontSize: 10, fontWeight: FontWeight.bold),
            ),
          ),
          if (gc.set.mechanic == SetMechanic.headliner && gc.human.heartsteelHearts > 0) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0x44EC4899),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFF472B6)),
              ),
              child: Text(
                '♥ ${gc.human.heartsteelHearts} (${gc.human.heartsteelRounds}/4)',
                style: const TextStyle(color: Color(0xFFF9A8D4), fontSize: 9.5, fontWeight: FontWeight.w900),
              ),
            ),
          ],
          if (gc.isScouting) ...[
            const SizedBox(width: 6),
            InkWell(
              onTap: () => gc.setScout(null),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: PixelTheme.cyan.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: PixelTheme.cyan),
                ),
                child: Text(
                  'Soi: ${gc.viewedPlayer.name} (Về sân)',
                  style: const TextStyle(color: PixelTheme.cyan, fontSize: 9, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
          const Spacer(),
          Text(
            '${gc.humanUsedSlots}/${gc.human.maxTeamSlots}',
            style: TextStyle(
              color: gc.humanUsedSlots < gc.human.maxTeamSlots ? PixelTheme.gold : PixelTheme.green,
              fontSize: 11,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 6),
          PixelButton(
            label: '${m.combatSpeed.toInt()}x',
            fontSize: 10,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            color: m.combatSpeed > 1 ? PixelTheme.gold.withValues(alpha: 0.25) : PixelTheme.panelLight,
            textColor: m.combatSpeed > 1 ? PixelTheme.gold : PixelTheme.textPrimary,
            onPressed: gc.toggleSpeed,
          ),
          const SizedBox(width: 4),
          PixelButton(
            label: 'Đồ',
            icon: Icons.auto_fix_high,
            fontSize: 9.5,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            onPressed: () => showItemRecipesDialog(context),
          ),
          const SizedBox(width: 4),
          PixelButton(
            label: 'Menu',
            icon: Icons.pause,
            fontSize: 9.5,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            onPressed: _showPauseMenu,
          ),
        ],
      ),
    );
  }

  Widget _buildSynergiesPanel() {
    final syn = gc.viewedSynergies.traits;
    return Container(
      width: 114,
      padding: const EdgeInsets.all(5),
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
            style: TextStyle(color: PixelTheme.textMuted, fontSize: 9, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: syn.isEmpty
                ? const Center(
                    child: Text('Đặt tướng lên\nbàn cờ', textAlign: TextAlign.center, style: TextStyle(color: PixelTheme.textMuted, fontSize: 9)),
                  )
                : ListView.separated(
                    itemCount: syn.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 3),
                    itemBuilder: (_, idx) => _buildTraitBadge(syn[idx]),
                  ),
          ),
          if (gc.match.activePortalId != null) ...[
            const Divider(color: PixelTheme.border, height: 6),
            Text(
              AugmentsData.portalById(gc.match.activePortalId)?.badge ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(color: PixelTheme.cyan, fontSize: 8.2, fontWeight: FontWeight.w900),
            ),
          ],
          if (gc.viewedPlayer.augmentIds.isNotEmpty) ...[
            const Divider(color: PixelTheme.border, height: 6),
            Wrap(
              spacing: 3,
              runSpacing: 3,
              children: [
                for (final aid in gc.viewedPlayer.augmentIds)
                  if (AugmentsData.byId(aid) != null)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                      decoration: BoxDecoration(
                        color: AugmentsData.byId(aid)!.tier.color.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(color: AugmentsData.byId(aid)!.tier.color),
                      ),
                      child: Text(
                        'LÕI',
                        style: TextStyle(color: AugmentsData.byId(aid)!.tier.color, fontSize: 7.5, fontWeight: FontWeight.w900),
                      ),
                    ),
              ],
            ),
          ],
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
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        decoration: BoxDecoration(
          color: active ? tierColor.withValues(alpha: 0.16) : PixelTheme.bg,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: active ? tierColor : PixelTheme.border, width: active ? 1.3 : 0.8),
        ),
        child: Row(
          children: [
            Container(
              width: 17,
              height: 17,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? tierColor : PixelTheme.panelLight,
                borderRadius: BorderRadius.circular(3),
              ),
              child: Text(
                '${at.count}',
                style: TextStyle(color: active ? Colors.black : PixelTheme.textMuted, fontSize: 9.5, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    at.trait.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: active ? PixelTheme.textPrimary : PixelTheme.textMuted, fontSize: 9.2, fontWeight: FontWeight.w800),
                  ),
                  Text(
                    at.trait.tiers.map((t) => '${t.count}').join('/'),
                    style: const TextStyle(color: PixelTheme.textMuted, fontSize: 7.5),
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
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide(color: trait.color, width: 1.5)),
        title: Text(trait.name, style: TextStyle(color: trait.color, fontSize: 15, fontWeight: FontWeight.w900)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(trait.description, style: const TextStyle(color: PixelTheme.textPrimary, fontSize: 11.5)),
            const SizedBox(height: 8),
            for (final tier in trait.tiers)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text('(${tier.count}) ${tier.label}', style: const TextStyle(color: PixelTheme.gold, fontSize: 11)),
              ),
          ],
        ),
        actions: [PixelButton(label: 'Đóng', onPressed: () => Navigator.of(ctx).pop())],
      ),
    );
  }

  Widget _buildBoardArea() {
    return LayoutBuilder(
      builder: (ctx, constraints) {
        _boardSize = constraints.biggest;
        final layout = HexGrid.computeLayout(_boardSize);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            setState(() => _gamepadActive = false);
            final hex = layout.hitTest(details.localPosition);
            if (hex != null) _onBoardTap(hex.row, hex.col);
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
                  gc.selectedUnitId = u.id;
                });
              }
            }
          },
          onPanUpdate: (details) {
            if (_draggingUnit == null) return;
            final hex = layout.hitTest(details.localPosition);
            if (hex != _hoverHex) setState(() => _hoverHex = hex);
          },
          onPanEnd: (_) {
            if (_draggingUnit != null && _hoverHex != null && HexGrid.isPlayerSide(_hoverHex!.row)) {
              gc.moveUnitToBoard(_draggingUnit!, _hoverHex!.row, _hoverHex!.col);
            }
            setState(() {
              _draggingUnit = null;
              _hoverHex = null;
            });
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(3, 2, 3, 2),
            child: CustomPaint(
              size: Size.infinite,
              painter: BoardPainter(
                set: gc.set,
                viewedPlayer: gc.viewedPlayer,
                combat: gc.activeCombat,
                isCombat: gc.match.phase == MatchPhase.combat,
                isScouting: gc.isScouting,
                selectedUnitId: gc.selectedUnitId,
                itemEquipMode: gc.selectedItemId != null,
                cursorHex: _gamepadActive && _focusZone == FocusZone.board
                    ? HexCoord(_cursorRow, _cursorCol)
                    : null,
                hoverHex: _hoverHex,
                spotlightHexes: gc.match.spotlightHexes,
                animTime: _animTime,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildBenchRow() {
    final bench = gc.viewedPlayer;
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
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
              width: 56,
              child: PixelButton(
                label: 'BÁN',
                icon: Icons.sell,
                color: PixelTheme.red,
                fontSize: 9.5,
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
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
    final isCursor = _gamepadActive && _focusZone == FocusZone.bench && _benchCursor == index;

    return GestureDetector(
      onTap: () {
        setState(() => _gamepadActive = false);
        _onBenchTap(index);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: isSelected ? PixelTheme.gold.withValues(alpha: 0.22) : PixelTheme.bg,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: isCursor || isSelected
                ? PixelTheme.gold
                : unit?.isChosen == true
                    ? const Color(0xFFFBBF24)
                    : (champ != null ? PixelTheme.costColor(champ.cost) : PixelTheme.border),
            width: (isCursor || isSelected) ? 2.0 : 1.0,
          ),
        ),
        child: champ != null && unit != null
            ? Stack(
                alignment: Alignment.center,
                children: [
                  PixelUnitIcon(champion: champ, size: 36),
                  Positioned(
                    top: 0,
                    child: Text(
                      '★' * unit.starLevel,
                      style: TextStyle(
                        fontSize: 8,
                        shadows: const [Shadow(color: Colors.black, blurRadius: 2)],
                        color: unit.starLevel == 3 ? PixelTheme.gold : unit.starLevel == 2 ? Colors.white : const Color(0xFFD97706),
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
                              PixelItemIcon(item: ItemsData.byId(iid)!, size: 10),
                        ],
                      ),
                    ),
                ],
              )
            : null,
      ),
    );
  }

  Widget _buildRightPanel() {
    final ranked = gc.match.rankedPlayers;
    return Container(
      width: 126,
      padding: const EdgeInsets.all(5),
      decoration: const BoxDecoration(
        color: PixelTheme.panel,
        border: Border(left: BorderSide(color: PixelTheme.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'XẾP HẠNG (SOI)',
            textAlign: TextAlign.center,
            style: TextStyle(color: PixelTheme.textMuted, fontSize: 8.8, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 3),
          Expanded(
            flex: 6,
            child: ListView.separated(
              itemCount: ranked.length,
              separatorBuilder: (_, _) => const SizedBox(height: 2),
              itemBuilder: (_, idx) {
                final p = ranked[idx];
                final isViewed = gc.viewedPlayer.id == p.id;
                final isCurrentOpp = !gc.match.isPvERound && gc.match.currentOpponentId == p.id;
                return InkWell(
                  onTap: () => gc.setScout(p.id),
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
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
                        Container(
                          width: 5,
                          height: 12,
                          color: p.alive ? parseHexColor(p.avatarColorHex) : Colors.white24,
                        ),
                        const SizedBox(width: 3),
                        Expanded(
                          child: Text(
                            '${isCurrentOpp ? '⚔' : ''}${p.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.alive ? PixelTheme.textPrimary : Colors.white38,
                              fontSize: 8.8,
                              fontWeight: p.isHuman ? FontWeight.w900 : FontWeight.w700,
                              decoration: p.alive ? null : TextDecoration.lineThrough,
                            ),
                          ),
                        ),
                        if (p.lastHpDelta < 0)
                          Padding(
                            padding: const EdgeInsets.only(right: 2),
                            child: Text(
                              '${p.lastHpDelta}',
                              style: const TextStyle(
                                color: Color(0xFFFCA5A5),
                                fontSize: 8.2,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        Text(
                          '${p.hp}',
                          style: TextStyle(
                            color: p.hp > 50 ? PixelTheme.green : p.hp > 20 ? PixelTheme.gold : PixelTheme.red,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const Divider(color: PixelTheme.border, height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('TÚI ĐỒ', style: TextStyle(color: PixelTheme.textMuted, fontSize: 8.8, fontWeight: FontWeight.w900)),
              if (gc.human.duplicators > 0) ...[
                const SizedBox(width: 4),
                Text('×${gc.human.duplicators}', style: const TextStyle(color: PixelTheme.cyan, fontSize: 8.5, fontWeight: FontWeight.w900)),
              ],
            ],
          ),
          const SizedBox(height: 3),
          Expanded(
            flex: 3,
            child: gc.human.itemBag.isEmpty
                ? const Center(child: Text('Trống', style: TextStyle(color: Colors.white24, fontSize: 9)))
                : GridView.builder(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      mainAxisSpacing: 3,
                      crossAxisSpacing: 3,
                    ),
                    itemCount: gc.human.itemBag.length,
                    itemBuilder: (_, idx) {
                      final iid = gc.human.itemBag[idx];
                      final item = ItemsData.byId(iid);
                      if (item == null) return const SizedBox.shrink();
                      final isSel = gc.selectedItemId == iid ||
                          (_gamepadActive && _focusZone == FocusZone.items && _itemCursor == idx);
                      return InkWell(
                        onTap: () => gc.selectItem(iid),
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSel ? PixelTheme.green.withValues(alpha: 0.28) : PixelTheme.bg,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: isSel ? PixelTheme.green : PixelTheme.border, width: isSel ? 1.8 : 1),
                          ),
                          child: PixelItemIcon(item: item, size: 24),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildShopBar() {
    final h = gc.human;
    final xpNeed = ShopManager.xpNeededFor(h.level);

    return Container(
      height: 88,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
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
                    Text('LV.${h.level}', style: const TextStyle(color: PixelTheme.cyan, fontSize: 11, fontWeight: FontWeight.w900)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: h.level >= PlayerState.maxLevel ? 1 : (h.xp / xpNeed).clamp(0.0, 1.0),
                        backgroundColor: PixelTheme.bg,
                        color: PixelTheme.cyan,
                        minHeight: 6,
                      ),
                    ),
                  ],
                ),
                PixelButton(
                  label: 'Mua XP 4g [L1]',
                  fontSize: 9.2,
                  color: const Color(0xFF1D4ED8),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  onPressed: gc.buyXp,
                ),
                PixelButton(
                  label: h.freeRerolls > 0 ? 'Đổi FREE (${h.freeRerolls})' : 'Đổi Shop 2g [X]',
                  fontSize: 9.2,
                  color: const Color(0xFFB45309),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  onPressed: gc.rerollShop,
                ),
              ],
            ),
          ),
          const SizedBox(width: 5),
          Expanded(
            child: Row(
              children: [
                for (int i = 0; i < 5; i++)
                  Expanded(child: _buildShopCard(i, h.shop[i])),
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
                    const Icon(Icons.monetization_on, color: PixelTheme.gold, size: 14),
                    const SizedBox(width: 2),
                    Text('${h.gold}g', style: const TextStyle(color: PixelTheme.gold, fontSize: 13.5, fontWeight: FontWeight.w900)),
                    const SizedBox(width: 3),
                    Text('+${h.currentInterest}', style: const TextStyle(color: PixelTheme.green, fontSize: 9.5, fontWeight: FontWeight.bold)),
                  ],
                ),
                PixelButton(
                  label: h.shopLocked ? 'Mở Shop' : 'Khóa',
                  fontSize: 9,
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  color: h.shopLocked ? PixelTheme.cyan.withValues(alpha: 0.25) : PixelTheme.panelLight,
                  onPressed: gc.toggleShopLock,
                ),
                PixelButton(
                  label: gc.match.phase == MatchPhase.combat ? 'ĐANG ĐÁNH' : 'CHIẾN!',
                  fontSize: 11,
                  color: gc.match.phase == MatchPhase.combat ? PixelTheme.border : PixelTheme.green,
                  textColor: gc.match.phase == MatchPhase.combat ? PixelTheme.textMuted : Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  onPressed: gc.match.phase == MatchPhase.planning ? gc.startCombatNow : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Commercial full-art Pixel Portrait Shop Card with upgrade highlight!
  Widget _buildShopCard(int index, ShopSlot slot) {
    final isCursor = _gamepadActive && _focusZone == FocusZone.shop && _shopCursor == index;
    if (slot.isEmpty) {
      return Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: PixelTheme.bg.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: isCursor ? PixelTheme.gold : PixelTheme.border, width: isCursor ? 2 : 1),
        ),
        child: const Center(child: Text('ĐÃ MUA', style: TextStyle(color: Colors.white12, fontSize: 9))),
      );
    }

    final champ = gc.set.getChampion(slot.championId!);
    if (champ == null) return const SizedBox.shrink();
    final costColor = PixelTheme.costColor(champ.cost);
    final canAfford = gc.human.gold >= slot.cost;
    final mergeStar = ShopManager.predictedMergeStar(gc.human, slot);

    return GestureDetector(
      onTap: () => gc.buyShopSlot(index),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(6),
          gradient: PixelTheme.costGradient(champ.cost),
          border: Border.all(
            color: isCursor || mergeStar > 0
                ? PixelTheme.gold
                : slot.isChosen
                    ? const Color(0xFFFDE047)
                    : costColor,
            width: (isCursor || mergeStar > 0 || slot.isChosen) ? 2.4 : 1.3,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: Opacity(
          opacity: canAfford ? 1.0 : 0.6,
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Full-card commercial 16-bit portrait!
              Positioned.fill(
                bottom: 20,
                child: PixelUnitIcon(champion: champ, size: 70),
              ),
              // Dark gradient scrim for trait/name readability
              const Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xAA080D16), Color(0xEE080D16)],
                      stops: [0.35, 0.72, 1.0],
                    ),
                  ),
                ),
              ),
              // Top-left special/upgrade badges
              Positioned(
                top: 2,
                left: 2,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (mergeStar > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: PixelTheme.gold,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          'NÂNG $mergeStar★!',
                          style: const TextStyle(color: Colors.black, fontSize: 7, fontWeight: FontWeight.w900),
                        ),
                      )
                    else if (slot.isChosen)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          gc.set.mechanic == SetMechanic.headliner ? 'SIÊU SAO' : 'TINH ANH',
                          style: const TextStyle(color: Colors.black, fontSize: 6.8, fontWeight: FontWeight.w900),
                        ),
                      ),
                    if (champ.isDragon)
                      Container(
                        margin: const EdgeInsets.only(top: 1),
                        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
                        decoration: BoxDecoration(color: PixelTheme.green, borderRadius: BorderRadius.circular(3)),
                        child: const Text('2 Ô', style: TextStyle(color: Colors.black, fontSize: 6.5, fontWeight: FontWeight.w900)),
                      ),
                  ],
                ),
              ),
              // Traits above footer
              Positioned(
                left: 3,
                right: 3,
                bottom: 20,
                child: Text(
                  champ.traits
                      .take(2)
                      .map((tid) => '${gc.set.getTrait(tid)?.name ?? tid}${slot.bonusTraitId == tid ? '+' : ''}')
                      .join(' • '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFE2E8F0),
                    fontSize: 7.4,
                    fontWeight: FontWeight.bold,
                    shadows: [Shadow(color: Colors.black, blurRadius: 2)],
                  ),
                ),
              ),
              // Name & gold footer
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  height: 19,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  color: Color.lerp(costColor, Colors.black, 0.65),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          champ.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.w900),
                        ),
                      ),
                      Text(
                        '${slot.cost}g',
                        style: const TextStyle(color: PixelTheme.gold, fontSize: 9.2, fontWeight: FontWeight.w900),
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
  // 5 Distinct Seasonal Event Overlays
  // ==========================================================
  Widget _buildPortalOverlay() {
    final ids = gc.match.offeredPortalIds;
    return _ModalBackdrop(
      title: 'CỔNG DỊCH CHUYỂN HEXTECH (MÙA 6)',
      subtitle: 'Chọn 1 luật chơi đặc biệt áp dụng suốt cả ván đấu',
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

  Widget _buildCarouselOverlay() {
    final offers = gc.match.carouselOffers;
    return _ModalBackdrop(
      title: 'VÒNG ĐI CHỢ • MÙA 1 (VÒNG ${gc.match.stageLabel})',
      subtitle: 'Chọn 1 tướng kèm trang bị miễn phí về hàng chờ!',
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: [
          for (int i = 0; i < offers.length; i++)
            _buildCarouselCard(i, offers[i]),
        ],
      ),
    );
  }

  Widget _buildCarouselCard(int idx, Map<String, dynamic> offer) {
    final champ = gc.set.getChampion(offer['championId'] as String);
    final item = ItemsData.byId(offer['itemId'] as String);
    if (champ == null || item == null) return const SizedBox.shrink();
    final focused = _gamepadActive && _shopCursor == idx;
    return InkWell(
      onTap: () => gc.pickCarouselOffer(idx),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 108,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: PixelTheme.panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: focused ? PixelTheme.gold : PixelTheme.costColor(champ.cost),
            width: focused ? 2.6 : 1.8,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelUnitIcon(champion: champ, size: 64),
            const SizedBox(height: 4),
            Text(champ.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w900)),
            const SizedBox(height: 3),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PixelItemIcon(item: item, size: 18),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(item.shortName, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: PixelTheme.gold, fontSize: 9.5, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAugmentOverlay() {
    final ids = gc.match.offeredAugmentIds;
    return _ModalBackdrop(
      title: 'LÕI CÔNG NGHỆ • VÒNG ${gc.match.stageLabel}',
      subtitle: 'Chọn 1 Lõi nâng cấp cho toàn đội',
      footer: PixelButton(
        label: gc.match.augmentRerollUsed ? 'Đã hết lượt đổi' : 'Đổi 3 Lõi mới (1 lần FREE) [X]',
        color: gc.match.augmentRerollUsed ? PixelTheme.border : PixelTheme.cyan,
        textColor: gc.match.augmentRerollUsed ? PixelTheme.textMuted : Colors.black,
        onPressed: gc.match.augmentRerollUsed ? null : gc.rerollAugments,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          for (int i = 0; i < ids.length; i++)
            if (AugmentsData.byId(ids[i]) != null) ...[
              _buildChoiceCard(
                badge: AugmentsData.byId(ids[i])!.tier.displayName.toUpperCase(),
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
                  if (o['type'] == 'item' && ItemsData.byId(o['id'] as String) != null)
                    PixelItemIcon(item: ItemsData.byId(o['id'] as String)!, size: 34)
                  else if (o['type'] == 'duplicator')
                    Image.asset('assets/items/duplicator.png', width: 34, height: 34, filterQuality: FilterQuality.none)
                  else
                    const Icon(Icons.monetization_on, color: PixelTheme.gold, size: 34),
                  const SizedBox(height: 6),
                  Text(
                    o['label'] as String,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: PixelTheme.textPrimary, fontSize: 10.5, fontWeight: FontWeight.w900),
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
            desc: 'Đổi $hearts ♥ lấy ~${estGold}g Vàng${hearts >= 35 ? ' + Trang bị lớn!' : '!'}',
            color: PixelTheme.green,
            focused: false,
            onTap: () => gc.resolveHeartsteelCashout(cashout: true),
          ),
          const SizedBox(width: 14),
          _buildChoiceCard(
            badge: 'MẠO HIỂM',
            title: 'Cược Gấp Đôi!',
            desc: 'Giữ lại $hearts ♥ và nhân 2× Trái Tim kiếm được trong 4 vòng tới!',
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
          border: Border.all(color: focused ? PixelTheme.gold : color, width: focused ? 3.0 : 2.0),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: color.withValues(alpha: 0.2), borderRadius: BorderRadius.circular(4)),
              child: Text(badge, style: TextStyle(color: color, fontSize: 9, fontWeight: FontWeight.w900)),
            ),
            const SizedBox(height: 8),
            Text(title, textAlign: TextAlign.center, style: const TextStyle(color: PixelTheme.textPrimary, fontSize: 12.5, fontWeight: FontWeight.w900)),
            const SizedBox(height: 6),
            Text(desc, textAlign: TextAlign.center, style: const TextStyle(color: PixelTheme.textMuted, fontSize: 10.5)),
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
          border: Border.all(color: rank == 1 ? PixelTheme.gold : (isWin ? PixelTheme.green : PixelTheme.red), width: 2.2),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              rank == 1 ? 'QUÁN QUÂN • HẠNG 1!' : 'KẾT THÚC • HẠNG #$rank',
              style: TextStyle(
                color: rank == 1 ? PixelTheme.gold : (isWin ? PixelTheme.green : PixelTheme.red),
                fontSize: 21,
                fontWeight: FontWeight.w900,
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
                          Text('#${gc.match.rankOf(p.id)}', style: TextStyle(color: p.isHuman ? PixelTheme.gold : PixelTheme.textMuted, fontWeight: FontWeight.w900, fontSize: 11)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(p.name, style: TextStyle(color: p.isHuman ? PixelTheme.gold : PixelTheme.textPrimary, fontWeight: p.isHuman ? FontWeight.w900 : FontWeight.normal, fontSize: 11.5)),
                          ),
                          Text('${p.hp} HP', style: const TextStyle(color: PixelTheme.textMuted, fontSize: 11)),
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
                    final next = GameController.newMatch(gc.set, difficulty: gc.match.difficulty);
                    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => GameScreen(controller: next)));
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
          Text(title, style: const TextStyle(color: PixelTheme.gold, fontSize: 15.5, fontWeight: FontWeight.w900, letterSpacing: 0.8)),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(color: PixelTheme.textMuted, fontSize: 11)),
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
