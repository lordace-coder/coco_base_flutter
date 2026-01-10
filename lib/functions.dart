import 'dart:convert';
import 'package:dio/dio.dart';

const String CLOUD_BASEURL = 'https://cloud.cocobase.buzz';

/// HTTP methods supported for cloud function execution
enum FunctionMethod {
  get,
  post;

  String get value => name.toUpperCase();
}

/// Response from a cloud function execution
class FunctionResponse<T> {
  /// The result returned by the function
  final T result;

  /// Whether the function executed successfully
  final bool success;

  /// Error message if the function failed, null otherwise
  final String? error;

  /// Time taken to execute the function in milliseconds
  final double executionTime;

  /// Console output from the function execution
  final String output;

  FunctionResponse({
    required this.result,
    required this.success,
    this.error,
    required this.executionTime,
    required this.output,
  });

  factory FunctionResponse.fromJson(Map<String, dynamic> json) {
    return FunctionResponse<T>(
      result: json['result'] as T,
      success: json['success'] as bool,
      error: json['error'] as String?,
      executionTime: (json['execution_time'] as num).toDouble(),
      output: json['output'] as String? ?? '',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'result': result,
      'success': success,
      if (error != null) 'error': error,
      'execution_time': executionTime,
      'output': output,
    };
  }
}

/// CloudFunction client for executing server-side functions.
///
/// Cloud functions allow you to run custom server-side logic without managing infrastructure.
/// Functions are written in Python and deployed to your Cocobase project.
///
/// Example:
/// ```dart
/// // Access via the Cocobase instance
/// final db = Cocobase(CocobaseConfig(
///   apiKey: 'your-api-key',
///   projectId: 'your-project-id'
/// ));
///
/// // Execute a function
/// final result = await db.functions.execute('sendEmail',
///   payload: {'to': 'user@example.com', 'subject': 'Hello'},
///   method: FunctionMethod.post
/// );
/// ```
class CloudFunction {
  final String projectId;
  final String Function() _getToken;
  late final Dio _dio;

  /// Creates a new CloudFunction client
  ///
  /// Throws [ArgumentError] if projectId is empty or invalid
  CloudFunction(this.projectId, this._getToken) {
    // Validate projectId
    if (projectId.trim().isEmpty) {
      throw ArgumentError(
        'CloudFunction requires a valid projectId. Please provide projectId in CocobaseConfig.',
      );
    }

    _dio = Dio(
      BaseOptions(
        baseUrl: CLOUD_BASEURL,
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    // Add auth interceptor
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final token = _getToken();
          if (token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  /// Execute a cloud function by name
  ///
  /// [functionName] - Name of the cloud function to execute
  /// [payload] - Optional data to send to the function
  /// [method] - HTTP method to use (defaults to GET if no payload, POST if payload provided)
  ///
  /// Returns a [FunctionResponse] with the result and execution metadata
  ///
  /// Throws [ArgumentError] if projectId is invalid
  /// Throws [DioException] if the request fails
  ///
  /// Example:
  /// ```dart
  /// // Simple GET request
  /// final result = await db.functions.execute('getStats');
  ///
  /// // POST request with payload
  /// final result = await db.functions.execute(
  ///   'processOrder',
  ///   payload: {
  ///     'orderId': '12345',
  ///     'items': [{'id': 1, 'quantity': 2}]
  ///   },
  ///   method: FunctionMethod.post
  /// );
  ///
  /// print(result.result); // Function output
  /// print(result.executionTime); // Execution time in ms
  /// print(result.output); // Console output
  /// ```
  Future<FunctionResponse<T>> execute<T>(
    String functionName, {
    Map<String, dynamic>? payload,
    FunctionMethod? method,
  }) async {
    // Validate projectId again in case it was modified
    if (projectId.trim().isEmpty) {
      throw ArgumentError(
        'Invalid projectId. Please ensure projectId is set in CocobaseConfig.',
      );
    }

    final url = '/functions/$projectId/func/$functionName';

    // Default to GET if no payload, POST if payload provided
    final requestMethod = method ?? (payload != null ? FunctionMethod.post : FunctionMethod.get);

    try {
      Response response;

      if (requestMethod == FunctionMethod.get) {
        response = await _dio.get(url);
      } else {
        // POST request
        final body = payload != null ? {'payload': payload} : null;
        response = await _dio.post(url, data: body);
      }

      return FunctionResponse<T>.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (e) {
      // If the server returned an error response, try to parse it as FunctionResponse
      if (e.response?.data != null) {
        try {
          return FunctionResponse<T>.fromJson(
            e.response!.data as Map<String, dynamic>,
          );
        } catch (_) {
          // If parsing fails, rethrow original error
          rethrow;
        }
      }
      rethrow;
    }
  }

  /// Execute a GET request to a cloud function
  ///
  /// Convenience method for GET requests without payload
  ///
  /// Example:
  /// ```dart
  /// final stats = await db.functions.get<Map<String, dynamic>>('getStats');
  /// print(stats.result);
  /// ```
  Future<FunctionResponse<T>> get<T>(String functionName) {
    return execute<T>(functionName, method: FunctionMethod.get);
  }

  /// Execute a POST request to a cloud function
  ///
  /// Convenience method for POST requests with payload
  ///
  /// Example:
  /// ```dart
  /// final result = await db.functions.post<Map<String, dynamic>>(
  ///   'sendEmail',
  ///   payload: {
  ///     'to': 'user@example.com',
  ///     'subject': 'Welcome',
  ///     'body': 'Thanks for signing up!'
  ///   }
  /// );
  /// ```
  Future<FunctionResponse<T>> post<T>(
    String functionName, {
    Map<String, dynamic>? payload,
  }) {
    return execute<T>(
      functionName,
      payload: payload,
      method: FunctionMethod.post,
    );
  }
}