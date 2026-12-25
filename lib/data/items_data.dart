import '../models/item.dart';
import '../models/set_definition.dart';
import 'seasonal_items_data.dart';

class ItemsData {
  static const List<String> standardComponentIds = [
    'sword',
    'bow',
    'rod',
    'tear',
    'vest',
    'cloak',
    'belt',
    'glove',
  ];

  static const List<String> componentIds = [
    ...standardComponentIds,
    'spatula',
  ];

  static const List<String> consumableIds = [
    'duplicator',
    'reforger',
    'remover',
  ];

  static const List<ItemDefinition> allItems = [
    // --- 9 Base Components (8 Combat + Spatula) ---
    ItemDefinition(
      id: 'sword',
      name: 'Kiếm B.F',
      shortName: 'Kiếm',
      description: '+10 SMCK',
      isComponent: true,
      colorHex: '#E5E7EB',
      accentHex: '#F59E0B',
      iconKey: 'sword',
      stats: StatBonus(ad: 10),
    ),
    ItemDefinition(
      id: 'bow',
      name: 'Cung Gỗ',
      shortName: 'Cung',
      description: '+10% Tốc đánh',
      isComponent: true,
      colorHex: '#D97706',
      accentHex: '#FDE68A',
      iconKey: 'bow',
      stats: StatBonus(attackSpeed: 0.10),
    ),
    ItemDefinition(
      id: 'rod',
      name: 'Gậy Quá Khổ',
      shortName: 'Gậy',
      description: '+10 SMPT',
      isComponent: true,
      colorHex: '#8B5CF6',
      accentHex: '#DDD6FE',
      iconKey: 'rod',
      stats: StatBonus(ap: 10),
    ),
    ItemDefinition(
      id: 'tear',
      name: 'Nước Mắt',
      shortName: 'Mắt',
      description: '+15 Mana đầu trận, +1 Mana/s',
      isComponent: true,
      colorHex: '#38BDF8',
      accentHex: '#E0F2FE',
      iconKey: 'tear',
      stats: StatBonus(startMana: 15, manaPerSec: 1),
    ),
    ItemDefinition(
      id: 'vest',
      name: 'Giáp Lưới',
      shortName: 'Giáp',
      description: '+20 Giáp',
      isComponent: true,
      colorHex: '#94A3B8',
      accentHex: '#F1F5F9',
      iconKey: 'vest',
      stats: StatBonus(armor: 20),
    ),
    ItemDefinition(
      id: 'cloak',
      name: 'Áo Choàng Bạc',
      shortName: 'Choàng',
      description: '+20 Kháng phép',
      isComponent: true,
      colorHex: '#2DD4BF',
      accentHex: '#CCFBF1',
      iconKey: 'cloak',
      stats: StatBonus(mr: 20),
    ),
    ItemDefinition(
      id: 'belt',
      name: 'Đai Khổng Lồ',
      shortName: 'Đai',
      description: '+150 Máu',
      isComponent: true,
      colorHex: '#EF4444',
      accentHex: '#FCA5A5',
      iconKey: 'belt',
      stats: StatBonus(hp: 150),
    ),
    ItemDefinition(
      id: 'glove',
      name: 'Găng Đấu Tập',
      shortName: 'Găng',
      description: '+20% Chí mạng',
      isComponent: true,
      colorHex: '#10B981',
      accentHex: '#A7F3D0',
      iconKey: 'glove',
      stats: StatBonus(critChance: 0.20),
    ),
    ItemDefinition(
      id: 'spatula',
      name: 'Xẻng Vàng',
      shortName: 'Xẻng',
      description: 'Ghép với đồ cơ bản tạo Ấn Tộc/Hệ hoặc Vương Miện Chiến Thuật.',
      isComponent: true,
      colorHex: '#FACC15',
      accentHex: '#FEF08A',
      iconKey: 'spatula',
      stats: StatBonus(),
    ),

    // --- 36 Combined Combat Items (ALL with authentic TFT passiveKey!) ---
    // sword combos (8)
    ItemDefinition(
      id: 'deathblade',
      name: 'Kiếm Tử Thần',
      shortName: 'KTT',
      description: '+55 SMCK, +10% Khuếch đại ST',
      isComponent: false,
      colorHex: '#DC2626',
      accentHex: '#FCD34D',
      iconKey: 'sword',
      recipe: ['sword', 'sword'],
      stats: StatBonus(ad: 55, damageAmp: 0.10),
      passiveKey: 'deathblade',
    ),
    ItemDefinition(
      id: 'giantslayer',
      name: 'Diệt Khổng Lồ',
      shortName: 'DKL',
      description: '+28 SMCK, +20% TĐ, +25% ST mục tiêu ≥1600 Máu',
      isComponent: false,
      colorHex: '#F59E0B',
      accentHex: '#FEF08A',
      iconKey: 'bow',
      recipe: ['sword', 'bow'],
      stats: StatBonus(ad: 28, attackSpeed: 0.20, ap: 15),
      passiveKey: 'giantslayer',
    ),
    ItemDefinition(
      id: 'hextech_gunblade',
      name: 'Kiếm Súng Hextech',
      shortName: 'KS',
      description: '+20 SMCK, +30 SMPT, +22% HM & hồi đồng minh thấp máu',
      isComponent: false,
      colorHex: '#3B82F6',
      accentHex: '#FDE047',
      iconKey: 'rod',
      recipe: ['sword', 'rod'],
      stats: StatBonus(ad: 20, ap: 30, lifesteal: 0.22),
      passiveKey: 'gunblade',
    ),
    ItemDefinition(
      id: 'spear_shojin',
      name: 'Ngọn Giáo Shojin',
      shortName: 'Shojin',
      description: '+20 SMCK, +20 SMPT, +15 Mana đầu trận & +5 Mana/đòn đánh',
      isComponent: false,
      colorHex: '#0EA5E9',
      accentHex: '#FDE68A',
      iconKey: 'tear',
      recipe: ['sword', 'tear'],
      stats: StatBonus(ad: 20, ap: 20, startMana: 15, manaPerSec: 2),
      passiveKey: 'shojin',
    ),
    ItemDefinition(
      id: 'edge_of_night',
      name: 'Áo Choàng Bóng Tối',
      shortName: 'ACBT',
      description: '+18 SMCK, +25 Giáp. Dưới 60% HP tàng hình, giải CC & +15% TĐ',
      isComponent: false,
      colorHex: '#6366F1',
      accentHex: '#C7D2FE',
      iconKey: 'vest',
      recipe: ['sword', 'vest'],
      stats: StatBonus(ad: 18, armor: 25),
      passiveKey: 'edge_of_night',
    ),
    ItemDefinition(
      id: 'bloodthirster',
      name: 'Huyết Kiếm',
      shortName: 'HK',
      description: '+25 SMCK, +25 KP, +25% HM. Dưới 40% HP tạo khiên 25% Máu tối đa',
      isComponent: false,
      colorHex: '#B91C1C',
      accentHex: '#FCA5A5',
      iconKey: 'sword',
      recipe: ['sword', 'cloak'],
      stats: StatBonus(ad: 25, mr: 25, lifesteal: 0.25),
      passiveKey: 'bloodthirster',
    ),
    ItemDefinition(
      id: 'steraks_gage',
      name: 'Móng Vuốt Sterak',
      shortName: 'Sterak',
      description: '+25 SMCK, +280 Máu. Dưới 60% HP +25% Máu tối đa & +35% SMCK',
      isComponent: false,
      colorHex: '#D97706',
      accentHex: '#FCA5A5',
      iconKey: 'belt',
      recipe: ['sword', 'belt'],
      stats: StatBonus(ad: 25, hp: 280),
      passiveKey: 'steraks',
    ),
    ItemDefinition(
      id: 'infinity_edge',
      name: 'Vô Cực Kiếm',
      shortName: 'VCK',
      description: '+35 SMCK, +35% CM. Kỹ năng có thể chí mạng (+ST CM dư)',
      isComponent: false,
      colorHex: '#FBBF24',
      accentHex: '#FEF9C3',
      iconKey: 'sword',
      recipe: ['sword', 'glove'],
      stats: StatBonus(ad: 35, critChance: 0.35),
      passiveKey: 'ie',
    ),

    // bow combos (7)
    ItemDefinition(
      id: 'red_buff',
      name: 'Bùa Đỏ',
      shortName: 'Bùa Đỏ',
      description: '+40% TĐ, +8% ST. Đòn đánh Thiêu đốt & Vết thương sâu (4s)',
      isComponent: false,
      colorHex: '#EF4444',
      accentHex: '#FDE047',
      iconKey: 'bow',
      recipe: ['bow', 'bow'],
      stats: StatBonus(attackSpeed: 0.40, damageAmp: 0.08),
      passiveKey: 'red_buff',
    ),
    ItemDefinition(
      id: 'guinsoo',
      name: 'Cuồng Đao Guinsoo',
      shortName: 'Guinsoo',
      description: '+20% TĐ, +15 SMPT. Mỗi đòn đánh cộng dồn +5% TĐ vô hạn!',
      isComponent: false,
      colorHex: '#F97316',
      accentHex: '#C4B5FD',
      iconKey: 'bow',
      recipe: ['bow', 'rod'],
      stats: StatBonus(attackSpeed: 0.20, ap: 15),
      passiveKey: 'guinsoo',
    ),
    ItemDefinition(
      id: 'statikk_shiv',
      name: 'Dao Điện Statikk',
      shortName: 'Statikk',
      description: '+22% TĐ, +20 SMPT, +15 Mana đầu trận. Mỗi 3 đòn giật sét 4 mục tiêu & giảm 30% KP',
      isComponent: false,
      colorHex: '#38BDF8',
      accentHex: '#FEF08A',
      iconKey: 'tear',
      recipe: ['bow', 'tear'],
      stats: StatBonus(attackSpeed: 0.22, ap: 20, startMana: 15, manaPerSec: 1),
      passiveKey: 'statikk',
    ),
    ItemDefinition(
      id: 'titans_resolve',
      name: 'Quyền Năng Khổng Lồ',
      shortName: 'QNKL',
      description: '+15% TĐ, +20 Giáp. Đánh/bị đánh cộng dồn 25 lần (+SMCK/SMPT, hóa to)',
      isComponent: false,
      colorHex: '#D97706',
      accentHex: '#CBD5E1',
      iconKey: 'vest',
      recipe: ['bow', 'vest'],
      stats: StatBonus(attackSpeed: 0.15, armor: 20),
      passiveKey: 'titans',
    ),
    ItemDefinition(
      id: 'runaans',
      name: 'Cuồng Cung Runaan',
      shortName: 'Runaan',
      description: '+22% TĐ, +22 SMCK, +22 KP. Bắn thêm tia 55% SMCK vào địch gần',
      isComponent: false,
      colorHex: '#14B8A6',
      accentHex: '#FDE68A',
      iconKey: 'bow',
      recipe: ['bow', 'cloak'],
      stats: StatBonus(attackSpeed: 0.22, ad: 22, mr: 22),
      passiveKey: 'runaans',
    ),
    ItemDefinition(
      id: 'nashors',
      name: 'Nanh Nashor',
      shortName: 'Nashor',
      description: '+20% TĐ, +30 SMPT, +200 Máu. Tung chiêu +40% TĐ trong 5s',
      isComponent: false,
      colorHex: '#A855F7',
      accentHex: '#FDE047',
      iconKey: 'rod',
      recipe: ['bow', 'belt'],
      stats: StatBonus(attackSpeed: 0.20, ap: 30, hp: 200),
      passiveKey: 'nashors',
    ),
    ItemDefinition(
      id: 'last_whisper',
      name: 'Cung Xanh',
      shortName: 'CX',
      description: '+25% TĐ, +22% CM, +15 SMCK. ST vật lý giảm 30% Giáp (3s)',
      isComponent: false,
      colorHex: '#22D3EE',
      accentHex: '#FDE68A',
      iconKey: 'bow',
      recipe: ['bow', 'glove'],
      stats: StatBonus(attackSpeed: 0.25, critChance: 0.22, ad: 15),
      passiveKey: 'last_whisper',
    ),

    // rod combos (6)
    ItemDefinition(
      id: 'rabadons',
      name: 'Mũ Phù Thủy Rabadon',
      shortName: 'Mũ PT',
      description: '+65 SMPT, +18% Khuếch đại ST',
      isComponent: false,
      colorHex: '#9333EA',
      accentHex: '#FDE047',
      iconKey: 'rod',
      recipe: ['rod', 'rod'],
      stats: StatBonus(ap: 65, damageAmp: 0.18),
      passiveKey: 'rabadons',
    ),
    ItemDefinition(
      id: 'archangels',
      name: 'Quyền Trượng Thiên Thần',
      shortName: 'QTTT',
      description: '+30 SMPT, +15 Mana đầu trận. Mỗi 5s tăng +30 SMPT vô hạn',
      isComponent: false,
      colorHex: '#38BDF8',
      accentHex: '#FDE047',
      iconKey: 'rod',
      recipe: ['rod', 'tear'],
      stats: StatBonus(ap: 30, startMana: 15, manaPerSec: 1),
      passiveKey: 'archangels',
    ),
    ItemDefinition(
      id: 'crownguard',
      name: 'Vương Miện Hoàng Gia',
      shortName: 'VMHG',
      description: '+25 SMPT, +25 Giáp. Khiên 30% HP đầu trận; sau 8s +35 SMPT',
      isComponent: false,
      colorHex: '#F59E0B',
      accentHex: '#C084FC',
      iconKey: 'vest',
      recipe: ['rod', 'vest'],
      stats: StatBonus(ap: 25, armor: 25),
      passiveKey: 'crownguard',
    ),
    ItemDefinition(
      id: 'ionic_spark',
      name: 'Nỏ Sét',
      shortName: 'Nỏ Sét',
      description: '+20 SMPT, +30 KP, +200 Máu. Giảm 30% KP quanh 2 ô & giật sét khi địch dùng chiêu',
      isComponent: false,
      colorHex: '#06B6D4',
      accentHex: '#DDD6FE',
      iconKey: 'cloak',
      recipe: ['rod', 'cloak'],
      stats: StatBonus(ap: 20, mr: 30, hp: 200),
      passiveKey: 'ionic_spark',
    ),
    ItemDefinition(
      id: 'morellonomicon',
      name: 'Quỷ Thư Morello',
      shortName: 'Quỷ Thư',
      description: '+30 SMPT, +200 Máu, +15% TĐ. Kỹ năng Thiêu đốt & Vết thương sâu',
      isComponent: false,
      colorHex: '#10B981',
      accentHex: '#FCA5A5',
      iconKey: 'rod',
      recipe: ['rod', 'belt'],
      stats: StatBonus(ap: 30, hp: 200, attackSpeed: 0.15),
      passiveKey: 'morello',
    ),
    ItemDefinition(
      id: 'jeweled_gauntlet',
      name: 'Găng Bảo Thạch',
      shortName: 'GBT',
      description: '+40 SMPT, +35% CM. Kỹ năng có thể chí mạng (+ST CM dư)',
      isComponent: false,
      colorHex: '#C084FC',
      accentHex: '#6EE7B7',
      iconKey: 'glove',
      recipe: ['rod', 'glove'],
      stats: StatBonus(ap: 40, critChance: 0.35),
      passiveKey: 'jg',
    ),

    // tear combos (5)
    ItemDefinition(
      id: 'blue_buff',
      name: 'Bùa Xanh',
      shortName: 'Bùa Xanh',
      description: '+20 Mana đầu, -10 Mana tối đa, hồi 10 Mana sau khi tung chiêu, +8% ST khi hạ gục',
      isComponent: false,
      colorHex: '#2563EB',
      accentHex: '#93C5FD',
      iconKey: 'tear',
      recipe: ['tear', 'tear'],
      stats: StatBonus(ad: 18, ap: 22, startMana: 20),
      passiveKey: 'blue_buff',
    ),
    ItemDefinition(
      id: 'protectors_vow',
      name: 'Lời Thề Hộ Vệ',
      shortName: 'LTHV',
      description: '+25 Giáp, +20 KP, +15 Mana đầu. Dưới 40% HP tạo khiên 25% HP & +20 Giáp/KP',
      isComponent: false,
      colorHex: '#60A5FA',
      accentHex: '#E2E8F0',
      iconKey: 'vest',
      recipe: ['tear', 'vest'],
      stats: StatBonus(armor: 25, mr: 20, startMana: 15, manaPerSec: 1),
      passiveKey: 'protectors_vow',
    ),
    ItemDefinition(
      id: 'adaptive_helm',
      name: 'Mũ Thích Nghi',
      shortName: 'MTN',
      description: '+15 Mana đầu. Hàng trước: +40 Giáp/KP. Hàng sau: +20 SMPT & +5 Mana/s',
      isComponent: false,
      colorHex: '#0EA5E9',
      accentHex: '#5EEAD4',
      iconKey: 'cloak',
      recipe: ['tear', 'cloak'],
      stats: StatBonus(mr: 25, ap: 15, startMana: 15, manaPerSec: 1),
      passiveKey: 'adaptive_helm',
    ),
    ItemDefinition(
      id: 'redemption',
      name: 'Dây Chuyền Chuộc Tội',
      shortName: 'Chuộc Tội',
      description: '+280 Máu, +15 Mana đầu. Mỗi 5s hồi 15% máu đã mất trong 1 ô & giảm 10% ST',
      isComponent: false,
      colorHex: '#22C55E',
      accentHex: '#FEF08A',
      iconKey: 'belt',
      recipe: ['tear', 'belt'],
      stats: StatBonus(hp: 280, startMana: 15, manaPerSec: 1, damageReduction: 0.10),
      passiveKey: 'redemption',
    ),
    ItemDefinition(
      id: 'hand_of_justice',
      name: 'Bàn Tay Công Lý',
      shortName: 'BTCL',
      description: '+18 SMCK, +20 SMPT, +15 Mana đầu, +15% HM, +20% CM (đầu trận tăng mạnh 1 nhánh)',
      isComponent: false,
      colorHex: '#FACC15',
      accentHex: '#E0F2FE',
      iconKey: 'glove',
      recipe: ['tear', 'glove'],
      stats: StatBonus(ad: 18, ap: 20, lifesteal: 0.15, critChance: 0.20, startMana: 15),
      passiveKey: 'hoj',
    ),

    // vest combos (4)
    ItemDefinition(
      id: 'bramble_vest',
      name: 'Áo Choàng Gai',
      shortName: 'Giáp Gai',
      description: '+65 Giáp, +7% Máu tối đa. Chặn 50% ST chí mạng & phản 100 phép AoE/2s',
      isComponent: false,
      colorHex: '#64748B',
      accentHex: '#F87171',
      iconKey: 'vest',
      recipe: ['vest', 'vest'],
      stats: StatBonus(armor: 65, hp: 150),
      passiveKey: 'bramble',
    ),
    ItemDefinition(
      id: 'gargoyle',
      name: 'Thú Tượng Thạch Giáp',
      shortName: 'Thú Tượng',
      description: '+32 Giáp, +32 KP. +10 Giáp/KP cho mỗi kẻ địch đang nhắm đánh mình',
      isComponent: false,
      colorHex: '#78716C',
      accentHex: '#94A3B8',
      iconKey: 'vest',
      recipe: ['vest', 'cloak'],
      stats: StatBonus(armor: 32, mr: 32, hp: 160),
      passiveKey: 'gargoyle',
    ),
    ItemDefinition(
      id: 'sunfire',
      name: 'Áo Choàng Lửa',
      shortName: 'ACL',
      description: '+30 Giáp, +280 Máu. Mỗi 2s Thiêu đốt & Vết thương sâu 1 địch gần',
      isComponent: false,
      colorHex: '#F97316',
      accentHex: '#FEF08A',
      iconKey: 'vest',
      recipe: ['vest', 'belt'],
      stats: StatBonus(armor: 30, hp: 280),
      passiveKey: 'sunfire',
    ),
    ItemDefinition(
      id: 'steadfast_heart',
      name: 'Trái Tim Kiên Định',
      shortName: 'TTKD',
      description: '+25 Giáp, +260 Máu, +18% CM. Giảm 15% ST khi trên 50% HP',
      isComponent: false,
      colorHex: '#475569',
      accentHex: '#6EE7B7',
      iconKey: 'vest',
      recipe: ['vest', 'glove'],
      stats: StatBonus(armor: 25, hp: 260, critChance: 0.18),
      passiveKey: 'steadfast',
    ),

    // cloak combos (3)
    ItemDefinition(
      id: 'dragons_claw',
      name: 'Vuốt Rồng',
      shortName: 'Vuốt Rồng',
      description: '+75 KP, +9% Máu tối đa. Hồi 5% Máu tối đa mỗi 2 giây',
      isComponent: false,
      colorHex: '#0D9488',
      accentHex: '#99F6E4',
      iconKey: 'cloak',
      recipe: ['cloak', 'cloak'],
      stats: StatBonus(mr: 75, hp: 150),
      passiveKey: 'dclaw',
    ),
    ItemDefinition(
      id: 'evenshroud',
      name: 'Giáp Vai Nguyệt Thần',
      shortName: 'GVNT',
      description: '+30 KP, +25 Giáp, +280 Máu. Giảm 30% Giáp kẻ địch trong 2 ô',
      isComponent: false,
      colorHex: '#4338CA',
      accentHex: '#A5F3FC',
      iconKey: 'cloak',
      recipe: ['cloak', 'belt'],
      stats: StatBonus(mr: 30, armor: 25, hp: 280),
      passiveKey: 'evenshroud',
    ),
    ItemDefinition(
      id: 'quicksilver',
      name: 'Áo Choàng Thủy Ngân',
      shortName: 'ACTN',
      description: '+28 KP, +28% TĐ, +20% CM. Miễn CC 14s đầu & +4% TĐ mỗi 2s',
      isComponent: false,
      colorHex: '#34D399',
      accentHex: '#FDE68A',
      iconKey: 'cloak',
      recipe: ['cloak', 'glove'],
      stats: StatBonus(mr: 28, attackSpeed: 0.28, critChance: 0.20),
      passiveKey: 'qss',
    ),

    // belt combos (2)
    ItemDefinition(
      id: 'warmogs',
      name: 'Giáp Máu Warmog',
      shortName: 'Warmog',
      description: '+600 Máu, +12% Máu tối đa, +10% Giảm ST',
      isComponent: false,
      colorHex: '#16A34A',
      accentHex: '#FCA5A5',
      iconKey: 'belt',
      recipe: ['belt', 'belt'],
      stats: StatBonus(hp: 600, damageReduction: 0.10),
      passiveKey: 'warmogs',
    ),
    ItemDefinition(
      id: 'guardbreaker',
      name: 'Chùy Đoản Côn',
      shortName: 'Chùy',
      description: '+250 Máu, +20% TĐ, +20% CM. Đánh trúng Khiên: +25% ST trong 3s',
      isComponent: false,
      colorHex: '#EC4899',
      accentHex: '#FDE047',
      iconKey: 'glove',
      recipe: ['belt', 'glove'],
      stats: StatBonus(hp: 250, attackSpeed: 0.20, critChance: 0.20),
      passiveKey: 'guardbreaker',
    ),

    // glove combo (1)
    ItemDefinition(
      id: 'thiefs_gloves',
      name: 'Găng Đạo Tặc',
      shortName: 'Găng ĐT',
      description: 'Đầu mỗi vòng tự động trang bị 2 món đồ lớn ngẫu nhiên!',
      isComponent: false,
      colorHex: '#10B981',
      accentHex: '#FBBF24',
      iconKey: 'glove',
      recipe: ['glove', 'glove'],
      stats: StatBonus(critChance: 0.20, hp: 150),
      passiveKey: 'thiefs_gloves',
    ),

    // --- Spatula Crown + 8 Craftable Emblems ---
    ItemDefinition(
      id: 'tacticians_crown',
      name: 'Vương Miện Chiến Thuật',
      shortName: 'Vương Miện',
      description: '+1 Giới hạn đội hình tối đa!',
      isComponent: false,
      isCrown: true,
      colorHex: '#FACC15',
      accentHex: '#EF4444',
      iconKey: 'tacticians_crown',
      recipe: ['spatula', 'spatula'],
      stats: StatBonus(),
      passiveKey: 'crown',
    ),
    ItemDefinition(
      id: 'emblem_sword',
      name: 'Ấn Tộc/Hệ (Kiếm)',
      shortName: 'Ấn Kiếm',
      description: 'Cấp thêm +1 Tộc/Hệ theo mùa & +10 SMCK.',
      isComponent: false,
      isEmblem: true,
      emblemComponent: 'sword',
      colorHex: '#FACC15',
      accentHex: '#E5E7EB',
      iconKey: 'emblem_gold',
      recipe: ['spatula', 'sword'],
      stats: StatBonus(ad: 10),
    ),
    ItemDefinition(
      id: 'emblem_bow',
      name: 'Ấn Tộc/Hệ (Cung)',
      shortName: 'Ấn Cung',
      description: 'Cấp thêm +1 Tộc/Hệ theo mùa & +10% TĐ.',
      isComponent: false,
      isEmblem: true,
      emblemComponent: 'bow',
      colorHex: '#FACC15',
      accentHex: '#D97706',
      iconKey: 'emblem_gold',
      recipe: ['spatula', 'bow'],
      stats: StatBonus(attackSpeed: 0.10),
    ),
    ItemDefinition(
      id: 'emblem_rod',
      name: 'Ấn Tộc/Hệ (Gậy)',
      shortName: 'Ấn Gậy',
      description: 'Cấp thêm +1 Tộc/Hệ theo mùa & +10 SMPT.',
      isComponent: false,
      isEmblem: true,
      emblemComponent: 'rod',
      colorHex: '#FACC15',
      accentHex: '#8B5CF6',
      iconKey: 'emblem_gold',
      recipe: ['spatula', 'rod'],
      stats: StatBonus(ap: 10),
    ),
    ItemDefinition(
      id: 'emblem_tear',
      name: 'Ấn Tộc/Hệ (Mắt)',
      shortName: 'Ấn Mắt',
      description: 'Cấp thêm +1 Tộc/Hệ theo mùa & +15 Mana đầu trận, +1 Mana/s.',
      isComponent: false,
      isEmblem: true,
      emblemComponent: 'tear',
      colorHex: '#FACC15',
      accentHex: '#38BDF8',
      iconKey: 'emblem_gold',
      recipe: ['spatula', 'tear'],
      stats: StatBonus(startMana: 15, manaPerSec: 1),
    ),
    ItemDefinition(
      id: 'emblem_vest',
      name: 'Ấn Tộc/Hệ (Giáp)',
      shortName: 'Ấn Giáp',
      description: 'Cấp thêm +1 Tộc/Hệ theo mùa & +20 Giáp.',
      isComponent: false,
      isEmblem: true,
      emblemComponent: 'vest',
      colorHex: '#FACC15',
      accentHex: '#94A3B8',
      iconKey: 'emblem_gold',
      recipe: ['spatula', 'vest'],
      stats: StatBonus(armor: 20),
    ),
    ItemDefinition(
      id: 'emblem_cloak',
      name: 'Ấn Tộc/Hệ (Choàng)',
      shortName: 'Ấn Choàng',
      description: 'Cấp thêm +1 Tộc/Hệ theo mùa & +20 Kháng phép.',
      isComponent: false,
      isEmblem: true,
      emblemComponent: 'cloak',
      colorHex: '#FACC15',
      accentHex: '#2DD4BF',
      iconKey: 'emblem_gold',
      recipe: ['spatula', 'cloak'],
      stats: StatBonus(mr: 20),
    ),
    ItemDefinition(
      id: 'emblem_belt',
      name: 'Ấn Tộc/Hệ (Đai)',
      shortName: 'Ấn Đai',
      description: 'Cấp thêm +1 Tộc/Hệ theo mùa & +150 Máu.',
      isComponent: false,
      isEmblem: true,
      emblemComponent: 'belt',
      colorHex: '#FACC15',
      accentHex: '#EF4444',
      iconKey: 'emblem_gold',
      recipe: ['spatula', 'belt'],
      stats: StatBonus(hp: 150),
    ),
    ItemDefinition(
      id: 'emblem_glove',
      name: 'Ấn Tộc/Hệ (Găng)',
      shortName: 'Ấn Găng',
      description: 'Cấp thêm +1 Tộc/Hệ theo mùa & +20% CM.',
      isComponent: false,
      isEmblem: true,
      emblemComponent: 'glove',
      colorHex: '#FACC15',
      accentHex: '#10B981',
      iconKey: 'emblem_gold',
      recipe: ['spatula', 'glove'],
      stats: StatBonus(critChance: 0.20),
    ),

    // --- 3 Consumable Items (TFT Utility) ---
    ItemDefinition(
      id: 'duplicator',
      name: 'Máy Nhân Bản Tướng',
      shortName: 'Nhân Bản',
      description:
          'Kéo lên tướng trên bàn cờ/hàng chờ để tạo thêm 1 bản sao 1★ (tự gộp 2★/3★).',
      isComponent: false,
      isConsumable: true,
      colorHex: '#38BDF8',
      accentHex: '#E0F2FE',
      iconKey: 'duplicator',
      stats: StatBonus(),
    ),
    ItemDefinition(
      id: 'reforger',
      name: 'Búa Rèn',
      shortName: 'Búa Rèn',
      description:
          'Kéo lên tướng cầm đồ để tháo & rèn lại toàn bộ trang bị sang món cùng bậc ngẫu nhiên.',
      isComponent: false,
      isConsumable: true,
      colorHex: '#A855F7',
      accentHex: '#E9D5FF',
      iconKey: 'reforger',
      stats: StatBonus(),
    ),
    ItemDefinition(
      id: 'remover',
      name: 'Nam Châm Ma Thuật',
      shortName: 'Gỡ Đồ',
      description:
          'Kéo lên tướng cầm đồ để tháo nhanh toàn bộ trang bị về Kệ Đồ.',
      isComponent: false,
      isConsumable: true,
      colorHex: '#FACC15',
      accentHex: '#FEF08A',
      iconKey: 'remover',
      stats: StatBonus(),
    ),
  ];

  static final Map<String, ItemDefinition> _byId = {
    for (final item in allItems) item.id: item,
    for (final item in SeasonalItemsData.allExtended) item.id: item,
  };

  static final Map<String, ItemDefinition> _recipeLookup = {
    for (final item in allItems)
      if (!item.isComponent && !item.isConsumable && item.recipe.length == 2)
        _pairKey(item.recipe[0], item.recipe[1]): item,
    for (final item in SeasonalItemsData.fryingPanAndCrowns)
      if (!item.isComponent && !item.isConsumable && item.recipe.length == 2)
        _pairKey(item.recipe[0], item.recipe[1]): item,
  };

  static String _pairKey(String a, String b) =>
      a.compareTo(b) <= 0 ? '$a+$b' : '$b+$a';

  static ItemDefinition? byId(String id) => _byId[id];

  static bool isConsumable(String id) => byId(id)?.isConsumable ?? false;

  static String displayNameFor(String id, SetDefinition set) {
    final item = byId(id);
    if (item == null) return id;
    if (item.isEmblem) {
      final t = set.emblemTraitFor(id);
      if (t != null) return 'Ấn ${t.name}';
    }
    return item.name;
  }

  static String displayDescriptionFor(String id, SetDefinition set) {
    final item = byId(id);
    if (item == null) return '';
    if (item.isEmblem) {
      final t = set.emblemTraitFor(id);
      if (t != null) {
        final statIdx = item.description.indexOf('&');
        final statSuffix =
            statIdx != -1 ? ' ${item.description.substring(statIdx)}' : '';
        return 'Tướng mang trở thành ${t.name} (+1 ${t.name})$statSuffix';
      }
    }
    if (id == 'spatula') {
      return 'Ghép với đồ cơ bản để tạo Ấn Tộc/Hệ mùa ${set.seasonNumber} hoặc Vương Miện.';
    }
    return item.description;
  }

  static ItemDefinition? combineItems(String a, String b) {
    final ia = byId(a);
    final ib = byId(b);
    if (ia == null || ib == null || !ia.isComponent || !ib.isComponent) {
      return null;
    }
    return _recipeLookup[_pairKey(a, b)];
  }

  static List<ItemDefinition> get components =>
      allItems.where((i) => i.isComponent).toList();

  static List<ItemDefinition> get standardComponents =>
      allItems.where((i) => i.isComponent && i.id != 'spatula').toList();

  static List<ItemDefinition> get combinedItems => allItems
      .where((i) =>
          !i.isComponent && !i.isEmblem && !i.isCrown && !i.isConsumable)
      .toList();

  static List<ItemDefinition> get emblems =>
      allItems.where((i) => i.isEmblem).toList();

  static List<ItemDefinition> get consumables =>
      allItems.where((i) => i.isConsumable).toList();

  static List<ItemDefinition> get radiantItems => SeasonalItemsData.radiantItems;
  static List<ItemDefinition> get shadowItems => SeasonalItemsData.shadowItems;
  static List<ItemDefinition> get artifactItems => SeasonalItemsData.artifactItems;
  static List<ItemDefinition> get supportItems => SeasonalItemsData.supportItems;
  static List<ItemDefinition> seasonalItemsFor(String group) =>
      SeasonalItemsData.bySeasonalGroup(group);
  static List<ItemDefinition> get allWithExtended => [
        ...allItems,
        ...SeasonalItemsData.allExtended,
      ];
}
