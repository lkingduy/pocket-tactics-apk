import 'dart:math' as math;
import 'package:flutter/painting.dart';

/// Manages zoom & pan camera transform for the TFT hex board.
/// Coordinates in "board space" match the unzoomed layout produced by
/// `HexGrid.computeLayout(viewportSize)`.
class BoardCamera {
  static const double minScale = 0.85;
  static const double maxScale = 2.6;

  double scale;
  Offset offset; // Translation in screen pixels after scaling

  BoardCamera({
    this.scale = 1.0,
    this.offset = Offset.zero,
  });

  bool get isDefault =>
      (scale - 1.0).abs() < 0.01 && offset.distance < 1.0;

  bool get isZoomed => scale > 1.04;

  /// Converts a point in viewport/screen coordinates to board coordinates.
  Offset screenToBoard(Offset screenPoint) {
    return Offset(
      (screenPoint.dx - offset.dx) / scale,
      (screenPoint.dy - offset.dy) / scale,
    );
  }

  /// Converts a point in board coordinates to viewport/screen coordinates.
  Offset boardToScreen(Offset boardPoint) {
    return Offset(
      boardPoint.dx * scale + offset.dx,
      boardPoint.dy * scale + offset.dy,
    );
  }

  /// Clamps translation so the board never drifts out of the viewport.
  void clamp(Size viewport) {
    scale = scale.clamp(minScale, maxScale);
    if (viewport.isEmpty) return;

    final scaledW = viewport.width * scale;
    final scaledH = viewport.height * scale;

    if (scale <= 1.0) {
      // Center board cleanly when zoomed out or at fit level
      offset = Offset(
        (viewport.width - scaledW) / 2.0,
        (viewport.height - scaledH) / 2.0,
      );
      return;
    }

    // Allow modest overscroll margin so corner hexes are easy to reach
    final padX = math.min(48.0, viewport.width * 0.08);
    final padY = math.min(36.0, viewport.height * 0.08);
    final minX = viewport.width - scaledW - padX;
    final maxX = padX;
    final minY = viewport.height - scaledH - padY;
    final maxY = padY;
    offset = Offset(
      offset.dx.clamp(minX, maxX),
      offset.dy.clamp(minY, maxY),
    );
  }

  /// Zooms smoothly around [focalPoint] (in screen coordinates).
  void zoomAt(double newScale, Offset focalPoint, Size viewport) {
    final target = newScale.clamp(minScale, maxScale);
    final boardPoint = screenToBoard(focalPoint);
    scale = target;
    offset = Offset(
      focalPoint.dx - boardPoint.dx * scale,
      focalPoint.dy - boardPoint.dy * scale,
    );
    clamp(viewport);
  }

  /// Multiplies current zoom by [factor] around [focalPoint].
  void zoomBy(double factor, Offset focalPoint, Size viewport) {
    zoomAt(scale * factor, focalPoint, viewport);
  }

  /// Translates the camera by [delta] screen pixels.
  void panBy(Offset delta, Size viewport) {
    offset = offset + delta;
    clamp(viewport);
  }

  /// Resets camera to default fit view.
  void reset() {
    scale = 1.0;
    offset = Offset.zero;
  }

  /// Applies the camera transform to a canvas.
  void applyToCanvas(Canvas canvas) {
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale, scale);
  }

  /// Copies state from another camera instance.
  BoardCamera clone() => BoardCamera(scale: scale, offset: offset);
}
