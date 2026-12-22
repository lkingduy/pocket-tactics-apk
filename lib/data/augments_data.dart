import '../models/augment.dart';
import '../models/set_definition.dart';

class HextechPortal {
  final String id;
  final String name;
  final String description;
  final String badge;
  final int colorValue;

  const HextechPortal({
    required this.id,
    required this.name,
    required this.description,
    required this.badge,
    required this.colorValue,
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

  static HextechPortal? portalById(String? id) {
    if (id == null) return null;
    for (final p in hextechPortals) {
      if (p.id == id) return p;
    }
    return null;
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
    ),
    AugmentDefinition(
      id: 'silver_item',
      name: 'Hộp Trang Bị',
      description: 'Nhận ngay 1 Trang bị thành phần ngẫu nhiên.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.bonusComponents,
      value: 1,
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
    ),
    AugmentDefinition(
      id: 'gold_level_up',
      name: 'Đột Phá Cấp Độ',
      description: 'Nhận ngay 24 Kinh Nghiệm (XP).',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.xpNow,
      value: 24,
    ),
    AugmentDefinition(
      id: 'gold_metabolic',
      name: 'Tái Tạo Linh Hồn',
      description: 'Hồi ngay 28 Máu Linh Thú.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.hpRegenPlayer,
      value: 28,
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
    ),

    // --- 8 Prismatic Augments ---
    AugmentDefinition(
      id: 'pris_new_recruit',
      name: 'Tân Binh Bổ Sung',
      description: 'Tối đa +1 tướng trên bàn cờ & +12 Vàng.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.extraMaxUnits,
      value: 1,
    ),
    AugmentDefinition(
      id: 'pris_windfall',
      name: 'Lộc Trời Ban',
      description: 'Nhận ngay 36 Vàng.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.goldNow,
      value: 36,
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
  ];

  static final Map<String, AugmentDefinition> _byId = {
    for (final a in allAugments) a.id: a,
  };

  static AugmentDefinition? byId(String id) => _byId[id];

  static List<AugmentDefinition> byTier(AugmentTier tier) =>
      allAugments.where((a) => a.tier == tier).toList();
}
