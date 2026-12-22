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
      gc.stepFrame(dt);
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

  // ==========================================================
  // Gamepad Input Handling
  // ==========================================================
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
      } else if (action == GameInputAction.confirm &&
          gc.match.offeredAugmentIds.isNotEmpty) {
        final idx = _shopCursor.clamp(0, gc.match.offeredAugmentIds.length - 1);
        gc.pickAugment(gc.match.offeredAugmentIds[idx]);
      }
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
          final next = (order.indexOf(_focusZone) + 1) % order.length;
          _focusZone = order[next];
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
    if (unit != null) {
      _showUnitInspector(unit);
    }
  }

  // ==========================================================
  // Touch Board & Bench Logic
  // ==========================================================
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

    if (targetUnit != null) {
      gc.selectUnit(targetUnit.id);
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

    if (targetUnit != null) {
      gc.selectUnit(targetUnit.id);
    }
  }

  // ==========================================================
  // Dialogs & Overlays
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
          constraints: const BoxConstraints(maxWidth: 400),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: PixelTheme.bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: PixelTheme.costColor(champ.cost)),
                      ),
                      child: PixelUnitIcon(champion: champ, size: 44),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${champ.name} ${'★' * unit.starLevel}${unit.isChosen ? ' [TINH ANH]' : ''}',
                            style: TextStyle(
                              color: unit.isChosen
                                  ? PixelTheme.gold
                                  : PixelTheme.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Wrap(
                            spacing: 4,
                            children: [
                              for (final tid in champ.traits)
                                if (gc.set.getTrait(tid) != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: gc.set.getTrait(tid)!.color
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
                    style: const TextStyle(
                      color: PixelTheme.textPrimary,
                      fontSize: 10.5,
                    ),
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
                            avatar: PixelItemIcon(item: ItemsData.byId(iid)!, size: 16),
                            label: Text(
                              ItemsData.byId(iid)!.name,
                              style: const TextStyle(fontSize: 10),
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (!readOnly && gc.match.phase != MatchPhase.combat)
                      PixelButton(
                        label: 'Bán (+${sellPrice}g)',
                        color: PixelTheme.red,
                        icon: Icons.sell,
                        onPressed: () {
                          gc.sellUnit(unit);
                          Navigator.of(ctx).pop();
                        },
                      ),
                    const SizedBox(width: 8),
                    PixelButton(
                      label: 'Đóng',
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
                  style: const TextStyle(
                    color: PixelTheme.gold,
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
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
              if (gc.statusToast != null)
                Positioned(
                  top: 38,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xE6111827),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: PixelTheme.gold, width: 1.5),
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
              if (gc.match.phase == MatchPhase.augmentSelect)
                _buildAugmentOverlay(),
              if (gc.match.phase == MatchPhase.gameOver)
                _buildGameOverOverlay(),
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
              border: Border.all(color: gc.set.primaryColor, width: 1),
            ),
            child: Text(
              gc.set.mechanic.shortBadge,
              style: TextStyle(
                color: gc.set.primaryColor,
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            'VÒNG ${m.stageLabel}',
            style: const TextStyle(
              color: PixelTheme.gold,
              fontSize: 12,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            gc.match.phase == MatchPhase.combat
                ? 'ĐANG GIAO TRANH • vs $oppLabel'
                : 'CHUẨN BỊ • kế tiếp: $oppLabel',
            style: const TextStyle(
              color: PixelTheme.textMuted,
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (gc.isScouting) ...[
            const SizedBox(width: 8),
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
                  'Đang xem: ${gc.viewedPlayer.name} (Chạm về sân)',
                  style: const TextStyle(
                    color: PixelTheme.cyan,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
          const Spacer(),
          Text(
            'Đội hình: ${gc.humanUsedSlots}/${gc.human.maxTeamSlots}',
            style: TextStyle(
              color: gc.humanUsedSlots < gc.human.maxTeamSlots
                  ? PixelTheme.gold
                  : PixelTheme.green,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 8),
          PixelButton(
            label: '${gc.match.combatSpeed.toInt()}x',
            fontSize: 10,
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
            color: gc.match.combatSpeed > 1
                ? PixelTheme.gold.withValues(alpha: 0.25)
                : PixelTheme.panelLight,
            textColor:
                gc.match.combatSpeed > 1 ? PixelTheme.gold : PixelTheme.textPrimary,
            onPressed: gc.toggleSpeed,
          ),
          const SizedBox(width: 5),
          PixelButton(
            label: 'Đồ',
            icon: Icons.auto_fix_high,
            fontSize: 10,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            onPressed: () => showItemRecipesDialog(context),
          ),
          const SizedBox(width: 5),
          PixelButton(
            label: 'Menu',
            icon: Icons.pause,
            fontSize: 10,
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
      width: 118,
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
            style: TextStyle(
              color: PixelTheme.textMuted,
              fontSize: 9.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: syn.isEmpty
                ? const Center(
                    child: Text(
                      'Đặt tướng lên\nbàn cờ',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: PixelTheme.textMuted,
                        fontSize: 9.5,
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: syn.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 3),
                    itemBuilder: (_, idx) => _buildTraitBadge(syn[idx]),
                  ),
          ),
          if (gc.viewedPlayer.augmentIds.isNotEmpty) ...[
            const Divider(color: PixelTheme.border, height: 6),
            Wrap(
              spacing: 3,
              runSpacing: 3,
              children: [
                for (final aid in gc.viewedPlayer.augmentIds)
                  if (AugmentsData.byId(aid) != null)
                    Tooltip(
                      message: AugmentsData.byId(aid)!.description,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AugmentsData.byId(aid)!.tier.color
                              .withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(
                            color: AugmentsData.byId(aid)!.tier.color,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          'LÕI',
                          style: TextStyle(
                            color: AugmentsData.byId(aid)!.tier.color,
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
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
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
        decoration: BoxDecoration(
          color: active ? tierColor.withValues(alpha: 0.16) : PixelTheme.bg,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: active ? tierColor : PixelTheme.border,
            width: active ? 1.3 : 0.8,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 18,
              height: 18,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active ? tierColor : PixelTheme.panelLight,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '${at.count}',
                style: TextStyle(
                  color: active ? Colors.black : PixelTheme.textMuted,
                  fontSize: 10,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 5),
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
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    at.trait.tiers.map((t) => '${t.count}').join('/'),
                    style: const TextStyle(
                      color: PixelTheme.textMuted,
                      fontSize: 8,
                    ),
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
          side: BorderSide(color: trait.color, width: 1.5),
        ),
        title: Text(
          trait.name,
          style: TextStyle(
            color: trait.color,
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              trait.description,
              style: const TextStyle(color: PixelTheme.textPrimary, fontSize: 11.5),
            ),
            const SizedBox(height: 8),
            for (final tier in trait.tiers)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '(${tier.count}) ${tier.label}',
                  style: const TextStyle(color: PixelTheme.gold, fontSize: 11),
                ),
              ),
          ],
        ),
        actions: [
          PixelButton(
            label: 'Đóng',
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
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
            if (hex != _hoverHex) {
              setState(() => _hoverHex = hex);
            }
          },
          onPanEnd: (_) {
            if (_draggingUnit != null && _hoverHex != null) {
              if (HexGrid.isPlayerSide(_hoverHex!.row)) {
                gc.moveUnitToBoard(_draggingUnit!, _hoverHex!.row, _hoverHex!.col);
              }
            }
            setState(() {
              _draggingUnit = null;
              _hoverHex = null;
            });
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 3, 4, 2),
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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: const BoxDecoration(
        color: PixelTheme.panel,
        border: Border(top: BorderSide(color: PixelTheme.border)),
      ),
      child: Row(
        children: [
          for (int i = 0; i < PlayerState.maxBenchSize; i++)
            Expanded(
              child: _buildBenchSlot(i, bench.unitAtBench(i)),
            ),
          if (gc.selectedUnitId != null && !gc.isScouting) ...[
            const SizedBox(width: 4),
            SizedBox(
              width: 58,
              child: PixelButton(
                label: 'BÁN',
                icon: Icons.sell,
                color: PixelTheme.red,
                fontSize: 10,
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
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
    final isCursor =
        _gamepadActive && _focusZone == FocusZone.bench && _benchCursor == index;

    return GestureDetector(
      onTap: () {
        setState(() => _gamepadActive = false);
        _onBenchTap(index);
      },
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        decoration: BoxDecoration(
          color: isSelected
              ? PixelTheme.gold.withValues(alpha: 0.2)
              : PixelTheme.bg,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: isCursor
                ? PixelTheme.gold
                : isSelected
                    ? PixelTheme.gold
                    : unit?.isChosen == true
                        ? const Color(0xFFFBBF24)
                        : (champ != null
                            ? PixelTheme.costColor(champ.cost)
                            : PixelTheme.border),
            width: (isCursor || isSelected) ? 2.0 : 1.0,
          ),
        ),
        child: champ != null && unit != null
            ? Stack(
                alignment: Alignment.center,
                children: [
                  PixelUnitIcon(champion: champ, size: 30),
                  Positioned(
                    top: 1,
                    child: Text(
                      '★' * unit.starLevel,
                      style: TextStyle(
                        fontSize: 7.5,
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
                            Container(
                              width: 5,
                              height: 5,
                              margin: const EdgeInsets.symmetric(horizontal: 1),
                              color: ItemsData.byId(iid)?.color ?? Colors.white,
                            ),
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
      width: 118,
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
            style: TextStyle(
              color: PixelTheme.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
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
                return InkWell(
                  onTap: () => gc.setScout(p.id),
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                    decoration: BoxDecoration(
                      color: isViewed
                          ? PixelTheme.cyan.withValues(alpha: 0.18)
                          : PixelTheme.bg,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: p.isHuman
                            ? PixelTheme.gold
                            : isViewed
                                ? PixelTheme.cyan
                                : PixelTheme.border,
                        width: (p.isHuman || isViewed) ? 1.2 : 0.7,
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 12,
                          color: p.alive
                              ? parseHexColor(p.avatarColorHex)
                              : Colors.white24,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: p.alive
                                  ? PixelTheme.textPrimary
                                  : Colors.white38,
                              fontSize: 9.2,
                              fontWeight: p.isHuman
                                  ? FontWeight.w900
                                  : FontWeight.w600,
                              decoration:
                                  p.alive ? null : TextDecoration.lineThrough,
                            ),
                          ),
                        ),
                        Text(
                          '${p.hp}',
                          style: TextStyle(
                            color: p.hp > 50
                                ? PixelTheme.green
                                : p.hp > 20
                                    ? PixelTheme.gold
                                    : PixelTheme.red,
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
          const Divider(color: PixelTheme.border, height: 8),
          const Text(
            'TÚI TRANG BỊ',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: PixelTheme.textMuted,
              fontSize: 9,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 3),
          Expanded(
            flex: 3,
            child: gc.human.itemBag.isEmpty
                ? const Center(
                    child: Text(
                      'Trống',
                      style: TextStyle(color: Colors.white24, fontSize: 9.5),
                    ),
                  )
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
                          (_gamepadActive &&
                              _focusZone == FocusZone.items &&
                              _itemCursor == idx);
                      return InkWell(
                        onTap: () => gc.selectItem(iid),
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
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
      height: 82,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
      decoration: const BoxDecoration(
        color: PixelTheme.panel,
        border: Border(top: BorderSide(color: PixelTheme.gold, width: 1.2)),
      ),
      child: Row(
        children: [
          // Economy & Actions Column
          SizedBox(
            width: 112,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Text(
                      'LV.${h.level}',
                      style: const TextStyle(
                        color: PixelTheme.cyan,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: LinearProgressIndicator(
                        value: h.level >= PlayerState.maxLevel
                            ? 1
                            : (h.xp / xpNeed).clamp(0.0, 1.0),
                        backgroundColor: PixelTheme.bg,
                        color: PixelTheme.cyan,
                        minHeight: 5,
                      ),
                    ),
                  ],
                ),
                PixelButton(
                  label: 'Mua XP 4g [L1]',
                  fontSize: 9.5,
                  color: const Color(0xFF1D4ED8),
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  onPressed: gc.buyXp,
                ),
                PixelButton(
                  label: h.freeRerolls > 0
                      ? 'Đổi FREE (${h.freeRerolls}) [X]'
                      : 'Đổi Shop 2g [X]',
                  fontSize: 9.5,
                  color: const Color(0xFFB45309),
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  onPressed: gc.rerollShop,
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // 5 Shop Cards
          Expanded(
            child: Row(
              children: [
                for (int i = 0; i < 5; i++)
                  Expanded(child: _buildShopCard(i, h.shop[i])),
              ],
            ),
          ),
          const SizedBox(width: 6),
          // Gold + Lock + Fight Button
          SizedBox(
            width: 98,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.monetization_on,
                        color: PixelTheme.gold, size: 14),
                    const SizedBox(width: 3),
                    Text(
                      '${h.gold}g',
                      style: const TextStyle(
                        color: PixelTheme.gold,
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '+${h.currentInterest}',
                      style: const TextStyle(
                        color: PixelTheme.green,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: PixelButton(
                        label: h.shopLocked ? 'Mở' : 'Khóa',
                        fontSize: 9,
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        color: h.shopLocked
                            ? PixelTheme.cyan.withValues(alpha: 0.25)
                            : PixelTheme.panelLight,
                        onPressed: gc.toggleShopLock,
                      ),
                    ),
                  ],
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
                  padding: const EdgeInsets.symmetric(vertical: 7),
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
            width: isCursor ? 2 : 1,
          ),
        ),
        child: const Center(
          child: Text('ĐÃ MUA', style: TextStyle(color: Colors.white12, fontSize: 9)),
        ),
      );
    }

    final champ = gc.set.getChampion(slot.championId!);
    if (champ == null) return const SizedBox.shrink();
    final costColor = PixelTheme.costColor(champ.cost);
    final canAfford = gc.human.gold >= slot.cost;

    return GestureDetector(
      onTap: () => gc.buyShopSlot(index),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: slot.isChosen
              ? const Color(0xFF33260A)
              : PixelTheme.bg,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isCursor
                ? PixelTheme.gold
                : slot.isChosen
                    ? const Color(0xFFFBBF24)
                    : costColor,
            width: (isCursor || slot.isChosen) ? 2.2 : 1.3,
          ),
        ),
        child: Opacity(
          opacity: canAfford ? 1.0 : 0.62,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Row(
                  children: [
                    PixelUnitIcon(champion: champ, size: 32),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (slot.isChosen)
                            const Text(
                              '★ TINH ANH',
                              style: TextStyle(
                                color: PixelTheme.gold,
                                fontSize: 7.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          for (final tid in champ.traits.take(2))
                            if (gc.set.getTrait(tid) != null)
                              Text(
                                '${gc.set.getTrait(tid)!.name}${slot.bonusTraitId == tid ? '+' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: gc.set.getTrait(tid)!.color,
                                  fontSize: 8.2,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                decoration: BoxDecoration(
                  color: costColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        champ.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: PixelTheme.textPrimary,
                          fontSize: 9.2,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      '${slot.cost}g',
                      style: const TextStyle(
                        color: PixelTheme.gold,
                        fontSize: 9.2,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAugmentOverlay() {
    final ids = gc.match.offeredAugmentIds;
    return Container(
      color: const Color(0xCC060912),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'CHỌN LÕI CÔNG NGHỆ • VÒNG ${gc.match.stageLabel}',
            style: const TextStyle(
              color: PixelTheme.gold,
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (int i = 0; i < ids.length; i++)
                if (AugmentsData.byId(ids[i]) != null) ...[
                  _buildAugmentCard(AugmentsData.byId(ids[i])!, i == _shopCursor && _gamepadActive),
                  if (i < ids.length - 1) const SizedBox(width: 12),
                ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAugmentCard(dynamic aug, bool focused) {
    final Color color = aug.tier.color as Color;
    return InkWell(
      onTap: () => gc.pickAugment(aug.id as String),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 190,
        height: 170,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: PixelTheme.panel,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: focused ? PixelTheme.gold : color,
            width: focused ? 3.0 : 2.0,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                (aug.tier.displayName as String).toUpperCase(),
                style: TextStyle(
                  color: color,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              aug.name as String,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: PixelTheme.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              aug.description as String,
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
    return Container(
      color: const Color(0xD9060912),
      alignment: Alignment.center,
      child: Container(
        width: 440,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: PixelTheme.panel,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: rank == 1 ? PixelTheme.gold : (isWin ? PixelTheme.green : PixelTheme.red),
            width: 2.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              rank == 1 ? 'QUÁN QUÂN • HẠNG 1!' : 'KẾT THÚC • HẠNG #$rank',
              style: TextStyle(
                color: rank == 1 ? PixelTheme.gold : (isWin ? PixelTheme.green : PixelTheme.red),
                fontSize: 22,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${gc.set.name} • Dừng ở vòng ${gc.match.stageLabel}',
              style: const TextStyle(color: PixelTheme.textMuted, fontSize: 11.5),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 130,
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
                              color: p.isHuman ? PixelTheme.gold : PixelTheme.textMuted,
                              fontWeight: FontWeight.w900,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              p.name,
                              style: TextStyle(
                                color: p.isHuman ? PixelTheme.gold : PixelTheme.textPrimary,
                                fontWeight: p.isHuman ? FontWeight.w900 : FontWeight.normal,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                          Text(
                            '${p.hp} HP',
                            style: const TextStyle(color: PixelTheme.textMuted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                PixelButton(
                  label: 'Chơi lại mùa này',
                  color: PixelTheme.gold,
                  textColor: Colors.black,
                  icon: Icons.replay,
                  onPressed: () {
                    final next = GameController.newMatch(gc.set);
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => GameScreen(controller: next)),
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
