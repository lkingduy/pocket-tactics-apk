import 'package:material_ui/material_ui.dart';
import '../engine/game_controller.dart';
import '../models/set_definition.dart';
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
    final sets = await SetRepository.loadAllSets();
    final saved = await StorageService.loadSavedMatch();
    String? summary;
    if (saved != null) {
      final s = sets.where((e) => e.id == saved.setId).firstOrNull;
      summary = '${s?.name ?? saved.setId} • Vòng ${saved.stageLabel} • ${saved.human.hp} HP';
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
      body: SafeArea(
        child: Container(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(0, -0.3),
              radius: 1.0,
              colors: [Color(0xFF1A2640), Color(0xFF0A0F1A)],
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: PixelTheme.gold),
                )
              : Row(
                  children: [
                    // Left Hero Banner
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
                              color: PixelTheme.gold.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: PixelTheme.gold, width: 1.2),
                            ),
                            child: const Text(
                              'OFFLINE • PIXEL AUTO-BATTLER • RP4 PRO',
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
                              fontSize: 40,
                              height: 0.96,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.0,
                              shadows: [
                                Shadow(color: Color(0xFF000000), offset: Offset(3, 3)),
                                Shadow(color: PixelTheme.cyan, blurRadius: 12),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${_sets.length} Mùa giải đa cơ chế • 8 người chơi (7 Bot AI)\nHỗ trợ cảm ứng kéo-thả & tay cầm vật lý',
                            style: const TextStyle(
                              color: PixelTheme.textMuted,
                              fontSize: 12,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 16),
                          if (previewChamps.isNotEmpty)
                            Row(
                              children: [
                                for (final c in previewChamps)
                                  Container(
                                    margin: const EdgeInsets.only(right: 8),
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: PixelTheme.panel,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: PixelTheme.costColor(c.cost),
                                        width: 1.5,
                                      ),
                                    ),
                                    child: PixelUnitIcon(champion: c, size: 32),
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
                              subtitle: _savedSummary ?? 'Trận đấu đã lưu offline',
                              color: PixelTheme.green,
                              icon: Icons.play_arrow_rounded,
                              onTap: _continueSavedMatch,
                            ),
                            const SizedBox(height: 10),
                          ],
                          _MenuCard(
                            title: 'CHƠI MỚI • CHỌN MÙA',
                            subtitle:
                                'Mùa 1, 4, 6, 7, 10 + hỗ trợ thêm gói JSON',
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
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  onPressed: () => showItemRecipesDialog(context),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: PixelButton(
                                  label: 'Điều khiển',
                                  icon: Icons.gamepad,
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  onPressed: () => showControlsDialog(context),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Gói 5 mùa chỉ ~101 KB • Chạy 100% không cần mạng',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: PixelTheme.textMuted.withValues(alpha: 0.75),
                              fontSize: 10,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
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
      color: PixelTheme.panel,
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
                color.withValues(alpha: 0.16),
                PixelTheme.panel,
              ],
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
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
                        color: PixelTheme.textMuted,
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
