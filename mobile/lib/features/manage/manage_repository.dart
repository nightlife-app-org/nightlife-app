import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../events/event.dart';
import '../tickets/ticketing.dart';

class ManagedVenue {
  const ManagedVenue({
    required this.id,
    required this.name,
    required this.city,
    required this.status,
    required this.myRole,
  });

  factory ManagedVenue.fromJson(Map<String, dynamic> j) => ManagedVenue(
    id: j['id'] as String,
    name: j['name'] as String,
    city: j['city'] as String,
    status: j['status'] as String,
    myRole: (j['myRole'] as String?) ?? 'staff',
  );

  final String id;
  final String name;
  final String city;

  /// pending, approved or suspended (admins approve new venues).
  final String status;
  final String myRole;

  bool get isOwner => myRole == 'owner';
  bool get isApproved => status == 'approved';
}

class SalesLine {
  const SalesLine(this.currency, this.gross, this.orders);
  final String currency;
  final double gross;
  final int orders;
}

class EventStats {
  const EventStats({
    required this.capacity,
    required this.issued,
    required this.checkedIn,
    required this.sales,
  });

  factory EventStats.fromJson(Map<String, dynamic> j) => EventStats(
    capacity: j['capacity'] as int,
    issued: j['issued'] as int,
    checkedIn: j['checkedIn'] as int,
    sales: [
      for (final s in j['sales'] as List<dynamic>)
        SalesLine(
          (s as Map<String, dynamic>)['currency'] as String,
          (s['gross'] as num).toDouble(),
          s['orders'] as int,
        ),
    ],
  );

  final int capacity;
  final int issued;
  final int checkedIn;
  final List<SalesLine> sales;
}

class ManagedEvent {
  const ManagedEvent(this.event, this.status, this.stats);

  factory ManagedEvent.fromJson(Map<String, dynamic> j) => ManagedEvent(
    Event.fromJson(j),
    j['status'] as String,
    EventStats.fromJson(j['stats'] as Map<String, dynamic>),
  );

  final Event event;

  /// draft, published or cancelled.
  final String status;
  final EventStats stats;
}

/// A ticket type as venue staff see it: with capacity and sales.
class ManagedTier {
  const ManagedTier(this.tier, this.capacity, this.sold);

  factory ManagedTier.fromJson(Map<String, dynamic> j) => ManagedTier(
    TicketTier.fromJson(j),
    (j['capacity'] as int?) ?? 0,
    (j['sold'] as int?) ?? 0,
  );

  final TicketTier tier;
  final int capacity;
  final int sold;
}

class PayoutStatus {
  const PayoutStatus({
    required this.paymentsAvailable,
    required this.connected,
    required this.chargesEnabled,
  });

  factory PayoutStatus.fromJson(Map<String, dynamic> j) => PayoutStatus(
    paymentsAvailable: j['paymentsAvailable'] as bool,
    connected: j['connected'] as bool,
    chargesEnabled: j['chargesEnabled'] as bool,
  );

  /// False when the server has no payment keys (paid tickets are off).
  final bool paymentsAvailable;
  final bool connected;
  final bool chargesEnabled;
}

enum CheckInResult { admitted, alreadyCheckedIn, voided, notFound, wrongEvent }

CheckInResult parseCheckInResult(String s) => switch (s) {
  'admitted' => CheckInResult.admitted,
  'already_checked_in' => CheckInResult.alreadyCheckedIn,
  'void' => CheckInResult.voided,
  'wrong_event' => CheckInResult.wrongEvent,
  _ => CheckInResult.notFound,
};

class ManageRepository {
  ManageRepository(this._dio);
  final Dio _dio;

  Future<T> _call<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<List<ManagedVenue>> myVenues() => _call(() async {
    final res = await _dio.get<List<dynamic>>('/venues/mine');
    return [
      for (final v in res.data!)
        ManagedVenue.fromJson(v as Map<String, dynamic>),
    ];
  });

  Future<List<ManagedEvent>> events(String venueId, {bool past = false}) =>
      _call(() async {
        final res = await _dio.get<List<dynamic>>(
          '/venues/$venueId/manage/events',
          queryParameters: {'scope': past ? 'past' : 'upcoming'},
        );
        return [
          for (final e in res.data!)
            ManagedEvent.fromJson(e as Map<String, dynamic>),
        ];
      });

  Future<Event> createEvent(String venueId, Map<String, dynamic> body) =>
      _call(() async {
        final res = await _dio.post<Map<String, dynamic>>(
          '/venues/$venueId/events',
          data: body,
        );
        return Event.fromJson(res.data!);
      });

  Future<void> updateEvent(String id, Map<String, dynamic> body) =>
      _call(() => _dio.patch<void>('/events/$id', data: body));

  Future<List<ManagedTier>> tiers(String eventId) => _call(() async {
    final res = await _dio.get<List<dynamic>>('/events/$eventId/tiers');
    return [
      for (final t in res.data!)
        ManagedTier.fromJson(t as Map<String, dynamic>),
    ];
  });

  Future<void> createTier(String eventId, Map<String, dynamic> body) =>
      _call(() => _dio.post<void>('/events/$eventId/tiers', data: body));

  Future<void> updateTier(String id, Map<String, dynamic> body) =>
      _call(() => _dio.patch<void>('/tiers/$id', data: body));

  Future<PayoutStatus> payouts(String venueId) => _call(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/venues/$venueId/payouts',
    );
    return PayoutStatus.fromJson(res.data!);
  });

  Future<String> onboardingLink(String venueId) => _call(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/venues/$venueId/payouts/onboarding',
    );
    return res.data!['url'] as String;
  });

  Future<Map<String, dynamic>> doorListJson(String eventId) => _call(() async {
    final res = await _dio.get<Map<String, dynamic>>(
      '/events/$eventId/door-list',
    );
    return res.data!;
  });

  Future<({CheckInResult result, String? tierName})> checkIn(
    String eventId,
    String code,
  ) => _call(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/events/$eventId/check-ins',
      data: {'code': code},
    );
    return (
      result: parseCheckInResult(res.data!['result'] as String),
      tierName: res.data!['tierName'] as String?,
    );
  });

  Future<List<({String code, CheckInResult result})>> sync(
    String eventId,
    List<String> codes,
  ) => _call(() async {
    final res = await _dio.post<Map<String, dynamic>>(
      '/events/$eventId/check-ins/sync',
      data: {'codes': codes},
    );
    return [
      for (final r in res.data!['results'] as List<dynamic>)
        (
          code: (r as Map<String, dynamic>)['code'] as String,
          result: parseCheckInResult(r['result'] as String),
        ),
    ];
  });
}

final manageRepositoryProvider = Provider(
  (ref) => ManageRepository(ref.watch(dioProvider)),
);

/// Venues the signed-in user owns or works at. Empty when signed out.
final myVenuesProvider = FutureProvider.autoDispose<List<ManagedVenue>>((
  ref,
) async {
  final me = await ref.watch(authControllerProvider.future);
  if (me == null) return const [];
  return ref.watch(manageRepositoryProvider).myVenues();
});

final managedEventsProvider = FutureProvider.autoDispose
    .family<List<ManagedEvent>, ({String venueId, bool past})>(
      (ref, q) =>
          ref.watch(manageRepositoryProvider).events(q.venueId, past: q.past),
    );

final managedTiersProvider = FutureProvider.autoDispose
    .family<List<ManagedTier>, String>(
      (ref, eventId) => ref.watch(manageRepositoryProvider).tiers(eventId),
    );

final payoutStatusProvider = FutureProvider.autoDispose
    .family<PayoutStatus, String>(
      (ref, venueId) => ref.watch(manageRepositoryProvider).payouts(venueId),
    );
