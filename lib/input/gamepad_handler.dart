import 'package:flutter/services.dart';

enum FocusZone { board, bench, shop, items }

enum GameInputAction {
  moveUp,
  moveDown,
  moveLeft,
  moveRight,
  confirm, // A / Enter / Space
  cancel, // B / Esc / Backspace
  reroll, // X / R
  sellOrInspect, // Y / S
  buyXp, // L1 / Q
  cycleZoneOrSpeed, // R1 / E
  pauseMenu, // Start / P
  startCombat, // Select / F
  zoomIn, // R2 / = / +
  zoomOut, // L2 / -
  resetCamera, // Thumbstick / 0
}

/// Maps physical Retroid Pocket 4 Pro Android gamepad KeyEvents and desktop keyboard keys.
class GamepadHandler {
  static GameInputAction? mapKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return null;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowUp ||
        key == LogicalKeyboardKey.keyW) {
      return GameInputAction.moveUp;
    }
    if (key == LogicalKeyboardKey.arrowDown) {
      return GameInputAction.moveDown;
    }
    if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.keyA) {
      return GameInputAction.moveLeft;
    }
    if (key == LogicalKeyboardKey.arrowRight ||
        key == LogicalKeyboardKey.keyD) {
      return GameInputAction.moveRight;
    }
    if (key == LogicalKeyboardKey.gameButtonA ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.space) {
      return GameInputAction.confirm;
    }
    if (key == LogicalKeyboardKey.gameButtonB ||
        key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.backspace) {
      return GameInputAction.cancel;
    }
    if (key == LogicalKeyboardKey.gameButtonX ||
        key == LogicalKeyboardKey.keyR) {
      return GameInputAction.reroll;
    }
    if (key == LogicalKeyboardKey.gameButtonY ||
        key == LogicalKeyboardKey.keyS) {
      return GameInputAction.sellOrInspect;
    }
    if (key == LogicalKeyboardKey.gameButtonLeft1 ||
        key == LogicalKeyboardKey.keyQ) {
      return GameInputAction.buyXp;
    }
    if (key == LogicalKeyboardKey.gameButtonRight1 ||
        key == LogicalKeyboardKey.keyE) {
      return GameInputAction.cycleZoneOrSpeed;
    }
    if (key == LogicalKeyboardKey.gameButtonRight2 ||
        key == LogicalKeyboardKey.equal ||
        key == LogicalKeyboardKey.numpadAdd) {
      return GameInputAction.zoomIn;
    }
    if (key == LogicalKeyboardKey.gameButtonLeft2 ||
        key == LogicalKeyboardKey.minus ||
        key == LogicalKeyboardKey.numpadSubtract) {
      return GameInputAction.zoomOut;
    }
    if (key == LogicalKeyboardKey.gameButtonThumbRight ||
        key == LogicalKeyboardKey.digit0) {
      return GameInputAction.resetCamera;
    }
    if (key == LogicalKeyboardKey.gameButtonStart ||
        key == LogicalKeyboardKey.keyP) {
      return GameInputAction.pauseMenu;
    }
    if (key == LogicalKeyboardKey.gameButtonSelect ||
        key == LogicalKeyboardKey.keyF) {
      return GameInputAction.startCombat;
    }
    return null;
  }
}
