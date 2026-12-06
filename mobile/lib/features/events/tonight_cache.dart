import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// Keeps the last Tonight feed on device so the app still shows something
/// in a club basement with no signal.
class TonightCache {
  static const _key = 'tonight_feed_v1';
  static const maxAge = Duration(hours: 12);

  Future<void> save(List<Map<String, dynamic>> events, DateTime at) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({'savedAt': at.toUtc().toIso8601String(), 'events': events}),
    );
  }

  /// Returns null when nothing is cached or the copy is older than [maxAge].
  Future<({DateTime savedAt, List<Map<String, dynamic>> events})?> load(
    DateTime now,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final savedAt = DateTime.parse(json['savedAt'] as String);
      if (now.difference(savedAt) > maxAge) return null;
      return (
        savedAt: savedAt.toLocal(),
        events: [
          for (final e in json['events'] as List<dynamic>)
            e as Map<String, dynamic>,
        ],
      );
    } on FormatException {
      return null;
    }
  }
}
