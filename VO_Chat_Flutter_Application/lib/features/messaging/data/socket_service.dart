import 'dart:async';
import 'package:socket_io_client/socket_io_client.dart' as io;
import '../../../core/config/app_config.dart';
import '../../../core/utils/app_logger.dart';

abstract class SocketService {
  void connect(String authToken);
  void disconnect();
  bool get isConnected;
  void joinConversation(String conversationId);
  void sendMessage(Map<String, dynamic> message, {Function(dynamic)? onAck});
  void acknowledgeStatus(String messageId, String conversationId, String status);
  Stream<Map<String, dynamic>> get onNewMessage;
  Stream<Map<String, dynamic>> get onStatusChange;
}

class SocketServiceImpl implements SocketService {
  final AppConfig config;
  io.Socket? _socket;
  final _messageController = StreamController<Map<String, dynamic>>.broadcast();
  final _statusController = StreamController<Map<String, dynamic>>.broadcast();
  bool _connected = false;

  SocketServiceImpl(this.config);

  @override
  bool get isConnected => _connected && _socket != null && _socket!.connected;

  @override
  Stream<Map<String, dynamic>> get onNewMessage => _messageController.stream;

  @override
  Stream<Map<String, dynamic>> get onStatusChange => _statusController.stream;

  @override
  void connect(String authToken) {
    if (_socket != null && _socket!.connected) return;

    AppLogger.info('Initializing Socket.IO connection to ${config.socketBaseUrl}');

    _socket = io.io(
      config.socketBaseUrl,
      io.OptionBuilder()
          .setTransports(['websocket', 'polling'])
          .enableAutoConnect()
          .enableReconnection()
          .setAuth({'token': authToken})
          .build(),
    );

    _socket!.onConnect((_) {
      _connected = true;
      AppLogger.info('Realtime socket connected successfully');
    });

    _socket!.onDisconnect((reason) {
      _connected = false;
      AppLogger.info('Realtime socket disconnected: $reason');
    });

    _socket!.onConnectError((err) {
      _connected = false;
      AppLogger.warn('Realtime socket connection error', err);
    });

    _socket!.on('message:new', (data) {
      if (data is Map<String, dynamic>) {
        _messageController.add(data);
      } else if (data is Map) {
        _messageController.add(Map<String, dynamic>.from(data));
      }
    });

    _socket!.on('message:status', (data) {
      if (data is Map<String, dynamic>) {
        _statusController.add(data);
      } else if (data is Map) {
        _statusController.add(Map<String, dynamic>.from(data));
      }
    });
  }

  @override
  void joinConversation(String conversationId) {
    if (isConnected) {
      _socket?.emit('conversation:join', conversationId);
    }
  }

  @override
  void sendMessage(Map<String, dynamic> message, {Function(dynamic)? onAck}) {
    if (isConnected) {
      _socket?.emitWithAck('message:send', message, ack: onAck);
    } else {
      AppLogger.warn('Cannot emit message:send - socket not connected');
      onAck?.call({'success': false, 'error': 'Socket disconnected'});
    }
  }

  @override
  void acknowledgeStatus(String messageId, String conversationId, String status) {
    if (isConnected) {
      _socket?.emit('message:ack', {
        'messageId': messageId,
        'conversationId': conversationId,
        'status': status,
      });
    }
  }

  @override
  void disconnect() {
    _socket?.disconnect();
    _socket?.dispose();
    _socket = null;
    _connected = false;
  }
}
