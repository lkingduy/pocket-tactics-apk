import 'package:flutter/painting.dart';

/// Procedural crisp pixel-art sprite matrices.
/// Legend:
///  '.' = transparent
///  'O' = dark outline (#111622)
///  'P' = primary color
///  'S' = secondary color
///  'A' = accent color
///  'W' = highlight / eyes / blade sheen (#F8FAFC)
///  'F' = warm skin / cream (#F3C69F)
class PixelSprites {
  static const Map<String, List<String>> unitMatrices = {
    'knight': [
      '......OOOO......',
      '.....OAAAAO.....',
      '....OPPPPPPO....',
      '...OPOWWWOPO..OO',
      '...OPOFOFOPO.OWO',
      '....OOPPPPO..OWO',
      '...OSSSSSSSO.OWO',
      '..OSPPPPPPPSOOWO',
      '..OSPAAPPPPSOWO.',
      '..OOSPPPPPPSOO..',
      '...OSPPPPPPSSO..',
      '...OSSSSSSSSO...',
      '....OOSSSSOO....',
      '....OSOOOSOO....',
      '...OSOO..OOSO...',
      '...OOOO..OOOO...',
    ],
    'mage': [
      '......OOOO......',
      '.....OPPPPO.....',
      '....OPAAAAPO....',
      '...OPPPPPPPPO...',
      '..OOPOOOOOOPOO..',
      '....OFOAWOFO..OO',
      '....OFFFFFFO.OAO',
      '...OOSSSSSSOOOWO',
      '..OSPPPPPPPPSOSO',
      '..OSPAAPPPPPSOSO',
      '..OOSPPPPPPSOO.O',
      '...OPPPPPPPPO..O',
      '...OSSSSSSSSO..O',
      '..OOPPPPPPPPOO..',
      '..OSSSSSSSSSSO..',
      '..OOOOOOOOOOOO..',
    ],
    'archer': [
      '.....OOOOO......',
      '....OPPPPPO..OO.',
      '...OPAAAAPPO.OWO',
      '...OFOFFOFO.O.WO',
      '....OFFFFFO.O.WO',
      '...OOSSSSSOO..WO',
      '..OSPPPPPPPSO.WO',
      '..OSPAAPPPPSOWO.',
      '..OOSPPPPPPOSOO.',
      '...OSPPPPPPPSO..',
      '...OSSSSSSSSO...',
      '....OPO..OPO....',
      '....OSO..OSO....',
      '...OOSO..OSOO...',
      '...OOOO..OOOO...',
      '................',
    ],
    'assassin': [
      '.....OOOOOO.....',
      '....OSSSSSSO....',
      '...OSPPPPPPSSO..',
      '...OSOWWWOWOSO..',
      '....OSSSSSSSO...',
      '...OAPPPPPPPAA..',
      '..OOPPPPPPPPOO..',
      '.OWOPSSSSSSPO...',
      'OWO.OSPPPPPSO...',
      '.O..OSPAAPPSO...',
      '....OSSSSSSSO...',
      '....OSO..OSO....',
      '...OSOO..OOSO...',
      '...OSSO..OSSO...',
      '...OOOO..OOOO...',
      '................',
    ],
    'brawler': [
      '....OOOOOOO.....',
      '...OFFFFFFFO....',
      '...OFOWOWOFO....',
      '...OFFFFFFFO....',
      '..OOPPPPPPPPOO..',
      '.OPPPPPPPPPPPPO.',
      'OPPAPPPPPPPPAPP.',
      'OSSOSSSSSSSSOSSO',
      'OSSO.OPPPPO.OSSO',
      '.OO..OSSSSO..OO.',
      '....OSPAAPSO....',
      '....OSOOOOOSO...',
      '...OPSO...OSPO..',
      '...OSSO...OSSO..',
      '...OOOO...OOOO..',
      '................',
    ],
    'tank': [
      '...OOOOOOOOOO...',
      '..OSSSSSSSSSSO..',
      '.OSPPAAAAAPPSSO.',
      '.OSOPOWWWOPOSSO.',
      '.OSOPPPPPPPPOSSO',
      'OOSPPPPPPPPPPSOO',
      'OSPPPAAPPAPPPSOO',
      'OSPPPPPPPPPPPSOO',
      'OOSPPPPPPPPPPSOO',
      '.OSSSSSSSSSSSSO.',
      '.OOSPPPPPPPPSOO.',
      '..OSSSSSSSSSSO..',
      '..OSSSSOSSSSSO..',
      '..OPPPPOOPPPPO..',
      '..OOOOOO.OOOOOO.',
      '................',
    ],
    'dragon': [
      '.OO.........OO..',
      'OAAO..OOOO.OAAO.',
      'OPPAOOPPPPOOAPPO',
      'OPPPOOWWWOPOPPPO',
      '.OPPPPPPPPPPPO..',
      '..OOPAAPAAPOO...',
      '.OOPPPPPPPPPPO..',
      'OPPSPPPPPPPPSPPO',
      'OPPSSSSSSSSSSPPO',
      '.OOSPPPPPPPPSOO.',
      '..OOPSSSSSSPOO..',
      '...OSPAAPPASO...',
      '..OSPO....OPSO..',
      '..OAAO....OAAO..',
      '..OOOO....OOOO..',
      '................',
    ],
    'mecha': [
      '....OOOOOOOO....',
      '...OSSSSSSSSO...',
      '..OSPPPPPPPPSO..',
      '..OSOAAWWWAAOSO.',
      '..OSSSSSSSSSSO..',
      '.OOPPPPPPPPPPOO.',
      'OAAOPPPPPPPPOAAO',
      'OSSOOPAAAPPOOSSO',
      'OSSO.OSSSSO.OSSO',
      '.OO.OSPPPPPSO.OO',
      '....OSSSSSSSO...',
      '....OPO..OPO....',
      '...OSPO..OPSO...',
      '...OAAO..OAAO...',
      '...OOOO..OOOO...',
      '................',
    ],
    'idol': [
      '.....OO..OO.....',
      '....OAAOOAAO....',
      '...OPPPPPPPPO...',
      '..OPOWWFFWWOPO..',
      '..OPOFFFFFFOPO..',
      '...OOPAAAAAPOO..',
      '..OSPPPPPPPPSO..',
      '.OOSPAAPPPPASOO.',
      'OAA.OSPPPPPSO.AA',
      '.O..OOPPPPPOO..O',
      '...OSPPPPPPPSO..',
      '...OSPAAPPPPSO..',
      '...OOOOOOOOOO...',
      '....OFO..OFO....',
      '...OSSO..OSSO...',
      '...OOOO..OOOO...',
    ],
    'monster': [
      '..OO........OO..',
      '.OAAO.OOOO.OAAO.',
      '..OPOPPPPPPOPO..',
      '..OPOWWOOWWOPO..',
      '..OPPPPPPPPPPO..',
      '.OOPPSSSSSSPPOO.',
      'OPPPPWOWOWOPPPPO',
      'OSPPSSSSSSSSPPSO',
      '.OOPPPPPPPPPPOO.',
      '..OPPPPPPPPPPO..',
      '..OSPAAPPPAASO..',
      '..OSSSSSSSSSSO..',
      '...OPOO..OOPO...',
      '..OSSO....OSSO..',
      '..OOOO....OOOO..',
      '................',
    ],
  };

  static const Map<String, List<String>> itemMatrices = {
    'sword': [
      '......OO',
      '.....OWO',
      '....OWPO',
      '...OWPO.',
      '.OOWPO..',
      '.OAPO...',
      'OAAO....',
      'OOO.....',
    ],
    'bow': [
      '..OOOO..',
      '.OP..WO.',
      'OP...WO.',
      'OP...WO.',
      'OAAAWWO.',
      'OP...WO.',
      '.OP..WO.',
      '..OOOO..',
    ],
    'rod': [
      '.....OOO',
      '....OAWO',
      '....OAAO',
      '...OPOO.',
      '..OPO...',
      '.OPO....',
      'OPO.....',
      'OO......',
    ],
    'tear': [
      '...OO...',
      '..OPO...',
      '.OPWPO..',
      'OPWWPPO.',
      'OPPPPPO.',
      'OPPPAPO.',
      '.OPPPO..',
      '..OOO...',
    ],
    'vest': [
      '.OO..OO.',
      'OPOOOOAO',
      'OPPPPPAO',
      'OPPWPPPO',
      'OPPPPPAO',
      '.OPPPAO.',
      '.OAAAAO.',
      '..OOOO..',
    ],
    'cloak': [
      '..OOOO..',
      '.OPPPPO.',
      'OPAWWAPO',
      'OPPPPPPO',
      'OPPPPPPO',
      'OPPAAPPO',
      'OAP..PAO',
      'OO....OO',
    ],
    'belt': [
      '........',
      '.OOOOOO.',
      'OPPPPPPO',
      'OPOAAOPO',
      'OPOAWOPO',
      'OPPPPPPO',
      '.OOOOOO.',
      '........',
    ],
    'glove': [
      '..OOOO..',
      '.OPPPPO.',
      'OPAWWAPO',
      'OPPPPPPO',
      'OPPAAPPO',
      '.OPPPPO.',
      '.OAAAAO.',
      '..OOOO..',
    ],
  };

  static void drawUnit(
    Canvas canvas,
    Rect bounds, {
    required String archetype,
    required Color primary,
    required Color secondary,
    required Color accent,
    bool flipX = false,
    double hitFlash = 0,
    double castFlash = 0,
  }) {
    final matrix = unitMatrices[archetype] ?? unitMatrices['knight']!;
    _drawMatrix(
      canvas,
      bounds,
      matrix,
      primary: primary,
      secondary: secondary,
      accent: accent,
      flipX: flipX,
      hitFlash: hitFlash,
      castFlash: castFlash,
    );
  }

  static void drawItem(
    Canvas canvas,
    Rect bounds, {
    required String iconKey,
    required Color primary,
    required Color accent,
  }) {
    final matrix = itemMatrices[iconKey] ?? itemMatrices['sword']!;
    _drawMatrix(
      canvas,
      bounds,
      matrix,
      primary: primary,
      secondary: const Color(0xFF1F2937),
      accent: accent,
    );
  }

  static void _drawMatrix(
    Canvas canvas,
    Rect bounds,
    List<String> matrix, {
    required Color primary,
    required Color secondary,
    required Color accent,
    bool flipX = false,
    double hitFlash = 0,
    double castFlash = 0,
  }) {
    final rows = matrix.length;
    final cols = matrix[0].length;
    final pxW = bounds.width / cols;
    final pxH = bounds.height / rows;
    final paint = Paint()..isAntiAlias = false;

    const outline = Color(0xFF0E131D);
    const white = Color(0xFFF8FAFC);
    const skin = Color(0xFFF3C69F);
    const castGlow = Color(0xFFFEF08A);

    for (int r = 0; r < rows; r++) {
      final line = matrix[r];
      for (int c = 0; c < cols; c++) {
        final ch = line[flipX ? (cols - 1 - c) : c];
        if (ch == '.') continue;

        Color color = switch (ch) {
          'O' => outline,
          'P' => primary,
          'S' => secondary,
          'A' => accent,
          'W' => white,
          'F' => skin,
          _ => primary,
        };

        if (hitFlash > 0.05) {
          color = Color.lerp(color, white, hitFlash.clamp(0.0, 0.85))!;
        } else if (castFlash > 0.05 && ch != 'O') {
          color = Color.lerp(color, castGlow, castFlash * 0.45)!;
        }

        paint.color = color;
        final x = bounds.left + c * pxW;
        final y = bounds.top + r * pxH;
        // Tiny overlap prevents hairline seams at non-integer DPR scaling.
        canvas.drawRect(
          Rect.fromLTWH(x, y, pxW + 0.35, pxH + 0.35),
          paint,
        );
      }
    }
  }
}
