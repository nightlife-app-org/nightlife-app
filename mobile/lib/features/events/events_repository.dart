import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/api/page.dart';
import 'event.dart';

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
      return Page.fromJson(res.data!, Event.fromJson);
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

/// Events running now or starting before 08:00 tomorrow.
final tonightEventsProvider = FutureProvider.autoDispose<List<Event>>((
  ref,
) async {
  final now = DateTime.now();
  final endOfNight = DateTime(now.year, now.month, now.day + 1, 8);
  final page = await ref
      .watch(eventsRepositoryProvider)
      .list(EventsQuery(to: endOfNight), limit: 50);
  return page.items;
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
