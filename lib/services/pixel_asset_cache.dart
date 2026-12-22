import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import '../data/items_data.dart';
import '../models/set_definition.dart';

class ArtEntry {
  final String portraitPath;
  final String? chibiPath;
  const ArtEntry({required this.portraitPath, this.chibiPath});
}

/// Caches decoded dart:ui images for zero-jank 60fps CustomPainter rendering.
class PixelAssetCache {
  static final PixelAssetCache instance = PixelAssetCache._();
  PixelAssetCache._();

  bool _manifestLoaded = false;
  final Map<String, ArtEntry> _manifest = {};
  final Map<String, ui.Image> _portraits = {};
  final Map<String, ui.Image> _sprites = {};
  final Map<String, ui.Image> _items = {};
  final Map<String, ui.Image> _arenas = {};

  Future<void> ensureManifest() async {
    if (_manifestLoaded) return;
    try {
      final raw = await rootBundle.loadString('assets/art_manifest.json');
      final map = jsonDecode(raw) as Map<String, dynamic>;
      map.forEach((cid, val) {
        final m = val as Map<String, dynamic>;
        _manifest[cid] = ArtEntry(
          portraitPath: m['portrait'] as String,
          chibiPath: m['chibi'] as String?,
        );
      });
    } catch (_) {
      // Gracefully fall back if manifest missing in unit tests.
    }
    _manifestLoaded = true;
  }

  String portraitPathFor(String championId, {String? fallbackArchetype}) {
    final entry = _manifest[championId];
    if (entry != null) return entry.portraitPath;
    final key = switch (fallbackArchetype) {
      'tank' => 'emerald_tank',
      'mage' => 'galaxy_mage',
      'idol' => 'sona_idol',
      'archer' => 'ashe_frost',
      'assassin' => 'zed_shadow',
      'dragon' => 'dragon_astral',
      'monster' => 'void_bug',
      'mecha' => 'jayce_hex',
      'brawler' => 'vi_brawler',
      _ => 'paladin_gold',
    };
    return 'assets/portraits/$key.png';
  }

  String? chibiPathFor(String championId) => _manifest[championId]?.chibiPath;

  Future<ui.Image?> _decodeAsset(String path) async {
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  /// Loads arena, portraits, chibi sprites for [set], plus all item icons.
  Future<void> preloadForSet(SetDefinition set) async {
    await ensureManifest();

    if (!_arenas.containsKey(set.id)) {
      final arena = await _decodeAsset('assets/arenas/${set.id}.png');
      if (arena != null) _arenas[set.id] = arena;
    }

    final futures = <Future<void>>[];

    for (final c in set.champions) {
      final pPath = portraitPathFor(c.id, fallbackArchetype: c.spriteArchetype);
      if (!_portraits.containsKey(c.id)) {
        futures.add(_decodeAsset(pPath).then((img) {
          if (img != null) _portraits[c.id] = img;
        }));
      }
      final cPath = chibiPathFor(c.id);
      if (cPath != null && !_sprites.containsKey(c.id)) {
        futures.add(_decodeAsset(cPath).then((img) {
          if (img != null) _sprites[c.id] = img;
        }));
      }
    }

    // Global item icons (only loaded once).
    if (_items.isEmpty) {
      for (final item in ItemsData.allItems) {
        futures.add(_decodeAsset('assets/items/${item.id}.png').then((img) {
          if (img != null) _items[item.id] = img;
        }));
      }
      for (final extra in const ['duplicator', 'remover']) {
        futures.add(_decodeAsset('assets/items/$extra.png').then((img) {
          if (img != null) _items[extra] = img;
        }));
      }
    }

    await Future.wait(futures);
  }

  ui.Image? getPortrait(String championId) => _portraits[championId];
  ui.Image? getChibi(String championId) => _sprites[championId];
  ui.Image? getItem(String itemId) => _items[itemId];
  ui.Image? getArena(String setId) => _arenas[setId];
}
