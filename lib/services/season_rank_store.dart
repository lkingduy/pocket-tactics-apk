import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/rank_models.dart';

/// Persists independent Ranked state for each of the 19 TFT seasons.
/// Uses SharedPreferences with a safe in-memory fallback for headless unit tests.
class SeasonRankStore {
  static const String _storageKey = 'pocket_tactics_season_ranks_v1';
  static final Map<String, SeasonRankState> _memoryFallback = {};

  static Future<SharedPreferences?> _prefsOrNull() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, SeasonRankState>> loadAll() async {
    final prefs = await _prefsOrNull();
    if (prefs == null) {
      return Map<String, SeasonRankState>.from(_memoryFallback);
    }
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      _memoryFallback.clear();
      return {};
    }
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final out = <String, SeasonRankState>{};
      for (final entry in decoded.entries) {
        out[entry.key] =
            SeasonRankState.fromJson(entry.value as Map<String, dynamic>);
      }
      _memoryFallback
        ..clear()
        ..addAll(out);
      return out;
    } catch (_) {
      return Map<String, SeasonRankState>.from(_memoryFallback);
    }
  }

  static Future<SeasonRankState> getForSet(String setId) async {
    final all = await loadAll();
    return all[setId] ?? SeasonRankState.initial(setId);
  }

  static Future<void> saveForSet(SeasonRankState state) async {
    final all = await loadAll();
    all[state.setId] = state;
    _memoryFallback[state.setId] = state;
    final prefs = await _prefsOrNull();
    if (prefs != null) {
      final map = all.map((k, v) => MapEntry(k, v.toJson()));
      await prefs.setString(_storageKey, jsonEncode(map));
    }
  }

  static Future<RankUpdateResult> applyMatchResult(
    String setId,
    int placement,
  ) async {
    final current = await getForSet(setId);
    final update = RankCalculator.applyPlacement(current, placement);
    await saveForSet(update.after);
    return update;
  }

  static Future<void> clearAll() async {
    _memoryFallback.clear();
    final prefs = await _prefsOrNull();
    if (prefs != null) {
      await prefs.remove(_storageKey);
    }
  }
}
