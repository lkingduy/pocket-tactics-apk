import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/match_history.dart';

/// Offline-first FIFO match history store retaining up to 20 most recent
/// matches per TFT season (newest first).
class MatchHistoryStore {
  static const int maxEntriesPerSeason = 20;
  static const String _keyPrefix = 'pocket_tactics_match_history_v1_';
  static final Map<String, List<MatchHistoryEntry>> _memoryFallback = {};

  static String _keyFor(String setId) => '$_keyPrefix$setId';

  static Future<SharedPreferences?> _prefsOrNull() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  static Future<List<MatchHistoryEntry>> loadForSet(String setId) async {
    final prefs = await _prefsOrNull();
    if (prefs == null) {
      return List<MatchHistoryEntry>.from(_memoryFallback[setId] ?? const []);
    }
    final raw = prefs.getString(_keyFor(setId));
    if (raw == null || raw.isEmpty) {
      _memoryFallback.remove(setId);
      return [];
    }
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      final entries = list
          .map((e) => MatchHistoryEntry.fromJson(e as Map<String, dynamic>))
          .toList();
      _memoryFallback[setId] = List<MatchHistoryEntry>.from(entries);
      return entries;
    } catch (_) {
      return List<MatchHistoryEntry>.from(_memoryFallback[setId] ?? const []);
    }
  }

  static Future<void> recordMatch(MatchHistoryEntry entry) async {
    final existing = await loadForSet(entry.setId);
    final updated = <MatchHistoryEntry>[entry, ...existing];
    if (updated.length > maxEntriesPerSeason) {
      updated.removeRange(maxEntriesPerSeason, updated.length);
    }
    _memoryFallback[entry.setId] = List<MatchHistoryEntry>.from(updated);
    final prefs = await _prefsOrNull();
    if (prefs != null) {
      final encoded = jsonEncode(updated.map((e) => e.toJson()).toList());
      await prefs.setString(_keyFor(entry.setId), encoded);
    }
  }

  static Future<int> countForSet(String setId) async {
    final entries = await loadForSet(setId);
    return entries.length;
  }

  static Future<void> clearForSet(String setId) async {
    _memoryFallback.remove(setId);
    final prefs = await _prefsOrNull();
    if (prefs != null) {
      await prefs.remove(_keyFor(setId));
    }
  }

  static Future<void> clearAll() async {
    final known = List<String>.from(_memoryFallback.keys);
    _memoryFallback.clear();
    final prefs = await _prefsOrNull();
    if (prefs != null) {
      for (final k in prefs.getKeys()) {
        if (k.startsWith(_keyPrefix)) {
          await prefs.remove(k);
        }
      }
      for (final setId in known) {
        await prefs.remove(_keyFor(setId));
      }
    }
  }
}
