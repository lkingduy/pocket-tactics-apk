import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/tacticians_data.dart';
import '../engine/game_controller.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../services/pixel_asset_cache.dart';
import '../services/set_repository.dart';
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
          backgroundColor: PixelTheme.panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: const BorderSide(color: PixelTheme.cyan, width: 1.8),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580, maxHeight: 340),
            child: Padding(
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

  String _seasonFeatureTag(SetMechanic m) => switch (m) {
        SetMechanic.classic => '🎡 Vòng Đi Chợ (Carousel) 1-1 / 2-4 / 3-4 / 4-4',
        SetMechanic.chosen => '🌟 Tinh Anh 2★ đảm bảo + 🏮 Lồng Đèn May Mắn',
        SetMechanic.augments => '🌀 Cổng Hextech + 24 Lõi (Đổi Lõi 1 lần)',
        SetMechanic.dragons => '🐉 Long Thần 2 ô (+3 Tộc) + 💎 Rồng Kho Báu',
        SetMechanic.headliner => '🎤 Siêu Sao + ✨ 3 Ô Sân Khấu + 💖 Nổ Hũ Heartsteel',
      };

  @override
  Widget build(BuildContext context) {
    final selected = _sets.isNotEmpty ? _sets[_selectedIndex] : null;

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
                    'CHỌN MÙA & ĐỘ KHÓ',
                    style: TextStyle(
                      color: PixelTheme.gold,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.0,
                    ),
                  ),
                  const Spacer(),
                  PixelButton(
                    label: '+ Thêm Mùa (JSON)',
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
                        itemCount: _sets.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 6),
                        itemBuilder: (_, idx) {
                          final s = _sets[idx];
                          final isSel = idx == _selectedIndex;
                          return InkWell(
                            onTap: () => setState(() => _selectedIndex = idx),
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
                              decoration: BoxDecoration(
                                color: isSel
                                    ? s.primaryColor.withValues(alpha: 0.22)
                                    : PixelTheme.panel,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSel ? s.primaryColor : PixelTheme.border,
                                  width: isSel ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(4),
                                    child: Image.asset(
                                      'assets/arenas/${s.id}.png',
                                      width: 48,
                                      height: 32,
                                      fit: BoxFit.cover,
                                      filterQuality: FilterQuality.none,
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
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          s.mechanic.shortBadge,
                                          style: TextStyle(
                                            color: s.primaryColor,
                                            fontSize: 9,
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
                        child: Container(
                          decoration: BoxDecoration(
                            color: PixelTheme.panel,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: selected.primaryColor, width: 1.8),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Opacity(
                                opacity: 0.25,
                                child: Image.asset(
                                  'assets/arenas/${selected.id}.png',
                                  fit: BoxFit.cover,
                                  filterQuality: FilterQuality.none,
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
                                    Wrap(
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
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                              decoration: BoxDecoration(
                                                color: t.color.withValues(alpha: 0.18),
                                                borderRadius: BorderRadius.circular(5),
                                                border: Border.all(color: t.color.withValues(alpha: 0.7)),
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
                                    const SizedBox(height: 8),
                                    // Portrait showcase strip
                                    Expanded(
                                      child: ListView.builder(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: selected.champions.length,
                                        itemBuilder: (_, ci) {
                                          final c = selected.champions[ci];
                                          return Container(
                                            width: 58,
                                            margin: const EdgeInsets.only(right: 6),
                                            padding: const EdgeInsets.all(3),
                                            decoration: BoxDecoration(
                                              color: const Color(0xCC0A0E17),
                                              borderRadius: BorderRadius.circular(6),
                                              border: Border.all(
                                                color: PixelTheme.costColor(c.cost),
                                                width: 1.4,
                                              ),
                                            ),
                                            child: Column(
                                              mainAxisAlignment: MainAxisAlignment.center,
                                              children: [
                                                PixelUnitIcon(champion: c, size: 42),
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
                                                    color: PixelTheme.costColor(c.cost),
                                                    fontSize: 7.8,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                ),
                                              ],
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
                                                    padding: const EdgeInsets.only(right: 5),
                                                    child: InkWell(
                                                      onTap: () => _setTactician(t.id),
                                                      borderRadius: BorderRadius.circular(6),
                                                      child: Container(
                                                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                                                        decoration: BoxDecoration(
                                                          color: _tacticianId == t.id
                                                              ? t.primaryColor.withValues(alpha: 0.25)
                                                              : PixelTheme.bg,
                                                          borderRadius: BorderRadius.circular(6),
                                                          border: Border.all(
                                                            color: _tacticianId == t.id ? t.accentColor : PixelTheme.border,
                                                            width: _tacticianId == t.id ? 2.0 : 1.0,
                                                          ),
                                                        ),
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
                                        for (final d in BotDifficulty.values) ...[
                                          _DifficultyChip(
                                            difficulty: d,
                                            selected: _difficulty == d,
                                            onTap: () => _setDifficulty(d),
                                          ),
                                          const SizedBox(width: 5),
                                        ],
                                        const Spacer(),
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
      };

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? _color.withValues(alpha: 0.25) : PixelTheme.bg,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: selected ? _color : PixelTheme.border,
            width: selected ? 2.0 : 1.0,
          ),
        ),
        child: Text(
          difficulty.displayName,
          style: TextStyle(
            color: selected ? _color : PixelTheme.textMuted,
            fontSize: 10.5,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
