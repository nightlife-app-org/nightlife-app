import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// The last ticket list per user, so QR codes open offline at the door.
/// Ticket codes are bearer credentials but live only on the owner's device;
/// the cache is wiped on sign-out.
class TicketsCache {
  static const _key = 'my_tickets_v1';

  Future<void> save(
    String userId,
    List<Map<String, dynamic>> tickets,
    DateTime at,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'userId': userId,
        'savedAt': at.toUtc().toIso8601String(),
        'tickets': tickets,
      }),
    );
  }

  Future<({DateTime savedAt, List<Map<String, dynamic>> tickets})?> load(
    String userId,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      if (json['userId'] != userId) return null;
      return (
        savedAt: DateTime.parse(json['savedAt'] as String).toLocal(),
        tickets: [
          for (final t in json['tickets'] as List<dynamic>)
            t as Map<String, dynamic>,
        ],
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
