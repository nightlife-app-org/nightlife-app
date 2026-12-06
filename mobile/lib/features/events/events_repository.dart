import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/api/page.dart';
import 'event.dart';
import 'tonight_cache.dart';

class EventsQuery {
  const EventsQuery({this.city, this.genres = const [], this.from, this.to});

  final String? city;
  final List<String> genres;
  final DateTime? from;
  final DateTime? to;

  @override
  bool operator ==(Object other) =>
      other is EventsQuery &&
      other.city == city &&
      other.genres.join(',') == genres.join(',') &&
      other.from == from &&
      other.to == to;

  @override
  int get hashCode => Object.hash(city, genres.join(','), from, to);
}

class EventsRepository {
  EventsRepository(this._dio);
  final Dio _dio;

  Future<Page<Event>> list(
    EventsQuery q, {
    String? cursor,
    int limit = 20,
  }) async {
    final json = await listJson(q, cursor: cursor, limit: limit);
    return Page.fromJson(json, Event.fromJson);
  }

  /// The raw page, for callers that cache it.
  Future<Map<String, dynamic>> listJson(
    EventsQuery q, {
    String? cursor,
    int limit = 20,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/events',
        queryParameters: {
          'limit': limit,
          'cursor': ?cursor,
          'city': ?q.city,
          if (q.genres.isNotEmpty) 'genres': q.genres.join(','),
          'from': ?q.from?.toUtc().toIso8601String(),
          'to': ?q.to?.toUtc().toIso8601String(),
        },
      );
      return res.data!;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<Event> get(String id) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/events/$id');
      return Event.fromJson(res.data!);
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}

final eventsRepositoryProvider = Provider(
  (ref) => EventsRepository(ref.watch(dioProvider)),
);

class TonightFeed {
  const TonightFeed(this.events, {this.cachedAt});
  final List<Event> events;

  /// Set when the network failed and this is the last saved copy.
  final DateTime? cachedAt;
}

final tonightCacheProvider = Provider((ref) => TonightCache());

/// Events running now or starting before 08:00 tomorrow. Falls back to the
/// last saved feed (up to 12 h old) when the device is offline.
final tonightEventsProvider = FutureProvider.autoDispose<TonightFeed>((
  ref,
) async {
  final now = DateTime.now();
  final endOfNight = DateTime(now.year, now.month, now.day + 1, 8);
  final cache = ref.watch(tonightCacheProvider);
  try {
    final json = await ref
        .watch(eventsRepositoryProvider)
        .listJson(EventsQuery(to: endOfNight), limit: 50);
    final raw = [
      for (final e in json['items'] as List<dynamic>) e as Map<String, dynamic>,
    ];
    await cache.save(raw, now);
    return TonightFeed(raw.map(Event.fromJson).toList());
  } on ApiException catch (e) {
    // Only fall back when the server could not be reached at all.
    if (e.statusCode != null) rethrow;
    final cached = await cache.load(now);
    if (cached == null) rethrow;
    return TonightFeed(
      cached.events
          .map(Event.fromJson)
          .where((ev) => ev.endsAt.isAfter(now))
          .toList(),
      cachedAt: cached.savedAt,
    );
  }
});

/// Upcoming events after tonight.
final upcomingEventsProvider = FutureProvider.autoDispose<List<Event>>((
  ref,
) async {
  final now = DateTime.now();
  final from = DateTime(now.year, now.month, now.day + 1, 8);
  final page = await ref
      .watch(eventsRepositoryProvider)
      .list(EventsQuery(from: from), limit: 30);
  return page.items;
});

final eventProvider = FutureProvider.autoDispose.family<Event, String>(
  (ref, id) => ref.watch(eventsRepositoryProvider).get(id),
);

final venueEventsProvider = FutureProvider.autoDispose
    .family<List<Event>, String>((ref, venueId) async {
      final dio = ref.watch(dioProvider);
      try {
        final res = await dio.get<Map<String, dynamic>>(
          '/events',
          queryParameters: {'venueId': venueId, 'limit': 20},
        );
        return Page.fromJson(res.data!, Event.fromJson).items;
      } catch (e) {
        throw ApiException.from(e);
      }
    });
