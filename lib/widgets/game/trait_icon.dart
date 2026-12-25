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
      'noble' || 'enlightened' || 'kda' || 'demacia' || 'star_guardian' || 'classical' => Icons.auto_awesome,
      'void' || 'cultist' || 'dark_star' || 'darkstar' || 'shadow_isles' || 'wraith' => Icons.blur_on,
      'glacial' || 'frost' || 'adept' || 'freljord' || 'crystal' => Icons.ac_unit,
      'demon' || 'hellfire' || 'executioner' || 'inferno' || 'noxus' || 'pentakill' || 'rock' => Icons.local_fire_department,
      'imperial' || 'warlord' || 'god_king' || 'divine' || 'emperor' || 'colossus' => Icons.workspace_premium,
      'wild' || 'elderwood' || 'jade' || 'beast' || 'woodland' || 'druid' || 'verdant' || 'riftbeast' || 'ixtal' => Icons.eco,
      'yordle' || 'fae' || 'popstar' || 'spellweaver' || 'sprykin' || 'blossom' || 'hyperpop' || 'stargazer' => Icons.stars,
      'phantom' || 'spirit' || 'shade' || 'emo' || 'revenant' || 'shadow' || 'lunar' || 'targon' || 'coven' => Icons.nights_stay,
      'pirate' || 'space_pirate' || 'fortune' || 'mercenary' || 'heartsteel' || 'bilgewater' || 'shimmerscale' || 'golden_ox' || 'cypher' => Icons.monetization_on,
      'hextech' || 'cybernetic' || 'clockwork' || 'innovator' || 'scrap' || 'piltover' || 'mecha' || 'mech_pilot' || 'mecha_prime' || 'exotech' || 'machine_herald' => Icons.precision_manufacturing,
      'dragon' || 'dragonsoul' || 'dragonslayer' || 'dragonmancer' || 'astral' || 'tempest' || 'primordian' || 'one_monster_band' => Icons.whatshot,
      'ninja' || 'assassin' || 'infiltrator' || 'rogue' || 'edgelord' || 'true_damage' || 'slayer' || 'ravager' || 'reaper' || 'vanquisher' => Icons.flash_on,
      'robot' || 'automata' || 'socialite' || 'disco' || 'edm' || 'illbeats' || 'battlecast' || 'astro' || 'gadgeteen' || 'admin' || 'manager' => Icons.memory,
      'exile' || 'duelist' || 'blademaster' || 'challenger' || 'swiftstriker' || 'quickstriker' || 'rapidfire' || 'ionia' => Icons.hardware,
      'knight' || 'vanguard' || 'warden' || 'guardian' || 'bodyguard' || 'cavalier' || 'bastion' || 'sentinel' || 'defender' || 'aegis' || 'mountain' || 'steel' || 'ironclad' => Icons.shield,
      'sorcerer' || 'mage' || 'arcanist' || 'mystic' || 'dazzler' || 'invoker' || 'scholar' || 'enchanter' || 'oracle' || 'prodigy' || 'conduit' || 'conductor' || 'alchemist' => Icons.auto_fix_high,
      'ranger' || 'sharpshooter' || 'hunter' || 'sniper' || 'swiftshot' || 'longshot' || 'deadeye' || 'marksman' || 'trickshot' || 'bigshot' || 'hitmaker' => Icons.gps_fixed,
      'brawler' || 'bruiser' || 'juggernaut' || 'mutant' || 'heavyweight' || 'berserker' || 'behemoth' || 'zaun' || 'chemtech' || 'chem_baron' => Icons.fitness_center,
      'elementalist' || 'evoker' || 'electric' || 'ionic_spark' || 'laser_corps' => Icons.bolt,
      'gunslinger' || 'twinshot' || 'cannoneer' || 'blaster' || 'artillerist' || 'demolitionist' => Icons.my_location,
      'shapeshifter' || 'keeper' || 'sculptor' || 'mirage' || 'form_swapper' || 'adaptor' || 'avatar' || 'collab' => Icons.transform,
      'ocean' || 'beach_pop' || 'cloud' || 'shurima' || 'desert' || 'country' => Icons.waves,
      'composer' || 'producer' || 'jazz' || 'rnb' || 'boy_band' || 'frontman' || 'choreographer' || 'encore' || 'bard' || 'storyweaver' || 'superfan' => Icons.music_note,
      'soulbound' || 'mascot' || 'summoner' || 'abomination' || 'black_rose' || 'eldritch' || 'hellion' || 'cruel' => Icons.group,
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
    final cy = h / 2 - 0.5;
    final rx = w * 0.45;
    final ry = h * 0.45;

    final pts = <Offset>[
      Offset(cx, cy - ry),
      Offset(cx + rx, cy - ry * 0.48),
      Offset(cx + rx, cy + ry * 0.48),
      Offset(cx, cy + ry),
      Offset(cx - rx, cy + ry * 0.48),
      Offset(cx - rx, cy - ry * 0.48),
    ];

    Path buildPath(double dy) {
      final p = Path()..moveTo(pts[0].dx, pts[0].dy + dy);
      for (int i = 1; i < 6; i++) {
        p.lineTo(pts[i].dx, pts[i].dy + dy);
      }
      return p..close();
    }

    final lipPath = buildPath(2.0);
    final topPath = buildPath(0.0);

    // Extruded dark bottom lip
    canvas.drawPath(
      lipPath,
      Paint()..color = Color.lerp(stroke, const Color(0xFF000000), 0.65)!,
    );

    // Top-left to bottom-right metallic gradient face
    canvas.drawPath(
      topPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(fill, Colors.white, 0.20)!,
            fill,
            Color.lerp(fill, Colors.black, 0.30)!,
          ],
        ).createShader(Rect.fromCenter(center: Offset(cx, cy), width: w, height: h)),
    );

    // Top-left specular bevel edges (5 -> 0 -> 1)
    final spec = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0x66FFFFFF);
    canvas.drawLine(pts[5], pts[0], spec);
    canvas.drawLine(pts[0], pts[1], spec);

    // Outer metallic stroke
    canvas.drawPath(
      topPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _HexBadgePainter old) =>
      old.fill != fill || old.stroke != stroke;
}
