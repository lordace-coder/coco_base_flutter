/// Models for CocoBase API responses
library;

/// Base class for auto-convertible models
///
/// Implement this to enable automatic conversion with listDocuments<T>
///
/// Example:
/// ```dart
/// class Book extends CocobaseModel<Book> {
///   final String title;
///   final String content;
///
///   Book({required this.title, required this.content});
///
///   @override
///   factory Book.fromJson(Map<String, dynamic> json) {
///     return Book(
///       title: json['title'],
///       content: json['content'],
///     );
///   }
/// }
///
/// // Now you can use it without specifying converter:
/// final books = await db.listDocuments<Book>("books");
/// ```
abstract class CocobaseModel<T> {
  /// Factory constructor that subclasses must implement
  ///
  /// This allows automatic conversion from JSON without needing
  /// to pass the converter function explicitly
  static T fromJson<T>(Map<String, dynamic> json) {
    throw UnimplementedError(
      'Subclasses of CocobaseModel must implement fromJson',
    );
  }
}

class Collection {
  final String id;
  final String name;
  final DateTime createdAt;

  Collection({required this.id, required this.name, required this.createdAt});

  factory Collection.fromJson(Map<String, dynamic> json) {
    return Collection(
      id: json['id'],
      name: json['name'],
      createdAt: DateTime.parse(json['created_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {'id': id, 'name': name, 'created_at': createdAt.toIso8601String()};
  }
}

/// Registry for automatic model converters
///
/// Register your models so listDocuments<T> can auto-convert without needing
/// to pass the converter function each time.
///
/// Example:
/// ```dart
/// CocobaseConverters.register<Book>(Book.fromJson);
///
/// // Now this works without the converter parameter:
/// final books = await db.listDocuments<Book>("books");
/// ```
class CocobaseConverters {
  static final Map<Type, Function> _converters = {};

  /// Register a converter for a model type
  static void register<T>(T Function(Map<String, dynamic>) converter) {
    _converters[T] = converter;
  }

  /// Get a converter for a model type
  static T Function(Map<String, dynamic>)? get<T>() {
    return _converters[T] as T Function(Map<String, dynamic>)?;
  }

  /// Check if a converter is registered
  static bool hasConverter<T>() {
    return _converters.containsKey(T);
  }

  /// Clear all registered converters
  static void clear() {
    _converters.clear();
  }
}

class Document<T> {
  final String id;
  final Map<String, dynamic> collection; // Can be String or Map
  final T data;
  final DateTime createdAt;
  final DateTime updatedAt;

  Document({
    required this.id,
    required this.collection,
    required this.data,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Document.fromJson(Map<String, dynamic> json) {
    // Handle collection being either a String or a Map
    dynamic collectionValue = json['collection'];

    return Document<T>(
      id: json['id'],
      collection: collectionValue,
      data: json['data'] as T,
      createdAt: DateTime.parse(json['created_at']),
      updatedAt: json['updated_at'] == null
          ? DateTime.parse(json['created_at'])
          : DateTime.parse(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'collection': collection,
      'data': data,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }

  @override
  String toString() {
    return 'Document(id: $id, collection: $collection, data: $data, createdAt: $createdAt, updatedAt: $updatedAt)';
  }
}

class BatchCreateResponse<T> {
  final int created;
  final List<Document<T>> documents;

  BatchCreateResponse({required this.created, required this.documents});

  factory BatchCreateResponse.fromJson(Map<String, dynamic> json) {
    return BatchCreateResponse<T>(
      created: json['created'],
      documents: (json['documents'] as List)
          .map((doc) => Document<T>.fromJson(doc))
          .toList(),
    );
  }
}

class BatchUpdateResponse {
  final int updated;

  BatchUpdateResponse({required this.updated});

  factory BatchUpdateResponse.fromJson(Map<String, dynamic> json) {
    return BatchUpdateResponse(updated: json['updated']);
  }
}

class BatchDeleteResponse {
  final int deleted;

  BatchDeleteResponse({required this.deleted});

  factory BatchDeleteResponse.fromJson(Map<String, dynamic> json) {
    return BatchDeleteResponse(deleted: json['deleted']);
  }
}

class CountResponse {
  final int count;

  CountResponse({required this.count});

  factory CountResponse.fromJson(Map<String, dynamic> json) {
    return CountResponse(count: json['count']);
  }
}

class AggregateResponse {
  final double result;

  AggregateResponse({required this.result});

  factory AggregateResponse.fromJson(Map<String, dynamic> json) {
    return AggregateResponse(result: (json['result'] as num).toDouble());
  }
}

class GroupByItem {
  final dynamic value;
  final int count;

  GroupByItem({required this.value, required this.count});

  factory GroupByItem.fromJson(Map<String, dynamic> json) {
    return GroupByItem(value: json['value'], count: json['count']);
  }

  Map<String, dynamic> toJson() {
    return {'value': value, 'count': count};
  }
}

class GroupByResponse {
  final List<GroupByItem> items;

  GroupByResponse({required this.items});

  factory GroupByResponse.fromJson(List<dynamic> json) {
    return GroupByResponse(
      items: json.map((item) => GroupByItem.fromJson(item)).toList(),
    );
  }
}

class SchemaField {
  final String name;
  final String type;
  final bool nullable;

  SchemaField({required this.name, required this.type, required this.nullable});

  factory SchemaField.fromJson(Map<String, dynamic> json) {
    return SchemaField(
      name: json['name'],
      type: json['type'],
      nullable: json['nullable'],
    );
  }

  Map<String, dynamic> toJson() {
    return {'name': name, 'type': type, 'nullable': nullable};
  }
}

class SchemaResponse {
  final List<SchemaField> fields;

  SchemaResponse({required this.fields});

  factory SchemaResponse.fromJson(Map<String, dynamic> json) {
    return SchemaResponse(
      fields: (json['fields'] as List)
          .map((field) => SchemaField.fromJson(field))
          .toList(),
    );
  }
}

class TokenResponse {
  final String accessToken;
  final String tokenType;

  TokenResponse({required this.accessToken, required this.tokenType});

  factory TokenResponse.fromJson(Map<String, dynamic> json) {
    return TokenResponse(
      accessToken: json['access_token'] ?? json['accessToken'] ?? '',
      tokenType: json['token_type'] ?? json['tokenType'] ?? 'Bearer',
    );
  }
}

class AppUser {
  final String id;
  final String email;
  final Map<String, dynamic> data;
  final List<String>? roles;
  final DateTime createdAt;
  final DateTime updatedAt;

  AppUser({
    required this.id,
    required this.email,
    required this.data,
    this.roles,
    required this.createdAt,
    required this.updatedAt,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: json['id'] as String,
      email: json['email'] as String,
      data: json['data'] as Map<String, dynamic>? ?? {},
      roles: (json['roles'] as List<dynamic>?)?.cast<String>(),
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'email': email,
      'data': data,
      if (roles != null) 'roles': roles,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

class Connection {
  final dynamic socket;
  final String name;
  bool closed;
  final Function() close;

  Connection({
    required this.socket,
    required this.name,
    required this.closed,
    required this.close,
  });
}


// Add this to your existing models.dart file

/// Response containing a list of users from auth collection
class AppUserList {
  /// Array of user objects
  final List<AppUser> data;
  
  /// Total number of users matching the query
  final int total;
  
  /// Limit used for this query
  final int limit;
  
  /// Offset used for this query
  final int offset;
  
  /// Whether there are more users beyond this page
  final bool hasMore;

  AppUserList({
    required this.data,
    required this.total,
    required this.limit,
    required this.offset,
    required this.hasMore,
  });

  factory AppUserList.fromJson(Map<String, dynamic> json) {
    return AppUserList(
      data: (json['data'] as List<dynamic>?)
              ?.map((user) => AppUser.fromJson(user as Map<String, dynamic>))
              .toList() ??
          [],
      total: json['total'] as int? ?? 0,
      limit: json['limit'] as int? ?? 0,
      offset: json['offset'] as int? ?? 0,
      hasMore: json['has_more'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'data': data.map((user) => user.toJson()).toList(),
      'total': total,
      'limit': limit,
      'offset': offset,
      'has_more': hasMore,
    };
  }
}


typedef VoidCallback = void Function();