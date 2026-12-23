import 'package:material_ui/material_ui.dart';
import '../engine/game_controller.dart';
import '../models/set_definition.dart';
import '../services/pixel_asset_cache.dart';
import '../services/set_repository.dart';
import '../services/storage_service.dart';
import '../widgets/pixel_widgets.dart';
import 'game_screen.dart';
import 'season_select_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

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
          '${s?.name ?? saved.setId} • ${saved.difficulty.displayName} • Vòng ${saved.stageLabel} • ${saved.human.hp} HP';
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

  @override
  Widget build(BuildContext context) {
    final previewChamps = _sets.isNotEmpty
        ? _sets.first.champions.where((c) => c.cost >= 3).take(5).toList()
        : [];

    return Scaffold(
      backgroundColor: PixelTheme.bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Gorgeous AI-generated 16-bit Pixel Key Art Banner!
          Image.asset(
            'assets/ui/home_banner.png',
            fit: BoxFit.cover,
            filterQuality: FilterQuality.none,
            errorBuilder: (_, _, _) => Container(color: PixelTheme.bg),
          ),
          // Gradient overlay for razor-sharp UI readability
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xD9070B14),
                  Color(0x990A1020),
                  Color(0xCC070B14),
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
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xCC111827),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: PixelTheme.gold,
                                    width: 1.3,
                                  ),
                                ),
                                child: const Text(
                                  'V3.0 • CHUẨN TFT MOBILE PIXEL',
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
                                      color: Color(0xFF000000),
                                      offset: Offset(3, 4),
                                      blurRadius: 4,
                                    ),
                                    Shadow(
                                      color: PixelTheme.cyan,
                                      blurRadius: 16,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${_sets.length} Mùa gốc (291 Tướng) • Linh Thú • Vòng Đi Chợ\n36+ Đồ & Xẻng Vàng • Lv.10 • Bảng Sát Thương • Tay cầm',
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
                              const SizedBox(height: 14),
                              if (previewChamps.isNotEmpty)
                                Row(
                                  children: [
                                    for (final c in previewChamps)
                                      Container(
                                        margin: const EdgeInsets.only(right: 8),
                                        padding: const EdgeInsets.all(2),
                                        decoration: BoxDecoration(
                                          color: PixelTheme.panel,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: PixelTheme.costColor(c.cost),
                                            width: 1.8,
                                          ),
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Color(0x99000000),
                                              blurRadius: 4,
                                              offset: Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: PixelUnitIcon(champion: c, size: 40),
                                      ),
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
                                    'Mùa 1, 4, 6, 7, 10 • Dễ / Khó / Rất Khó',
                                color: PixelTheme.gold,
                                icon: Icons.grid_view_rounded,
                                onTap: _openSeasonSelect,
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: PixelButton(
                                      label: 'Bảng ghép đồ',
                                      icon: Icons.auto_fix_high,
                                      color: const Color(0xE6131B2A),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 10),
                                      onPressed: () => showItemRecipesDialog(
                                        context,
                                        sets: _sets,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: PixelButton(
                                      label: 'Điều khiển',
                                      icon: Icons.gamepad,
                                      color: const Color(0xE6131B2A),
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 10),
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

class _MenuCard extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xE6111927),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color, width: 2.0),
            gradient: LinearGradient(
              colors: [
                color.withValues(alpha: 0.22),
                const Color(0xE6111927),
              ],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x99000000),
                offset: Offset(0, 3),
                blurRadius: 6,
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        color: color,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFFCBD5E1),
                        fontSize: 10.5,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: color, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}
