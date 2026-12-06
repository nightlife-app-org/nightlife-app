import 'package:dio/dio.dart';

/// A user-presentable API failure.
class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  factory ApiException.from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) {
      final data = error.response?.data;
      final raw = data is Map ? data['message'] : null;
      final message = switch (raw) {
        final String s => s,
        final List<dynamic> l when l.isNotEmpty => l.first.toString(),
        _ => switch (error.type) {
          DioExceptionType.connectionTimeout ||
          DioExceptionType.receiveTimeout ||
          DioExceptionType.connectionError =>
            'Can\'t reach the server. Check your connection.',
          _ => 'Something went wrong. Please try again.',
        },
      };
      return ApiException(message, statusCode: error.response?.statusCode);
    }
    return ApiException('Something went wrong. Please try again.');
  }

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
