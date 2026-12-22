import '../models/augment.dart';
import '../models/set_definition.dart';

class AugmentsData {
  static const List<AugmentDefinition> allAugments = [
    // --- 6 Silver Augments ---
    AugmentDefinition(
      id: 'silver_coin_pouch',
      name: 'Túi Vàng Nhỏ',
      description: 'Nhận ngay 9 Vàng.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.goldNow,
      value: 9,
    ),
    AugmentDefinition(
      id: 'silver_first_aid',
      name: 'Hộp Cứu Thương',
      description: 'Cả đội +120 Máu và +10 Giáp.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(hp: 120, armor: 10),
    ),
    AugmentDefinition(
      id: 'silver_study',
      name: 'Học Viện Chiến Thuật',
      description: 'Nhận ngay 10 Kinh Nghiệm (XP).',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.xpNow,
      value: 10,
    ),
    AugmentDefinition(
      id: 'silver_blades',
      name: 'Lưỡi Kiếm Sắc',
      description: 'Cả đội +10 SMCK và +10% Tốc đánh.',
      tier: AugmentTier.silver,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(ad: 10, attackSpeed: 0.10),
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

    // --- 6 Gold Augments ---
    AugmentDefinition(
      id: 'gold_rich_get_richer',
      name: 'Kẻ Giàu Càng Giàu',
      description: 'Nhận ngay 14 Vàng và tăng giới hạn Lợi tức lên +7.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.bonusInterestCap,
      value: 2,
    ),
    AugmentDefinition(
      id: 'gold_cybernetic',
      name: 'Cấy Ghép Siêu Việt',
      description: 'Cả đội +200 Máu, +18 SMCK, +20 SMPT.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(hp: 200, ad: 18, ap: 20),
    ),
    AugmentDefinition(
      id: 'gold_vampirism',
      name: 'Khế Ước Huyết Tộc',
      description: 'Cả đội +18% Hút máu và +120 Khiên đầu trận.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(lifesteal: 0.18, shield: 120),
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
      description: 'Nhận ngay 20 Kinh Nghiệm (XP).',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.xpNow,
      value: 20,
    ),
    AugmentDefinition(
      id: 'gold_metabolic',
      name: 'Tái Tạo Linh Hồn',
      description: 'Hồi ngay 25 Máu Linh Thú.',
      tier: AugmentTier.gold,
      effectType: AugmentEffectType.hpRegenPlayer,
      value: 25,
    ),

    // --- 6 Prismatic Augments ---
    AugmentDefinition(
      id: 'pris_new_recruit',
      name: 'Tân Binh Bổ Sung',
      description: 'Tối đa +1 tướng trên bàn cờ & +10 Vàng.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.extraMaxUnits,
      value: 1,
    ),
    AugmentDefinition(
      id: 'pris_windfall',
      name: 'Lộc Trời Ban',
      description: 'Nhận ngay 32 Vàng.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.goldNow,
      value: 32,
    ),
    AugmentDefinition(
      id: 'pris_ascension',
      name: 'Thăng Hoa Tối Thượng',
      description: 'Cả đội +320 Máu, +28 SMCK, +35 SMPT, +22% TĐ.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(hp: 320, ad: 28, ap: 35, attackSpeed: 0.22),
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
      description: 'Cả đội +6 Mana/s, +30 SMPT và +15% ST.',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.combatStats,
      combatBonus: StatBonus(manaPerSec: 6, ap: 30, damageAmp: 0.15),
    ),
    AugmentDefinition(
      id: 'pris_xp_rush',
      name: 'Tăng Tốc Thần Tốc',
      description: 'Nhận ngay 36 Kinh Nghiệm (XP).',
      tier: AugmentTier.prismatic,
      effectType: AugmentEffectType.xpNow,
      value: 36,
    ),
  ];

  static final Map<String, AugmentDefinition> _byId = {
    for (final a in allAugments) a.id: a,
  };

  static AugmentDefinition? byId(String id) => _byId[id];

  static List<AugmentDefinition> byTier(AugmentTier tier) =>
      allAugments.where((a) => a.tier == tier).toList();
}
