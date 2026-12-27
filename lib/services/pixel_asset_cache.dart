import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import '../data/items_data.dart';
import '../data/seasonal_items_data.dart';
import '../data/tacticians_data.dart';
import '../models/loot_orb.dart';
import '../models/set_definition.dart';

class ArtEntry {
  final String portraitPath;
  final String? chibiPath;
  final String? sheetPath;
  final int sheetCols;
  final int sheetRows;
  final int frameSize;

  const ArtEntry({
    required this.portraitPath,
    this.chibiPath,
    this.sheetPath,
    this.sheetCols = 4,
    this.sheetRows = 4,
    this.frameSize = 192,
  });
}

/// Path-deduplicated dart:ui image cache for zero-jank 60fps CustomPainter rendering.
class PixelAssetCache {
  static final PixelAssetCache instance = PixelAssetCache._();
  PixelAssetCache._();

  static const List<String> _pveKeys = [
    'minion_melee',
    'minion_caster',
    'krug',
    'wolf',
    'raptor',
    'elder_dragon',
    'jade_statue',
    'sand_soldier',
    'turret',
    'mech_bear',
    'ghoul',
    'mech_dragon',
  ];

  bool _manifestLoaded = false;
  String? _loadedSheetSetId;
  final Map<String, ArtEntry> _manifest = {};
  final Map<String, ui.Image> _byPath = {};
  final Map<String, ui.Image> _portraits = {};
  final Map<String, ui.Image> _sprites = {};
  final Map<String, ui.Image> _sheets = {};
  final Map<String, ui.Image> _items = {};
  final Map<String, ui.Image> _arenas = {};
  final Map<String, ui.Image> _tacticians = {};
  final Map<String, ui.Image> _pve = {};
  final Map<String, ui.Image> _orbs = {};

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
          sheetPath: m['sheet'] as String?,
          sheetCols: (m['sheetCols'] as int?) ?? 4,
          sheetRows: (m['sheetRows'] as int?) ?? 4,
          frameSize: (m['frameSize'] as int?) ?? 192,
        );
      });
    } catch (_) {
      // Gracefully fall back if manifest missing in unit tests.
    }
    _manifestLoaded = true;
  }

  ArtEntry? getArtEntry(String championId) => _manifest[championId];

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
  String? sheetPathFor(String championId) => _manifest[championId]?.sheetPath;

  Future<ui.Image?> _decodePath(String path) async {
    if (_byPath.containsKey(path)) return _byPath[path];
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      _byPath[path] = frame.image;
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  void _evictSheets() {
    final uniquePaths = <String>{};
    for (final cid in _sheets.keys) {
      final p = _manifest[cid]?.sheetPath;
      if (p != null) uniquePaths.add(p);
    }
    _sheets.clear();
    final disposed = <ui.Image>{};
    for (final p in uniquePaths) {
      final img = _byPath.remove(p);
      if (img != null && disposed.add(img)) {
        img.dispose();
      }
    }
  }

  /// Loads arena, carousel arena, portraits, chibis, 4x4 animated sheets, tacticians, PvE, orbs & item icons.
  Future<void> preloadForSet(SetDefinition set) async {
    await ensureManifest();

    if (_loadedSheetSetId != null && _loadedSheetSetId != set.id) {
      _evictSheets();
    }
    _loadedSheetSetId = set.id;

    final futures = <Future<void>>[];

    if (!_arenas.containsKey(set.id)) {
      futures.add(_decodePath('assets/arenas/${set.id}.webp').then((img) async {
        final resolved = img ?? await _decodePath('assets/arenas/${set.id}.png');
        if (resolved != null) _arenas[set.id] = resolved;
      }));
    }
    if (!_arenas.containsKey('carousel')) {
      futures.add(_decodePath('assets/arenas/carousel_arena.png').then((img) {
        if (img != null) _arenas['carousel'] = img;
      }));
    }

    for (final c in set.champions) {
      final pPath = portraitPathFor(c.id, fallbackArchetype: c.spriteArchetype);
      if (!_portraits.containsKey(c.id)) {
        futures.add(_decodePath(pPath).then((img) {
          if (img != null) _portraits[c.id] = img;
        }));
      }
      final cPath = chibiPathFor(c.id);
      if (cPath != null && !_sprites.containsKey(c.id)) {
        futures.add(_decodePath(cPath).then((img) {
          if (img != null) _sprites[c.id] = img;
        }));
      }
      final sPath = sheetPathFor(c.id);
      if (sPath != null && !_sheets.containsKey(c.id)) {
        futures.add(_decodePath(sPath).then((img) {
          if (img != null) _sheets[c.id] = img;
        }));
      }
    }

    if (_tacticians.isEmpty) {
      for (final t in TacticiansData.all) {
        futures.add(_decodePath(t.assetPath).then((img) {
          if (img != null) _tacticians[t.id] = img;
        }));
      }
    }

    if (_pve.isEmpty) {
      for (final key in _pveKeys) {
        futures.add(_decodePath('assets/pve/$key.png').then((img) {
          if (img != null) _pve[key] = img;
        }));
      }
    }

    if (_orbs.isEmpty) {
      for (final tier in OrbTier.values) {
        futures.add(_decodePath('assets/items/orb_${tier.name}.png').then((img) {
          if (img != null) _orbs[tier.name] = img;
        }));
      }
    }

    if (_items.isEmpty) {
      for (final item in [...ItemsData.allItems, ...SeasonalItemsData.allExtended]) {
        futures.add(_decodePath('assets/items/${item.id}.png').then((img) {
          if (img != null) _items[item.id] = img;
        }));
      }
      for (final extra in const [
        'duplicator',
        'remover',
        'reforger',
        'emblem_gold',
        'spatula',
        'frying_pan',
        'tacticians_crown',
        'tacticians_cape',
        'tacticians_shield',
        'emblem_pan_sword',
        'emblem_pan_bow',
        'emblem_pan_rod',
        'emblem_pan_tear',
        'emblem_pan_vest',
        'emblem_pan_cloak',
        'emblem_pan_belt',
        'emblem_pan_glove',
      ]) {
        futures.add(_decodePath('assets/items/$extra.png').then((img) {
          if (img != null) _items[extra] = img;
        }));
      }
    }

    await Future.wait(futures);
  }

  ui.Image? getPortrait(String championId) => _portraits[championId];
  ui.Image? getChibi(String championId) => _sprites[championId];
  ui.Image? getSpriteSheet(String championId) => _sheets[championId];
  ui.Image? getItem(String itemId) {
    final direct = _items[itemId];
    if (direct != null) return direct;
    if (itemId.startsWith('emblem_')) return _items['emblem_gold'];
    final def = ItemsData.byId(itemId);
    if (def != null) {
      return _items[def.iconKey] ?? _items['emblem_gold'];
    }
    return null;
  }
  ui.Image? getArena(String setId) => _arenas[setId];
  ui.Image? getCarouselArena() => _arenas['carousel'];
  ui.Image? getTactician(String tacticianId) =>
      _tacticians[tacticianId] ?? _tacticians['pengu'];
  ui.Image? getPve(String key) => _pve[key];
  ui.Image? getOrb(OrbTier tier) => _orbs[tier.name];
}
