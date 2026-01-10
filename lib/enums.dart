/// Aggregate operations for document queries
enum AggregateOperation {
  sum,
  avg,
  min,
  max;

  /// Convert enum to string for API requests
  String get value => name;
}

/// Export formats for collection data
enum ExportFormat {
  json,
  csv;

  /// Convert enum to string for API requests
  String get value => name;
}

/// Platform types for Google authentication
enum AuthPlatform {
  web,
  mobile,
  ios,
  android;

  /// Convert enum to string for API requests
  String get value => name;
}