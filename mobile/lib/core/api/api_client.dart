import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/token_store.dart';
import '../config.dart';
import '../demo/demo_api.dart';

final tokenStoreProvider = Provider<TokenStore>(
  (ref) => AppConfig.demoMode ? MemoryTokenStore() : TokenStore(),
);

/// Called when a refresh fails so the app can drop to signed-out.
final sessionExpiredProvider = Provider<void Function()>((ref) => () {});

final dioProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: '${AppConfig.apiBaseUrl}/api/v1',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 15),
      headers: {'accept': 'application/json'},
    ),
  );
  if (AppConfig.demoMode) dio.interceptors.add(DemoInterceptor());
  dio.interceptors.add(
    AuthInterceptor(
      dio: dio,
      store: ref.watch(tokenStoreProvider),
      onSessionExpired: () => ref.read(sessionExpiredProvider)(),
    ),
  );
  return dio;
});

/// Adds the bearer token and transparently refreshes it once on a 401.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this.dio,
    required this.store,
    required this.onSessionExpired,
  });

  final Dio dio;
  final TokenStore store;
  final void Function() onSessionExpired;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final tokens = await store.read();
    if (tokens != null) {
      options.headers['authorization'] = 'Bearer ${tokens.accessToken}';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final isAuthCall = err.requestOptions.path.startsWith('/auth/');
    final alreadyRetried = err.requestOptions.extra['retried'] == true;
    if (err.response?.statusCode != 401 || isAuthCall || alreadyRetried) {
      return handler.next(err);
    }
    final tokens = await store.read();
    if (tokens == null) return handler.next(err);
    try {
      final res = await dio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': tokens.refreshToken},
      );
      final fresh = Tokens.fromJson(res.data!);
      await store.write(fresh);
      final retry = err.requestOptions
        ..headers['authorization'] = 'Bearer ${fresh.accessToken}'
        ..extra['retried'] = true;
      handler.resolve(await dio.fetch<dynamic>(retry));
    } on DioException {
      await store.clear();
      onSessionExpired();
      handler.next(err);
    }
  }
}
