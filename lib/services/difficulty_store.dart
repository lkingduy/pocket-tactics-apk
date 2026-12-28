import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/rank_models.dart';

/// Persists the player's freely chosen bot difficulty (Đồng V -> Thách Đấu).
/// Uses SharedPreferences with an in-memory fallback for headless unit tests.
class DifficultyStore {
  static const String _storageKey = 'pocket_tactics_difficulty_rank_v1';
  static DifficultyRank _memoryFallback = DifficultyRank.defaultLevel;

  static Future<SharedPreferences?> _prefsOrNull() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  static Future<DifficultyRank> load() async {
    final prefs = await _prefsOrNull();
    if (prefs == null) return _memoryFallback;
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return _memoryFallback;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final parsed = DifficultyRank.fromJson(decoded);
      _memoryFallback = parsed;
      return parsed;
    } catch (_) {
      return _memoryFallback;
    }
  }

  static Future<void> save(DifficultyRank rank) async {
    final normalized = DifficultyRank.normalized(rank.tier, rank.division);
    _memoryFallback = normalized;
    final prefs = await _prefsOrNull();
    if (prefs != null) {
      await prefs.setString(_storageKey, jsonEncode(normalized.toJson()));
    }
  }

  static Future<void> reset() async {
    _memoryFallback = DifficultyRank.defaultLevel;
    final prefs = await _prefsOrNull();
    if (prefs != null) {
      await prefs.remove(_storageKey);
    }
  }
}
