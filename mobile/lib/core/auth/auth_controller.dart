import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api_client.dart';
import '../api/api_exception.dart';
import 'token_store.dart';

class Me {
  const Me({
    required this.id,
    required this.email,
    required this.displayName,
    required this.role,
  });

  factory Me.fromJson(Map<String, dynamic> json) => Me(
    id: json['id'] as String,
    email: json['email'] as String,
    displayName: json['displayName'] as String,
    role: json['role'] as String,
  );

  final String id;
  final String email;
  final String displayName;
  final String role;
}

/// `null` = signed out. Browsing never requires an account; sign-in is asked
/// for only at buy or save time.
final authControllerProvider = AsyncNotifierProvider<AuthController, Me?>(
  AuthController.new,
);

class AuthController extends AsyncNotifier<Me?> {
  Dio get _dio => ref.read(dioProvider);
  TokenStore get _store => ref.read(tokenStoreProvider);

  @override
  Future<Me?> build() async {
    if (await _store.read() == null) return null;
    try {
      return await _fetchMe();
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _store.clear();
        return null;
      }
      rethrow;
    }
  }

  Future<Me> _fetchMe() async {
    final res = await _dio.get<Map<String, dynamic>>('/me');
    return Me.fromJson(res.data!);
  }

  Future<void> login({required String email, required String password}) =>
      _authenticate('/auth/login', {'email': email, 'password': password});

  Future<void> register({
    required String email,
    required String password,
    required String displayName,
    required DateTime dateOfBirth,
  }) => _authenticate('/auth/register', {
    'email': email,
    'password': password,
    'displayName': displayName,
    'dateOfBirth': dateOfBirth.toIso8601String().substring(0, 10),
  });

  Future<void> _authenticate(String path, Map<String, dynamic> body) async {
    try {
      final res = await _dio.post<Map<String, dynamic>>(path, data: body);
      await _store.write(Tokens.fromJson(res.data!));
      state = AsyncData(await _fetchMe());
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post<void>('/auth/logout');
    } catch (_) {
      // Signing out locally must work even offline.
    }
    await _store.clear();
    state = const AsyncData(null);
  }

  Future<void> deleteAccount() async {
    try {
      await _dio.delete<void>('/me');
    } catch (e) {
      throw ApiException.from(e);
    }
    await _store.clear();
    state = const AsyncData(null);
  }

  void sessionExpired() => state = const AsyncData(null);
}
