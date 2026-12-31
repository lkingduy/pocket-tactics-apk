import 'package:material_ui/material_ui.dart';
import '../engine/game_controller.dart';
import '../models/set_definition.dart';
import '../services/pixel_asset_cache.dart';
import '../services/set_repository.dart';
import '../services/storage_service.dart';
import '../widgets/pixel_widgets.dart';
import 'game_screen.dart';
import 'match_history_screen.dart';
import 'season_select_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  /// Returns up to [count] preview champions covering ascending cost tiers
  /// (1g -> 5g...), sorted strictly ascending by [ChampionDefinition.cost]
  /// then alphabetically by [ChampionDefinition.name].
  static List<ChampionDefinition> sortedPreviewChampions(
    List<ChampionDefinition> champions, {
    int count = 5,
  }) {
    if (champions.isEmpty || count <= 0) return const [];
    final sorted = List<ChampionDefinition>.from(champions)
      ..sort((a, b) {
        final byCost = a.cost.compareTo(b.cost);
        if (byCost != 0) return byCost;
        return a.name.compareTo(b.name);
      });
    final picked = <ChampionDefinition>[];
    final seenCosts = <int>{};
    for (final c in sorted) {
      if (picked.length >= count) break;
      if (seenCosts.add(c.cost)) {
        picked.add(c);
      }
    }
    if (picked.length < count) {
      for (final c in sorted) {
        if (picked.length >= count) break;
        if (!picked.contains(c)) picked.add(c);
      }
    }
    picked.sort((a, b) {
      final byCost = a.cost.compareTo(b.cost);
      if (byCost != 0) return byCost;
      return a.name.compareTo(b.name);
    });
    return picked;
  }

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<SetDefinition> _sets = [];
  bool _loading = true;
  bool _hasSave = false;
  String? _savedSummary;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await PixelAssetCache.instance.ensureManifest();
    final sets = await SetRepository.loadAllSets();
    final saved = await StorageService.loadSavedMatch();
    String? summary;
    if (saved != null) {
      final s = sets.where((e) => e.id == saved.setId).firstOrNull;
      summary =
          '${s?.name ?? saved.setId} • ${saved.rankDisplayShort} • Vòng ${saved.stageLabel} • ${saved.human.hp} HP';
    }
    if (!mounted) return;
    setState(() {
      _sets = sets;
      _hasSave = saved != null;
      _savedSummary = summary;
      _loading = false;
    });
  }

  Future<void> _continueSavedMatch() async {
    final saved = await StorageService.loadSavedMatch();
    if (saved == null || !mounted) return;
    final setDef = _sets.where((e) => e.id == saved.setId).firstOrNull;
    if (setDef == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không tìm thấy dữ liệu mùa đã lưu.')),
      );
      return;
    }
    await PixelAssetCache.instance.preloadForSet(setDef);
    if (!mounted) return;
    final controller = GameController(set: setDef, match: saved);
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => GameScreen(controller: controller)),
    );
    await _loadData();
  }

  Future<void> _openSeasonSelect() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SeasonSelectScreen(
          initialSets: _sets,
          onSetsChanged: _loadData,
        ),
      ),
    );
    await _loadData();
  }

  Future<void> _openMatchHistory() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MatchHistoryScreen(sets: _sets),
      ),
    );
    await _loadData();
  }

  @override
  Widget build(BuildContext context) {
    final previewChamps = _sets.isNotEmpty
        ? HomeScreen.sortedPreviewChampions(_sets.first.champions, count: 5)
        : const <ChampionDefinition>[];
    final totalChamps = _sets.fold<int>(0, (sum, s) => sum + s.champions.length);

    return Scaffold(
      backgroundColor: PixelTheme.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Gorgeous AI-generated 16-bit Pixel Key Art Banner!
          Image.asset(
            'assets/ui/home_banner.png',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, _, _) => Container(color: PixelTheme.bg),
          ),
          // 2.5D atmospheric gradient overlay for razor-sharp UI readability
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xE0070B14),
                  Color(0x9E0A1020),
                  Color(0xD5070B14),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(color: PixelTheme.gold),
                    )
                  : Row(
                      children: [
                        // Left Hero Title
                        Expanded(
                          flex: 6,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3.5,
                                ),
                                decoration: PixelTheme.raised25D(
                                  base: const Color(0xE6141F33),
                                  borderColor: PixelTheme.gold,
                                  borderWidth: 1.4,
                                  radius: 5,
                                  depth: 2.4,
                                  glowColor: PixelTheme.gold,
                                ),
                                child: const Text(
                                  'V7.5 • FULL 2.5D PIXEL TFT',
                                  style: TextStyle(
                                    color: PixelTheme.gold,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'POCKET\nTACTICS',
                                style: TextStyle(
                                  color: PixelTheme.textPrimary,
                                  fontSize: 42,
                                  height: 0.94,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2.2,
                                  shadows: [
                                    Shadow(
                                      color: Color(0xFF0E2A47),
                                      offset: Offset(2, 2),
                                      blurRadius: 0,
                                    ),
                                    Shadow(
                                      color: Color(0xFF071321),
                                      offset: Offset(3.5, 4.5),
                                      blurRadius: 0,
                                    ),
                                    Shadow(
                                      color: Color(0xCC000000),
                                      offset: Offset(5, 7),
                                      blurRadius: 6,
                                    ),
                                    Shadow(
                                      color: PixelTheme.cyan,
                                      blurRadius: 18,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${_sets.length} Mùa TFT ($totalChamps tướng) • Linh Thú • Vòng Đi Chợ\nTự Do Chọn Độ Khó Đồng V → Thách Đấu • Lịch Sử Đấu 19 Mùa',
                                style: const TextStyle(
                                  color: Color(0xFFDCE5F2),
                                  fontSize: 11.5,
                                  height: 1.35,
                                  shadows: [
                                    Shadow(
                                      color: Color(0xFF000000),
                                      blurRadius: 3,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (previewChamps.isNotEmpty)
                                Row(
                                  children: [
                                    for (final c in previewChamps)
                                      _Preview25DChampCard(champion: c),
                                  ],
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 24),
                        // Right Action Menu
                        Expanded(
                          flex: 5,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (_hasSave) ...[
                                _MenuCard(
                                  title: 'TIẾP TỤC TRẬN ĐẤU',
                                  subtitle:
                                      _savedSummary ?? 'Trận đấu đã lưu offline',
                                  color: PixelTheme.green,
                                  icon: Icons.play_arrow_rounded,
                                  onTap: _continueSavedMatch,
                                ),
                                const SizedBox(height: 10),
                              ],
                              _MenuCard(
                                title: 'CHƠI MỚI • CHỌN MÙA',
                                subtitle:
                                    '${_sets.length} Mùa TFT • Tự do chọn độ khó Đồng V → Thách Đấu',
                                color: PixelTheme.gold,
                                icon: Icons.grid_view_rounded,
                                onTap: _openSeasonSelect,
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: PixelButton(
                                      key: const Key('home_match_history_btn'),
                                      label: 'Lịch sử',
                                      icon: Icons.history_rounded,
                                      color: const Color(0xE6182338),
                                      fontSize: 10.2,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 10),
                                      onPressed: _openMatchHistory,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: PixelButton(
                                      label: 'Ghép đồ',
                                      icon: Icons.auto_fix_high,
                                      color: const Color(0xE6182338),
                                      fontSize: 10.2,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 10),
                                      onPressed: () => showItemRecipesDialog(
                                        context,
                                        sets: _sets,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: PixelButton(
                                      label: 'Điều khiển',
                                      icon: Icons.gamepad,
                                      color: const Color(0xE6182338),
                                      fontSize: 10.2,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 10),
                                      onPressed: () =>
                                          showControlsDialog(context),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Preview25DChampCard extends StatelessWidget {
  final ChampionDefinition champion;
  const _Preview25DChampCard({required this.champion});

  @override
  Widget build(BuildContext context) {
    final costCol = PixelTheme.costColor(champion.shopTier);
    return Container(
      margin: const EdgeInsets.only(right: 8, bottom: 3),
      padding: const EdgeInsets.all(2.5),
      decoration: PixelTheme.raised25D(
        base: PixelTheme.panel,
        borderColor: costCol,
        borderWidth: 1.8,
        radius: 7,
        depth: 3.0,
        glowColor: champion.cost >= 5 ? costCol : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PixelUnitIcon(champion: champion, size: 38),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 0.5),
            decoration: BoxDecoration(
              color: Color.lerp(costCol, Colors.black, 0.72),
              borderRadius: BorderRadius.circular(3.5),
              border: Border.all(color: costCol.withValues(alpha: 0.8), width: 0.8),
            ),
            child: Text(
              '${champion.cost}g',
              style: TextStyle(
                color: costCol,
                fontSize: 8.2,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuCard extends StatefulWidget {
  final String title;
  final String subtitle;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  const _MenuCard({
    required this.title,
    required this.subtitle,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  @override
  State<_MenuCard> createState() => _MenuCardState();
}

class _MenuCardState extends State<_MenuCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final baseCol = Color.lerp(widget.color, const Color(0xFF0E1626), 0.74)!;
    final lipDepth = _pressed ? 1.5 : 4.2;
    final pressOffset = _pressed ? 2.5 : 0.0;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 65),
        curve: Curves.easeOut,
        margin: const EdgeInsets.only(bottom: 4.0),
        transform: Matrix4.translationValues(0, pressOffset, 0),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: PixelTheme.raised25D(
          base: baseCol,
          borderColor: widget.color,
          borderWidth: 2.0,
          radius: 10,
          depth: lipDepth,
          lipColor: Color.lerp(widget.color, Colors.black, 0.62)!,
          glowColor: widget.color,
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: PixelTheme.recessed25D(
                base: widget.color.withValues(alpha: 0.22),
                borderColor: widget.color.withValues(alpha: 0.7),
                radius: 8,
                borderWidth: 1.1,
              ),
              child: Icon(widget.icon, color: widget.color, size: 24),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.title,
                    style: TextStyle(
                      color: widget.color,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      shadows: const [
                        Shadow(color: Colors.black, offset: Offset(0, 1.5), blurRadius: 2),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFCBD5E1),
                      fontSize: 10.2,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: widget.color, size: 20),
          ],
        ),
      ),
    );
  }
}
