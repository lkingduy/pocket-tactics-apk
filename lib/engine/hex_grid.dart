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

  /// Computes flat-to-pointy hex geometry fitted nicely inside [size].
  static HexLayout computeLayout(Size size) {
    const sqrt3 = 1.7320508075688772;
    final horizFactor = cols * sqrt3 + sqrt3 * 0.5;
    final vertFactor = rows * 1.5 + 0.5;
    final maxRByW = (size.width - 16) / horizFactor;
    final maxRByH = (size.height - 16) / vertFactor;
    final radius = math.max(10.0, math.min(maxRByW, maxRByH));
    final boardW = horizFactor * radius;
    final boardH = vertFactor * radius;
    final originX = (size.width - boardW) / 2.0 + (sqrt3 * radius / 2.0);
    final originY = (size.height - boardH) / 2.0 + radius;
    return HexLayout(radius: radius, originX: originX, originY: originY);
  }
}

class HexLayout {
  final double radius;
  final double originX;
  final double originY;

  const HexLayout({
    required this.radius,
    required this.originX,
    required this.originY,
  });

  static const double _sqrt3 = 1.7320508075688772;

  Offset centerOf(double row, double col) {
    final x = originX + _sqrt3 * radius * (col + (row.round().isOdd ? 0.5 : 0.0));
    final y = originY + 1.5 * radius * row;
    return Offset(x, y);
  }

  Offset centerOfFloat(double row, double col) {
    final rowFloor = row.floor();
    final rowCeil = row.ceil();
    final frac = row - rowFloor;
    final xFloor = _sqrt3 * radius * (col + (rowFloor.isOdd ? 0.5 : 0.0));
    final xCeil = _sqrt3 * radius * (col + (rowCeil.isOdd ? 0.5 : 0.0));
    final x = originX + xFloor + (xCeil - xFloor) * frac;
    final y = originY + 1.5 * radius * row;
    return Offset(x, y);
  }

  HexCoord? hitTest(Offset point) {
    HexCoord? best;
    double bestDist = radius * 0.98;
    for (int r = 0; r < HexGrid.rows; r++) {
      for (int c = 0; c < HexGrid.cols; c++) {
        final center = centerOf(r.toDouble(), c.toDouble());
        final d = (point - center).distance;
        if (d < bestDist) {
          bestDist = d;
          best = HexCoord(r, c);
        }
      }
    }
    return best;
  }

  Path hexPath(Offset center, {double scale = 0.95}) {
    final r = radius * scale;
    final path = Path();
    for (int i = 0; i < 6; i++) {
      final angle = (60 * i - 30) * math.pi / 180.0;
      final px = center.dx + r * math.cos(angle);
      final py = center.dy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }
    path.close();
    return path;
  }
}
