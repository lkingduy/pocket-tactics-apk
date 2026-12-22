import 'package:material_ui/material_ui.dart';
import '../../models/set_definition.dart';
import '../../widgets/pixel_widgets.dart';

/// Displays a crisp pixel trait emblem if `assets/traits/<id>.png` exists,
/// otherwise renders a clean TFT-style hexagonal badge with a semantic glyph.
class TraitIcon extends StatelessWidget {
  final TraitDefinition trait;
  final double size;
  final Color? tint;
  final bool showHexFrame;
  final Color? frameColor;
  final Color? frameFill;

  const TraitIcon({
    super.key,
    required this.trait,
    this.size = 22,
    this.tint,
    this.showHexFrame = false,
    this.frameColor,
    this.frameFill,
  });

  static IconData glyphForTrait(String traitId) {
    return switch (traitId) {
      'noble' || 'enlightened' || 'kda' => Icons.auto_awesome,
      'void' || 'cultist' || 'darkstar' => Icons.blur_on,
      'glacial' || 'frost' || 'adept' => Icons.ac_unit,
      'demon' || 'hellfire' || 'executioner' || 'inferno' => Icons.local_fire_department,
      'imperial' || 'warlord' || 'pentakill' => Icons.workspace_premium,
      'wild' || 'elderwood' || 'jade' || 'beast' => Icons.eco,
      'yordle' || 'fae' || 'popstar' || 'spellweaver' => Icons.stars,
      'phantom' || 'spirit' || 'shade' || 'emo' || 'revenant' => Icons.nights_stay,
      'pirate' || 'fortune' || 'mercenary' || 'heartsteel' => Icons.monetization_on,
      'hextech' || 'cybernetic' || 'clockwork' || 'innovator' || 'scrap' => Icons.precision_manufacturing,
      'dragon' || 'dragonsoul' || 'astral' || 'tempest' => Icons.whatshot,
      'ninja' || 'assassin' || 'edgelord' || 'true_damage' => Icons.flash_on,
      'robot' || 'automata' || 'socialite' || 'disco' => Icons.memory,
      'exile' || 'duelist' || 'blademaster' || 'challenger' => Icons.hardware,
      'knight' || 'vanguard' || 'warden' || 'guardian' || 'bodyguard' || 'cavalier' || 'bastion' || 'sentinel' => Icons.shield,
      'sorcerer' || 'mage' || 'arcanist' || 'mystic' || 'dazzler' => Icons.auto_fix_high,
      'ranger' || 'sharpshooter' || 'hunter' || 'sniper' || 'rapidfire' || 'swiftshot' => Icons.gps_fixed,
      'brawler' || 'bruiser' || 'juggernaut' || 'colossus' || 'mutant' => Icons.fitness_center,
      'elementalist' || 'evoker' || 'chemtech' || 'electric' => Icons.bolt,
      'gunslinger' || 'twinshot' || 'cannoneer' || 'big_shot' => Icons.my_location,
      'shapeshifter' || 'keeper' || 'sculptor' || 'mirage' => Icons.transform,
      _ => Icons.hexagon_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final effectiveTint = tint ?? trait.color;
    final imgSize = showHexFrame ? size * 0.64 : size;
    final icon = Image.asset(
      'assets/traits/${trait.id}.png',
      width: imgSize,
      height: imgSize,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.none,
      color: tint,
      colorBlendMode: tint != null ? BlendMode.srcATop : null,
      errorBuilder: (_, _, _) => Icon(
        glyphForTrait(trait.id),
        size: imgSize * 0.92,
        color: effectiveTint,
      ),
    );

    if (!showHexFrame) return icon;

    return CustomPaint(
      size: Size.square(size),
      painter: _HexBadgePainter(
        fill: frameFill ?? PixelTheme.bg,
        stroke: frameColor ?? trait.color,
      ),
      child: SizedBox(
        width: size,
        height: size,
        child: Center(child: icon),
      ),
    );
  }
}

class _HexBadgePainter extends CustomPainter {
  final Color fill;
  final Color stroke;
  const _HexBadgePainter({required this.fill, required this.stroke});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final rx = w * 0.46;
    final ry = h * 0.48;
    final path = Path()
      ..moveTo(cx, cy - ry)
      ..lineTo(cx + rx, cy - ry * 0.48)
      ..lineTo(cx + rx, cy + ry * 0.48)
      ..lineTo(cx, cy + ry)
      ..lineTo(cx - rx, cy + ry * 0.48)
      ..lineTo(cx - rx, cy - ry * 0.48)
      ..close();

    canvas.drawPath(path, Paint()..color = fill);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _HexBadgePainter old) =>
      old.fill != fill || old.stroke != stroke;
}
