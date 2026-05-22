import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;
// Import for HttpClient
import 'dart:io';

typedef Listener = void Function(Map<String, dynamic> data);

/// Reconnecting WebSocket implementation with automatic reconnection
class ReconnectingWebSocket {
  final String url;
  final Map<String, dynamic> authData;
  WebSocketChannel? _channel;
  int _reconnectDelay = 1000;
  final int _maxReconnectDelay = 30000;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  bool _closed = false; // prevents reconnect after explicit close()
  bool _hasConnectedOnce = false;
  void Function(MessageEvent)? _onMessage;
  void Function()? _onReconnect;

  ReconnectingWebSocket(this.url, this.authData);

  void connect() {
    if (_closed) return;
    try {
      _channel = WebSocketChannel.connect(Uri.parse(url));

      _channel!.sink.add(jsonEncode(authData));
      _reconnectDelay = 1000;

      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
        if (_channel != null) send({'type': 'ping'});
      });

      _channel!.stream.listen(
        (message) {
          if (!_hasConnectedOnce) {
            _hasConnectedOnce = true;
          }
          _onMessage?.call(MessageEvent(data: message));
        },
        onError: (_) => _handleDisconnect(),
        onDone: () => _handleDisconnect(),
      );
    } catch (_) {
      _handleDisconnect();
    }
  }

  void _handleDisconnect() {
    _pingTimer?.cancel();
    if (_closed) return;

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(milliseconds: _reconnectDelay), () {
      if (_closed) return;
      _reconnectDelay = (_reconnectDelay * 2).clamp(0, _maxReconnectDelay);
      if (_hasConnectedOnce) _onReconnect?.call();
      connect();
    });
  }

  void send(Map<String, dynamic> message) {
    if (_channel != null) {
      try {
        _channel!.sink.add(jsonEncode(message));
      } catch (_) {}
    }
  }

  void onMessage(void Function(MessageEvent) callback) {
    _onMessage = callback;
  }

  void onReconnect(void Function() callback) {
    _onReconnect = callback;
  }

  void close() {
    _closed = true;
    _pingTimer?.cancel();
    _reconnectTimer?.cancel();
    _channel?.sink.close(status.goingAway);
  }
}

/// Message event wrapper
class MessageEvent {
  final dynamic data;
  MessageEvent({required this.data});
}

/// Collection watcher for real-time document updates
///
/// Watches a collection for create, update, and delete events with automatic reconnection.
///
/// Example:
/// ```dart
/// final watcher = CollectionWatcher('books', apiKey);
///
/// watcher.onCreate((data) {
///   print('New document: ${data['data']}');
/// });
///
/// watcher.onUpdate((data) {
///   print('Updated document: ${data['data']}');
/// });
///
/// watcher.onDelete((data) {
///   print('Deleted document: ${data['data']}');
/// });
///
/// watcher.connect();
///
/// // Later, when done
/// watcher.disconnect();
/// ```
class CollectionWatcher {
  final String url;
  final String apiKey;
  final Map<String, dynamic>? filters;
  ReconnectingWebSocket? _reconnecting;

  Listener? _onConnected;
  Listener? _onCreate;
  Listener? _onUpdate;
  Listener? _onDelete;
  Listener? _onError;
  Listener? _onClose;
  void Function()? _onReconnect;

  CollectionWatcher(
    String collectionName,
    this.apiKey, {
    this.filters,
    String baseURL = 'https://api.cocobase.cc',
  }) : url = '${baseURL.replaceAll(RegExp(r'^http'), 'ws')}/realtime/collections/$collectionName';

  /// Connect to the collection WebSocket
  void connect() {
    _reconnecting = ReconnectingWebSocket(url, {
      'api_key': apiKey,
      if (filters != null) 'filters': filters,
    });

    _reconnecting!.onReconnect(() => _onReconnect?.call());
    _reconnecting!.connect();
    _reconnecting!.onMessage((ev) {
      try {
        final data = jsonDecode(ev.data as String) as Map<String, dynamic>;
        final eventType = data['event'];

        switch (eventType) {
          case 'connected':
            _onConnected?.call(data);
            break;
          case 'create':
            _onCreate?.call(data);
            break;
          case 'update':
            _onUpdate?.call(data);
            break;
          case 'delete':
            _onDelete?.call(data);
            break;
          default:
          // Unknown event
        }
      } catch (err) {
        _onError?.call({'error': err.toString()});
      }
    });
  }

  /// Called when connection is established
  void onConnected(Listener callback) {
    _onConnected = callback;
  }

  /// Called when a document is created
  void onCreate(Listener callback) {
    _onCreate = callback;
  }

  /// Called when a document is updated
  void onUpdate(Listener callback) {
    _onUpdate = callback;
  }

  /// Called when a document is deleted
  void onDelete(Listener callback) {
    _onDelete = callback;
  }

  /// Called when an error occurs
  void onError(Listener callback) {
    _onError = callback;
  }

  /// Called when connection is closed
  void onClose(Listener callback) {
    _onClose = callback;
  }

  /// Called when the WebSocket reconnects after a dropped connection.
  void onReconnect(void Function() callback) {
    _onReconnect = callback;
  }

  /// Disconnect from the WebSocket
  void disconnect() {
    _onClose?.call({});
    _reconnecting?.close();
  }
}

/// Project-wide broadcast for real-time messaging
///
/// Send and receive messages across your entire project with automatic reconnection.
///
/// Example:
/// ```dart
/// final broadcast = ProjectBroadcast(
///   apiKey,
///   userId: 'user-123',
///   userName: 'John Doe'
/// );
///
/// broadcast.onMessage((data) {
///   print('Received: ${data['data']}');
/// });
///
/// broadcast.connect();
/// broadcast.send({'message': 'Hello everyone!'});
///
/// // Later
/// broadcast.disconnect();
/// ```
class ProjectBroadcast {
  final String url;
  final String apiKey;
  final String? userId;
  final String? userName;
  ReconnectingWebSocket? _reconnecting;
  final List<Listener> _listeners = [];

  ProjectBroadcast(
    this.apiKey, {
    this.userId,
    this.userName,
    String baseURL = 'https://api.cocobase.cc',
  }) : url = '${baseURL.replaceAll(RegExp(r'^http'), 'ws')}/realtime/broadcast';

  /// Connect to the broadcast WebSocket
  void connect() {
    _reconnecting = ReconnectingWebSocket(url, {
      'api_key': apiKey,
      if (userId != null) 'user_id': userId,
      if (userName != null) 'user_name': userName,
    });

    _reconnecting!.connect();
    _reconnecting!.onMessage((ev) {
      final data = jsonDecode(ev.data as String) as Map<String, dynamic>;
      if (data['type'] == 'message') {
        for (final callback in _listeners) {
          callback(data);
        }
      }
    });
  }

  /// Send a message to all connected clients
  void send(Map<String, dynamic> data) {
    _reconnecting?.send({'type': 'message', 'data': data});
  }

  /// Listen for incoming messages
  void onMessage(Listener callback) {
    _listeners.add(callback);
  }

  /// Disconnect from the broadcast
  void disconnect() {
    _reconnecting?.close();
  }
}

/// Room-based chat for real-time communication
///
/// Create or join chat rooms with event-based messaging and automatic reconnection.
///
/// Example:
/// ```dart
/// final room = RoomChat(
///   'room-123',
///   apiKey,
///   userId: 'user-123',
///   userName: 'John Doe'
/// );
///
/// // Listen to events
/// room.on('connected', (data) {
///   print('Connected to room');
/// });
///
/// room.on('message', (data) {
///   print('New message: ${data['content']}');
/// });
///
/// room.on('user_joined', (data) {
///   print('User joined: ${data['user_name']}');
/// });
///
/// // Create a new room
/// room.create(roomTitle: 'My Chat Room');
///
/// // Or join an existing room
/// // room.join();
///
/// // Send messages
/// room.sendMessage({'text': 'Hello everyone!'});
///
/// // Leave when done
/// room.leave();
/// ```
class RoomChat {
  final String url;
  final String apiKey;
  final String? userId;
  final String? userName;
  ReconnectingWebSocket? _reconnecting;
  final Map<String, List<Listener>> _listeners = {};

  RoomChat(
    String roomId,
    this.apiKey, {
    this.userId,
    this.userName,
    String baseURL = 'https://api.cocobase.cc',
  }) : url = '${baseURL.replaceAll(RegExp(r'^http'), 'ws')}/realtime/rooms/$roomId';

  /// Create a new room
  void create({String? roomTitle}) {
    _connect('create', roomTitle: roomTitle);
  }

  /// Join an existing room
  void join() {
    _connect('join');
  }

  void _connect(String action, {String? roomTitle}) {
    _reconnecting = ReconnectingWebSocket(url, {
      'api_key': apiKey,
      if (userId != null) 'user_id': userId,
      if (userName != null) 'user_name': userName,
      'action': action,
      if (roomTitle != null) 'room_title': roomTitle,
    });

    _reconnecting!.connect();
    _reconnecting!.onMessage((ev) {
      final data = jsonDecode(ev.data as String) as Map<String, dynamic>;
      final eventType = data['event'] ?? data['type'];

      if (eventType != null && _listeners.containsKey(eventType)) {
        for (final callback in _listeners[eventType]!) {
          callback(data);
        }
      }
    });
  }

  /// Send a message to the room
  void sendMessage(Map<String, dynamic> content) {
    _reconnecting?.send({'type': 'message', 'content': content});
  }

  /// Listen for specific events
  ///
  /// Common events: 'connected', 'message', 'user_joined', 'user_left'
  void on(String event, Listener callback) {
    if (!_listeners.containsKey(event)) {
      _listeners[event] = [];
    }
    _listeners[event]!.add(callback);
  }

  /// Leave the room
  void leave() {
    _reconnecting?.close();
  }
}

/// List all available rooms
///
/// Example:
/// ```dart
/// final rooms = await listRooms(apiKey);
/// for (final room in rooms) {
///   print('Room: ${room['title']}');
/// }
/// ```
Future<List<dynamic>> listRooms(
  String apiKey, {
  String baseURL = 'https://api.cocobase.cc',
}) async {
  final response = await Future(() async {
    final uri = Uri.parse('$baseURL/realtime/rooms');
    final request = await HttpClient().getUrl(uri);
    request.headers.set('X-API-Key', apiKey);
    final httpResponse = await request.close();

    if (httpResponse.statusCode != 200) {
      final text = await httpResponse.transform(utf8.decoder).join();
      throw Exception('Failed to list rooms: $text');
    }

    final responseBody = await httpResponse.transform(utf8.decoder).join();
    return jsonDecode(responseBody);
  });

  return response as List<dynamic>;
}

