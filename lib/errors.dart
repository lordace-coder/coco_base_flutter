/// Typed error hierarchy for CocoBase SDK.
///
/// All SDK errors extend [CocobaseError], so you can catch specific types:
/// ```dart
/// try {
///   await db.getDocument('posts', 'bad-id');
/// } catch (e) {
///   if (e is NotFoundError) {
///     showNotFound();
///   } else if (e is UnauthorizedError) {
///     redirectToLogin();
///   } else if (e is RateLimitError) {
///     showRetryMessage();
///   }
/// }
/// ```
library;

class CocobaseError implements Exception {
  final int statusCode;
  final String url;
  final String method;
  final dynamic detail;
  final String suggestion;

  const CocobaseError({
    required this.statusCode,
    required this.url,
    required this.method,
    required this.detail,
    required this.suggestion,
  });

  @override
  String toString() =>
      'CocobaseError($statusCode $method $url): $suggestion\nDetail: $detail';
}

class NotFoundError extends CocobaseError {
  const NotFoundError({
    required super.url,
    required super.method,
    required super.detail,
    required super.suggestion,
  }) : super(statusCode: 404);

  @override
  String toString() => 'NotFoundError: $suggestion';
}

class UnauthorizedError extends CocobaseError {
  const UnauthorizedError({
    required super.url,
    required super.method,
    required super.detail,
    required super.suggestion,
  }) : super(statusCode: 401);

  @override
  String toString() => 'UnauthorizedError: $suggestion';
}

class ForbiddenError extends CocobaseError {
  const ForbiddenError({
    required super.url,
    required super.method,
    required super.detail,
    required super.suggestion,
  }) : super(statusCode: 403);

  @override
  String toString() => 'ForbiddenError: $suggestion';
}

class RateLimitError extends CocobaseError {
  const RateLimitError({
    required super.url,
    required super.method,
    required super.detail,
    required super.suggestion,
  }) : super(statusCode: 429);

  @override
  String toString() => 'RateLimitError: $suggestion';
}

class ValidationError extends CocobaseError {
  const ValidationError({
    required super.url,
    required super.method,
    required super.detail,
    required super.suggestion,
  }) : super(statusCode: 422);

  @override
  String toString() => 'ValidationError: $suggestion';
}

class ServerError extends CocobaseError {
  const ServerError({
    required super.statusCode,
    required super.url,
    required super.method,
    required super.detail,
    required super.suggestion,
  });

  @override
  String toString() => 'ServerError($statusCode): $suggestion';
}

class TimeoutError extends CocobaseError {
  const TimeoutError({required super.url, required super.method})
    : super(
        statusCode: 0,
        detail: 'Request timed out',
        suggestion: 'Check your internet connection or increase the timeout',
      );

  @override
  String toString() => 'TimeoutError: $suggestion';
}

/// Factory that maps HTTP status codes to typed error classes.
CocobaseError createHttpError({
  required int statusCode,
  required String url,
  required String method,
  required dynamic detail,
  required String suggestion,
}) {
  switch (statusCode) {
    case 401:
      return UnauthorizedError(
        url: url,
        method: method,
        detail: detail,
        suggestion: suggestion,
      );
    case 403:
      return ForbiddenError(
        url: url,
        method: method,
        detail: detail,
        suggestion: suggestion,
      );
    case 404:
      return NotFoundError(
        url: url,
        method: method,
        detail: detail,
        suggestion: suggestion,
      );
    case 422:
      return ValidationError(
        url: url,
        method: method,
        detail: detail,
        suggestion: suggestion,
      );
    case 429:
      return RateLimitError(
        url: url,
        method: method,
        detail: detail,
        suggestion: suggestion,
      );
    default:
      if (statusCode >= 500) {
        return ServerError(
          statusCode: statusCode,
          url: url,
          method: method,
          detail: detail,
          suggestion: suggestion,
        );
      }
      return CocobaseError(
        statusCode: statusCode,
        url: url,
        method: method,
        detail: detail,
        suggestion: suggestion,
      );
  }
}
