import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One ticket as the door sees it offline. Only a hash of the code is kept.
class DoorEntry {
  const DoorEntry({required this.status, required this.tierName});

  factory DoorEntry.fromJson(Map<String, dynamic> j) => DoorEntry(
    status: j['status'] as String,
    tierName: j['tierName'] as String,
  );

  /// valid, checked_in or void.
  final String status;
  final String tierName;

  DoorEntry admitted() => DoorEntry(status: 'checked_in', tierName: tierName);

  Map<String, dynamic> toJson() => {'status': status, 'tierName': tierName};
}

class DoorSnapshot {
  const DoorSnapshot({
    required this.entries,
    required this.pending,
    required this.listAt,
  });

  /// codeHash -> entry.
  final Map<String, DoorEntry> entries;

  /// Codes admitted offline, waiting to be uploaded.
  final List<String> pending;

  /// When the door list was last downloaded.
  final DateTime? listAt;
}

/// Keeps the door list and unsent scans on the device, per event, so a
/// phone that loses signal mid-night keeps admitting people and never
/// forgets a scan.
class DoorStore {
  String _key(String eventId) => 'door_v1_$eventId';

  Future<DoorSnapshot> load(String eventId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(eventId));
    if (raw == null) {
      return const DoorSnapshot(entries: {}, pending: [], listAt: null);
    }
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return DoorSnapshot(
        entries: {
          for (final MapEntry(:key, :value)
              in (j['entries'] as Map<String, dynamic>).entries)
            key: DoorEntry.fromJson(value as Map<String, dynamic>),
        },
        pending: List<String>.from(j['pending'] as List<dynamic>),
        listAt: switch (j['listAt']) {
          final String s => DateTime.parse(s).toLocal(),
          _ => null,
        },
      );
    } on FormatException {
      return const DoorSnapshot(entries: {}, pending: [], listAt: null);
    }
  }

  Future<void> save(String eventId, DoorSnapshot s) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key(eventId),
      jsonEncode({
        'entries': {
          for (final MapEntry(:key, :value) in s.entries.entries)
            key: value.toJson(),
        },
        'pending': s.pending,
        'listAt': s.listAt?.toUtc().toIso8601String(),
      }),
    );
  }
}
