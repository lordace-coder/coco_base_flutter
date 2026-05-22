import 'dart:convert';
import 'package:coco_base_flutter/coco_base_flutter.dart';
import 'package:coco_base_flutter/errors.dart';
import 'package:dio/dio.dart';
import 'package:coco_base_flutter/models.dart';
import 'package:coco_base_flutter/query.dart';
import 'package:coco_base_flutter/enums.dart';

/// Callback type definitions for authentication events
typedef OnLoginCallback = void Function(AppUser user, String token);
typedef OnLogoutCallback = void Function();
typedef OnRegisterCallback = void Function(AppUser user, String token);
typedef OnUserUpdateCallback = void Function(AppUser user);
typedef OnTokenChangeCallback = void Function(String? token);
typedef OnAuthStateChangeCallback = void Function(AppUser? user, String? token);

/// Authentication callbacks container
class AuthCallbacks {
  final OnLoginCallback? onLogin;
  final OnLogoutCallback? onLogout;
  final OnRegisterCallback? onRegister;
  final OnUserUpdateCallback? onUserUpdate;
  final OnTokenChangeCallback? onTokenChange;
  final OnAuthStateChangeCallback? onAuthStateChange;

  AuthCallbacks({
    this.onLogin,
    this.onLogout,
    this.onRegister,
    this.onUserUpdate,
    this.onTokenChange,
    this.onAuthStateChange,
  });

  /// Merge with another AuthCallbacks object
  AuthCallbacks merge(AuthCallbacks other) {
    return AuthCallbacks(
      onLogin: other.onLogin ?? onLogin,
      onLogout: other.onLogout ?? onLogout,
      onRegister: other.onRegister ?? onRegister,
      onUserUpdate: other.onUserUpdate ?? onUserUpdate,
      onTokenChange: other.onTokenChange ?? onTokenChange,
      onAuthStateChange: other.onAuthStateChange ?? onAuthStateChange,
    );
  }
}

/// Authentication handler for Cocobase client.
///
/// Provides methods for user authentication, registration, and user management.
/// This class handles all authentication-related operations and maintains user session state.
///
/// Example:
/// ```dart
/// final db = Cocobase(CocobaseConfig(apiKey: 'your-key'));
/// await db.auth.login('user@example.com', 'password');
/// ```
class AuthHandler {
  final String baseURL;
  final String? apiKey;
  final AuthStore? authStore;
  final Dio _dio;

  String? _token;
  AppUser? _user;
  AuthCallbacks _callbacks = AuthCallbacks();
  final _authStateListeners =
      <void Function(AppUser? user, String? token)>[];

  AuthHandler({
    required this.baseURL,
    required this.apiKey,
    required this.authStore,
    required Dio dio,
  }) : _dio = dio;

  /// Register callbacks for authentication events.
  /// This allows your application to respond to auth state changes in a framework-agnostic way.
  ///
  /// Example:
  /// ```dart
  /// // Flutter example with Provider/Riverpod
  /// db.auth.onAuthEvent(AuthCallbacks(
  ///   onLogin: (user, token) {
  ///     ref.read(userProvider.notifier).state = user;
  ///     ref.read(authProvider.notifier).state = true;
  ///   },
  ///   onLogout: () {
  ///     ref.read(userProvider.notifier).state = null;
  ///     ref.read(authProvider.notifier).state = false;
  ///   },
  ///   onUserUpdate: (user) {
  ///     ref.read(userProvider.notifier).state = user;
  ///   }
  /// ));
  ///
  /// // GetX example
  /// db.auth.onAuthEvent(AuthCallbacks(
  ///   onLogin: (user, token) {
  ///     Get.find<AuthController>().setUser(user);
  ///     Get.find<AuthController>().setToken(token);
  ///   },
  ///   onLogout: () {
  ///     Get.find<AuthController>().clearAuth();
  ///   }
  /// ));
  /// ```
  void onAuthEvent(AuthCallbacks callbacks) {
    _callbacks = _callbacks.merge(callbacks);
  }

  /// Remove all registered callbacks
  void clearAuthCallbacks() {
    _callbacks = AuthCallbacks();
  }

  /// Subscribe to auth state changes.
  ///
  /// Fires whenever the user logs in, logs out, or [initAuth] completes.
  /// Returns an unsubscribe function — call it to stop listening.
  ///
  /// ```dart
  /// final unsub = db.auth.onAuthStateChange((user, token) {
  ///   if (user != null) showHome();
  ///   else showLogin();
  /// });
  ///
  /// // cleanup
  /// unsub();
  /// ```
  VoidCallback onAuthStateChange(
    void Function(AppUser? user, String? token) callback,
  ) {
    _authStateListeners.add(callback);
    return () => _authStateListeners.remove(callback);
  }

  void _fireAuthStateChange() {
    _callbacks.onAuthStateChange?.call(_user, _token);
    for (final cb in List.of(_authStateListeners)) {
      cb(_user, _token);
    }
  }

  /// Get the current authentication token
  String? getToken() => _token;

  /// Get the current user object
  AppUser? getUser() => _user;

  /// Set the authentication token and store it
  Future<void> setToken(String token) async {
    _token = token;
    await authStore?.setToken(token);
    _callbacks.onTokenChange?.call(token);
  }

  /// Update the current user object
  Future<void> setUser(AppUser user) async {
    _user = user;
    // Store user as JSON string
    await authStore?.setToken(jsonEncode(user.toJson()));
  }

  /// Make an authenticated request to the API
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

  /// Provide error suggestions based on HTTP status codes
  String _getErrorSuggestion(int status, String method) {
    switch (status) {
      case 401:
        return 'Check if your API key is valid and properly set';
      case 403:
        return "You don't have permission to perform this action. Verify your access rights";
      case 404:
        return 'The requested resource was not found. Verify the path and ID are correct';
      case 405:
        return 'The $method method is not allowed for this endpoint. Check the API documentation for supported methods';
      case 422:
        return 'Request body is invalid. Check the fields you are sending';
      case 429:
        return "You've exceeded the rate limit. Please wait before making more requests";
      default:
        if (status >= 500) return 'Server error. Try again later';
        return 'Check the API documentation and verify your request format';
    }
  }

  /// Initialize authentication by restoring the session from storage.
  ///
  /// Returns `true` if authenticated. Safe to call on every app start —
  /// it will not log the user out on network errors or server downtime,
  /// only on explicit auth rejections (401/403).
  ///
  /// Example:
  /// ```dart
  /// final isAuthenticated = await db.auth.initAuth();
  /// if (isAuthenticated) {
  ///   print('Logged in as: ${db.auth.getUser()?.email}');
  /// }
  /// ```
  Future<bool> initAuth() async {
    final token = await authStore?.getToken();

    if (token == null || token.isEmpty) {
      _token = null;
      _user = null;
      _fireAuthStateChange();
      return false;
    }

    _token = token;

    try {
      await getCurrentUser();
    } catch (e) {
      // Only revoke the session when the server explicitly rejects the token.
      // Network errors, timeouts, and 5xx do NOT mean the token is invalid.
      if (e is UnauthorizedError || e is ForbiddenError) {
        _token = null;
        _user = null;
        await authStore?.setToken('');
        _fireAuthStateChange();
        return false;
      }
      // For all other errors (network, timeout, 5xx): keep token, user may be
      // null until the next successful getCurrentUser() call.
    }

    _fireAuthStateChange();
    return _token != null;
  }

  /// Authenticate a user with email and password
  ///
  /// Example:
  /// ```dart
  /// await db.auth.login('user@example.com', 'password123');
  /// print('Logged in as: ${db.auth.getUser()?.email}');
  /// ```
  Future<void> login(String email, String password) async {
    final response = await _request<Map<String, dynamic>>(
      'POST',
      '/auth-collections/login',
      body: {'email': email, 'password': password},
      useDataKey: false,
    );

    final tokenResponse = TokenResponse.fromJson(response);
    _token = tokenResponse.accessToken;
    await setToken(_token!);

    if (response['user'] != null) {
      _user = AppUser.fromJson(response['user']);
      await setUser(_user!);
    } else {
      await getCurrentUser();
    }

    // Trigger login callback
    if (_user != null) {
      _callbacks.onLogin?.call(_user!, _token!);
    }
  }

  /// Register a new user with email, password, and optional additional data
  ///
  /// Example:
  /// ```dart
  /// await db.auth.register('user@example.com', 'password123', {
  ///   'username': 'johndoe',
  ///   'fullName': 'John Doe'
  /// });
  /// ```
  Future<void> register(
    String email,
    String password, {
    Map<String, dynamic>? data,
  }) async {
    final response = await _request<Map<String, dynamic>>(
      'POST',
      '/auth-collections/signup',
      body: {'email': email, 'password': password, 'data': data},
      useDataKey: false,
    );

    final tokenResponse = TokenResponse.fromJson(response);
    _token = tokenResponse.accessToken;
    await setToken(_token!);

    if (response['user'] != null) {
      _user = AppUser.fromJson(response['user']);
      await setUser(_user!);
    } else {
      await getCurrentUser();
    }

    // Trigger register callback
    if (_user != null) {
      _callbacks.onRegister?.call(_user!, _token!);
    }
  }

  /// Authenticate a user using Google Sign-In with ID token
  ///
  /// This method verifies the Google ID token and either creates a new user
  /// or logs in an existing user who registered with Google OAuth.
  ///
  /// Throws:
  /// - [Exception] If Google Sign-In is not enabled in project settings
  /// - [Exception] If the Google ID token is invalid or expired
  /// - [Exception] If email is already registered with password authentication
  ///
  /// Example:
  /// ```dart
  /// // Mobile - After getting ID token from Google Sign-In SDK
  /// final user = await db.auth.loginWithGoogle(idToken, AuthPlatform.mobile);
  /// print('Logged in: ${user.email}');
  /// ```
  Future<AppUser> loginWithGoogle(
    String idToken, {
    AuthPlatform platform = AuthPlatform.web,
  }) async {
    final response = await _request<Map<String, dynamic>>(
      'POST',
      '/auth-collections/google-verify',
      body: {'id_token': idToken, 'platform': platform.value},
      useDataKey: false,
    );

    _token = response['access_token'];
    await setToken(_token!);

    _user = AppUser.fromJson(response['user']);
    await setUser(_user!);

    // Trigger login callback
    _callbacks.onLogin?.call(_user!, _token!);

    return _user!;
  }

  /// Authenticate a user using GitHub OAuth with authorization code
  ///
  /// This method exchanges the GitHub authorization code for a user session.
  /// It creates a new user or logs in an existing user who registered with GitHub OAuth.
  ///
  /// Throws:
  /// - [Exception] If GitHub Sign-In is not enabled in project settings
  /// - [Exception] If the GitHub authorization code is invalid or expired
  /// - [Exception] If email is already registered with password authentication
  ///
  /// Example:
  /// ```dart
  /// // After GitHub OAuth callback
  /// final code = Uri.parse(callbackUrl).queryParameters['code'];
  /// if (code != null) {
  ///   final user = await db.auth.loginWithGithub(
  ///     code,
  ///     'http://localhost:3000/auth/github/callback',
  ///     AuthPlatform.web
  ///   );
  ///   print('Logged in: ${user.email}');
  /// }
  /// ```
  Future<AppUser> loginWithGithub(
    String code,
    String redirectUri, {
    AuthPlatform platform = AuthPlatform.web,
  }) async {
    final response = await _request<Map<String, dynamic>>(
      'POST',
      '/auth-collections/github-verify',
      body: {
        'code': code,
        'redirect_uri': redirectUri,
        'platform': platform.value,
      },
      useDataKey: false,
    );

    _token = response['access_token'];
    await setToken(_token!);

    _user = AppUser.fromJson(response['user']);
    await setUser(_user!);

    // Trigger login callback
    _callbacks.onLogin?.call(_user!, _token!);

    return _user!;
  }

  /// Register with file uploads (avatar, cover photo, etc.)
  ///
  /// Example:
  /// ```dart
  /// // Register with avatar
  /// final avatarFile = await MultipartFile.fromFile('path/to/avatar.jpg');
  /// await db.auth.registerWithFiles(
  ///   'john@example.com',
  ///   'password123',
  ///   data: {'username': 'johndoe', 'full_name': 'John Doe'},
  ///   files: {'avatar': avatarFile}
  /// );
  ///
  /// // Register with multiple files
  /// await db.auth.registerWithFiles(
  ///   'john@example.com',
  ///   'password123',
  ///   data: {'username': 'johndoe'},
  ///   files: {
  ///     'avatar': avatarFile,
  ///     'cover_photo': coverFile
  ///   }
  /// );
  /// ```
  Future<AppUser> registerWithFiles(
    String email,
    String password, {
    Map<String, dynamic>? data,
    Map<String, dynamic>? files,
  }) async {
    final formData = FormData();

    // Add JSON data
    formData.fields.add(
      MapEntry(
        'data',
        jsonEncode({'email': email, 'password': password, 'data': data}),
      ),
    );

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

    final response = await _dio.post(
      '/auth-collections/signup',
      data: formData,
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Registration failed: ${response.data}');
    }

    final responseData = response.data as Map<String, dynamic>;
    _token = responseData['access_token'];
    await setToken(_token!);

    _user = AppUser.fromJson(responseData['user']);
    await setUser(_user!);

    // Trigger register callback
    _callbacks.onRegister?.call(_user!, _token!);

    return _user!;
  }

  /// Logout the current user by clearing the token and user data
  ///
  /// Example:
  /// ```dart
  /// db.auth.logout();
  /// print('User logged out');
  /// ```
  Future<void> logout() async {
    _token = null;
    _user = null;
    await authStore?.setToken('');

    _callbacks.onLogout?.call();
    _callbacks.onTokenChange?.call(null);
    _fireAuthStateChange();
  }

  /// Check if a user is currently authenticated
  ///
  /// Example:
  /// ```dart
  /// if (db.auth.isAuthenticated()) {
  ///   print('User is logged in');
  /// }
  /// ```
  bool isAuthenticated() => _token != null && _token!.isNotEmpty;

  /// Fetch the current authenticated user's data from the server
  ///
  /// Example:
  /// ```dart
  /// final user = await db.auth.getCurrentUser();
  /// print('Current user: ${user.email}');
  /// ```
  Future<AppUser> getCurrentUser() async {
    if (_token == null) {
      throw Exception('User is not authenticated');
    }

    final response = await _request<Map<String, dynamic>>(
      'GET',
      '/auth-collections/user',
    );

    if (response.isEmpty) {
      throw Exception('Failed to fetch current user');
    }

    _user = AppUser.fromJson(response);
    await setUser(_user!);
    return _user!;
  }

  /// Update the current user's profile data
  ///
  /// Example:
  /// ```dart
  /// await db.auth.updateUser(
  ///   data: {
  ///     'bio': 'Updated bio',
  ///     'website': 'https://example.com'
  ///   }
  /// );
  /// ```
  Future<AppUser> updateUser({
    Map<String, dynamic>? data,
    String? email,
    String? password,
  }) async {
    if (_token == null) {
      throw Exception('User is not authenticated');
    }

    // Build request body by excluding null values
    final Map<String, dynamic> body = {};
    if (data != null) {
      final currentData = _user?.data ?? {};
      body['data'] = {...currentData, ...data};
    }
    if (email != null) body['email'] = email;
    if (password != null) body['password'] = password;

    final response = await _request<Map<String, dynamic>>(
      'PATCH',
      '/auth-collections/user',
      body: body,
      useDataKey: false,
    );

    _user = AppUser.fromJson(response);
    await setUser(_user!);

    // Trigger user update callback
    _callbacks.onUserUpdate?.call(_user!);

    return _user!;
  }

  /// Update current user with file uploads
  ///
  /// Example:
  /// ```dart
  /// // Update only avatar
  /// final newAvatar = await MultipartFile.fromFile('path/to/new_avatar.jpg');
  /// await db.auth.updateUserWithFiles(
  ///   files: {'avatar': newAvatar}
  /// );
  ///
  /// // Update bio and avatar
  /// await db.auth.updateUserWithFiles(
  ///   data: {'bio': 'Updated bio'},
  ///   files: {'avatar': newAvatar}
  /// );
  ///
  /// // Update multiple fields and files
  /// await db.auth.updateUserWithFiles(
  ///   data: {'username': 'newusername', 'bio': 'New bio'},
  ///   email: 'newemail@example.com',
  ///   files: {
  ///     'avatar': newAvatar,
  ///     'cover_photo': newCover
  ///   }
  /// );
  /// ```
  Future<AppUser> updateUserWithFiles({
    Map<String, dynamic>? data,
    String? email,
    String? password,
    Map<String, dynamic>? files,
  }) async {
    if (_token == null) {
      throw Exception('User is not authenticated');
    }

    final formData = FormData();

    // Build request body by excluding null values
    final Map<String, dynamic> body = {};
    if (data != null) {
      final currentData = _user?.data ?? {};
      body['data'] = {...currentData, ...data};
    }
    if (email != null) body['email'] = email;
    if (password != null) body['password'] = password;

    // Add JSON data if there's any
    if (body.isNotEmpty) {
      formData.fields.add(MapEntry('data', jsonEncode(body)));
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

    final response = await _dio.patch('/auth-collections/user', data: formData);

    if (response.statusCode != 200) {
      throw Exception('User update failed: ${response.data}');
    }

    _user = AppUser.fromJson(response.data);
    await setUser(_user!);

    // Trigger user update callback
    _callbacks.onUserUpdate?.call(_user!);

    return _user!;
  }

  /// Check if the current user has a specific role
  ///
  /// Example:
  /// ```dart
  /// if (db.auth.hasRole('admin')) {
  ///   print('User is an admin');
  /// }
  /// ```
  bool hasRole(String role) {
    if (_user == null) return false;
    final roles = _user!.roles ?? [];
    return roles.contains(role);
  }

  /// List users from the auth collection with optional filtering and pagination
  ///
  /// Example:
  /// ```dart
  /// final users = await db.auth.listUsers(
  ///   queryBuilder: QueryBuilder()
  ///     .where('status', 'active')
  ///     .limit(10)
  /// );
  /// ```
  Future<AppUserList> listUsers({QueryBuilder? queryBuilder}) async {
    final queryStr = queryBuilder?.build() ?? '';
    final path =
        '/auth-collections/users${queryStr.isNotEmpty ? '?$queryStr' : ''}';

    final response = await _request<Map<String, dynamic>>('GET', path);
    return AppUserList.fromJson(response);
  }

  /// Get a user by their ID
  ///
  /// Example:
  /// ```dart
  /// final user = await db.auth.getUserById('user-123');
  /// print('User: ${user.email}');
  /// ```
  Future<AppUser> getUserById(String userId) async {
    final response = await _request<Map<String, dynamic>>(
      'GET',
      '/auth-collections/users/$userId',
    );
    return AppUser.fromJson(response);
  }
}
