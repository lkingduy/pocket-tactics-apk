import 'dart:math' as math;
import 'dart:ui';

/// 7 columns x 8 rows odd-r offset hex grid (rows 0-3 enemy, 4-7 player).
class HexCoord {
  final int row;
  final int col;
  const HexCoord(this.row, this.col);

  @override
  bool operator ==(Object other) =>
      other is HexCoord && other.row == row && other.col == col;

  @override
  int get hashCode => Object.hash(row, col);

  @override
  String toString() => '($row,$col)';
}

class HexGrid {
  static const int rows = 8;
  static const int cols = 7;
  static const int playerMinRow = 4;
  static const int playerMaxRow = 7;

  static bool inBounds(int row, int col) =>
      row >= 0 && row < rows && col >= 0 && col < cols;

  static bool isPlayerSide(int row) => row >= playerMinRow && row < rows;

  /// Converts odd-r offset (row, col) to cube coordinates (x, y, z).
  static (int, int, int) toCube(int row, int col) {
    final x = col - ((row - (row & 1)) ~/ 2);
    final z = row;
    final y = -x - z;
    return (x, y, z);
  }

  static int hexDistance(int r1, int c1, int r2, int c2) {
    final (x1, y1, z1) = toCube(r1, c1);
    final (x2, y2, z2) = toCube(r2, c2);
    final dx = (x1 - x2).abs();
    final dy = (y1 - y2).abs();
    final dz = (z1 - z2).abs();
    return math.max(dx, math.max(dy, dz));
  }

  /// Odd-r offset neighbors.
  static List<HexCoord> neighbors(int row, int col) {
    final even = (row & 1) == 0;
    final offsets = even
        ? const [
            (0, -1), (0, 1), (-1, -1), (-1, 0), (1, -1), (1, 0),
          ]
        : const [
            (0, -1), (0, 1), (-1, 0), (-1, 1), (1, 0), (1, 1),
          ];
    final result = <HexCoord>[];
    for (final (dr, dc) in offsets) {
      final nr = row + dr;
      final nc = col + dc;
      if (inBounds(nr, nc)) result.add(HexCoord(nr, nc));
    }
    return result;
  }

  /// Returns the next unoccupied adjacent hex moving toward (tr, tc), or null if blocked.
  static HexCoord? nextStepToward(
    int fromRow,
    int fromCol,
    int targetRow,
    int targetCol,
    Set<HexCoord> occupied,
  ) {
    final start = HexCoord(fromRow, fromCol);
    final goal = HexCoord(targetRow, targetCol);
    if (start == goal) return null;

    // Fast greedy neighbor check first, falling back to BFS.
    final queue = <HexCoord>[start];
    final cameFrom = <HexCoord, HexCoord?>{start: null};
    HexCoord? closest = start;
    int closestDist = hexDistance(fromRow, fromCol, targetRow, targetCol);

    while (queue.isNotEmpty) {
      final current = queue.removeAt(0);
      for (final next in neighbors(current.row, current.col)) {
        if (cameFrom.containsKey(next)) continue;
        if (occupied.contains(next) && next != goal) continue;
        cameFrom[next] = current;
        final d = hexDistance(next.row, next.col, targetRow, targetCol);
        if (d < closestDist) {
          closestDist = d;
          closest = next;
        }
        if (next == goal || d == 1) {
          closest = next;
          queue.clear();
          break;
        }
        queue.add(next);
      }
    }

    if (closest == null || closest == start) {
      // Fallback: pick any free neighbor that minimizes distance.
      HexCoord? best;
      int bestDist = hexDistance(fromRow, fromCol, targetRow, targetCol);
      for (final n in neighbors(fromRow, fromCol)) {
        if (occupied.contains(n)) continue;
        final d = hexDistance(n.row, n.col, targetRow, targetCol);
        if (d <= bestDist) {
          bestDist = d;
          best = n;
        }
      }
      return best;
    }

    var step = closest;
    while (cameFrom[step] != null && cameFrom[step] != start) {
      step = cameFrom[step]!;
    }
    if (occupied.contains(step)) return null;
    return step;
  }

  /// Mirrors a player-side coordinate (row 4..7) to the enemy half (row 0..3).
  static HexCoord mirrorForEnemy(int row, int col) {
    return HexCoord(rows - 1 - row, cols - 1 - col);
  }

  /// Computes 2.5D perspective hex geometry fitted cleanly inside [size]
  /// (and inside optional [leftSafe]/[rightSafe]/[topSafe]/[bottomSafe] margins
  /// so floating HUD rails and the raised bench never obscure corner units).
  static HexLayout computeLayout(
    Size size, {
    double leftSafe = 0.0,
    double rightSafe = 0.0,
    double topSafe = 0.0,
    double bottomSafe = 0.0,
  }) {
    const sqrt3 = 1.7320508075688772;
    const double tiltY = 0.64;
    const double farScale = 0.72;
    const double nearScale = 1.14;

    double scaleAt(double row) =>
        farScale + (nearScale - farScale) * (row / (rows - 1)).clamp(0.0, 1.0);

    final normYs = List<double>.filled(rows, 0.0);
    for (int r = 1; r < rows; r++) {
      final avgSc = 0.5 * (scaleAt((r - 1).toDouble()) + scaleAt(r.toDouble()));
      normYs[r] = normYs[r - 1] + 1.5 * tiltY * avgSc;
    }

    // Reserve headroom for row-0 HP bars/crests and bottom room for row-7 full
    // champion sprites, pedestals, item sockets, and the raised 3D bench trough.
    final topPad = topSafe > 0.0 ? topSafe + 10.0 : math.max(36.0, size.height * 0.13);
    final bottomPad = bottomSafe > 0.0
        ? bottomSafe + 12.0
        : math.max(58.0, size.height * 0.185);
    final usableW = math.max(120.0, size.width - leftSafe - rightSafe - 16.0);
    final usableH = math.max(80.0, size.height - topPad - bottomPad);

    final horizFactor = (cols * sqrt3 + sqrt3 * 0.5) * nearScale + 1.45;
    final vertFactor = normYs[rows - 1] + (farScale * 0.6 + nearScale * 0.7) * tiltY;
    final maxRByW = usableW / horizFactor;
    final maxRByH = usableH / vertFactor;
    final radius = math.max(10.0, math.min(maxRByW, maxRByH));

    final boardSpanY = normYs[rows - 1] * radius;
    final topY = topPad + (usableH - boardSpanY) / 2.0;
    final boardCenterX = leftSafe + math.max(0.0, size.width - leftSafe - rightSafe) / 2.0;

    final originX = boardCenterX - sqrt3 * radius * 3.25;
    return HexLayout(
      radius: radius,
      originX: originX,
      originY: topY,
      boardCenterX: boardCenterX,
      tiltY: tiltY,
      farScale: farScale,
      nearScale: nearScale,
      normRowYs: normYs,
    );
  }
}

class HexLayout {
  final double radius;
  final double originX;
  final double originY;
  final double boardCenterX;
  final double tiltY;
  final double farScale;
  final double nearScale;
  final List<double> normRowYs;

  const HexLayout({
    required this.radius,
    required this.originX,
    required this.originY,
    this.boardCenterX = 0.0,
    this.tiltY = 0.68,
    this.farScale = 0.76,
    this.nearScale = 1.12,
    this.normRowYs = const [],
  });

  static const double _sqrt3 = 1.7320508075688772;
  static const double _midCol = 3.25;

  /// Perspective depth scale multiplier for a given grid row (0 = far, 7 = near).
  double perspectiveScaleAt(double row) {
    final t = (row / (HexGrid.rows - 1)).clamp(0.0, 1.0);
    return farScale + (nearScale - farScale) * t;
  }

  double _yForFloatRow(double row) {
    if (normRowYs.length < HexGrid.rows) {
      return originY + 1.5 * radius * tiltY * row;
    }
    final clamped = row.clamp(0.0, (HexGrid.rows - 1).toDouble());
    final r0 = clamped.floor();
    final r1 = clamped.ceil();
    final f = clamped - r0;
    final ny = normRowYs[r0] + (normRowYs[r1] - normRowYs[r0]) * f;
    final extra = row < 0
        ? row * 1.5 * tiltY * farScale
        : (row > HexGrid.rows - 1
            ? (row - (HexGrid.rows - 1)) * 1.5 * tiltY * nearScale
            : 0.0);
    return originY + (ny + extra) * radius;
  }

  Offset centerOf(double row, double col) {
    final sc = perspectiveScaleAt(row);
    final stagger = row.round().isOdd ? 0.5 : 0.0;
    final cx = boardCenterX > 0 ? boardCenterX : originX + _sqrt3 * radius * _midCol;
    final x = cx + _sqrt3 * radius * sc * (col + stagger - _midCol);
    final y = _yForFloatRow(row);
    return Offset(x, y);
  }

  Offset centerOfFloat(double row, double col) {
    final rowFloor = row.floor();
    final rowCeil = row.ceil();
    final frac = row - rowFloor;
    final sc = perspectiveScaleAt(row);
    final staggerFloor = rowFloor.isOdd ? 0.5 : 0.0;
    final staggerCeil = rowCeil.isOdd ? 0.5 : 0.0;
    final stagger = staggerFloor + (staggerCeil - staggerFloor) * frac;
    final cx = boardCenterX > 0 ? boardCenterX : originX + _sqrt3 * radius * _midCol;
    final x = cx + _sqrt3 * radius * sc * (col + stagger - _midCol);
    final y = _yForFloatRow(row);
    return Offset(x, y);
  }

  /// Perspective-accurate elliptical hit-test for all 56 hex tiles.
  HexCoord? hitTest(Offset point) {
    HexCoord? best;
    double bestDist = 0.98;
    for (int r = 0; r < HexGrid.rows; r++) {
      final sc = perspectiveScaleAt(r.toDouble());
      final rx = radius * sc;
      final ry = rx * tiltY;
      for (int c = 0; c < HexGrid.cols; c++) {
        final center = centerOf(r.toDouble(), c.toDouble());
        final dx = (point.dx - center.dx) / rx;
        final dy = (point.dy - center.dy) / ry;
        final d = math.sqrt(dx * dx + dy * dy);
        if (d < bestDist) {
          bestDist = d;
          best = HexCoord(r, c);
        }
      }
    }
    return best;
  }

  /// Returns a perspective-tilted hexagon path centered at [center].
  Path hexPath(Offset center, {double scale = 0.95, double depthScale = 1.0}) {
    final r = radius * scale * depthScale;
    final path = Path();
    for (int i = 0; i < 6; i++) {
      final angle = (60 * i - 30) * math.pi / 180.0;
      final px = center.dx + r * math.cos(angle);
      final py = center.dy + r * tiltY * math.sin(angle);
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    return path;
  }

  /// Returns the 6 screen-space projected vertices of the hexagon at ([row], [col]).
  List<Offset> hexVerticesAt(
    double row,
    double col, {
    double scale = 0.94,
    double yOffset = 0.0,
  }) {
    final sc = perspectiveScaleAt(row);
    final center = centerOfFloat(row, col) + Offset(0, yOffset);
    final r = radius * scale * sc;
    return List<Offset>.generate(6, (i) {
      final angle = (60 * i - 30) * math.pi / 180.0;
      return Offset(
        center.dx + r * math.cos(angle),
        center.dy + r * tiltY * math.sin(angle),
      );
    });
  }

  /// Returns the 2.5D perspective-projected hexagon path for grid coordinate ([row], [col]).
  Path hexPathAt(double row, double col, {double scale = 0.94, double yOffset = 0.0}) {
    final center = centerOfFloat(row, col) + Offset(0, yOffset);
    return hexPath(center, scale: scale, depthScale: perspectiveScaleAt(row));
  }

  /// Returns the 3 front-facing 3D extrusion side-wall quads (bottom-right, bottom, bottom-left)
  /// of the beveled hex tile at ([row], [col]).
  List<Path> hexExtrusionFaces(
    double row,
    double col, {
    double scale = 0.94,
    double thickness = 5.5,
    double yOffset = 0.0,
  }) {
    final sc = perspectiveScaleAt(row);
    final h = thickness * sc;
    final pts = hexVerticesAt(row, col, scale: scale, yOffset: yOffset);
    // Bottom-facing edges in screen space: (0->1), (1->2), (2->3)
    Path quad(Offset a, Offset b) => Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy)
      ..lineTo(b.dx, b.dy + h)
      ..lineTo(a.dx, a.dy + h)
      ..close();
    return [quad(pts[0], pts[1]), quad(pts[1], pts[2]), quad(pts[2], pts[3])];
  }

  /// Trapezoidal 2.5D deck corners: [topLeft, topRight, bottomRight, bottomLeft].
  List<Offset> boardDeckCorners({double marginX = 0.72, double marginY = 0.62}) {
    final topLeft = centerOf(0, -marginX) +
        Offset(-radius * farScale * 0.48, -radius * farScale * tiltY * (1.0 + marginY * 0.48));
    final topRight = centerOf(0, (HexGrid.cols - 1) + marginX) +
        Offset(radius * farScale * 0.48, -radius * farScale * tiltY * (1.0 + marginY * 0.48));
    final bottomRight = centerOf((HexGrid.rows - 1).toDouble(), (HexGrid.cols - 1) + marginX * 0.95) +
        Offset(radius * nearScale * 0.46, radius * nearScale * tiltY * (1.0 + marginY * 0.45));
    final bottomLeft = centerOf((HexGrid.rows - 1).toDouble(), -marginX * 0.95) +
        Offset(-radius * nearScale * 0.46, radius * nearScale * tiltY * (1.0 + marginY * 0.45));
    return [topLeft, topRight, bottomRight, bottomLeft];
  }

  /// Wider lower terraced plinth corners sitting beneath the main raised deck.
  List<Offset> outerPlinthCorners({double yDrop = 10.0}) {
    final c = boardDeckCorners(marginX: 1.05, marginY: 0.92);
    return [
      c[0] + Offset(-4.0, yDrop * 0.45),
      c[1] + Offset(4.0, yDrop * 0.45),
      c[2] + Offset(8.0, yDrop),
      c[3] + Offset(-8.0, yDrop),
    ];
  }

  Path boardDeckTopPath({double marginX = 0.72, double marginY = 0.62}) {
    final c = boardDeckCorners(marginX: marginX, marginY: marginY);
    return Path()
      ..moveTo(c[0].dx, c[0].dy)
      ..lineTo(c[1].dx, c[1].dy)
      ..lineTo(c[2].dx, c[2].dy)
      ..lineTo(c[3].dx, c[3].dy)
      ..close();
  }

  Path boardDeckFrontWallPath({double thickness = 22.0}) {
    final c = boardDeckCorners();
    return Path()
      ..moveTo(c[3].dx, c[3].dy)
      ..lineTo(c[2].dx, c[2].dy)
      ..lineTo(c[2].dx, c[2].dy + thickness)
      ..lineTo(c[3].dx, c[3].dy + thickness)
      ..close();
  }

  /// Angled 3D left cliff wall quad along the left deck edge.
  Path boardDeckLeftWallPath({
    double thickness = 22.0,
    double bevelInset = 10.0,
    double marginX = 0.72,
    double marginY = 0.62,
  }) {
    final c = boardDeckCorners(marginX: marginX, marginY: marginY);
    return Path()
      ..moveTo(c[0].dx, c[0].dy)
      ..lineTo(c[3].dx, c[3].dy)
      ..lineTo(c[3].dx - bevelInset, c[3].dy + thickness)
      ..lineTo(c[0].dx - bevelInset * 0.62, c[0].dy + thickness * 0.62)
      ..close();
  }

  /// Angled 3D right cliff wall quad along the right deck edge.
  Path boardDeckRightWallPath({
    double thickness = 22.0,
    double bevelInset = 10.0,
    double marginX = 0.72,
    double marginY = 0.62,
  }) {
    final c = boardDeckCorners(marginX: marginX, marginY: marginY);
    return Path()
      ..moveTo(c[1].dx, c[1].dy)
      ..lineTo(c[2].dx, c[2].dy)
      ..lineTo(c[2].dx + bevelInset, c[2].dy + thickness)
      ..lineTo(c[1].dx + bevelInset * 0.62, c[1].dy + thickness * 0.62)
      ..close();
  }
}
