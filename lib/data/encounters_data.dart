import '../models/set_definition.dart';

/// TFT Galaxies (S3), Runeterra Portals (S9/S10), Legends (S9),
/// Elemental Hexes (S2), and Encounters (S11 + Opening Encounters S13/S14/S15/S19).
class GalaxyDef {
  final String id;
  final String name;
  final String description;
  final String badge;
  final int colorValue;
  const GalaxyDef({
    required this.id,
    required this.name,
    required this.description,
    required this.badge,
    required this.colorValue,
  });
}

class LegendDef {
  final String id;
  final String name;
  final String title;
  final String description;
  final int colorValue;
  const LegendDef({
    required this.id,
    required this.name,
    required this.title,
    required this.description,
    required this.colorValue,
  });
}

class EncounterDef {
  final String id;
  final String name;
  final String championName;
  final String description;
  final String badge;
  final String effectType; // gold, xp, item, artifact, radiant, rerolls, hp, prismaticAll, dupe, crown, pan, powerSnax, heal
  final int value;
  final int colorValue;
  final int? seasonNumber; // null = shared/S11
  const EncounterDef({
    required this.id,
    required this.name,
    required this.championName,
    required this.description,
    required this.badge,
    required this.effectType,
    this.value = 0,
    required this.colorValue,
    this.seasonNumber,
  });
}

class ElementalHexDef {
  final String id; // inferno, ocean, cloud, mountain
  final String name;
  final String description;
  final int colorValue;
  final StatBonus bonus;
  const ElementalHexDef({
    required this.id,
    required this.name,
    required this.description,
    required this.colorValue,
    required this.bonus,
  });
}

class EncountersData {
  // --- Set 2: 4 Elemental Hexes ---
  static const List<ElementalHexDef> elementalHexes = [
    ElementalHexDef(
      id: 'inferno',
      name: 'Ô Hỏa Ngục',
      description: 'Tướng đứng trên ô nhận +30% Tốc đánh & +10% ST.',
      colorValue: 0xFFEF4444,
      bonus: StatBonus(attackSpeed: 0.30, damageAmp: 0.10),
    ),
    ElementalHexDef(
      id: 'ocean',
      name: 'Ô Đại Dương',
      description: 'Tướng đứng trên ô nhận +6 Mana/s & +18 SMPT.',
      colorValue: 0xFF0EA5E9,
      bonus: StatBonus(manaPerSec: 6, ap: 18),
    ),
    ElementalHexDef(
      id: 'cloud',
      name: 'Ô Gió Lốc',
      description: 'Tướng đứng trên ô nhận +20% Giảm ST & +15% Chí mạng.',
      colorValue: 0xFF5EEAD4,
      bonus: StatBonus(damageReduction: 0.20, critChance: 0.15),
    ),
    ElementalHexDef(
      id: 'mountain',
      name: 'Ô Đất Đá',
      description: 'Tướng đứng trên ô nhận +320 Máu & +28 Giáp/KP.',
      colorValue: 0xFFD97706,
      bonus: StatBonus(hp: 320, armor: 28, mr: 28),
    ),
  ];

  static ElementalHexDef? elementById(String? id) {
    if (id == null) return null;
    for (final e in elementalHexes) {
      if (e.id == id) return e;
    }
    return null;
  }

  // --- Set 3: 10 Galaxies ---
  static const List<GalaxyDef> galaxies = [
    GalaxyDef(
      id: 'neekoverse',
      name: 'Thiên Hà Neeko',
      description: 'Mỗi người chơi bắt đầu trận với 2 Máy Nhân Bản Tướng!',
      badge: '2× NHÂN BẢN',
      colorValue: 0xFF22C55E,
    ),
    GalaxyDef(
      id: 'trade_sector',
      name: 'Thiên Hà Giao Thương',
      description: 'Mỗi vòng nhận +1 lượt Đổi cửa hàng miễn phí!',
      badge: 'FREE ROLL',
      colorValue: 0xFF38BDF8,
    ),
    GalaxyDef(
      id: 'superdense',
      name: 'Thiên Hà Siêu Đặc',
      description: 'Nhận +1 giới hạn đội hình tối đa ở Stage 3-1!',
      badge: '+1 Ô ĐỘI',
      colorValue: 0xFFFACC15,
    ),
    GalaxyDef(
      id: 'treasure_trove',
      name: 'Thiên Hà Kho Báu',
      description: 'Rơi thêm nhiều Vàng & Mảnh trang bị mỗi vòng quái!',
      badge: 'NHIỀU ĐỒ',
      colorValue: 0xFFF59E0B,
    ),
    GalaxyDef(
      id: 'medium_legends',
      name: 'Thiên Hà Linh Thú Lớn',
      description: 'Mọi Linh Thú bắt đầu với 125 Máu!',
      badge: '125 HP',
      colorValue: 0xFF10B981,
    ),
    GalaxyDef(
      id: 'star_cluster',
      name: 'Thiên Hà Chòm Sao',
      description: 'Bắt đầu với 8 Vàng thêm để lên bài cực sớm!',
      badge: '+8g ĐẦU',
      colorValue: 0xFFC084FC,
    ),
    GalaxyDef(
      id: 'lilac_nebula',
      name: 'Tinh Vân Tử Đinh Hương',
      description: 'Vòng Đi Chợ đầu tiên (1-1) xuất hiện tướng 4 Vàng!',
      badge: '4g Ở 1-1',
      colorValue: 0xFFA855F7,
    ),
    GalaxyDef(
      id: 'dwarf_planet',
      name: 'Hành Tinh Lùn',
      description: 'Nhận +10% Tốc đánh & +100 Máu toàn đội suốt trận!',
      badge: 'TĂNG TỐC',
      colorValue: 0xFFEF4444,
    ),
    GalaxyDef(
      id: 'galactic_armory',
      name: 'Kho Vũ Khí Ngân Hà',
      description: 'Bắt đầu với 2 trang bị lớn giống nhau cho mọi người!',
      badge: '2 ĐỒ LỚN',
      colorValue: 0xFF60A5FA,
    ),
    GalaxyDef(
      id: 'big_bang',
      name: 'Thiên Hà Big Bang',
      description: 'Mỗi vòng nhận +2 Vàng và +2 XP thưởng thêm!',
      badge: '+2g/+2XP',
      colorValue: 0xFFF472B6,
    ),
  ];

  static GalaxyDef? galaxyById(String? id) {
    if (id == null) return null;
    for (final g in galaxies) {
      if (g.id == id) return g;
    }
    return null;
  }

  // --- Set 9: 8 Legends ---
  static const List<LegendDef> legends = [
    LegendDef(
      id: 'urf',
      name: 'Urf',
      title: 'Ấn Tộc/Hệ',
      description: 'Luôn ưu tiên ra Lõi tặng Ấn Tộc/Hệ & Xẻng Vàng.',
      colorValue: 0xFFFACC15,
    ),
    LegendDef(
      id: 'ornn',
      name: 'Ornn',
      title: 'Tạo Tác',
      description: 'Luôn ưu tiên ra Lõi tặng Tạo Tác Ornn độc quyền.',
      colorValue: 0xFFF97316,
    ),
    LegendDef(
      id: 'ezreal',
      name: 'Ezreal',
      title: 'Trang Bị',
      description: 'Luôn ưu tiên ra Lõi mưa Trang bị & Vàng.',
      colorValue: 0xFF38BDF8,
    ),
    LegendDef(
      id: 'pengu',
      name: 'Pengu',
      title: 'Hồi Máu',
      description: 'Luôn ưu tiên ra Lõi Hồi Máu Linh Thú & Phòng Thủ.',
      colorValue: 0xFF22C55E,
    ),
    LegendDef(
      id: 'tf',
      name: 'Twisted Fate',
      title: 'Hoàn Hảo',
      description: 'Luôn ưu tiên ra Lõi Búa Rèn & Trang bị chuẩn BIS.',
      colorValue: 0xFFA855F7,
    ),
    LegendDef(
      id: 'leesin',
      name: 'Lee Sin',
      title: 'Reroll',
      description: 'Luôn ưu tiên ra Lõi Đổi cửa hàng miễn phí & Máy Nhân Bản.',
      colorValue: 0xFFEF4444,
    ),
    LegendDef(
      id: 'asol',
      name: 'Aurelion Sol',
      title: 'Lên Cấp',
      description: 'Luôn ưu tiên ra Lõi Kinh Nghiệm (XP) & Fast-9/10.',
      colorValue: 0xFF60A5FA,
    ),
    LegendDef(
      id: 'tahm',
      name: 'Tahm Kench',
      title: 'Đại Gia',
      description: 'Luôn ưu tiên ra Lõi Vàng & Giới hạn Lợi tức.',
      colorValue: 0xFFF59E0B,
    ),
  ];

  static LegendDef? legendById(String? id) {
    if (id == null) return null;
    for (final l in legends) {
      if (l.id == id) return l;
    }
    return null;
  }

  // --- Set 11 & Opening Encounters (24 total) ---
  static const List<EncounterDef> encounters = [
    EncounterDef(
      id: 'enc_ahri_hp',
      name: 'Phúc Lành Ahri',
      championName: 'Ahri',
      description: 'Ahri ban +15 Máu Linh Thú cho mọi người chơi!',
      badge: '+15 HP',
      effectType: 'hp',
      value: 15,
      colorValue: 0xFFF472B6,
    ),
    EncounterDef(
      id: 'enc_ornn_artifact',
      name: 'Lò Rèn Ornn',
      championName: 'Ornn',
      description: 'Ornn mở Kho Tạo Tác miễn phí — chọn 1 Tạo Tác huyền thoại!',
      badge: 'TẠO TÁC',
      effectType: 'artifact',
      value: 1,
      colorValue: 0xFFF97316,
    ),
    EncounterDef(
      id: 'enc_kayn_gold',
      name: 'Món Nợ Kayn',
      championName: 'Kayn',
      description: 'Mọi người nhận ngay +14 Vàng thưởng nóng!',
      badge: '+14g',
      effectType: 'gold',
      value: 14,
      colorValue: 0xFFFACC15,
    ),
    EncounterDef(
      id: 'enc_sett_xp',
      name: 'Phòng Tập Sett',
      championName: 'Sett',
      description: 'Luyện tập cùng Sett nhận ngay +16 Kinh Nghiệm (XP)!',
      badge: '+16 XP',
      effectType: 'xp',
      value: 16,
      colorValue: 0xFF38BDF8,
    ),
    EncounterDef(
      id: 'enc_bard_reroll',
      name: 'Khúc Nhạc Bard',
      championName: 'Bard',
      description: 'Bard tặng +5 lượt Đổi cửa hàng miễn phí!',
      badge: '+5 ROLL',
      effectType: 'rerolls',
      value: 5,
      colorValue: 0xFF22C55E,
    ),
    EncounterDef(
      id: 'enc_morgana_item',
      name: 'Món Quà Morgana',
      championName: 'Morgana',
      description: 'Nhận ngay 2 mảnh trang bị ngẫu nhiên!',
      badge: '+2 MẢNH',
      effectType: 'item',
      value: 2,
      colorValue: 0xFFA855F7,
    ),
    EncounterDef(
      id: 'enc_lillia_radiant',
      name: 'Giấc Mơ Lillia',
      championName: 'Lillia',
      description: 'Mở Kho Trang Bị Ánh Sáng — chọn 1/3 món thăng hoa!',
      badge: 'ÁNH SÁNG',
      effectType: 'radiant',
      value: 1,
      colorValue: 0xFFFEF08A,
    ),
    EncounterDef(
      id: 'enc_lee_dupe',
      name: 'Quyền Cước Lee Sin',
      championName: 'Lee Sin',
      description: 'Nhận ngay 1 Máy Nhân Bản & 1 Gỡ Đồ!',
      badge: 'NHÂN BẢN',
      effectType: 'dupe',
      value: 1,
      colorValue: 0xFFEF4444,
    ),
    EncounterDef(
      id: 'enc_azir_gold',
      name: 'Kho Báu Shurima',
      championName: 'Azir',
      description: 'Azir ban tặng +18 Vàng!',
      badge: '+18g',
      effectType: 'gold',
      value: 18,
      colorValue: 0xFFFACC15,
    ),
    EncounterDef(
      id: 'enc_soraka_heal',
      name: 'Ánh Sao Soraka',
      championName: 'Soraka',
      description: 'Hồi ngay 25 Máu Linh Thú cho người chơi!',
      badge: '+25 HP',
      effectType: 'heal',
      value: 25,
      colorValue: 0xFF34D399,
    ),
    EncounterDef(
      id: 'enc_udyr_pan',
      name: 'Linh Hồn Udyr',
      championName: 'Udyr',
      description: 'Nhận 1 Xẻng Vàng & 1 Búa Rèn Ma Thuật!',
      badge: 'XẺNG VÀNG',
      effectType: 'spatula',
      value: 1,
      colorValue: 0xFFF59E0B,
    ),
    EncounterDef(
      id: 'enc_yone_crown',
      name: 'Nhát Chém Yone',
      championName: 'Yone',
      description: 'Bữa tiệc Siêu Cấp: tặng 1 Vương Miện Chiến Thuật (+1 ô)!',
      badge: '+1 Ô ĐỘI',
      effectType: 'crown',
      value: 1,
      colorValue: 0xFFFACC15,
    ),
    EncounterDef(
      id: 'enc_kaisa_reroll',
      name: 'Săn Mồi Kai\'Sa',
      championName: 'Kai\'Sa',
      description: 'Nhận +3 lượt Đổi cửa hàng & +6 Vàng!',
      badge: '3 ROLL + 6g',
      effectType: 'rerolls',
      value: 3,
      colorValue: 0xFFC084FC,
    ),
    EncounterDef(
      id: 'enc_shen_item',
      name: 'Lò Rèn Shen',
      championName: 'Shen',
      description: 'Tặng 1 món Đồ Hỗ Trợ cho cả đội!',
      badge: 'ĐỒ HỖ TRỢ',
      effectType: 'support',
      value: 1,
      colorValue: 0xFF34D399,
    ),
    EncounterDef(
      id: 'enc_teemo_gold',
      name: 'Nấm Vàng Teemo',
      championName: 'Teemo',
      description: 'Đạp trúng nấm... đầy vàng! +12 Vàng & +2 Roll miễn phí.',
      badge: '+12g',
      effectType: 'gold',
      value: 12,
      colorValue: 0xFF84CC16,
    ),
    EncounterDef(
      id: 'enc_syndra_xp',
      name: 'Tinh Tú Syndra',
      championName: 'Syndra',
      description: 'Nhận ngay +12 XP & +1 Mảnh trang bị!',
      badge: '+12 XP',
      effectType: 'xp',
      value: 12,
      colorValue: 0xFFA855F7,
    ),
    // Opening Encounters for S13 / S14 / S15 / S19
    EncounterDef(
      id: 'enc_s13_jinx',
      name: 'Bữa Tiệc Jinx (Arcane)',
      championName: 'Jinx',
      description: 'Kỳ Ngộ Mở Màn S13: +10 Vàng & +1 Mảnh trang bị!',
      badge: 'ARCANE',
      effectType: 'gold',
      value: 10,
      colorValue: 0xFFEC4899,
      seasonNumber: 13,
    ),
    EncounterDef(
      id: 'enc_s13_vander',
      name: 'Tam Kim Cương Vander',
      championName: 'Vander',
      description: 'Kỳ Ngộ Mở Màn S13: Cả 3 vòng Lõi nâng lên Kim Cương!',
      badge: 'ALL PRISMATIC',
      effectType: 'prismaticAll',
      value: 1,
      colorValue: 0xFFC084FC,
      seasonNumber: 13,
    ),
    EncounterDef(
      id: 'enc_s13_viktor',
      name: 'Tiến Hóa Viktor',
      championName: 'Viktor',
      description: 'Kỳ Ngộ Mở Màn S13: Mở Kho Tạo Tác & +1 Gỡ Đồ!',
      badge: 'TẠO TÁC',
      effectType: 'artifact',
      value: 1,
      colorValue: 0xFF06B6D4,
      seasonNumber: 13,
    ),
    EncounterDef(
      id: 'enc_s14_garen',
      name: 'Mạng Lưới Exotech',
      championName: 'Garen',
      description: 'Kỳ Ngộ Mở Màn S14: Tặng 1 Trang bị Exotech độc quyền!',
      badge: 'EXOTECH',
      effectType: 'seasonal',
      value: 1,
      colorValue: 0xFF06B6D4,
      seasonNumber: 14,
    ),
    EncounterDef(
      id: 'enc_s15_lee',
      name: 'Khai Mạc K.O. Coliseum',
      championName: 'Lee Sin',
      description: 'Kỳ Ngộ Mở Màn S15: Tặng thêm 1 Bánh Power Snax & +6 Vàng!',
      badge: 'POWER SNAX',
      effectType: 'powerSnax',
      value: 1,
      colorValue: 0xFFF97316,
      seasonNumber: 15,
    ),
    EncounterDef(
      id: 'enc_s15_seraphine',
      name: 'Lễ Hội Anime',
      championName: 'Seraphine',
      description: 'Kỳ Ngộ Mở Màn S15: Tất cả Lõi Kim Cương & +1 Bánh Power Snax!',
      badge: 'ALL PRISMATIC',
      effectType: 'prismaticAll',
      value: 1,
      colorValue: 0xFFEC4899,
      seasonNumber: 15,
    ),
    EncounterDef(
      id: 'enc_s19_prismatic_tour',
      name: 'Chuyến Lưu Diễn Kim Cương',
      championName: 'Ahri',
      description: 'Kỳ Ngộ Độc Quyền S19: Mọi Lõi đều là Kim Cương & +10 Vàng khởi động!',
      badge: 'PRISMATIC TOUR',
      effectType: 'prismaticAll',
      value: 1,
      colorValue: 0xFFC084FC,
      seasonNumber: 19,
    ),
    EncounterDef(
      id: 'enc_s19_collab',
      name: 'Đêm Diễn Collab',
      championName: 'Sona',
      description: 'Kỳ Ngộ Độc Quyền S19: Tặng 1 Chảo Vàng & 1 Xẻng Vàng!',
      badge: 'CHẢO + XẺNG',
      effectType: 'pan',
      value: 1,
      colorValue: 0xFFFACC15,
      seasonNumber: 19,
    ),
  ];

  static EncounterDef? encounterById(String? id) {
    if (id == null) return null;
    for (final e in encounters) {
      if (e.id == id) return e;
    }
    return null;
  }

  static List<EncounterDef> encountersForSeason(int seasonNumber) {
    final specific = encounters.where((e) => e.seasonNumber == seasonNumber).toList();
    if (specific.isNotEmpty) return specific;
    return encounters.where((e) => e.seasonNumber == null).toList();
  }
}
