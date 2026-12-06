import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_exception.dart';
import '../../core/api/page.dart';
import '../../core/location.dart';
import 'venue.dart';

class VenuesRepository {
  VenuesRepository(this._dio);
  final Dio _dio;

  Future<Page<Venue>> list({
    String? query,
    List<String> genres = const [],
    LatLngPoint? near,
    double radiusKm = 25,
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
          if (near != null) ...{
            'lat': near.latitude,
            'lng': near.longitude,
            'radiusKm': radiusKm,
          },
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
  const ExploreFilter({this.query = '', this.genre, this.near});
  final String query;
  final String? genre;

  /// When set, results are limited to 25 km and sorted by distance.
  final LatLngPoint? near;

  ExploreFilter copyWith({
    String? query,
    String? genre,
    bool clearGenre = false,
    LatLngPoint? near,
    bool clearNear = false,
  }) => ExploreFilter(
    query: query ?? this.query,
    genre: clearGenre ? null : (genre ?? this.genre),
    near: clearNear ? null : (near ?? this.near),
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

  void setNear(LatLngPoint? p) => state = p == null
      ? state.copyWith(clearNear: true)
      : state.copyWith(near: p);
}

enum ExploreView { list, map }

final exploreViewProvider =
    NotifierProvider<ExploreViewController, ExploreView>(
      ExploreViewController.new,
    );

class ExploreViewController extends Notifier<ExploreView> {
  @override
  ExploreView build() => ExploreView.list;
  void toggle() =>
      state = state == ExploreView.list ? ExploreView.map : ExploreView.list;
}

final exploreVenuesProvider = FutureProvider.autoDispose<List<Venue>>((
  ref,
) async {
  final f = ref.watch(exploreFilterProvider);
  final page = await ref
      .watch(venuesRepositoryProvider)
      .list(query: f.query, genres: [?f.genre], near: f.near, limit: 100);
  return page.items;
});

final venueProvider = FutureProvider.autoDispose.family<Venue, String>(
  (ref, idOrSlug) => ref.watch(venuesRepositoryProvider).get(idOrSlug),
);
