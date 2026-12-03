import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Client-side watermarks for "hide for me" conversations.
///
/// Backend soft-delete often returns full history when a new message arrives.
/// Messages at or before [hiddenAt] stay suppressed until the user clears the
/// watermark (not done automatically on new mail).
class HiddenConversationsStore {
  HiddenConversationsStore._(this._prefs, this._map);

  static const _key = 'chat.hiddenConversations';

  final SharedPreferences _prefs;
  final Map<String, DateTime> _map;

  static Future<HiddenConversationsStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    final map = <String, DateTime>{};
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final at = DateTime.tryParse('${entry.value}');
            if (at != null) map['${entry.key}'] = at.toUtc();
          }
        }
      } catch (_) {}
    }
    return HiddenConversationsStore._(prefs, map);
  }

  DateTime? hiddenAt(String conversationId) => _map[conversationId];

  bool isHidden(String conversationId) => _map.containsKey(conversationId);

  /// True when [sentAt] should still be shown after a hide.
  bool isVisible(String conversationId, DateTime sentAt) {
    final at = _map[conversationId];
    if (at == null) return true;
    return sentAt.toUtc().isAfter(at);
  }

  Future<void> hide(String conversationId, {DateTime? at}) async {
    _map[conversationId] = (at ?? DateTime.now()).toUtc();
    await _persist();
  }

  Future<void> clear(String conversationId) async {
    if (_map.remove(conversationId) == null) return;
    await _persist();
  }

  Future<void> _persist() async {
    final encoded = {
      for (final entry in _map.entries) entry.key: entry.value.toIso8601String(),
    };
    await _prefs.setString(_key, jsonEncode(encoded));
  }
}
