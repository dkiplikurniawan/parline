import 'package:dio/dio.dart';

import 'package:parline/core/models/analytics.dart';
import 'package:parline/core/models/json_reader.dart';

/// Failures the UI distinguishes: the server answered with an error envelope, or no answer.
sealed class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// The server answered with the error envelope of API_CONTRACT §1.1.
class ApiException extends AppException {
  const ApiException({
    required this.statusCode,
    required this.code,
    required String message,
    required this.requestId,
    this.details = const [],
  }) : super(message);

  final int statusCode;
  final String code;
  final String requestId;
  final List<Json> details;
}

/// No usable answer: offline, timed out, DNS failure, or a non-JSON response.
class NetworkException extends AppException {
  const NetworkException(super.message);
}

AppException mapDioException(DioException error) {
  final response = error.response;
  if (error.type == DioExceptionType.badResponse && response != null) {
    final data = response.data;
    if (data is Map<String, Object?>) {
      try {
        final body = ApiErrorBody.fromJson(JsonReader(data));
        return ApiException(
          statusCode: response.statusCode ?? 0,
          code: body.code,
          message: body.message,
          requestId: body.requestId,
          details: body.details,
        );
      } on FormatException {
        // Not the contract envelope (e.g. a proxy error page): reported as unreachable below.
      }
    }
    return NetworkException('HTTP ${response.statusCode} without the API error envelope');
  }
  return NetworkException(error.message ?? error.type.name);
}
