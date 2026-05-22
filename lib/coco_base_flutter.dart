library;

import 'dart:convert';
import 'package:coco_base_flutter/query.dart';
import 'package:coco_base_flutter/models.dart';
import 'package:coco_base_flutter/auth.dart';
import 'package:coco_base_flutter/enums.dart';
import 'package:coco_base_flutter/errors.dart';
import 'package:coco_base_flutter/functions.dart';
import 'package:coco_base_flutter/realtime.dart';
import 'package:dio/dio.dart';

export 'package:coco_base_flutter/query.dart';
export 'package:coco_base_flutter/models.dart';
export 'package:coco_base_flutter/auth.dart';
export 'package:coco_base_flutter/enums.dart';
export 'package:coco_base_flutter/errors.dart';
export 'package:coco_base_flutter/functions.dart';
export 'package:coco_base_flutter/realtime.dart';
export 'package:coco_base_flutter/widgets.dart';

// AuthStore
/// ALLOWS USER TO IMPLEMENT CUSTOM AUTH STORAGE MECHANISMS
class AuthStore {
  Function(String) setToken;
  Future<String?> Function() getToken;

  AuthStore({required this.setToken, required this.getToken});
}

// Config
class CocobaseConfig {
  final String apiKey;
  final String? projectId;
  final String? baseUrl;
  final AuthStore? authStore;

  /// Request timeout in milliseconds. Set to 0 to disable. Default: 30000.
  final int timeout;

  CocobaseConfig({
    required this.apiKey,
    this.projectId,
    this.baseUrl,
    this.authStore,
    this.timeout = 30000,
  });
}

// Utils
const String DEFAULT_BASEURL = 'https://api.cocobase.cc';

/// Main Cocobase client for interacting with the Cocobase backend API.
///
/// Provides methods for:
/// - Document CRUD operations (Create, Read, Update, Delete)
/// - User authentication and management (via `db.auth`)
/// - File uploads
/// - Real-time data synchronization
/// - Cloud functions execution
/// - Batch operations
/// - Advanced querying and aggregations
///
/// Example:
/// ```dart
/// // Initialize the client
/// final db = Cocobase(CocobaseConfig(
///   apiKey: 'your-api-key',
///   projectId: 'your-project-id'
/// ));
///
/// // Create a document
/// await db.createDocument('users', {'name': 'John Doe'});
///
/// // Query documents
/// final users = await db.listDocuments('users',
///   filters: {'status': 'active'});
/// ```
class Cocobase {
  final String baseURL;
  String? apiKey;
  final String? projectId;
  late final Dio _dio;
  final CocobaseConfig config;

  /// Authentication handler - use `db.auth.login()`, `db.auth.register()`, etc.
  late final AuthHandler auth;

  /// Cloud functions handler - use `db.functions.execute()`, `db.functions.get()`, etc.
  late final CloudFunction functions;

  /// Realtime helper factories for WebSocket connections
  ///
  /// Use `db.realtime.collection()`, `db.realtime.broadcast()`, `db.realtime.room()`, or `db.realtime.listRooms()`
  late final RealtimeHelpers realtime;

  Cocobase(CocobaseConfig config)
    : baseURL = config.baseUrl ?? DEFAULT_BASEURL,
      apiKey = config.apiKey,
      projectId = config.projectId,
      config = config {
    final timeoutDuration = config.timeout > 0
        ? Duration(milliseconds: config.timeout)
        : const Duration(seconds: 300);
    _dio = Dio(
      BaseOptions(
        baseUrl: baseURL,
        connectTimeout: timeoutDuration,
        receiveTimeout: timeoutDuration,
        headers: {'Content-Type': 'application/json'},
      ),
    );

    // Initialize auth handler
    auth = AuthHandler(
      baseURL: baseURL,
      apiKey: apiKey,
      authStore: config.authStore,
      dio: _dio,
    );

    // Initialize cloud functions handler
    functions = CloudFunction(
      config.projectId ?? '',
      () => auth.getToken() ?? '',
    );

    // Initialize realtime helpers
    realtime = RealtimeHelpers(apiKey: apiKey ?? '', baseURL: baseURL);

    // Add interceptors for auth and API key
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (apiKey != null) {
            options.headers['x-api-key'] = apiKey;
          }
          final token = auth.getToken();
          if (token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
      ),
    );
  }

  // ============================================================================
  // DEPRECATED AUTH METHODS - Use db.auth.* instead
  // ============================================================================

  /// @deprecated Use `db.auth.getToken()` instead
  @Deprecated('Use db.auth.getToken() instead')
  String? getToken() => auth.getToken();

  /// @deprecated Use `db.auth.getUser()` instead
  @Deprecated('Use db.auth.getUser() instead')
  AppUser? get user => auth.getUser();

  /// @deprecated Use `db.auth.setToken()` instead
  @Deprecated('Use db.auth.setToken() instead')
  Future<void> setToken(String token) => auth.setToken(token);

  /// @deprecated Use `db.auth.initAuth()` instead
  @Deprecated('Use db.auth.initAuth() instead')
  Future<void> initAuth() => auth.initAuth();

  /// @deprecated Use `db.auth.login()` instead
  @Deprecated('Use db.auth.login() instead')
  Future<void> login(String email, String password) =>
      auth.login(email, password);

  /// @deprecated Use `db.auth.register()` instead
  @Deprecated('Use db.auth.register() instead')
  Future<void> register(
    String email,
    String password, {
    Map<String, dynamic>? data,
  }) => auth.register(email, password, data: data);

  /// @deprecated Use `db.auth.registerWithFiles()` instead
  @Deprecated('Use db.auth.registerWithFiles() instead')
  Future<AppUser> registerWithFiles(
    String email,
    String password, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? files,
  }) => auth.registerWithFiles(email, password, data: data, files: files);

  /// @deprecated Use `db.auth.loginWithGoogle()` instead
  @Deprecated('Use db.auth.loginWithGoogle() instead')
  Future<AppUser> loginWithGoogle(
    String idToken, {
    AuthPlatform platform = AuthPlatform.web,
  }) => auth.loginWithGoogle(idToken, platform: platform);

  /// @deprecated Use `db.auth.logout()` instead
  @Deprecated('Use db.auth.logout() instead')
  void logout() => auth.logout();

  /// @deprecated Use `db.auth.isAuthenticated()` instead
  @Deprecated('Use db.auth.isAuthenticated() instead')
  bool isAuthenticated() => auth.isAuthenticated();

  /// @deprecated Use `db.auth.getCurrentUser()` instead
  @Deprecated('Use db.auth.getCurrentUser() instead')
  Future<AppUser> getCurrentUser() => auth.getCurrentUser();

  /// @deprecated Use `db.auth.updateUser()` instead
  @Deprecated('Use db.auth.updateUser() instead')
  Future<AppUser> updateUser({
    Map<String, dynamic>? data,
    String? email,
    String? password,
  }) => auth.updateUser(data: data, email: email, password: password);

  /// @deprecated Use `db.auth.updateUserWithFiles()` instead
  @Deprecated('Use db.auth.updateUserWithFiles() instead')
  Future<AppUser> updateUserWithFiles({
    Map<String, dynamic>? data,
    String? email,
    String? password,
    Map<String, dynamic>? files,
  }) => auth.updateUserWithFiles(
    data: data,
    email: email,
    password: password,
    files: files,
  );

  /// @deprecated Use `db.auth.hasRole()` instead
  @Deprecated('Use db.auth.hasRole() instead')
  bool hasRole(String role) => auth.hasRole(role);

  /// @deprecated Use `db.auth.listUsers()` instead
  @Deprecated('Use db.auth.listUsers() instead')
  Future<AppUserList> listUsers({QueryBuilder? queryBuilder}) =>
      auth.listUsers(queryBuilder: queryBuilder);

  /// @deprecated Use `db.auth.getUserById()` instead
  @Deprecated('Use db.auth.getUserById() instead')
  Future<AppUser> getUserById(String userId) => auth.getUserById(userId);

  // ============================================================================
  // INTERNAL REQUEST HELPER
  // ============================================================================

  Future<T> _request<T>(
    String method,
    String path, {
    dynamic body,
    bool useDataKey = true,
  }) async {
    final data = useDataKey ? {'data': body} : body;
    final url = '$baseURL$path';

    try {
      Response response;

      switch (method.toUpperCase()) {
        case 'GET':
          response = await _dio.get(path);
          break;
        case 'POST':
          response = await _dio.post(path, data: body != null ? data : null);
          break;
        case 'PATCH':
          response = await _dio.patch(path, data: body != null ? data : null);
          break;
        case 'DELETE':
          response = await _dio.delete(path);
          break;
        default:
          throw Exception('Unsupported HTTP method: $method');
      }

      return response.data as T;
    } on DioException catch (e) {
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        throw TimeoutError(url: url, method: method);
      }
      final statusCode = e.response?.statusCode ?? 0;
      throw createHttpError(
        statusCode: statusCode,
        url: url,
        method: method,
        detail: e.response?.data ?? e.message,
        suggestion: _getErrorSuggestion(statusCode, method),
      );
    }
  }

  String _getErrorSuggestion(int status, String method) {
    switch (status) {
      case 401:
        return 'Check if your API key is valid and properly set';
      case 403:
        return 'You don\'t have permission to perform this action. Verify your access rights';
      case 404:
        return 'The requested resource was not found. Verify the path and ID are correct';
      case 405:
        return 'The $method method is not allowed for this endpoint. Check the API documentation for supported methods';
      case 422:
        return 'Request body is invalid. Check the fields you are sending';
      case 429:
        return 'You\'ve exceeded the rate limit. Please wait before making more requests';
      default:
        if (status >= 500) return 'Server error. Try again later';
        return 'Check the API documentation and verify your request format';
    }
  }

  // ============================================================================
  // FILE UPLOAD HELPER
  // ============================================================================

  /// Upload a file from a file path
  Future<String> uploadFileFromPath({
    required String filepath,
    String? fileName,
  }) async {
    final formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(filepath, filename: fileName),
    });
    final response = await _request(
      'POST',
      "/collections/file",
      body: formData,
    );

    return response['url'];
  }

  // ============================================================================
  // COLLECTIONS MANAGEMENT
  // ============================================================================

  /// Create a new collection
  Future<Collection> createCollection(String name) async {
    final response = await _request<Map<String, dynamic>>(
      'POST',
      '/collections/',
      body: {'name': name},
      useDataKey: false,
    );
    return Collection.fromJson(response);
  }

  /// List all collections
  Future<List<Collection>> listCollections() async {
    final response = await _request<List<dynamic>>('GET', '/collections/');
    return response.map((json) => Collection.fromJson(json)).toList();
  }

  /// Get a specific collection by name or ID
  Future<Collection> getCollection(String nameOrId) async {
    final response = await _request<Map<String, dynamic>>(
      'GET',
      '/collections/$nameOrId',
    );
    return Collection.fromJson(response);
  }

  /// Update a collection's name
  Future<Collection> updateCollection(String nameOrId, String newName) async {
    final response = await _request<Map<String, dynamic>>(
      'PATCH',
      '/collections/$nameOrId',
      body: {'name': newName},
      useDataKey: false,
    );
    return Collection.fromJson(response);
  }

  /// Delete a collection (WARNING: This deletes all documents!)
  Future<Map<String, bool>> deleteCollection(String nameOrId) async {
    return await _request<Map<String, bool>>(
      'DELETE',
      '/collections/$nameOrId',
    );
  }

  // ============================================================================
  // DOCUMENTS CRUD
  // ============================================================================

  /// Get a single document by ID
  Future<Document<T>> getDocument<T>(
    String collection,
    String docId, {
    List<String>? populate,
    T Function(Map<String, dynamic>)? converter,
  }) async {
    String path = '/collections/$collection/documents/$docId';

    if (populate != null && populate.isNotEmpty) {
      final populateParams = populate.map((p) => 'populate=$p').join('&');
      path = '$path?$populateParams';
    }

    final response = await _request<Map<String, dynamic>>('GET', path);
    final doc = Document<Map<String, dynamic>>.fromJson(response);

    final finalConverter = converter ?? CocobaseConverters.get<T>();

    if (finalConverter == null) {
      return Document<T>(
        id: doc.id,
        collection: doc.collection,
        data: doc.data as T,
        createdAt: doc.createdAt,
        updatedAt: doc.updatedAt,
      );
    }

    return Document<T>(
      id: doc.id,
      collection: doc.collection,
      data: finalConverter(doc.data),
      createdAt: doc.createdAt,
      updatedAt: doc.updatedAt,
    );
  }

  /// Create a new document
  Future<Document<T>> createDocument<T>(String collection, T data) async {
    final response = await _request<Map<String, dynamic>>(
      'POST',
      '/collections/documents?collection=$collection',
      body: data,
    );
    return Document<T>.fromJson(response);
  }

  /// Create a document with file uploads
  Future<Document<T>> createDocumentWithFiles<T>(
    String collection,
    T data,
    Map<String, dynamic> files,
  ) async {
    final formData = FormData();

    // Add JSON data
    formData.fields.add(MapEntry('data', jsonEncode(data)));

    // Add files
    for (final entry in files.entries) {
      final fieldName = entry.key;
      final fileValue = entry.value;

      if (fileValue is List) {
        for (final file in fileValue) {
          if (file is MultipartFile) {
            formData.files.add(MapEntry(fieldName, file));
          }
        }
      } else if (fileValue is MultipartFile) {
        formData.files.add(MapEntry(fieldName, fileValue));
      }
    }

    final response = await _dio.post(
      '/collections/documents?collection=$collection',
      data: formData,
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('File upload failed: ${response.data}');
    }

    return Document<T>.fromJson(response.data);
  }

  /// Update an existing document
  Future<Document<T>> updateDocument<T>(
    String collection,
    String docId,
    Map<String, dynamic> data,
  ) async {
    final response = await _request<Map<String, dynamic>>(
      'PATCH',
      '/collections/$collection/documents/$docId',
      body: data,
    );
    return Document<T>.fromJson(response);
  }

  /// Update a document with file uploads
  Future<Document<T>> updateDocumentWithFiles<T>(
    String collection,
    String docId, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? files,
  }) async {
    final formData = FormData();

    // Add data if provided
    if (data != null) {
      formData.fields.add(MapEntry('data', jsonEncode(data)));
    }

    // Add files if provided
    if (files != null) {
      for (final entry in files.entries) {
        final fieldName = entry.key;
        final fileValue = entry.value;

        if (fileValue is List) {
          for (final file in fileValue) {
            if (file is MultipartFile) {
              formData.files.add(MapEntry(fieldName, file));
            }
          }
        } else if (fileValue is MultipartFile) {
          formData.files.add(MapEntry(fieldName, fileValue));
        }
      }
    }

    final response = await _dio.patch(
      '/collections/$collection/documents/$docId',
      data: formData,
    );

    if (response.statusCode != 200) {
      throw Exception('File upload failed: ${response.data}');
    }

    return Document<T>.fromJson(response.data);
  }

  /// Delete a document
  Future<Map<String, bool>> deleteDocument(
    String collection,
    String docId,
  ) async {
    return await _request<Map<String, bool>>(
      'DELETE',
      '/collections/$collection/documents/$docId',
    );
  }

  /// List documents with filtering and pagination
  Future<List<Document<T>>> listDocuments<T>(
    String collection, {
    QueryBuilder? queryBuilder,
    Map<String, dynamic>? filters,
    T Function(Map<String, dynamic>)? converter,
  }) async {
    final finalBuilder = filters != null
        ? QueryBuilder().whereAll(filters)
        : queryBuilder;

    final queryStr = finalBuilder?.build() ?? '';

    final path =
        '/collections/$collection/documents'
        '${queryStr.isNotEmpty ? '?$queryStr' : ''}';

    final response = await _request<List<dynamic>>('GET', path);

    return response.map((json) {
      final doc = Document<Map<String, dynamic>>.fromJson(json);
      final finalConverter = converter ?? CocobaseConverters.get<T>();

      if (finalConverter == null) {
        return Document<T>(
          id: doc.id,
          collection: doc.collection,
          data: doc.data as T,
          createdAt: doc.createdAt,
          updatedAt: doc.updatedAt,
        );
      }

      return Document<T>(
        id: doc.id,
        collection: doc.collection,
        data: finalConverter(doc.data),
        createdAt: doc.createdAt,
        updatedAt: doc.updatedAt,
      );
    }).toList();
  }

  // ============================================================================
  // BATCH OPERATIONS
  // ============================================================================

  /// Batch create multiple documents
  Future<List<Document<T>>> createDocuments<T>(
    String collection,
    List<Map<String, dynamic>> documents,
  ) async {
    final response = await _request<List<dynamic>>(
      'POST',
      '/collections/$collection/batch/documents/create',
      body: {'documents': documents},
      useDataKey: false,
    );
    return response.map((json) => Document<T>.fromJson(json)).toList();
  }

  /// Batch update multiple documents
  Future<List<Document<T>>> updateDocuments<T>(
    String collection,
    Map<String, Map<String, dynamic>> updates,
  ) async {
    final response = await _request<List<dynamic>>(
      'POST',
      '/collections/$collection/batch/documents/update',
      body: {'updates': updates},
      useDataKey: false,
    );
    return response.map((json) => Document<T>.fromJson(json)).toList();
  }

  /// Batch delete multiple documents
  Future<Map<String, dynamic>> deleteDocuments(
    String collection,
    List<String> docIds,
  ) async {
    return await _request<Map<String, dynamic>>(
      'POST',
      '/collections/$collection/batch/documents/delete',
      body: {'document_ids': docIds},
      useDataKey: false,
    );
  }

  // ============================================================================
  // ADVANCED QUERY FEATURES
  // ============================================================================

  /// Count documents matching filters
  Future<CountResponse> countDocuments(
    String collection, {
    QueryBuilder? queryBuilder,
    Map<String, dynamic>? filters,
  }) async {
    final finalBuilder = filters != null
        ? QueryBuilder().whereAll(filters)
        : queryBuilder;

    final queryStr = finalBuilder?.build() ?? '';

    final path =
        '/collections/$collection/query/documents/count'
        '${queryStr.isNotEmpty ? '?$queryStr' : ''}';

    final response = await _request<Map<String, dynamic>>('GET', path);
    return CountResponse.fromJson(response);
  }

  /// Aggregate documents (sum, avg, min, max)
  ///
  /// Example 1: Sum with filters map
  /// ```dart
  /// final result = await db.aggregateDocuments("books",
  ///   field: 'price',
  ///   operation: AggregateOperation.sum,
  ///   filters: {'status': 'published'});
  /// print(result.value);  // Total price
  /// ```
  ///
  /// Example 2: Average with QueryBuilder
  /// ```dart
  /// final result = await db.aggregateDocuments("books",
  ///   field: 'rating',
  ///   operation: AggregateOperation.avg,
  ///   queryBuilder: QueryBuilder().whereGreaterThan('votes', 10));
  /// ```
  Future<AggregateResponse> aggregateDocuments(
    String collection, {
    required String field,
    required AggregateOperation operation,
    QueryBuilder? queryBuilder,
    Map<String, dynamic>? filters,
  }) async {
    final finalBuilder = filters != null
        ? QueryBuilder().whereAll(filters)
        : queryBuilder;

    String queryStr = 'field=$field&operation=${operation.value}';

    if (finalBuilder != null) {
      final builderQuery = finalBuilder.build();
      if (builderQuery.isNotEmpty) {
        queryStr = '$queryStr&$builderQuery';
      }
    }

    final path = '/collections/$collection/query/documents/aggregate?$queryStr';
    final response = await _request<Map<String, dynamic>>('GET', path);
    return AggregateResponse.fromJson(response);
  }

  /// Group documents by field value
  Future<GroupByResponse> groupByField(
    String collection, {
    required String field,
    QueryBuilder? queryBuilder,
    Map<String, dynamic>? filters,
  }) async {
    final finalBuilder = filters != null
        ? QueryBuilder().whereAll(filters)
        : queryBuilder;

    String queryStr = 'field=$field';

    if (finalBuilder != null) {
      final builderQuery = finalBuilder.build();
      if (builderQuery.isNotEmpty) {
        queryStr = '$queryStr&$builderQuery';
      }
    }

    final path = '/collections/$collection/query/documents/group-by?$queryStr';
    final response = await _request<List<dynamic>>('GET', path);
    return GroupByResponse.fromJson(response);
  }

  /// Get collection schema
  Future<SchemaResponse> getCollectionSchema(String collection) async {
    final response = await _request<Map<String, dynamic>>(
      'GET',
      '/collections/$collection/query/schema',
    );
    return SchemaResponse.fromJson(response);
  }

  /// Export collection data
  ///
  /// Example:
  /// ```dart
  /// // Export as JSON
  /// final data = await db.exportCollection("books",
  ///   format: ExportFormat.json);
  ///
  /// // Export as CSV with populated relationships
  /// final csv = await db.exportCollection("books",
  ///   format: ExportFormat.csv,
  ///   populate: ['author', 'publisher']);
  /// ```
  Future<dynamic> exportCollection(
    String collection, {
    ExportFormat format = ExportFormat.json,
    List<String>? populate,
  }) async {
    String queryStr = 'format=${format.value}';

    if (populate != null && populate.isNotEmpty) {
      final populateParams = populate.map((p) => 'populate=$p').join('&');
      queryStr = '$queryStr&$populateParams';
    }

    final path = '/collections/$collection/export?$queryStr';
    final response = await _request('GET', path);
    return response;
  }

  // ============================================================================
  // LIVE QUERIES — onSnapshot
  // ============================================================================

  /// Subscribe to a collection and receive live updates.
  ///
  /// Fires immediately with the current data, then again whenever a document
  /// is created, updated, or deleted. Returns a cancel function — call it
  /// to stop listening and close the WebSocket.
  ///
  /// Example (Flutter widget):
  /// ```dart
  /// late VoidCallback _unsub;
  ///
  /// @override
  /// void initState() {
  ///   super.initState();
  ///   _unsub = db.onSnapshot<Post>(
  ///     'posts',
  ///     queryBuilder: QueryBuilder().orderByDesc('created_at').limit(20),
  ///     onData: (posts) => setState(() => _posts = posts),
  ///     converter: Post.fromJson,
  ///   );
  /// }
  ///
  /// @override
  /// void dispose() {
  ///   _unsub();
  ///   super.dispose();
  /// }
  /// ```
  VoidCallback onSnapshot<T>(
    String collection, {
    QueryBuilder? queryBuilder,
    Map<String, dynamic>? filters,
    T Function(Map<String, dynamic>)? converter,
    required void Function(List<Document<T>> docs) onData,
    void Function(CocobaseError error)? onError,
  }) {
    Future<void> refresh() async {
      try {
        final docs = await listDocuments<T>(
          collection,
          queryBuilder: queryBuilder,
          filters: filters,
          converter: converter,
        );
        onData(docs);
      } on CocobaseError catch (e) {
        onError?.call(e);
      }
    }

    // Fire immediately
    refresh();

    // Watch for changes via WebSocket
    final watcher = realtime.collection(collection);
    watcher.onCreate((_) => refresh());
    watcher.onUpdate((_) => refresh());
    watcher.onDelete((_) => refresh());
    watcher.connect();

    return () => watcher.disconnect();
  }

  // ============================================================================
  // PAGINATION HELPER
  // ============================================================================

  /// Create a stateful paginator for a collection.
  ///
  /// Tracks page position and fetches pages on demand.
  ///
  /// Example:
  /// ```dart
  /// final pager = db.paginate<Post>('posts',
  ///   queryBuilder: QueryBuilder().orderByDesc('created_at'),
  ///   pageSize: 20,
  ///   converter: Post.fromJson,
  /// );
  ///
  /// // First page
  /// final page = await pager.nextPage();
  /// print(page.data);     // List<Document<Post>>
  /// print(page.hasMore);  // true/false
  ///
  /// // Next page
  /// final page2 = await pager.nextPage();
  ///
  /// // Go back
  /// await pager.prevPage();
  ///
  /// // Jump
  /// await pager.goToPage(3);
  ///
  /// // Reset
  /// pager.reset();
  /// ```
  Paginator<T> paginate<T>(
    String collection, {
    QueryBuilder? queryBuilder,
    Map<String, dynamic>? filters,
    T Function(Map<String, dynamic>)? converter,
    int pageSize = 20,
  }) {
    return Paginator<T>(
      fetchPage: (offset) => listDocuments<T>(
        collection,
        queryBuilder: (queryBuilder ?? QueryBuilder())
            .limit(pageSize + 1)
            .offset(offset),
        filters: filters,
        converter: converter,
      ),
      pageSize: pageSize,
    );
  }
}

// ============================================================================
// PAGINATOR
// ============================================================================

/// A page of results returned by [Paginator].
class Page<T> {
  final List<Document<T>> data;
  final bool hasMore;
  final int page;
  final int pageSize;
  final int offset;

  const Page({
    required this.data,
    required this.hasMore,
    required this.page,
    required this.pageSize,
    required this.offset,
  });
}

/// Stateful paginator returned by [Cocobase.paginate].
class Paginator<T> {
  final Future<List<Document<T>>> Function(int offset) _fetchPage;
  final int pageSize;

  int _currentPage = -1;
  bool _hasMore = true;

  Paginator({
    required Future<List<Document<T>>> Function(int offset) fetchPage,
    required this.pageSize,
  }) : _fetchPage = fetchPage;

  /// Whether the last fetched page has more after it.
  bool get hasMore => _hasMore;

  /// Current 0-based page index. -1 before first fetch.
  int get currentPage => _currentPage;

  Future<Page<T>> _fetch(int pageIndex) async {
    final offset = pageIndex * pageSize;
    final raw = await _fetchPage(offset);
    _hasMore = raw.length > pageSize;
    final data = _hasMore ? raw.sublist(0, pageSize) : raw;
    _currentPage = pageIndex;
    return Page<T>(
      data: data,
      hasMore: _hasMore,
      page: pageIndex,
      pageSize: pageSize,
      offset: offset,
    );
  }

  /// Fetch the next page.
  Future<Page<T>> nextPage() => _fetch(_currentPage + 1);

  /// Fetch the previous page. Clamps to page 0.
  Future<Page<T>> prevPage() => _fetch(_currentPage > 0 ? _currentPage - 1 : 0);

  /// Jump to an arbitrary 0-based page index.
  Future<Page<T>> goToPage(int pageIndex) => _fetch(pageIndex);

  /// Reset position without fetching.
  void reset() {
    _currentPage = -1;
    _hasMore = true;
  }
}

/// Helper class for realtime WebSocket connections
///
/// Example:
/// ```dart
/// // Watch a collection
/// final watcher = db.realtime.collection('books');
/// watcher.onCreate((data) => print('New book: $data'));
/// watcher.connect();
///
/// // Project broadcast
/// final broadcast = db.realtime.broadcast(userId: 'user-123');
/// broadcast.onMessage((data) => print('Message: $data'));
/// broadcast.connect();
///
/// // Room chat
/// final room = db.realtime.room('room-123', userId: 'user-123');
/// room.on('message', (data) => print('Chat: $data'));
/// room.create(roomTitle: 'My Room');
/// ```
class RealtimeHelpers {
  final String apiKey;
  final String baseURL;

  RealtimeHelpers({required this.apiKey, required this.baseURL});

  /// Create a collection watcher
  CollectionWatcher collection(
    String collectionName, {
    Map<String, dynamic>? filters,
  }) {
    return CollectionWatcher(
      collectionName,
      apiKey,
      filters: filters,
      baseURL: baseURL,
    );
  }

  /// Create a project broadcast
  ProjectBroadcast broadcast({String? userId, String? userName}) {
    return ProjectBroadcast(
      apiKey,
      userId: userId,
      userName: userName,
      baseURL: baseURL,
    );
  }

  /// Create a room chat
  RoomChat room(String roomId, {String? userId, String? userName}) {
    return RoomChat(
      roomId,
      apiKey,
      userId: userId,
      userName: userName,
      baseURL: baseURL,
    );
  }

  /// List all available rooms
  Future<List<dynamic>> listAllRooms() {
    return listRooms(apiKey, baseURL: baseURL);
  }
}
