import '../models/augment.dart';
import '../models/set_definition.dart';
import 'seasonal_augments_data.dart';

class HextechPortal {
  final String id;
  final String name;
  final String description;
  final String badge;
  final int colorValue;
  final int? seasonNumber; // null = shared/S6

  const HextechPortal({
    required this.id,
    required this.name,
    required this.description,
    required this.badge,
    required this.colorValue,
    this.seasonNumber,
  });
}

class AugmentsData {
  static const List<HextechPortal> hextechPortals = [
    HextechPortal(
      id: 'gold_portal',
      name: 'Cổng Vàng Ròng',
      description: 'Mỗi vòng nhận thêm +3 Vàng (dễ tích lợi tức & lên cấp sớm).',
      badge: '+3g / VÒNG',
      colorValue: 0xFFFACC15,
    ),
    HextechPortal(
      id: 'item_portal',
      name: 'Cổng Lò Rèn Hextech',
      description: 'Nhận ngay 2 mảnh trang bị & +1 mảnh mỗi khi sang Stage mới.',
      badge: 'MƯA TRANG BỊ',
      colorValue: 0xFF38BDF8,
    ),
    HextechPortal(
      id: 'prismatic_portal',
      name: 'Cổng Đại Tiệc Kim Cương',
      description: 'Lõi nâng cấp đầu tiên (2-1) nâng lên bậc Kim Cương cực mạnh!',
      badge: 'LÕI KIM CƯƠNG',
      colorValue: 0xFFC084FC,
    ),
    HextechPortal(
      id: 'xp_portal',
      name: 'Cổng Học Viện Piltover',
      description: 'Mỗi vòng nhận thêm +2 Kinh Nghiệm (XP) miễn phí.',
      badge: '+2 XP / VÒNG',
      colorValue: 0xFF22C55E,
    ),
  ];

  // Extended S9 Runeterra Region Portals (12) & S10 Remix Portals (4)
  static const List<HextechPortal> regionPortals = [
    HextechPortal(id: 'reg_demacia', name: 'Demacia: Vương Triều', description: 'Mở đầu trận nhận +1 Trang bị Ánh Sáng hoặc Tạo Tác.', badge: 'ÁNH SÁNG', colorValue: 0xFFFEF08A, seasonNumber: 9),
    HextechPortal(id: 'reg_noxus', name: 'Noxus: Võ Đài', description: 'Mỗi khi thắng giao tranh nhận +2 Vàng thưởng!', badge: '+2g THẮNG', colorValue: 0xFFEF4444, seasonNumber: 9),
    HextechPortal(id: 'reg_ionia', name: 'Ionia: Đền An Nhiên', description: 'Nhận +10 Vàng & +1 lượt Đổi miễn phí mỗi vòng.', badge: 'FREE ROLL', colorValue: 0xFFF472B6, seasonNumber: 9),
    HextechPortal(id: 'reg_piltover', name: 'Piltover: Đại Học', description: 'Tất cả 3 Lõi nâng cấp đều là bậc Kim Cương!', badge: 'ALL PRISMATIC', colorValue: 0xFFC084FC, seasonNumber: 9),
    HextechPortal(id: 'reg_zaun', name: 'Zaun: Hầm Thí Nghiệm', description: 'Tặng ngay 2 Mảnh trang bị & +1 Gỡ Đồ!', badge: '+2 MẢNH', colorValue: 0xFF84CC16, seasonNumber: 9),
    HextechPortal(id: 'reg_shurima', name: 'Shurima: Chợ Đêm', description: 'Stage 2-1 & 4-1 nhận +12 Vàng & +1 Búa Rèn.', badge: '+12g', colorValue: 0xFFFACC15, seasonNumber: 9),
    HextechPortal(id: 'reg_freljord', name: 'Freljord: Lò Rèn Ornn', description: 'Nhận ngay 1 Tạo Tác Ornn độc quyền!', badge: 'TẠO TÁC', colorValue: 0xFF38BDF8, seasonNumber: 9),
    HextechPortal(id: 'reg_shadow', name: 'Quần Đảo Bóng Đêm', description: 'Mỗi Stage mới nhận +1 Máy Nhân Bản Tướng!', badge: 'NHÂN BẢN', colorValue: 0xFF14B8A6, seasonNumber: 9),
    HextechPortal(id: 'reg_targon', name: 'Targon: Đỉnh Thiên Sơn', description: 'Khi còn ≤40 HP nhận ngay gói tiếp tế +20g & +1 Đồ Lớn!', badge: 'CỨU NGUY', colorValue: 0xFF60A5FA, seasonNumber: 9),
    HextechPortal(id: 'reg_bilgewater', name: 'Bilgewater: Bến Cảng', description: 'Tặng ngay +15 Vàng & +1 Xẻng Vàng!', badge: 'XẺNG + 15g', colorValue: 0xFFF97316, seasonNumber: 9),
    HextechPortal(id: 'reg_ixtal', name: 'Ixtal: Rừng Nguyên Sinh', description: 'Đầu trận toàn đội nhận +150 Máu & +12% Tốc đánh/SMPT!', badge: 'NGUYÊN SINH', colorValue: 0xFF10B981, seasonNumber: 9),
    HextechPortal(id: 'reg_bandle', name: 'Bandle City: Quán Trọ', description: 'Nhận ngay +1 ô đội hình khi lên Cấp 6!', badge: '+1 Ô ĐỘI', colorValue: 0xFF22C55E, seasonNumber: 9),
    HextechPortal(id: 'reg_void', name: 'Hư Không: Khe Nứt', description: 'Mỗi vòng nhận +3 Kinh Nghiệm (XP)!', badge: '+3 XP/VÒNG', colorValue: 0xFFA855F7, seasonNumber: 9),
    // Set 10 Remix Portals
    HextechPortal(id: 's10_showtime', name: 'Giờ Vàng Lên Sân', description: 'Cả 3 vòng Lõi nâng cấp đều là bậc Kim Cương!', badge: 'ALL PRISMATIC', colorValue: 0xFFE879F9, seasonNumber: 10),
    HextechPortal(id: 's10_multi_talent', name: 'Đa Tài (Multi-Talented)', description: 'Mỗi vòng nhận thêm +2 Vàng & +2 XP!', badge: '+2g/+2XP', colorValue: 0xFFFACC15, seasonNumber: 10),
    HextechPortal(id: 's10_scuttle', name: 'Bữa Tiệc Cua Kỳ Cục', description: 'Vòng quái rơi thêm cực nhiều Vàng & Đồ!', badge: 'MƯA CUA', colorValue: 0xFF38BDF8, seasonNumber: 10),
    HextechPortal(id: 's10_component_anvils', name: 'Đe Trang Bị', description: 'Bắt đầu với 3 Mảnh trang bị ngẫu nhiên!', badge: '+3 MẢNH', colorValue: 0xFF22C55E, seasonNumber: 10),
  ];

  static HextechPortal? portalById(String? id) {
    if (id == null) return null;
    for (final p in hextechPortals) {
      if (p.id == id) return p;
    }
    for (final p in regionPortals) {
      if (p.id == id) return p;
    }
    return null;
  }

  static List<HextechPortal> portalsForSeason(int seasonNumber) {
    final specific = regionPortals.where((p) => p.seasonNumber == seasonNumber).toList();
    if (specific.isNotEmpty) return specific;
    return hextechPortals;
  }

  static const List<AugmentDefinition> allAugments = [
    // --- 8 Silver Augments ---
    AugmentDefinition(
      id: 'silver_coin_pouch',
      name: 'Túi Vàng Nhỏ',
      description: 'Nhận ngay 10 Vàng.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.goldNow,
      value: 10,
      instantGold: 10,
    ),
    AugmentDefinition(
      id: 'silver_first_aid',
      name: 'Hộp Cứu Thương',
      description: 'Cả đội +140 Máu và +12 Giáp.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(hp: 140, armor: 12),
    ),
    AugmentDefinition(
      id: 'silver_study',
      name: 'Học Viện Chiến Thuật',
      description: 'Nhận ngay 12 Kinh Nghiệm (XP).',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.xpNow,
      value: 12,
      instantXp: 12,
    ),
    AugmentDefinition(
      id: 'silver_blades',
      name: 'Lưỡi Kiếm Sắc',
      description: 'Cả đội +12 SMCK và +12% Tốc đánh.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(ad: 12, attackSpeed: 0.12),
    ),
    AugmentDefinition(
      id: 'silver_reroll',
      name: 'Vé Xoay May Mắn',
      description: 'Nhận +1 lượt Đổi cửa hàng miễn phí mỗi vòng.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.freeRerollsPerRound,
      value: 1,
      freeRerollsPerRound: 1,
    ),
    AugmentDefinition(
      id: 'silver_item',
      name: 'Hộp Trang Bị',
      description: 'Nhận ngay 1 Trang bị thành phần ngẫu nhiên.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.bonusComponents,
      value: 1,
      bonusComponents: 1,
    ),
    AugmentDefinition(
      id: 'silver_mana_battery',
      name: 'Pin Năng Lượng',
      description: 'Cả đội +3 Mana/s và +15 SMPT.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(manaPerSec: 3, ap: 15),
    ),
    AugmentDefinition(
      id: 'silver_iron_skin',
      name: 'Da Sắt Thép',
      description: 'Cả đội +18 Giáp, +18 Kháng phép và +90 Khiên.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(armor: 18, mr: 18, shield: 90),
    ),

    // --- 8 Gold Augments ---
    AugmentDefinition(
      id: 'gold_rich_get_richer',
      name: 'Kẻ Giàu Càng Giàu',
      description: 'Nhận ngay 16 Vàng và tăng giới hạn Lợi tức lên +7.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.bonusInterestCap,
      value: 2,
      instantGold: 16,
      bonusInterestCap: 2,
    ),
    AugmentDefinition(
      id: 'gold_cybernetic',
      name: 'Cấy Ghép Siêu Việt',
      description: 'Cả đội +220 Máu, +20 SMCK, +22 SMPT.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(hp: 220, ad: 20, ap: 22),
    ),
    AugmentDefinition(
      id: 'gold_vampirism',
      name: 'Khế Ước Huyết Tộc',
      description: 'Cả đội +20% Hút máu và +160 Khiên đầu trận.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(lifesteal: 0.20, shield: 160),
    ),
    AugmentDefinition(
      id: 'gold_components',
      name: 'Kho Vũ Khí Bạc',
      description: 'Nhận ngay 2 Trang bị thành phần ngẫu nhiên.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.bonusComponents,
      value: 2,
      bonusComponents: 2,
    ),
    AugmentDefinition(
      id: 'gold_level_up',
      name: 'Đột Phá Cấp Độ',
      description: 'Nhận ngay 24 Kinh Nghiệm (XP).',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.xpNow,
      value: 24,
      instantXp: 24,
    ),
    AugmentDefinition(
      id: 'gold_metabolic',
      name: 'Tái Tạo Linh Hồn',
      description: 'Hồi ngay 28 Máu Linh Thú.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.hpRegenPlayer,
      value: 28,
      instantPlayerHp: 28,
    ),
    AugmentDefinition(
      id: 'gold_crit_masters',
      name: 'Sát Thương Chuẩn Xác',
      description: 'Cả đội +25% Chí mạng và +14% Khuếch đại ST.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(critChance: 0.25, damageAmp: 0.14),
    ),
    AugmentDefinition(
      id: 'gold_hyper_roll',
      name: 'Quay Đều Tay',
      description: 'Nhận +2 lượt Đổi cửa hàng miễn phí mỗi vòng.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.freeRerollsPerRound,
      value: 2,
      freeRerollsPerRound: 2,
    ),

    // --- 8 Prismatic Augments ---
    AugmentDefinition(
      id: 'pris_new_recruit',
      name: 'Tân Binh Bổ Sung',
      description: 'Tối đa +1 tướng trên bàn cờ & +12 Vàng.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.extraMaxUnits,
      value: 1,
      extraMaxUnits: 1,
      instantGold: 12,
    ),
    AugmentDefinition(
      id: 'pris_windfall',
      name: 'Lộc Trời Ban',
      description: 'Nhận ngay 36 Vàng.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.goldNow,
      value: 36,
      instantGold: 36,
    ),
    AugmentDefinition(
      id: 'pris_ascension',
      name: 'Thăng Hoa Tối Thượng',
      description: 'Cả đội +360 Máu, +30 SMCK, +38 SMPT, +25% TĐ.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(hp: 360, ad: 30, ap: 38, attackSpeed: 0.25),
    ),
    AugmentDefinition(
      id: 'pris_armory',
      name: 'Rương Thần Khí',
      description: 'Nhận ngay 4 Trang bị thành phần ngẫu nhiên.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.bonusComponents,
      value: 4,
      bonusComponents: 4,
    ),
    AugmentDefinition(
      id: 'pris_mana_flow',
      name: 'Suối Nguồn Mana',
      description: 'Cả đội +7 Mana/s, +35 SMPT và +18% ST.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(manaPerSec: 7, ap: 35, damageAmp: 0.18),
    ),
    AugmentDefinition(
      id: 'pris_xp_rush',
      name: 'Tăng Tốc Thần Tốc',
      description: 'Nhận ngay 40 Kinh Nghiệm (XP).',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.xpNow,
      value: 40,
      instantXp: 40,
    ),
    AugmentDefinition(
      id: 'pris_titan_wall',
      name: 'Pháo Đài Bất Hoại',
      description: 'Cả đội +550 Máu, +40 Giáp/KP và +350 Khiên đầu trận.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(hp: 550, armor: 40, mr: 40, shield: 350),
    ),
    AugmentDefinition(
      id: 'pris_executioner',
      name: 'Hành Quyết Toàn Sân',
      description: 'Cả đội +35% Chí mạng, +25% Hút máu và +24% ST.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(critChance: 0.35, lifesteal: 0.25, damageAmp: 0.24),
    ),
    AugmentDefinition(
      id: 'gold_frying_pan',
      name: 'Chảo Vàng May Mắn',
      description: 'Nhận ngay 1 Chảo Vàng & +6 Vàng.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.bonusFryingPan,
      value: 1,
      bonusFryingPans: 1,
      instantGold: 6,
    ),
    AugmentDefinition(
      id: 'pris_pan_spatula_duo',
      name: 'Song Kiếm Xẻng Chảo',
      description: 'Nhận ngay 1 Chảo Vàng, 1 Xẻng Vàng & +1 Búa Rèn!',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.bonusFryingPan,
      value: 2,
      bonusFryingPans: 1,
      bonusSpatulas: 1,
      bonusReforgers: 1,
    ),
  ];

  static final Map<String, AugmentDefinition> _byId = {
    for (final a in allAugments) a.id: a,
    for (final a in SeasonalAugmentsData.all) a.id: a,
  };

  static List<AugmentDefinition> get allWithSeasonal => [
        ...allAugments,
        ...SeasonalAugmentsData.all,
      ];

  static AugmentDefinition? byId(String id) => _byId[id];

  static List<AugmentDefinition> byTier(AugmentTier tier) =>
      allAugments.where((a) => a.tier == tier).toList();

  /// Returns augments eligible for [seasonNumber] and [tier], mixing the shared
  /// pool with that season's exclusive augments (and optional S9 Legend bias).
  static List<AugmentDefinition> forSeasonTier(
    int seasonNumber,
    AugmentTier tier, {
    String? legendId,
  }) {
    final base = allAugments.where((a) => a.tier == tier);
    final seasonal = SeasonalAugmentsData.all.where(
      (a) =>
          a.tier == tier &&
          a.seasonNumber == seasonNumber &&
          (legendId == null || a.legendId == null || a.legendId == legendId),
    );
    return [...base, ...seasonal];
  }

  static List<AugmentDefinition> legendAugmentsFor(String legendId, AugmentTier tier) {
    final exact = SeasonalAugmentsData.all
        .where((a) => a.legendId == legendId && a.tier == tier)
        .toList();
    if (exact.isNotEmpty) return exact;
    return SeasonalAugmentsData.all.where((a) => a.legendId == legendId).toList();
  }

  static List<AugmentDefinition> exclusiveForSeason(int seasonNumber) =>
      SeasonalAugmentsData.all
          .where((a) => a.seasonNumber == seasonNumber)
          .toList();
}
