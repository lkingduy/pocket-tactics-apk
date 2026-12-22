import '../models/tactician.dart';

class TacticiansData {
  static const String defaultTacticianId = 'pengu';

  static const List<TacticianDefinition> all = [
    TacticianDefinition(
      id: 'pengu',
      name: 'Pengu Hiệp Sĩ',
      title: 'Cánh Cụt Hoàng Gia',
      primaryHex: '#38BDF8',
      accentHex: '#FACC15',
      assetPath: 'assets/tacticians/pengu.png',
    ),
    TacticianDefinition(
      id: 'choncc',
      name: 'Choncc',
      title: 'Rồng Béo Ham Ăn',
      primaryHex: '#F472B6',
      accentHex: '#FDE047',
      assetPath: 'assets/tacticians/choncc.png',
    ),
    TacticianDefinition(
      id: 'aoshin',
      name: 'Ao Shin',
      title: 'Rồng Sấm Nhỏ',
      primaryHex: '#2DD4BF',
      accentHex: '#FDE047',
      assetPath: 'assets/tacticians/aoshin.png',
    ),
    TacticianDefinition(
      id: 'shisa',
      name: 'Shisa',
      title: 'Cáo Lửa Linh Hồn',
      primaryHex: '#F97316',
      accentHex: '#FEF08A',
      assetPath: 'assets/tacticians/shisa.png',
    ),
    TacticianDefinition(
      id: 'dango',
      name: 'Dango',
      title: 'Bánh Trôi Ngọt Ngào',
      primaryHex: '#FDE68A',
      accentHex: '#FB7185',
      assetPath: 'assets/tacticians/dango.png',
    ),
    TacticianDefinition(
      id: 'poro',
      name: 'Poro',
      title: 'Bông Tuyết Đáng Yêu',
      primaryHex: '#F1F5F9',
      accentHex: '#D97706',
      assetPath: 'assets/tacticians/poro.png',
    ),
  ];

  static final Map<String, TacticianDefinition> _byId = {
    for (final t in all) t.id: t,
  };

  static TacticianDefinition byId(String id) => _byId[id] ?? all.first;

  static String botTacticianFor(int botIndex, String excludeHumanId) {
    final pool = all.where((t) => t.id != excludeHumanId).toList();
    if (pool.isEmpty) return all[botIndex % all.length].id;
    return pool[botIndex % pool.length].id;
  }
}
