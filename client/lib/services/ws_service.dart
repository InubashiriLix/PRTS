import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// WebSocket 连接状态
enum WsStatus { disconnected, connecting, connected, error }

/// WebSocket 服务 — 与 PRTS 家庭服务器的实时通信
class WsService {
  WebSocketChannel? _channel;
  WsStatus _status = WsStatus.disconnected;
  String? _error;

  final _messageController = StreamController<Map<String, dynamic>>.broadcast();

  WsStatus get status => _status;
  String? get error => _error;
  Stream<Map<String, dynamic>> get messages => _messageController.stream;

  /// 连接到 PRTS 服务器
  Future<void> connect({
    String host = 'localhost',
    int port = 18789,
    String? token,
  }) async {
    _status = WsStatus.connecting;
    try {
      final uri = Uri(
        scheme: 'ws',
        host: host,
        port: port,
        path: '/ws',
        queryParameters: token != null ? {'token': token} : null,
      );

      _channel = WebSocketChannel.connect(uri);
      _status = WsStatus.connected;

      _channel!.stream.listen(
        (data) {
          final json = jsonDecode(data as String) as Map<String, dynamic>;
          _messageController.add(json);
        },
        onError: (e) {
          _error = e.toString();
          _status = WsStatus.error;
        },
        onDone: () {
          _status = WsStatus.disconnected;
        },
      );
    } catch (e) {
      _error = e.toString();
      _status = WsStatus.error;
    }
  }

  /// 发送 JSON 消息
  void send(Map<String, dynamic> message) {
    _channel?.sink.add(jsonEncode(message));
  }

  /// 发送 LLM 对话请求
  void sendChat(String text) {
    send({
      'type': 'agent',
      'payload': {'text': text},
    });
  }

  /// 断开连接
  void disconnect() {
    _channel?.sink.close();
    _status = WsStatus.disconnected;
  }
}

/// Riverpod Provider
final wsServiceProvider = Provider<WsService>((ref) {
  return WsService();
});
