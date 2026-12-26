import 'dart:math' as math;
import 'dart:ui';

/// True 3D pinhole perspective camera looking down at the TFT hex arena plane (`y = 0`).
///
/// World coordinates:
/// - `+x`: right across columns (col 0 -> col 6)
/// - `+y`: upward above the arena floor (`y = 0` is ground plane)
/// - `+z`: toward the viewer / near edge (row 0 = far negative z, row 7 = near positive z)
class Arena3DCamera {
  final double camX;
  final double camY;
  final double camZ;
  final double targetX;
  final double targetY;
  final double targetZ;
  final double focalLength;
  final double screenCenterX;
  final double screenCenterY;
  final double baseScale;

  // Orthonormal basis vectors (computed once)
  final double _fx;
  final double _fy;
  final double _fz;
  final double _uy;
  final double _uz;

  const Arena3DCamera._({
    required this.camX,
    required this.camY,
    required this.camZ,
    required this.targetX,
    required this.targetY,
    required this.targetZ,
    required this.focalLength,
    required this.screenCenterX,
    required this.screenCenterY,
    required this.baseScale,
    required this._fx,
    required this._fy,
    required this._fz,
    required this._uy,
    required this._uz,
  });

  /// Constructs a pinhole camera positioned at `(camX, camY, camZ)` looking at `(targetX, targetY, targetZ)`.
  factory Arena3DCamera({
    required double camX,
    required double camY,
    required double camZ,
    required double targetX,
    required double targetY,
    required double targetZ,
    required double focalLength,
    required double screenCenterX,
    required double screenCenterY,
  }) {
    final dx = targetX - camX;
    final dy = targetY - camY;
    final dz = targetZ - camZ;
    final len = math.sqrt(dx * dx + dy * dy + dz * dz);
    final fx = dx / len;
    final fy = dy / len;
    final fz = dz / len;
    // right = (1, 0, 0); up = right × f = (0, -fz, fy) normalized (since fx == 0 for classic TFT pitch)
    final uLen = math.sqrt(fz * fz + fy * fy);
    final uy = uLen > 1e-6 ? (-fz / uLen) : 1.0;
    final uz = uLen > 1e-6 ? (fy / uLen) : 0.0;

    return Arena3DCamera._(
      camX: camX,
      camY: camY,
      camZ: camZ,
      targetX: targetX,
      targetY: targetY,
      targetZ: targetZ,
      focalLength: focalLength,
      screenCenterX: screenCenterX,
      screenCenterY: screenCenterY,
      baseScale: focalLength / len,
      fx: fx,
      fy: fy,
      fz: fz,
      uy: uy,
      uz: uz,
    );
  }

  /// Fits the 7×8 world hex board (`width ~ 13.0`, `depth ~ 12.2` in hex-radius=1.0 units)
  /// cleanly inside the safe viewport region with authentic TFT ~41° elevation angle.
  factory Arena3DCamera.fitBoard(
    Size size, {
    double leftSafe = 0.0,
    double rightSafe = 0.0,
    double topSafe = 0.0,
    double bottomSafe = 0.0,
    double pitchDegrees = 41.0,
    double fovDegrees = 34.0,
  }) {
    final pitchRad = pitchDegrees * math.pi / 180.0;
    final fovRad = fovDegrees * math.pi / 180.0;
    const distance = 24.5;

    final safeL = leftSafe;
    final safeR = rightSafe;
    final safeT = topSafe > 0.0 ? topSafe + 8.0 : math.max(40.0, size.height * 0.145);
    final safeB = bottomSafe > 0.0 ? bottomSafe + 6.0 : math.max(68.0, size.height * 0.21);

    final usableW = math.max(160.0, size.width - safeL - safeR - 18.0);
    final usableH = math.max(100.0, size.height - safeT - safeB);
    final boardCenterX = safeL + math.max(0.0, size.width - safeL - safeR) / 2.0;

    // World extents of the 7x8 hex grid (unit hex radius = 1.0):
    // X: col 0 even = -3.25 * sqrt3 = -5.629, col 6 odd = +3.25 * sqrt3 = +5.629, plus outer hex radius ~1.0 -> halfW = 6.72
    // Z: row 0 = -5.25, row 7 = +5.25, plus outer hex radius ~1.0 -> halfZ = 6.25 (plus small margin for rim/row-0 HP & row-7 feet)
    const halfW = 7.05;
    const halfZNear = 6.45;
    const halfZFar = 6.35;

    final camY = distance * math.sin(pitchRad);
    final camZ = distance * math.cos(pitchRad);

    // Reference unit-focal camera centered at origin to measure exact normalized projected bounds
    final unitCam = Arena3DCamera(
      camX: 0.0,
      camY: camY,
      camZ: camZ,
      targetX: 0.0,
      targetY: 0.0,
      targetZ: 0.0,
      focalLength: 1.0,
      screenCenterX: 0.0,
      screenCenterY: 0.0,
    );

    final farLeft = unitCam.project(-halfW, 0.0, -halfZFar).screen;
    final farRight = unitCam.project(halfW, 0.0, -halfZFar).screen;
    final nearLeft = unitCam.project(-halfW, 0.0, halfZNear).screen;
    final nearRight = unitCam.project(halfW, 0.0, halfZNear).screen;

    final normMinX = math.min(farLeft.dx, nearLeft.dx);
    final normMaxX = math.max(farRight.dx, nearRight.dx);
    final normMinY = math.min(farLeft.dy, farRight.dy);
    final normMaxY = math.max(nearLeft.dy, nearRight.dy);

    final normSpanW = math.max(0.01, normMaxX - normMinX);
    final normSpanH = math.max(0.01, normMaxY - normMinY);

    // Fit tightly with pleasant FOV perspective factor
    final maxFocalW = usableW / normSpanW;
    final maxFocalH = usableH / normSpanH;
    final naturalFocal = (usableH * 0.5) / math.tan(fovRad * 0.5);
    final focal = math.min(
      math.max(naturalFocal * 0.65, math.min(maxFocalW, maxFocalH)),
      math.min(maxFocalW, maxFocalH),
    );

    final normMidY = (normMinY + normMaxY) * 0.5;
    final targetCenterY = safeT + usableH * 0.5 - normMidY * focal;

    return Arena3DCamera(
      camX: 0.0,
      camY: camY,
      camZ: camZ,
      targetX: 0.0,
      targetY: 0.0,
      targetZ: 0.0,
      focalLength: math.max(80.0, focal),
      screenCenterX: boardCenterX,
      screenCenterY: targetCenterY,
    );
  }

  /// Projects a 3D world point `(wx, wy, wz)` into screen coordinates and its local px/unit scale.
  ({Offset screen, double scale}) project(double wx, double wy, double wz) {
    final vx = wx - camX;
    final vy = wy - camY;
    final vz = wz - camZ;

    final cz = vx * _fx + vy * _fy + vz * _fz;
    final safeZ = cz > 0.5 ? cz : 0.5;
    final cx = vx;
    final cy = vy * _uy + vz * _uz;

    final scale = focalLength / safeZ;
    return (
      screen: Offset(
        screenCenterX + cx * scale,
        screenCenterY - cy * scale,
      ),
      scale: scale,
    );
  }

  /// Exact analytical inverse projection from a 2D screen point onto the horizontal plane `y = groundY`.
  ({double x, double z}) unprojectGround(Offset screenPoint, {double groundY = 0.0}) {
    final nx = (screenPoint.dx - screenCenterX) / focalLength;
    final ny = -(screenPoint.dy - screenCenterY) / focalLength;

    final dx = nx + _fx;
    final dy = ny * _uy + _fy;
    final dz = ny * _uz + _fz;

    if (dy.abs() < 1e-6) {
      return (x: targetX, z: targetZ);
    }
    final t = (groundY - camY) / dy;
    final safeT = t > 0.1 ? t : 0.1;
    return (
      x: camX + safeT * dx,
      z: camZ + safeT * dz,
    );
  }

  /// Projects a list of 3D world points into screen offsets.
  List<Offset> projectPoints(List<(double, double, double)> worldPts) {
    return worldPts.map((p) => project(p.$1, p.$2, p.$3).screen).toList();
  }

  /// Projects a 3D quad into a closed screen-space [Path].
  Path projectPolygonPath(List<(double, double, double)> worldPts) {
    final path = Path();
    for (int i = 0; i < worldPts.length; i++) {
      final pt = project(worldPts[i].$1, worldPts[i].$2, worldPts[i].$3).screen;
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    return path;
  }
}
