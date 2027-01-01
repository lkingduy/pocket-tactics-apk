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
    'frying_pan',
  ];

  static const List<String> consumableIds = [
    'duplicator',
    'lesser_duplicator',
    'reforger',
    'remover',
    'tome_of_traits',
    'masterwork_upgrade',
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
      description: 'Ghép với đồ cơ bản tạo Ấn Tộc/Hệ, Vương Miện (+Xẻng) hoặc Áo Choàng Chiến Thuật (+Chảo).',
      isComponent: true,
      colorHex: '#FACC15',
      accentHex: '#FEF08A',
      iconKey: 'spatula',
      stats: StatBonus(),
    ),
    ItemDefinition(
      id: 'frying_pan',
      name: 'Chảo Vàng',
      shortName: 'Chảo',
      description: 'Ghép với đồ cơ bản tạo Ấn Hệ, Áo Choàng Chiến Thuật (+Xẻng) hoặc Khiên Chiến Thuật (+Chảo).',
      isComponent: true,
      colorHex: '#F59E0B',
      accentHex: '#FEF08A',
      iconKey: 'frying_pan',
      stats: StatBonus(),
      explicitCategory: ItemCategory.component,
    ),

    // --- 36 Combined Combat Items (ALL with authentic TFT passiveKey!) ---
    // sword combos (8)
    ItemDefinition(
      id: 'deathblade',
      name: 'Kiếm Tử Thần',
      shortName: 'KTT',
      description: '+55 SMCK, +10% Khuếch đại sát thương.',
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
      description:
          '+28 SMCK, +15 SMPT, +20% Tốc đánh. Nội tại: Gây thêm +25% sát thương lên mục tiêu có ≥1600 Máu tối đa.',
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
      description:
          '+20 SMCK, +30 SMPT, +22% Hút máu toàn phần. Nội tại: Hồi máu cho đồng minh thấp máu nhất bằng 20% sát thương gây ra.',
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
      description:
          '+20 SMCK, +20 SMPT, +15 Mana khởi đầu, +2 Mana/s. Nội tại: Mỗi đòn đánh hồi thêm +5 Mana.',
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
      description:
          '+18 SMCK, +25 Giáp. Nội tại (1 lần): Dưới 60% Máu trở nên không thể chọn làm mục tiêu trong 1.5s, giải khống chế/thiêu đốt và nhận +15% Tốc đánh trong 5s.',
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
      description:
          '+25 SMCK, +25 Kháng phép, +25% Hút máu toàn phần. Nội tại (1 lần): Dưới 40% Máu nhận Khiên bằng 25% Máu tối đa.',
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
      description:
          '+25 SMCK, +280 Máu. Nội tại (1 lần): Dưới 60% Máu tăng +25% Máu tối đa, +35% SMCK và phóng to đến hết giao tranh.',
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
      description:
          '+35 SMCK, +35% Chí mạng. Nội tại: Kỹ năng có thể chí mạng; tỉ lệ chí mạng dư trên 100% chuyển thành sát thương chí mạng.',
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
      description:
          '+40% Tốc đánh, +8% Khuếch đại sát thương. Nội tại: Đòn đánh và kỹ năng gây Thiêu đốt và Vết thương sâu (-33% hồi máu) trong 4s.',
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
      description:
          '+20% Tốc đánh, +15 SMPT. Nội tại: Mỗi đòn đánh cộng dồn +5% Tốc đánh vô hạn đến hết giao tranh.',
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
      description:
          '+22% Tốc đánh, +20 SMPT, +15 Mana khởi đầu, +1 Mana/s. Nội tại: Mỗi 3 đòn đánh giật sét tối đa 4 mục tiêu và giảm 30% Kháng phép.',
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
      description:
          '+15% Tốc đánh, +20 Giáp. Nội tại: Khi đánh hoặc nhận sát thương, cộng dồn +2 SMCK & +2 SMPT (tối đa 25 tầng). Khi đủ 25 tầng nhận thêm +25 Giáp, +25 Kháng phép và phóng to.',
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
      description:
          '+22% Tốc đánh, +22 SMCK, +22 Kháng phép. Nội tại: Đòn đánh bắn thêm 1 tia phụ gây 55% SMCK vào kẻ địch lân cận.',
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
      description:
          '+20% Tốc đánh, +30 SMPT, +200 Máu. Nội tại: Sau khi tung chiêu nhận +40% Tốc đánh trong 5s.',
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
      description:
          '+25% Tốc đánh, +22% Chí mạng, +15 SMCK. Nội tại: Đòn đánh gây Phá Giáp (-30% Giáp mục tiêu) trong 3s.',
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
      description: '+65 SMPT, +18% Khuếch đại sát thương.',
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
      description:
          '+30 SMPT, +15 Mana khởi đầu, +1 Mana/s. Nội tại: Mỗi 5s tăng +30 SMPT vô hạn đến hết giao tranh.',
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
      description:
          '+25 SMPT, +25 Giáp. Nội tại: Đầu giao tranh nhận Khiên bằng 30% Máu tối đa; sau 8 giây nhận thêm +35 SMPT.',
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
      description:
          '+20 SMPT, +30 Kháng phép, +200 Máu. Nội tại: Giảm 30% Kháng phép kẻ địch trong 2 ô và giật sét gây 140% Mana tối đa thành sát thương phép khi chúng tung chiêu.',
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
      description:
          '+30 SMPT, +200 Máu, +15% Tốc đánh. Nội tại: Đòn đánh và kỹ năng gây Thiêu đốt và Vết thương sâu (-33% hồi máu) trong 4s.',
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
      description:
          '+40 SMPT, +35% Chí mạng. Nội tại: Kỹ năng có thể chí mạng; tỉ lệ chí mạng dư trên 100% chuyển thành sát thương chí mạng.',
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
      description:
          '+18 SMCK, +22 SMPT, +20 Mana khởi đầu. Nội tại (Duy nhất): Giảm 10 Mana tối đa (tối thiểu 20), hồi 10 Mana sau khi tung chiêu, và tăng +8% sát thương trong 8s khi tham gia hạ gục.',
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
      description:
          '+25 Giáp, +20 Kháng phép, +15 Mana khởi đầu, +1 Mana/s. Nội tại (1 lần): Dưới 40% Máu nhận Khiên bằng 25% Máu tối đa, +20 Giáp & +20 Kháng phép.',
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
      description:
          '+25 Kháng phép, +15 SMPT, +15 Mana khởi đầu, +1 Mana/s. Nội tại: Đặt 2 hàng trước nhận +40 Giáp & +40 Kháng phép; đặt 2 hàng sau nhận +20 SMPT & +5 Mana/s.',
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
      description:
          '+280 Máu, +15 Mana khởi đầu, +1 Mana/s, +10% Giảm sát thương. Nội tại: Mỗi 5s hồi 15% Máu đã mất cho đồng minh trong 1 ô.',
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
      description:
          '+18 SMCK, +20 SMPT, +15 Mana khởi đầu, +15% Hút máu toàn phần, +20% Chí mạng. Nội tại: Đầu giao tranh tăng ngẫu nhiên +18% Khuếch đại sát thương HOẶC +18% Hút máu toàn phần.',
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
      description:
          '+65 Giáp, +150 Máu. Nội tại: +7% Máu tối đa, giảm 50% sát thương chí mạng nhận vào, và mỗi 2s khi bị đánh sẽ phản 100 sát thương phép lên kẻ địch lân cận.',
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
      description:
          '+32 Giáp, +32 Kháng phép, +160 Máu. Nội tại: Nhận thêm +10 Giáp & +10 Kháng phép cho mỗi kẻ địch đang nhắm đánh bản thân.',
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
      description:
          '+30 Giáp, +280 Máu. Nội tại: Mỗi 2s gây Thiêu đốt và Vết thương sâu (-33% hồi máu) lên 1 kẻ địch gần nhất.',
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
      description:
          '+25 Giáp, +260 Máu, +18% Chí mạng. Nội tại: Giảm 15% sát thương nhận vào khi còn trên 50% Máu (giảm 8% khi thấp hơn).',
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
      description:
          '+75 Kháng phép, +150 Máu. Nội tại: +9% Máu tối đa và hồi 5% Máu tối đa mỗi 2 giây.',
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
      description:
          '+30 Kháng phép, +25 Giáp, +280 Máu. Nội tại: Giảm 30% Giáp kẻ địch trong 2 ô và nhận thêm +25 Giáp/Kháng phép trong 10s đầu.',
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
      description:
          '+28 Kháng phép, +28% Tốc đánh, +20% Chí mạng. Nội tại: Miễn khống chế trong 14s đầu giao tranh và nhận +4% Tốc đánh mỗi 2s.',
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
      description:
          '+600 Máu, +10% Giảm sát thương. Nội tại: Tăng thêm +12% Máu tối đa.',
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
      description:
          '+250 Máu, +20% Tốc đánh, +20% Chí mạng. Nội tại: Đánh trúng kẻ địch có Khiên sẽ tăng +25% Khuếch đại sát thương trong 3s.',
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
      description:
          '+20% Chí mạng, +150 Máu. Nội tại: Đầu mỗi giao tranh tự động trang bị 2 món đồ hoàn chỉnh ngẫu nhiên (chiếm trọn 3 ô đồ).',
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
      description: '+1 Giới hạn đội hình tối đa khi giữ trên bàn hoặc trang bị!',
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
      iconKey: 'emblem_sword',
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
      iconKey: 'emblem_bow',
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
      iconKey: 'emblem_rod',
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
      iconKey: 'emblem_tear',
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
      iconKey: 'emblem_vest',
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
      iconKey: 'emblem_cloak',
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
      iconKey: 'emblem_belt',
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
      iconKey: 'emblem_glove',
      recipe: ['spatula', 'glove'],
      stats: StatBonus(critChance: 0.20),
    ),

    // --- Frying Pan Crowns + 8 Craftable Pan Emblems (Universal Core Items) ---
    ItemDefinition(
      id: 'tacticians_cape',
      name: 'Áo Choàng Chiến Thuật',
      shortName: 'AC CT',
      description:
          '+1 Giới hạn đội hình tối đa! +100 Máu, +10% Tốc đánh. Nội tại: Rơi +1 Vàng mỗi 10s giao tranh.',
      isComponent: false,
      isCrown: true,
      colorHex: '#FACC15',
      accentHex: '#38BDF8',
      iconKey: 'tacticians_cape',
      recipe: ['spatula', 'frying_pan'],
      stats: StatBonus(hp: 100, attackSpeed: 0.10),
      passiveKey: 'tacticians_cape',
      explicitCategory: ItemCategory.crown,
    ),
    ItemDefinition(
      id: 'tacticians_shield',
      name: 'Khiên Chiến Thuật',
      shortName: 'Khiên CT',
      description:
          '+1 Giới hạn đội hình tối đa! +180 Khiên, +15 Giáp & Kháng phép. Nội tại: Đầu trận cả đội nhận +100 Khiên; rơi +1 Vàng khi tướng cầm khiên bị hạ gục.',
      isComponent: false,
      isCrown: true,
      colorHex: '#FACC15',
      accentHex: '#22C55E',
      iconKey: 'tacticians_shield',
      recipe: ['frying_pan', 'frying_pan'],
      stats: StatBonus(shield: 180, armor: 15, mr: 15),
      passiveKey: 'tacticians_shield',
      explicitCategory: ItemCategory.crown,
    ),
    ItemDefinition(
      id: 'emblem_pan_sword',
      name: 'Ấn Hệ (Chảo + Kiếm)',
      shortName: 'ẤnH Kiếm',
      description: 'Cấp thêm +1 Hệ theo mùa & +15 SMCK.',
      isComponent: false,
      isEmblem: true,
      isFryingPanEmblem: true,
      emblemComponent: 'sword',
      colorHex: '#F59E0B',
      accentHex: '#E5E7EB',
      iconKey: 'emblem_pan_sword',
      recipe: ['frying_pan', 'sword'],
      stats: StatBonus(ad: 15),
    ),
    ItemDefinition(
      id: 'emblem_pan_bow',
      name: 'Ấn Hệ (Chảo + Cung)',
      shortName: 'ẤnH Cung',
      description: 'Cấp thêm +1 Hệ theo mùa & +15% Tốc đánh.',
      isComponent: false,
      isEmblem: true,
      isFryingPanEmblem: true,
      emblemComponent: 'bow',
      colorHex: '#F59E0B',
      accentHex: '#D97706',
      iconKey: 'emblem_pan_bow',
      recipe: ['frying_pan', 'bow'],
      stats: StatBonus(attackSpeed: 0.15),
    ),
    ItemDefinition(
      id: 'emblem_pan_rod',
      name: 'Ấn Hệ (Chảo + Gậy)',
      shortName: 'ẤnH Gậy',
      description: 'Cấp thêm +1 Hệ theo mùa & +18 SMPT.',
      isComponent: false,
      isEmblem: true,
      isFryingPanEmblem: true,
      emblemComponent: 'rod',
      colorHex: '#F59E0B',
      accentHex: '#8B5CF6',
      iconKey: 'emblem_pan_rod',
      recipe: ['frying_pan', 'rod'],
      stats: StatBonus(ap: 18),
    ),
    ItemDefinition(
      id: 'emblem_pan_tear',
      name: 'Ấn Hệ (Chảo + Mắt)',
      shortName: 'ẤnH Mắt',
      description: 'Cấp thêm +1 Hệ theo mùa & +3 Mana/s.',
      isComponent: false,
      isEmblem: true,
      isFryingPanEmblem: true,
      emblemComponent: 'tear',
      colorHex: '#F59E0B',
      accentHex: '#38BDF8',
      iconKey: 'emblem_pan_tear',
      recipe: ['frying_pan', 'tear'],
      stats: StatBonus(manaPerSec: 3),
    ),
    ItemDefinition(
      id: 'emblem_pan_vest',
      name: 'Ấn Hệ (Chảo + Giáp)',
      shortName: 'ẤnH Giáp',
      description: 'Cấp thêm +1 Hệ theo mùa & +26 Giáp.',
      isComponent: false,
      isEmblem: true,
      isFryingPanEmblem: true,
      emblemComponent: 'vest',
      colorHex: '#F59E0B',
      accentHex: '#94A3B8',
      iconKey: 'emblem_pan_vest',
      recipe: ['frying_pan', 'vest'],
      stats: StatBonus(armor: 26),
    ),
    ItemDefinition(
      id: 'emblem_pan_cloak',
      name: 'Ấn Hệ (Chảo + Choàng)',
      shortName: 'ẤnH Choàng',
      description: 'Cấp thêm +1 Hệ theo mùa & +26 Kháng phép.',
      isComponent: false,
      isEmblem: true,
      isFryingPanEmblem: true,
      emblemComponent: 'cloak',
      colorHex: '#F59E0B',
      accentHex: '#2DD4BF',
      iconKey: 'emblem_pan_cloak',
      recipe: ['frying_pan', 'cloak'],
      stats: StatBonus(mr: 26),
    ),
    ItemDefinition(
      id: 'emblem_pan_belt',
      name: 'Ấn Hệ (Chảo + Đai)',
      shortName: 'ẤnH Đai',
      description: 'Cấp thêm +1 Hệ theo mùa & +220 Máu.',
      isComponent: false,
      isEmblem: true,
      isFryingPanEmblem: true,
      emblemComponent: 'belt',
      colorHex: '#F59E0B',
      accentHex: '#EF4444',
      iconKey: 'emblem_pan_belt',
      recipe: ['frying_pan', 'belt'],
      stats: StatBonus(hp: 220),
    ),
    ItemDefinition(
      id: 'emblem_pan_glove',
      name: 'Ấn Hệ (Chảo + Găng)',
      shortName: 'ẤnH Găng',
      description: 'Cấp thêm +1 Hệ theo mùa & +20% Chí mạng.',
      isComponent: false,
      isEmblem: true,
      isFryingPanEmblem: true,
      emblemComponent: 'glove',
      colorHex: '#F59E0B',
      accentHex: '#10B981',
      iconKey: 'emblem_pan_glove',
      recipe: ['frying_pan', 'glove'],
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
    ItemDefinition(
      id: 'lesser_duplicator',
      name: 'Máy Nhân Bản Cỡ Nhỏ',
      shortName: 'NB Nhỏ',
      description:
          'Kéo lên tướng 1-3 vàng để tạo thêm 1 bản sao 1★ (tự gộp 2★/3★).',
      isComponent: false,
      isConsumable: true,
      colorHex: '#7DD3FC',
      accentHex: '#38BDF8',
      iconKey: 'lesser_duplicator',
      stats: StatBonus(),
    ),
    ItemDefinition(
      id: 'tome_of_traits',
      name: 'Sách Chọn Ấn',
      shortName: 'Sách Ấn',
      description:
          'Chạm để mở Kho Ấn và chọn 1 trong 4 Ấn Tộc/Hệ (bao gồm cả Ấn không ghép được)!',
      isComponent: false,
      isConsumable: true,
      colorHex: '#FBBF24',
      accentHex: '#A855F7',
      iconKey: 'tome_of_traits',
      stats: StatBonus(),
    ),
    ItemDefinition(
      id: 'masterwork_upgrade',
      name: 'Nâng Cấp Tuyệt Tác',
      shortName: 'Tuyệt Tác',
      description:
          'Kéo lên tướng đang cầm đồ lớn cơ bản để nâng cấp 1 món lên bậc Ánh Sáng!',
      isComponent: false,
      isConsumable: true,
      colorHex: '#FEF08A',
      accentHex: '#F97316',
      iconKey: 'masterwork_upgrade',
      stats: StatBonus(),
    ),
  ];

  /// Complete 36/36 mapping from standard combined item ID to Radiant counterpart ID.
  static const Map<String, String> radiantUpgradeMap = {
    'deathblade': 'rad_deathblade',
    'giantslayer': 'rad_giantslayer',
    'hextech_gunblade': 'rad_gunblade',
    'spear_shojin': 'rad_spear_shojin',
    'edge_of_night': 'rad_edge_of_night',
    'bloodthirster': 'rad_bloodthirster',
    'steraks_gage': 'rad_steraks_gage',
    'infinity_edge': 'rad_infinity_edge',
    'red_buff': 'rad_red_buff',
    'guinsoo': 'rad_guinsoo',
    'statikk_shiv': 'rad_statikk_shiv',
    'titans_resolve': 'rad_titans',
    'runaans': 'rad_runaans',
    'nashors': 'rad_nashors',
    'last_whisper': 'rad_last_whisper',
    'rabadons': 'rad_rabadons',
    'archangels': 'rad_archangels',
    'crownguard': 'rad_crownguard',
    'ionic_spark': 'rad_ionic_spark',
    'morellonomicon': 'rad_morellonomicon',
    'jeweled_gauntlet': 'rad_jeweled_gauntlet',
    'blue_buff': 'rad_blue_buff',
    'protectors_vow': 'rad_protectors_vow',
    'adaptive_helm': 'rad_adaptive_helm',
    'redemption': 'rad_redemption',
    'hand_of_justice': 'rad_hand_of_justice',
    'bramble_vest': 'rad_bramble',
    'gargoyle': 'rad_gargoyle',
    'sunfire': 'rad_sunfire',
    'steadfast_heart': 'rad_steadfast_heart',
    'dragons_claw': 'rad_dragons_claw',
    'evenshroud': 'rad_evenshroud',
    'quicksilver': 'rad_quicksilver',
    'warmogs': 'rad_warmogs',
    'guardbreaker': 'rad_guardbreaker',
    'thiefs_gloves': 'rad_thiefs_gloves',
  };

  static String? radiantUpgradeFor(String baseId) => radiantUpgradeMap[baseId];

  static final Map<String, ItemDefinition> _byId = {
    for (final item in allItems) item.id: item,
    for (final item in SeasonalItemsData.allExtended) item.id: item,
  };

  static final Map<String, ItemDefinition> _recipeLookup = {
    for (final item in allItems)
      if (!item.isComponent && !item.isConsumable && item.recipe.length == 2)
        _pairKey(item.recipe[0], item.recipe[1]): item,
  };

  static String _pairKey(String a, String b) =>
      a.compareTo(b) <= 0 ? '$a+$b' : '$b+$a';

  static ItemDefinition? byId(String id) {
    final direct = _byId[id];
    if (direct != null) return direct;
    if (id.startsWith('emblem_trait_') && id.length > 'emblem_trait_'.length) {
      return ItemDefinition(
        id: id,
        name: 'Ấn Tộc/Hệ',
        shortName: 'Ấn TH',
        description: 'Cấp thêm +1 Tộc/Hệ tương ứng & +150 Máu.',
        isComponent: false,
        isEmblem: true,
        colorHex: '#FBBF24',
        accentHex: '#FEF08A',
        iconKey: 'emblem_gold',
        stats: const StatBonus(hp: 150),
        explicitCategory: ItemCategory.emblem,
      );
    }
    return null;
  }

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
      return 'Ghép với đồ cơ bản để tạo Ấn Tộc/Hệ mùa ${set.seasonNumber}, Vương Miện (+Xẻng) hoặc Áo Choàng Chiến Thuật (+Chảo).';
    }
    if (id == 'frying_pan') {
      return 'Ghép với đồ cơ bản để tạo Ấn Hệ mùa ${set.seasonNumber}, Áo Choàng Chiến Thuật (+Xẻng) hoặc Khiên Chiến Thuật (+Chảo).';
    }
    return item.description;
  }

  /// Concise non-zero stat pills generated directly from [ItemDefinition.stats]
  /// so UI dialogs never miss any numerical stat granted by the item.
  static List<String> statPillsFor(String id) {
    final item = byId(id);
    if (item == null) return const [];
    final s = item.stats;
    final pills = <String>[];
    String fmt(int v) => v >= 0 ? '+$v' : '$v';
    if (s.hp != 0) pills.add('${fmt(s.hp.round())} Máu');
    if (s.ad != 0) pills.add('${fmt(s.ad.round())} SMCK');
    if (s.ap != 0) pills.add('${fmt(s.ap.round())} SMPT');
    if (s.attackSpeed != 0) {
      pills.add('${fmt((s.attackSpeed * 100).round())}% Tốc đánh');
    }
    if (s.armor != 0) pills.add('${fmt(s.armor.round())} Giáp');
    if (s.mr != 0) pills.add('${fmt(s.mr.round())} Kháng phép');
    if (s.critChance != 0) {
      pills.add('${fmt((s.critChance * 100).round())}% Chí mạng');
    }
    if (s.lifesteal != 0) {
      pills.add('${fmt((s.lifesteal * 100).round())}% Hút máu TP');
    }
    if (s.startMana != 0) pills.add('${fmt(s.startMana.round())} Mana đầu');
    if (s.manaPerSec != 0) pills.add('${fmt(s.manaPerSec.round())} Mana/s');
    if (s.damageAmp != 0) {
      pills.add('${fmt((s.damageAmp * 100).round())}% Khuếch đại ST');
    }
    if (s.damageReduction != 0) {
      pills.add('${fmt((s.damageReduction * 100).round())}% Giảm ST');
    }
    if (s.shield != 0) pills.add('${fmt(s.shield.round())} Khiên');
    if (item.isCrown) pills.add('+1 ô đội hình');
    return pills;
  }

  /// Returns the complete, untruncated item effect summary with dynamic
  /// emblem resolution when [set] is provided.
  static String fullEffectSummaryFor(String id, SetDefinition? set) {
    final item = byId(id);
    if (item == null) return '';
    return set != null ? displayDescriptionFor(id, set) : item.description;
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

  static List<ItemDefinition> get standardComponents => allItems
      .where((i) => i.isComponent && i.id != 'spatula' && i.id != 'frying_pan')
      .toList();

  static List<ItemDefinition> get crowns =>
      allItems.where((i) => i.isCrown).toList();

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
