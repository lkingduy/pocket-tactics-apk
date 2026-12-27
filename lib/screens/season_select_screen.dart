import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/tacticians_data.dart';
import '../engine/game_controller.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../services/pixel_asset_cache.dart';
import '../services/set_repository.dart';
import '../widgets/game/champion_card.dart';
import '../widgets/game/trait_detail_dialog.dart';
import '../widgets/game/trait_icon.dart';
import '../widgets/pixel_widgets.dart';
import 'game_screen.dart';

class SeasonSelectScreen extends StatefulWidget {
  final List<SetDefinition> initialSets;
  final Future<void> Function() onSetsChanged;

  const SeasonSelectScreen({
    super.key,
    required this.initialSets,
    required this.onSetsChanged,
  });

  /// Returns a new list sorted strictly ascending by [ChampionDefinition.cost]
  /// (smallest tier/star first -> largest), tie-breaking alphabetically by name.
  static List<ChampionDefinition> sortedChampionsAscending(
    List<ChampionDefinition> champions,
  ) {
    final copy = List<ChampionDefinition>.from(champions);
    copy.sort((a, b) {
      final byCost = a.cost.compareTo(b.cost);
      if (byCost != 0) return byCost;
      return a.name.compareTo(b.name);
    });
    return copy;
  }

  @override
  State<SeasonSelectScreen> createState() => _SeasonSelectScreenState();
}

class _SeasonSelectScreenState extends State<SeasonSelectScreen> {
  static const _diffKey = 'pocket_tactics_bot_difficulty_v2';
  static const _tactKey = 'pocket_tactics_tactician_v3';
  late List<SetDefinition> _sets;
  int _selectedIndex = 0;
  BotDifficulty _difficulty = BotDifficulty.hard;
  String _tacticianId = TacticiansData.defaultTacticianId;
  bool _starting = false;

  @override
  void initState() {
    super.initState();
    _sets = List<SetDefinition>.from(widget.initialSets);
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_diffKey);
    final savedTact = prefs.getString(_tactKey);
    if (!mounted) return;
    setState(() {
      _difficulty = BotDifficulty.fromString(saved);
      if (savedTact != null && savedTact.isNotEmpty) {
        _tacticianId = savedTact;
      }
    });
  }

  Future<void> _setDifficulty(BotDifficulty diff) async {
    setState(() => _difficulty = diff);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_diffKey, diff.name);
  }

  Future<void> _setTactician(String id) async {
    setState(() => _tacticianId = id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tactKey, id);
  }

  Future<void> _reloadSets() async {
    final loaded = await SetRepository.loadAllSets();
    await widget.onSetsChanged();
    if (!mounted) return;
    setState(() {
      _sets = loaded;
      if (_selectedIndex >= _sets.length) {
        _selectedIndex = _sets.isEmpty ? 0 : _sets.length - 1;
      }
    });
  }

  Future<void> _startMatch(SetDefinition setDef) async {
    if (_starting) return;
    setState(() => _starting = true);
    await PixelAssetCache.instance.preloadForSet(setDef);
    if (!mounted) return;
    final controller = GameController.newMatch(
      setDef,
      difficulty: _difficulty,
      tacticianId: _tacticianId,
    );
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => GameScreen(controller: controller)),
    );
  }

  Future<void> _showImportJsonDialog() async {
    final textCtrl = TextEditingController();
    String? errorMsg;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580, maxHeight: 340),
            child: Container(
              decoration: PixelTheme.raised25D(
                base: PixelTheme.panel,
                borderColor: PixelTheme.cyan,
                borderWidth: 1.8,
                radius: 11,
                depth: 5.0,
              ),
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.upload_file, color: PixelTheme.cyan, size: 18),
                      const SizedBox(width: 6),
                      const Text(
                        'THÊM GÓI MÙA TÙY CHỈNH (JSON)',
                        style: TextStyle(
                          color: PixelTheme.cyan,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => Navigator.of(ctx).pop(),
                        icon: const Icon(Icons.close, color: Colors.white70, size: 18),
                      ),
                    ],
                  ),
                  const Text(
                    'Dán nội dung JSON theo chuẩn SetDefinition để mở thêm mùa TFT cũ bất kỳ mà không cần cài lại APK.',
                    style: TextStyle(color: PixelTheme.textMuted, fontSize: 10.5),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: TextField(
                      controller: textCtrl,
                      maxLines: null,
                      expands: true,
                      style: const TextStyle(
                        color: PixelTheme.textPrimary,
                        fontSize: 11,
                        fontFamily: 'monospace',
                      ),
                      decoration: InputDecoration(
                        hintText: '{"id": "set_03_galaxies", "name": "Mùa 3: Thiên Hà", ...}',
                        hintStyle: const TextStyle(color: Colors.white24),
                        filled: true,
                        fillColor: PixelTheme.bg,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(6),
                          borderSide: const BorderSide(color: PixelTheme.border),
                        ),
                      ),
                    ),
                  ),
                  if (errorMsg != null) ...[
                    const SizedBox(height: 6),
                    Text(errorMsg!, style: const TextStyle(color: PixelTheme.red, fontSize: 11)),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      PixelButton(label: 'Hủy', onPressed: () => Navigator.of(ctx).pop()),
                      const SizedBox(width: 8),
                      PixelButton(
                        label: 'Lưu Gói Mùa',
                        color: PixelTheme.cyan,
                        textColor: Colors.black,
                        icon: Icons.save,
                        onPressed: () async {
                          final err = await SetRepository.saveCustomSetJson(textCtrl.text.trim());
                          if (err != null) {
                            setState(() => errorMsg = err);
                          } else {
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            await _reloadSets();
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    textCtrl.dispose();
  }

  String _eraFilter = 'all'; // 'all', '1-5', '6-10', '11-15', '16-19'

  List<SetDefinition> get _filteredSets {
    return _sets.where((s) {
      return switch (_eraFilter) {
        '1-5' => s.seasonNumber >= 1 && s.seasonNumber <= 5,
        '6-10' => s.seasonNumber >= 6 && s.seasonNumber <= 10,
        '11-15' => s.seasonNumber >= 11 && s.seasonNumber <= 15,
        '16-19' => s.seasonNumber >= 16 && s.seasonNumber <= 19,
        _ => true,
      };
    }).toList();
  }

  String _seasonFeatureTag(SetMechanic m) => switch (m) {
        SetMechanic.classic => '🎡 Vòng Đi Chợ 1-1 / X-4 • Chuẩn Cổ Điển (không Lõi)',
        SetMechanic.elements => '🔥💧💨⛰ 2 Ô Nguyên Tố ngẫu nhiên • Lux 7g (không Lõi)',
        SetMechanic.galaxies => '🌌 10 Thiên Hà thay đổi luật trận đấu (không Lõi)',
        SetMechanic.chosen => '🌟 Tinh Anh 2★ + 🏮 Lồng Đèn May Mắn + Lò Tạo Tác',
        SetMechanic.reckoning => '☀️ Kho Vũ Khí Ánh Sáng & Hắc Ám + Phúc Lành (<40 HP)',
        SetMechanic.augments => '🌀 Cổng Hextech + Lõi Công Nghệ + Đồ Hỗ Trợ',
        SetMechanic.dragons => '🐉 Long Thần 2 ô (+3 Tộc) + 💎 Rồng Kho Báu + Kim Long',
        SetMechanic.heroAugments => '🦸 Lõi Anh Hùng (Chủ Lực/Hỗ Trợ) + Hiểm Họa',
        SetMechanic.legends => '👑 8 Huyền Thoại + 12 Cổng Vùng Đất Runeterra',
        SetMechanic.headliner => '🎤 Siêu Sao + ✨ 3 Ô Sân Khấu + 💖 Nổ Hũ Heartsteel',
        SetMechanic.encounters => '🎭 24 Kỳ Ngộ giữa trận + Hình Xăm Mặc Ảnh',
        SetMechanic.charms => '🔮 28 Bùa trong Shop (1/vòng) + 🍳 Chảo Vàng',
        SetMechanic.anomaly => '🧬 Dị Thường 4-6 (xoay 1g) + Hóa Chủ + Kỳ Ngộ Mở Màn',
        SetMechanic.hacks => '💻 Biến Cố Hack (Shop 2★/Trứng/Lõi) + Đồ Exotech',
        SetMechanic.powerUps => '⚡ Power Snax: 24 Tuyệt Kỹ Thức Tỉnh Anime',
        SetMechanic.unlockables => '🔓 Mở Khóa 16 Tướng Huyền Thoại trong trận!',
        SetMechanic.spaceGods => '✨ 9 Thần Không Gian (thay Đi Chợ) + Thần Ân 4-7',
        SetMechanic.wisps => '🌿 24 Tinh Linh Rừng (Wisps) trong Shop + Chảo Vàng',
        SetMechanic.prismaticTour => '🌈 Mở Khóa Tướng 7g + Tộc Collab + 5 Nhiệm Vụ KC',
      };

  @override
  Widget build(BuildContext context) {
    final visible = _filteredSets;
    final safeIdx = visible.isEmpty ? 0 : _selectedIndex.clamp(0, visible.length - 1);
    final selected = visible.isNotEmpty ? visible[safeIdx] : null;

    return Scaffold(
      backgroundColor: PixelTheme.bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            children: [
              // Header
              Row(
                children: [
                  PixelButton(
                    label: 'Quay lại',
                    icon: Icons.arrow_back,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    '19 MÙA TFT & ĐỘ KHÓ',
                    style: TextStyle(
                      color: PixelTheme.gold,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const Spacer(),
                  for (final era in const [
                    ('all', 'Tất cả'),
                    ('1-5', 'S1–5'),
                    ('6-10', 'S6–10'),
                    ('11-15', 'S11–15'),
                    ('16-19', 'S16–19'),
                  ]) ...[
                    InkWell(
                      onTap: () => setState(() {
                        _eraFilter = era.$1;
                        _selectedIndex = 0;
                      }),
                      borderRadius: BorderRadius.circular(5),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                        margin: const EdgeInsets.only(right: 4, bottom: 2),
                        decoration: _eraFilter == era.$1
                            ? PixelTheme.raised25D(
                                base: const Color(0xFF14354B),
                                borderColor: PixelTheme.cyan,
                                radius: 5,
                                borderWidth: 1.3,
                                depth: 2.0,
                              )
                            : PixelTheme.recessed25D(radius: 5, borderWidth: 0.9),
                        child: Text(
                          era.$2,
                          style: TextStyle(
                            color: _eraFilter == era.$1 ? PixelTheme.cyan : PixelTheme.textMuted,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                  ],
                  PixelButton(
                    label: '+ JSON',
                    icon: Icons.add_box_outlined,
                    onPressed: _showImportJsonDialog,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Body
              Expanded(
                child: Row(
                  children: [
                    // Left season list
                    SizedBox(
                      width: 230,
                      child: ListView.separated(
                        itemCount: visible.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, idx) {
                          final s = visible[idx];
                          final isSel = idx == safeIdx;
                          return InkWell(
                            onTap: () => setState(() => _selectedIndex = idx),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 2),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                              decoration: isSel
                                  ? PixelTheme.raised25D(
                                      base: Color.lerp(s.primaryColor, const Color(0xFF101827), 0.72)!,
                                      borderColor: s.primaryColor,
                                      borderWidth: 2.0,
                                      radius: 8,
                                      depth: 2.8,
                                      glowColor: s.primaryColor,
                                    )
                                  : PixelTheme.raised25D(
                                      base: PixelTheme.panel,
                                      borderColor: PixelTheme.border,
                                      borderWidth: 1.0,
                                      radius: 8,
                                      depth: 1.8,
                                    ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: Image.asset(
                                      'assets/arenas/${s.id}.webp',
                                      width: 48,
                                      height: 32,
                                      fit: BoxFit.cover,
                                      filterQuality: FilterQuality.high,
                                      errorBuilder: (_, _, _) => Container(
                                        width: 48,
                                        height: 32,
                                        color: s.primaryColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          s.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: PixelTheme.textPrimary,
                                            fontSize: 11.2,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${s.mechanic.shortBadge} • ${s.champions.length}T',
                                          style: TextStyle(
                                            color: s.primaryColor,
                                            fontSize: 8.8,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    // Right details card with arena banner & difficulty picker
                    if (selected != null)
                      Expanded(
                        child: Builder(builder: (_) {
                          final sortedChamps =
                              SeasonSelectScreen.sortedChampionsAscending(
                            selected.champions,
                          );
                          return Container(
                            margin: const EdgeInsets.only(bottom: 4),
                            decoration: PixelTheme.raised25D(
                              base: PixelTheme.panel,
                              borderColor: selected.primaryColor,
                              borderWidth: 1.8,
                              radius: 10,
                              depth: 4.0,
                              glowColor: selected.primaryColor,
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                Opacity(
                                  opacity: 0.25,
                                  child: Image.asset(
                                    'assets/arenas/${selected.id}.webp',
                                    fit: BoxFit.cover,
                                    filterQuality: FilterQuality.high,
                                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  selected.name,
                                                  style: TextStyle(
                                                    color: selected.primaryColor,
                                                    fontSize: 17,
                                                    fontWeight: FontWeight.w900,
                                                    shadows: const [
                                                      Shadow(color: Colors.black, offset: Offset(0, 1.5), blurRadius: 2),
                                                    ],
                                                  ),
                                                ),
                                                Text(
                                                  _seasonFeatureTag(selected.mechanic),
                                                  style: const TextStyle(
                                                    color: PixelTheme.textPrimary,
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (selected.isCustom)
                                            IconButton(
                                              onPressed: () async {
                                                await SetRepository.deleteCustomSet(selected.id);
                                                await _reloadSets();
                                              },
                                              icon: const Icon(Icons.delete_outline, color: PixelTheme.red, size: 20),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(maxHeight: 96),
                                        child: SingleChildScrollView(
                                          child: Wrap(
                                            spacing: 5,
                                            runSpacing: 4,
                                            children: [
                                              for (final t in selected.traits)
                                                InkWell(
                                                  onTap: () => showTraitDetailDialog(
                                                    context: context,
                                                    set: selected,
                                                    trait: t,
                                                  ),
                                                  borderRadius: BorderRadius.circular(5),
                                                  child: Container(
                                                    margin: const EdgeInsets.only(bottom: 1.5),
                                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                                    decoration: PixelTheme.raised25D(
                                                      base: Color.lerp(t.color, const Color(0xFF0A0E17), 0.78)!,
                                                      borderColor: t.color.withValues(alpha: 0.78),
                                                      radius: 5,
                                                      borderWidth: 1.0,
                                                      depth: 1.8,
                                                    ),
                                                    child: Row(
                                                      mainAxisSize: MainAxisSize.min,
                                                      children: [
                                                        TraitIcon(trait: t, size: 13),
                                                        const SizedBox(width: 4),
                                                        Text(
                                                          t.name,
                                                          style: TextStyle(
                                                            color: t.color,
                                                            fontSize: 10,
                                                            fontWeight: FontWeight.bold,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      // Portrait showcase strip (sorted strictly ascending by cost/tier!)
                                      Expanded(
                                        child: ListView.builder(
                                          scrollDirection: Axis.horizontal,
                                          itemCount: sortedChamps.length,
                                          itemBuilder: (_, ci) {
                                            final c = sortedChamps[ci];
                                            final costCol = PixelTheme.costColor(c.shopTier);
                                            return InkWell(
                                              onTap: () => showChampionDetailDialog(
                                                context: context,
                                                set: selected,
                                                champion: c,
                                                readOnly: true,
                                                onTraitTap: (t) => showTraitDetailDialog(
                                                  context: context,
                                                  set: selected,
                                                  trait: t,
                                                ),
                                              ),
                                              borderRadius: BorderRadius.circular(7),
                                              child: Container(
                                                width: 60,
                                                margin: const EdgeInsets.fromLTRB(0, 0, 6, 3.5),
                                                padding: const EdgeInsets.all(3),
                                                decoration: PixelTheme.raised25D(
                                                  base: const Color(0xE00C1220),
                                                  borderColor: costCol,
                                                  borderWidth: 1.5,
                                                  radius: 7,
                                                  depth: 2.6,
                                                ),
                                                child: Column(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    Flexible(
                                                      child: FittedBox(
                                                        fit: BoxFit.contain,
                                                        child: PixelUnitIcon(champion: c, size: 42),
                                                      ),
                                                    ),
                                                    const SizedBox(height: 2),
                                                    Text(
                                                      c.name,
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: const TextStyle(
                                                        color: PixelTheme.textPrimary,
                                                        fontSize: 8.2,
                                                        fontWeight: FontWeight.bold,
                                                      ),
                                                    ),
                                                    Text(
                                                      c.isDragon ? '${c.cost}g • 2ô' : '${c.cost}g',
                                                      style: TextStyle(
                                                        color: costCol,
                                                        fontSize: 7.8,
                                                        fontWeight: FontWeight.w900,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      // Tactician Selector Strip (6 pixel Little Legends!)
                                      Row(
                                        children: [
                                          const Text(
                                            'LINH THÚ:',
                                            style: TextStyle(
                                              color: PixelTheme.textMuted,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: SingleChildScrollView(
                                              scrollDirection: Axis.horizontal,
                                              child: Row(
                                                children: [
                                                  for (final t in TacticiansData.all)
                                                    Padding(
                                                      padding: const EdgeInsets.only(right: 5, bottom: 2),
                                                      child: InkWell(
                                                        onTap: () => _setTactician(t.id),
                                                        borderRadius: BorderRadius.circular(6),
                                                        child: Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                                                          decoration: _tacticianId == t.id
                                                              ? PixelTheme.raised25D(
                                                                  base: Color.lerp(t.primaryColor, const Color(0xFF0A0E17), 0.65)!,
                                                                  borderColor: t.accentColor,
                                                                  radius: 6,
                                                                  borderWidth: 1.8,
                                                                  depth: 2.2,
                                                                  glowColor: t.accentColor,
                                                                )
                                                              : PixelTheme.recessed25D(radius: 6, borderWidth: 0.9),
                                                          child: Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              PixelTacticianIcon(tacticianId: t.id, size: 22),
                                                              const SizedBox(width: 4),
                                                              Text(
                                                                t.name.split(' ').first,
                                                                style: TextStyle(
                                                                  color: _tacticianId == t.id ? t.accentColor : PixelTheme.textPrimary,
                                                                  fontSize: 8.8,
                                                                  fontWeight: FontWeight.w800,
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      // Difficulty Selector + Start Button Row
                                      Row(
                                        children: [
                                          const Text(
                                            'ĐỘ KHÓ BOT:',
                                            style: TextStyle(
                                              color: PixelTheme.textMuted,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w900,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: SingleChildScrollView(
                                              scrollDirection: Axis.horizontal,
                                              child: Row(
                                                children: [
                                                  for (final d in BotDifficulty.values) ...[
                                                    _DifficultyChip(
                                                      difficulty: d,
                                                      selected: _difficulty == d,
                                                      onTap: () => _setDifficulty(d),
                                                    ),
                                                    const SizedBox(width: 4),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          PixelButton(
                                            label: _starting ? 'ĐANG NẠP...' : 'BẮT ĐẦU',
                                            icon: Icons.play_arrow_rounded,
                                            color: selected.primaryColor,
                                            textColor: Colors.black,
                                            fontSize: 13,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 18,
                                              vertical: 10,
                                            ),
                                            onPressed: _starting ? null : () => _startMatch(selected),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '${selected.champions.length} tướng • ${selected.traits.length} tộc/hệ • ${_difficulty.description}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: PixelTheme.textMuted,
                                          fontSize: 9.2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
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

class _DifficultyChip extends StatelessWidget {
  final BotDifficulty difficulty;
  final bool selected;
  final VoidCallback onTap;

  const _DifficultyChip({
    required this.difficulty,
    required this.selected,
    required this.onTap,
  });

  Color get _color => switch (difficulty) {
        BotDifficulty.easy => PixelTheme.green,
        BotDifficulty.hard => PixelTheme.gold,
        BotDifficulty.veryHard => PixelTheme.red,
        BotDifficulty.nightmare => const Color(0xFFA855F7),
        BotDifficulty.legendary => const Color(0xFF38BDF8),
      };

  @override
  Widget build(BuildContext context) {
    final borderCol = selected
        ? (difficulty == BotDifficulty.legendary ? PixelTheme.gold : _color)
        : PixelTheme.border;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        margin: const EdgeInsets.only(bottom: 2),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: selected
            ? PixelTheme.raised25D(
                base: Color.lerp(_color, const Color(0xFF0A0E17), 0.68)!,
                borderColor: borderCol,
                radius: 5,
                borderWidth: 2.0,
                depth: 2.2,
                glowColor: _color,
              )
            : PixelTheme.recessed25D(radius: 5, borderWidth: 0.9),
        child: Text(
          difficulty.displayName,
          style: TextStyle(
            color: selected ? _color : PixelTheme.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
