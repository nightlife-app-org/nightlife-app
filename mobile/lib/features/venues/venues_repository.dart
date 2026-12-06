import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/api/page.dart';
import 'venue.dart';

class VenuesRepository {
  VenuesRepository(this._dio);
  final Dio _dio;

  Future<Page<Venue>> list({
    String? query,
    List<String> genres = const [],
    String? cursor,
    int limit = 30,
  }) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        '/venues',
        queryParameters: {
          'limit': limit,
          'cursor': ?cursor,
          if (query != null && query.isNotEmpty) 'q': query,
          if (genres.isNotEmpty) 'genres': genres.join(','),
        },
      );
      return Page.fromJson(res.data!, Venue.fromJson);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<Venue> get(String idOrSlug) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/venues/$idOrSlug');
      return Venue.fromJson(res.data!);
    } catch (e) {
      throw ApiException.from(e);
    }
  }
}

final venuesRepositoryProvider = Provider(
  (ref) => VenuesRepository(ref.watch(dioProvider)),
);

class ExploreFilter {
  const ExploreFilter({this.query = '', this.genre});
  final String query;
  final String? genre;

  ExploreFilter copyWith({
    String? query,
    String? genre,
    bool clearGenre = false,
  }) => ExploreFilter(
    query: query ?? this.query,
    genre: clearGenre ? null : (genre ?? this.genre),
  );
}

final exploreFilterProvider =
    NotifierProvider<ExploreFilterController, ExploreFilter>(
      ExploreFilterController.new,
    );

class ExploreFilterController extends Notifier<ExploreFilter> {
  @override
  ExploreFilter build() => const ExploreFilter();

  void setQuery(String q) => state = state.copyWith(query: q.trim());
  void toggleGenre(String g) => state = state.genre == g
      ? state.copyWith(clearGenre: true)
      : state.copyWith(genre: g);
}

final exploreVenuesProvider = FutureProvider.autoDispose<List<Venue>>((
  ref,
) async {
  final f = ref.watch(exploreFilterProvider);
  final page = await ref
      .watch(venuesRepositoryProvider)
      .list(query: f.query, genres: [?f.genre]);
  return page.items;
});

final venueProvider = FutureProvider.autoDispose.family<Venue, String>(
  (ref, idOrSlug) => ref.watch(venuesRepositoryProvider).get(idOrSlug),
);
