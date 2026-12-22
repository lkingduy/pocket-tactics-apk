import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/match_state.dart';

class StorageService {
  static const String _savedMatchKey = 'pocket_tactics_saved_match_v1';

  static Future<void> saveMatch(MatchState match) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(match.toJson());
    await prefs.setString(_savedMatchKey, encoded);
  }

  static Future<MatchState?> loadSavedMatch() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_savedMatchKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return MatchState.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> hasSavedMatch() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_savedMatchKey);
    return raw != null && raw.isNotEmpty;
  }

  static Future<void> clearSavedMatch() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_savedMatchKey);
  }
}
