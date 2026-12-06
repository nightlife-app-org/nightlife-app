import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../manage_repository.dart';
import 'door_store.dart';

String hashTicketCode(String code) =>
    sha256.convert(utf8.encode(code)).toString();

class ScanOutcome {
  const ScanOutcome(this.result, {this.tierName, this.offline = false});
  final CheckInResult result;
  final String? tierName;

  /// Decided on this phone from the downloaded list, not by the server.
  final bool offline;

  bool get admitted => result == CheckInResult.admitted;
}

/// Door logic for one event. Asks the server first; when the network is
/// gone it decides from the downloaded door list and queues the scan.
class DoorController extends ChangeNotifier {
  DoorController({
    required this.eventId,
    required this.repo,
    required this.store,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final String eventId;
  final ManageRepository repo;
  final DoorStore store;
  final DateTime Function() _clock;

  var _entries = <String, DoorEntry>{};
  var _pending = <String>[];
  DateTime? _listAt;
  var _offline = false;
  var _conflicts = 0;
  ScanOutcome? _last;
  String? _lastCode;
  DateTime? _lastAt;

  int get total => _entries.values.where((e) => e.status != 'void').length;
  int get checkedIn =>
      _entries.values.where((e) => e.status == 'checked_in').length;
  int get pendingCount => _pending.length;
  DateTime? get listAt => _listAt;
  bool get offline => _offline;

  /// Offline admissions the server later said were already used.
  int get conflicts => _conflicts;
  ScanOutcome? get last => _last;

  /// Loads the saved list, then tries to refresh it and upload queued scans.
  Future<void> start() async {
    final snap = await store.load(eventId);
    _entries = Map.of(snap.entries);
    _pending = List.of(snap.pending);
    _listAt = snap.listAt;
    notifyListeners();
    await refresh();
  }

  /// Uploads queued scans, then downloads a fresh door list.
  Future<void> refresh() async {
    try {
      await _sync();
      final json = await repo.doorListJson(eventId);
      final fresh = {
        for (final t in json['tickets'] as List<dynamic>)
          (t as Map<String, dynamic>)['codeHash'] as String: DoorEntry(
            status: t['status'] as String,
            tierName: t['tierName'] as String,
          ),
      };
      // Scans still queued stay admitted locally.
      for (final code in _pending) {
        final h = hashTicketCode(code);
        final e = fresh[h];
        if (e != null && e.status == 'valid') fresh[h] = e.admitted();
      }
      _entries = fresh;
      _listAt = _clock();
      _offline = false;
    } on ApiException catch (e) {
      if (e.statusCode != null) rethrow;
      _offline = true;
    }
    await _persist();
    notifyListeners();
  }

  /// Handles a code read by the camera or typed in. Repeat reads of the
  /// same code within 3 seconds (the camera sees it many times) are ignored.
  Future<ScanOutcome?> scan(String raw) async {
    final code = raw.trim();
    if (code.isEmpty) return null;
    final now = _clock();
    if (code == _lastCode &&
        _lastAt != null &&
        now.difference(_lastAt!) < const Duration(seconds: 3)) {
      return null;
    }
    _lastCode = code;
    _lastAt = now;

    ScanOutcome outcome;
    try {
      final r = await repo.checkIn(eventId, code);
      outcome = ScanOutcome(r.result, tierName: r.tierName);
      _offline = false;
      final h = hashTicketCode(code);
      final e = _entries[h];
      if (e != null && r.result == CheckInResult.admitted) {
        _entries[h] = e.admitted();
      }
      if (_pending.isNotEmpty) await _trySync();
    } on ApiException catch (e) {
      if (e.statusCode != null) rethrow;
      _offline = true;
      outcome = _decideOffline(code);
    }
    _last = outcome;
    await _persist();
    notifyListeners();
    return outcome;
  }

  ScanOutcome _decideOffline(String code) {
    final h = hashTicketCode(code);
    final e = _entries[h];
    if (e == null) {
      return const ScanOutcome(CheckInResult.notFound, offline: true);
    }
    switch (e.status) {
      case 'valid':
        _entries[h] = e.admitted();
        _pending.add(code);
        return ScanOutcome(
          CheckInResult.admitted,
          tierName: e.tierName,
          offline: true,
        );
      case 'void':
        return ScanOutcome(
          CheckInResult.voided,
          tierName: e.tierName,
          offline: true,
        );
      default:
        return ScanOutcome(
          CheckInResult.alreadyCheckedIn,
          tierName: e.tierName,
          offline: true,
        );
    }
  }

  /// Best-effort upload after a live scan; a failure keeps the queue.
  Future<void> _trySync() async {
    try {
      await _sync();
    } on ApiException {
      // Retried on the next scan or refresh.
    }
  }

  Future<void> _sync() async {
    if (_pending.isEmpty) return;
    final batch = List.of(_pending);
    final results = await repo.sync(eventId, batch);
    _conflicts += results
        .where((r) => r.result != CheckInResult.admitted)
        .length;
    _pending.removeRange(0, batch.length);
  }

  Future<void> _persist() => store.save(
    eventId,
    DoorSnapshot(entries: _entries, pending: _pending, listAt: _listAt),
  );
}
