import '../models/set_definition.dart';

/// Set 13 Anomalies (24), Set 15 Power Ups (24), Set 14 Hacks (10), Set 17 Space Gods (9).
class UnitEnhancementDef {
  final String id;
  final String name;
  final String description;
  final String role; // 'carry_ad', 'carry_ap', 'tank', 'flex'
  final StatBonus bonus;
  final int colorValue;
  final bool isPowerUp; // false = S13 Anomaly, true = S15 Power Up
  const UnitEnhancementDef({
    required this.id,
    required this.name,
    required this.description,
    required this.role,
    required this.bonus,
    required this.colorValue,
    this.isPowerUp = false,
  });
}

class HackDef {
  final String id;
  final String name;
  final String description;
  final String badge;
  final int colorValue;
  const HackDef({
    required this.id,
    required this.name,
    required this.description,
    required this.badge,
    required this.colorValue,
  });
}

class SpaceGodDef {
  final String id;
  final String name;
  final String domain;
  final String offeringDesc;
  final String boonName;
  final String boonDesc;
  final StatBonus boonBonus;
  final int boonGold;
  final int colorValue;
  const SpaceGodDef({
    required this.id,
    required this.name,
    required this.domain,
    required this.offeringDesc,
    required this.boonName,
    required this.boonDesc,
    this.boonBonus = const StatBonus(),
    this.boonGold = 0,
    required this.colorValue,
  });
}

class AnomaliesPowerUpsData {
  // --- Set 13: 24 Anomalies (4-6 permanent unit evolution) ---
  static const List<UnitEnhancementDef> anomalies = [
    UnitEnhancementDef(id: 'anom_giant', name: 'Khổng Lồ Hóa', description: '+1000 Máu tối đa & +20 Giáp/KP.', role: 'tank', bonus: StatBonus(hp: 1000, armor: 20, mr: 20), colorValue: 0xFF22C55E),
    UnitEnhancementDef(id: 'anom_berserk', name: 'Cuồng Chiến', description: '+60 SMCK & +25% Hút máu.', role: 'carry_ad', bonus: StatBonus(ad: 60, lifesteal: 0.25), colorValue: 0xFFEF4444),
    UnitEnhancementDef(id: 'anom_arcane_master', name: 'Bậc Thầy Pháp Thuật', description: '+75 SMPT & +5 Mana/s.', role: 'carry_ap', bonus: StatBonus(ap: 75, manaPerSec: 5), colorValue: 0xFFA855F7),
    UnitEnhancementDef(id: 'anom_hyper', name: 'Siêu Tốc', description: '+65% Tốc đánh.', role: 'carry_ad', bonus: StatBonus(attackSpeed: 0.65), colorValue: 0xFFF59E0B),
    UnitEnhancementDef(id: 'anom_iron', name: 'Giáp Bất Hoại', description: '+65 Giáp, +65 KP & +12% Giảm ST.', role: 'tank', bonus: StatBonus(armor: 65, mr: 65, damageReduction: 0.12), colorValue: 0xFF94A3B8),
    UnitEnhancementDef(id: 'anom_crit', name: 'Ánh Mắt Tử Thần', description: '+55% Chí mạng & +20% ST.', role: 'carry_ad', bonus: StatBonus(critChance: 0.55, damageAmp: 0.20), colorValue: 0xFFFACC15),
    UnitEnhancementDef(id: 'anom_mana_surge', name: 'Tràn Trề Năng Lượng', description: '+10 Mana/s & +40 SMPT.', role: 'carry_ap', bonus: StatBonus(manaPerSec: 10, ap: 40), colorValue: 0xFF38BDF8),
    UnitEnhancementDef(id: 'anom_fortress', name: 'Pháo Đài Sống', description: '+600 Khiên đầu trận & +500 Máu.', role: 'tank', bonus: StatBonus(shield: 600, hp: 500), colorValue: 0xFF60A5FA),
    UnitEnhancementDef(id: 'anom_leech', name: 'Ma Cà Rồng', description: '+40% Hút máu & +350 Máu.', role: 'flex', bonus: StatBonus(lifesteal: 0.40, hp: 350), colorValue: 0xFFDC2626),
    UnitEnhancementDef(id: 'anom_apex', name: 'Kẻ Săn Đỉnh Cao', description: '+30% Khuếch đại ST.', role: 'flex', bonus: StatBonus(damageAmp: 0.30), colorValue: 0xFFEC4899),
    UnitEnhancementDef(id: 'anom_titan', name: 'Quyền Năng Bất Tận', description: '+400 Máu, +35 SMCK, +40 SMPT.', role: 'flex', bonus: StatBonus(hp: 400, ad: 35, ap: 40), colorValue: 0xFFD97706),
    UnitEnhancementDef(id: 'anom_phantom', name: 'Bóng Ma Tàng Hình', description: '+30% TĐ, +30% CM & +20% HM.', role: 'carry_ad', bonus: StatBonus(attackSpeed: 0.30, critChance: 0.30, lifesteal: 0.20), colorValue: 0xFF6366F1),
    UnitEnhancementDef(id: 'anom_cosmic', name: 'Tinh Tú Giáng Lâm', description: '+55 SMPT, +30% TĐ & +15% ST.', role: 'carry_ap', bonus: StatBonus(ap: 55, attackSpeed: 0.30, damageAmp: 0.15), colorValue: 0xFFC084FC),
    UnitEnhancementDef(id: 'anom_stone', name: 'Thạch Giáp Cổ Đại', description: '+85 Giáp & +85 Kháng phép.', role: 'tank', bonus: StatBonus(armor: 85, mr: 85), colorValue: 0xFF78716C),
    UnitEnhancementDef(id: 'anom_overcharge', name: 'Quá Tải Hextech', description: '+45% TĐ & +6 Mana/s.', role: 'carry_ap', bonus: StatBonus(attackSpeed: 0.45, manaPerSec: 6), colorValue: 0xFF06B6D4),
    UnitEnhancementDef(id: 'anom_executioner', name: 'Đao Phủ', description: '+45 SMCK, +40% Chí mạng.', role: 'carry_ad', bonus: StatBonus(ad: 45, critChance: 0.40), colorValue: 0xFFB91C1C),
    UnitEnhancementDef(id: 'anom_phoenix', name: 'Hồi Sinh Phượng Hoàng', description: '+550 Máu & +32% Giảm ST tạm thời.', role: 'tank', bonus: StatBonus(hp: 550, damageReduction: 0.22), colorValue: 0xFFF97316),
    UnitEnhancementDef(id: 'anom_shimmer', name: 'Huyết Thanh Shimmer', description: '+50 SMCK, +50% TĐ (siêu tốc).', role: 'carry_ad', bonus: StatBonus(ad: 50, attackSpeed: 0.50), colorValue: 0xFF84CC16),
    UnitEnhancementDef(id: 'anom_hex_core', name: 'Lõi Hextech Hoàn Mỹ', description: '+55 SMPT, +300 Khiên, +4 Mana/s.', role: 'carry_ap', bonus: StatBonus(ap: 55, shield: 300, manaPerSec: 4), colorValue: 0xFF0EA5E9),
    UnitEnhancementDef(id: 'anom_duelist', name: 'Kiếm Sĩ Độc Tôn', description: '+40 SMCK, +40% TĐ, +15% HM.', role: 'carry_ad', bonus: StatBonus(ad: 40, attackSpeed: 0.40, lifesteal: 0.15), colorValue: 0xFFFDE047),
    UnitEnhancementDef(id: 'anom_warden', name: 'Hộ Vệ Thần Thánh', description: '+700 Máu, +45 Giáp/KP & +250 Khiên.', role: 'tank', bonus: StatBonus(hp: 700, armor: 45, mr: 45, shield: 250), colorValue: 0xFF34D399),
    UnitEnhancementDef(id: 'anom_void_touch', name: 'Chạm Hư Không', description: '+65 SMPT & +22% ST.', role: 'carry_ap', bonus: StatBonus(ap: 65, damageAmp: 0.22), colorValue: 0xFF9333EA),
    UnitEnhancementDef(id: 'anom_golden', name: 'Ánh Vàng Vinh Quang', description: '+350 Máu, +30 SMCK/SMPT, +20% TĐ.', role: 'flex', bonus: StatBonus(hp: 350, ad: 30, ap: 30, attackSpeed: 0.20), colorValue: 0xFFFACC15),
    UnitEnhancementDef(id: 'anom_overload', name: 'Bùng Nổ Năng Lượng', description: '+8 Mana/s, +25% ST & +250 Máu.', role: 'carry_ap', bonus: StatBonus(manaPerSec: 8, damageAmp: 0.25, hp: 250), colorValue: 0xFF22D3EE),
  ];

  // --- Set 15: 24 Power Ups (Power Snax — removable & transferable!) ---
  static const List<UnitEnhancementDef> powerUps = [
    UnitEnhancementDef(id: 'pu_over9000', name: 'Trên 9000!', description: '+550 Máu, +35 SMCK/SMPT, +25% TĐ!', role: 'flex', bonus: StatBonus(hp: 550, ad: 35, ap: 35, attackSpeed: 0.25), colorValue: 0xFFFACC15, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_one_punch', name: 'Đấm Phát Chết Luôn', description: '+65 SMCK & +25% Khuếch đại ST!', role: 'carry_ad', bonus: StatBonus(ad: 65, damageAmp: 0.25), colorValue: 0xFFEF4444, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_kame', name: 'Siêu Pháp Sư Anime', description: '+80 SMPT & +6 Mana/s!', role: 'carry_ap', bonus: StatBonus(ap: 80, manaPerSec: 6), colorValue: 0xFF38BDF8, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_rapid', name: 'Liên Hoàn Quyền', description: '+60% Tốc đánh & +20 SMCK!', role: 'carry_ad', bonus: StatBonus(attackSpeed: 0.60, ad: 20), colorValue: 0xFFF97316, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_tank_god', name: 'Phòng Thủ Tuyệt Đối', description: '+850 Máu, +55 Giáp/KP!', role: 'tank', bonus: StatBonus(hp: 850, armor: 55, mr: 55), colorValue: 0xFF22C55E, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_shadow_clone', name: 'Phân Thân Ảnh Thuật', description: '+35% TĐ, +40% Chí mạng & +20% ST!', role: 'carry_ad', bonus: StatBonus(attackSpeed: 0.35, critChance: 0.40, damageAmp: 0.20), colorValue: 0xFFA855F7, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_vamp_lord', name: 'Chúa Tể Huyết Tộc', description: '+38% Hút máu & +450 Máu!', role: 'flex', bonus: StatBonus(lifesteal: 0.38, hp: 450), colorValue: 0xFFDC2626, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_iron_wall', name: 'Bức Tường Sắt', description: '+700 Khiên đầu trận & +20% Giảm ST!', role: 'tank', bonus: StatBonus(shield: 700, damageReduction: 0.20), colorValue: 0xFF94A3B8, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_star_power', name: 'Hào Quang Tinh Tú', description: '+60 SMPT, +40% Chí mạng & +18% ST!', role: 'carry_ap', bonus: StatBonus(ap: 60, critChance: 0.40, damageAmp: 0.18), colorValue: 0xFFEC4899, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_mana_burst', name: 'Bộc Phát Mana', description: '+12 Mana/s & +40 SMPT!', role: 'carry_ap', bonus: StatBonus(manaPerSec: 12, ap: 40), colorValue: 0xFF0EA5E9, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_blade_dance', name: 'Vũ Điệu Kiếm Khách', description: '+45 SMCK, +40% TĐ & +20% HM!', role: 'carry_ad', bonus: StatBonus(ad: 45, attackSpeed: 0.40, lifesteal: 0.20), colorValue: 0xFFFDE047, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_colossus', name: 'Chiến Thần Khổng Lồ', description: '+1100 Máu & +30 Giáp/KP!', role: 'tank', bonus: StatBonus(hp: 1100, armor: 30, mr: 30), colorValue: 0xFF15803D, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_crit_god', name: 'Nhát Chém Định Mệnh', description: '+60% Chí mạng & +30% ST!', role: 'carry_ad', bonus: StatBonus(critChance: 0.60, damageAmp: 0.30), colorValue: 0xFFF59E0B, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_thunder', name: 'Lôi Thần Giáng Thế', description: '+55% TĐ, +45 SMPT & +3 Mana/s!', role: 'carry_ap', bonus: StatBonus(attackSpeed: 0.55, ap: 45, manaPerSec: 3), colorValue: 0xFFFACC15, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_regen', name: 'Bất Tử Chiến Ý', description: '+650 Máu, +28% HM, +30 Giáp/KP!', role: 'tank', bonus: StatBonus(hp: 650, lifesteal: 0.28, armor: 30, mr: 30), colorValue: 0xFF34D399, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_demon_mode', name: 'Trạng Thái Quỷ Hóa', description: '+55 SMCK, +25% ST & +25% HM!', role: 'carry_ad', bonus: StatBonus(ad: 55, damageAmp: 0.25, lifesteal: 0.25), colorValue: 0xFF9333EA, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_crystal', name: 'Đấu Sĩ Pha Lê', description: '+400 Khiên, +40 Giáp/KP & +25 SMPT!', role: 'tank', bonus: StatBonus(shield: 400, armor: 40, mr: 40, ap: 25), colorValue: 0xFFC084FC, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_sniper', name: 'Xạ Thủ Siêu Thanh', description: '+40 SMCK, +50% TĐ & +15% ST!', role: 'carry_ad', bonus: StatBonus(ad: 40, attackSpeed: 0.50, damageAmp: 0.15), colorValue: 0xFF22D3EE, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_arcane_over', name: 'Thiên Thạch Tối Thượng', description: '+95 SMPT & +18% Khuếch đại ST!', role: 'carry_ap', bonus: StatBonus(ap: 95, damageAmp: 0.18), colorValue: 0xFF8B5CF6, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_golden_hero', name: 'Anh Hùng Hoàng Kim', description: '+400 Máu, +40 SMCK/SMPT, +30% TĐ!', role: 'flex', bonus: StatBonus(hp: 400, ad: 40, ap: 40, attackSpeed: 0.30), colorValue: 0xFFFACC15, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_brawler_king', name: 'Vua Đấu Trường', description: '+750 Máu, +35 SMCK & +25% HM!', role: 'tank', bonus: StatBonus(hp: 750, ad: 35, lifesteal: 0.25), colorValue: 0xFFD97706, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_void_fist', name: 'Nắm Đấm Hư Không', description: '+50 SMCK, +50 SMPT & +20% ST!', role: 'flex', bonus: StatBonus(ad: 50, ap: 50, damageAmp: 0.20), colorValue: 0xFF6366F1, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_wind_step', name: 'Phong Ảnh Vô Song', description: '+70% TĐ & +30% Chí mạng!', role: 'carry_ad', bonus: StatBonus(attackSpeed: 0.70, critChance: 0.30), colorValue: 0xFF5EEAD4, isPowerUp: true),
    UnitEnhancementDef(id: 'pu_final_form', name: 'Hình Thái Cuối Cùng', description: '+600 Máu, +45 SMCK, +60 SMPT, +15% Giảm ST!', role: 'flex', bonus: StatBonus(hp: 600, ad: 45, ap: 60, damageReduction: 0.15), colorValue: 0xFFFEF08A, isPowerUp: true),
  ];

  // --- Set 14: 10 Cyber City Hacks ---
  static const List<HackDef> hacks = [
    HackDef(id: 'hack_2star_shop', name: 'Shop 2★ Hack', description: 'Tướng trong cửa hàng có tỷ lệ xuất hiện sẵn ở 2★!', badge: 'SHOP 2★', colorValue: 0xFF06B6D4),
    HackDef(id: 'hack_lucky_shop', name: 'Shop May Mắn', description: 'Mỗi vòng có cơ hội mở Shop phù hợp tộc/hệ đang đánh!', badge: 'LUCKY SHOP', colorValue: 0xFF22C55E),
    HackDef(id: 'hack_egg', name: 'Trứng Hack Bí Ẩn', description: 'Chọn 1 quả trứng (3/5/7 vòng) để nở ra Kho Báu cực khủng!', badge: 'TRỨNG HACK', colorValue: 0xFFFACC15),
    HackDef(id: 'hack_dual_augment', name: 'Lõi Kép Hack', description: 'Nhận thêm 1 lựa chọn Hacked Augment (2 Bạc hoặc 1 Vàng)!', badge: 'LÕI HACK', colorValue: 0xFFC084FC),
    HackDef(id: 'hack_exotech', name: 'Tiếp Tế Exotech', description: 'Tặng 1 Trang bị Công Nghệ Cao độc quyền Mùa 14!', badge: 'EXOTECH', colorValue: 0xFF38BDF8),
    HackDef(id: 'hack_gold_rain', name: 'Mưa Tiền Điện Tử', description: 'Hack hệ thống ngân hàng: +10 Vàng cho mọi người!', badge: '+10g', colorValue: 0xFFFACC15),
    HackDef(id: 'hack_free_rolls', name: 'Bẻ Khóa Cửa Hàng', description: 'Nhận +4 lượt Đổi cửa hàng miễn phí!', badge: '+4 ROLL', colorValue: 0xFF10B981),
    HackDef(id: 'hack_hp_orb', name: 'Hộp Máu Hack', description: 'Hồi ngay +14 Máu Linh Thú!', badge: '+14 HP', colorValue: 0xFFEF4444),
    HackDef(id: 'hack_artifact', name: 'Kho Đồ Bị Lộ', description: 'Mở Kho Tạo Tác Ornn miễn phí!', badge: 'TẠO TÁC', colorValue: 0xFFF97316),
    HackDef(id: 'hack_xp_surge', name: 'Ép Xung Hệ Thống', description: 'Nhận ngay +16 Kinh Nghiệm (XP)!', badge: '+16 XP', colorValue: 0xFF60A5FA),
  ];

  // --- Set 17: 9 Space Gods (Realm of the Gods — replaces Carousel!) ---
  static const List<SpaceGodDef> spaceGods = [
    SpaceGodDef(id: 'god_ahri', name: 'Ahri', domain: 'Thần Thịnh Vượng', offeringDesc: 'Vàng & Lợi Tức', boonName: 'Thần Ân Thịnh Vượng', boonDesc: '+20 Vàng & +1 giới hạn Lợi tức!', boonGold: 20, colorValue: 0xFFF472B6),
    SpaceGodDef(id: 'god_asol', name: 'Aurelion Sol', domain: 'Thần Vũ Trụ', offeringDesc: 'Kinh Nghiệm & Cấp Độ', boonName: 'Thần Ân Tinh Vân', boonDesc: '+28 XP & +18% Khuếch đại ST!', boonBonus: StatBonus(damageAmp: 0.18), boonGold: 6, colorValue: 0xFF38BDF8),
    SpaceGodDef(id: 'god_ekko', name: 'Ekko', domain: 'Thần Thời Gian', offeringDesc: 'Tốc Độ & Reroll', boonName: 'Thần Ân Thời Gian', boonDesc: 'Cả đội +28% TĐ & +4 Roll miễn phí!', boonBonus: StatBonus(attackSpeed: 0.28), colorValue: 0xFF22D3EE),
    SpaceGodDef(id: 'god_evelynn', name: 'Evelynn', domain: 'Thần Bóng Tối', offeringDesc: 'Trang Bị & Chí Mạng', boonName: 'Thần Ân Ma Mị', boonDesc: 'Cả đội +30% CM & +20% Hút máu!', boonBonus: StatBonus(critChance: 0.30, lifesteal: 0.20), colorValue: 0xFFA855F7),
    SpaceGodDef(id: 'god_kayle', name: 'Kayle', domain: 'Thần Ánh Sáng', offeringDesc: 'Đồ Ánh Sáng & Công Thủ', boonName: 'Thần Ân Phán Quyết', boonDesc: 'Nhận 1 Đồ Ánh Sáng & +200 Máu cả đội!', boonBonus: StatBonus(hp: 200), colorValue: 0xFFFEF08A),
    SpaceGodDef(id: 'god_soraka', name: 'Soraka', domain: 'Thần Sinh Mệnh', offeringDesc: 'Hồi Máu & Chống Chịu', boonName: 'Thần Ân Cứu Rỗi', boonDesc: 'Hồi +22 HP Linh Thú & +25 Giáp/KP đội!', boonBonus: StatBonus(armor: 25, mr: 25), colorValue: 0xFF34D399),
    SpaceGodDef(id: 'god_thresh', name: 'Thresh', domain: 'Thần Linh Hồn', offeringDesc: 'Nhân Bản & Hồn Phách', boonName: 'Thần Ân Ngục Tối', boonDesc: 'Nhận 1 Máy Nhân Bản & +280 Khiên đội!', boonBonus: StatBonus(shield: 280), colorValue: 0xFF14B8A6),
    SpaceGodDef(id: 'god_varus', name: 'Varus', domain: 'Thần Xạ Tiễn', offeringDesc: 'Sát Thương Vật Lý', boonName: 'Thần Ân Thiên Cung', boonDesc: 'Cả đội +32 SMCK & +18% Tốc đánh!', boonBonus: StatBonus(ad: 32, attackSpeed: 0.18), colorValue: 0xFFEF4444),
    SpaceGodDef(id: 'god_yasuo', name: 'Yasuo', domain: 'Thần Phong Kiếm', offeringDesc: 'Ô Thần & Cường Hóa', boonName: 'Thần Ân Gió Lốc', boonDesc: 'Tăng +50% sức mạnh Ô Thần & +12 Vàng!', boonBonus: StatBonus(damageAmp: 0.14, ap: 25), boonGold: 12, colorValue: 0xFF5EEAD4),
  ];

  static UnitEnhancementDef? anomalyById(String? id) {
    if (id == null) return null;
    for (final a in anomalies) {
      if (a.id == id) return a;
    }
    return null;
  }

  static UnitEnhancementDef? powerUpById(String? id) {
    if (id == null) return null;
    for (final p in powerUps) {
      if (p.id == id) return p;
    }
    return null;
  }

  static HackDef? hackById(String? id) {
    if (id == null) return null;
    for (final h in hacks) {
      if (h.id == id) return h;
    }
    return null;
  }

  static SpaceGodDef? godById(String? id) {
    if (id == null) return null;
    for (final g in spaceGods) {
      if (g.id == id) return g;
    }
    return null;
  }
}
