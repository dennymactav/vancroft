import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:vancroft/utilities/appClient.dart';

class SocketService {
  late IO.Socket socket;

  final ValueNotifier<bool> isOnline = ValueNotifier(false);

  void connect() {
    socket = IO.io(
      ApiClient.resolveBaseUrl(),
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .build(),
    );

    socket.onConnect((_) {
      debugPrint('ONLINE: Connected to server');
      isOnline.value = true;
    });

    socket.onDisconnect((_) {
      debugPrint('OFFLINE: Disconnected from server');
      isOnline.value = false;
    });

    socket.onConnectError((error) {
      debugPrint('Connection error: $error');
      isOnline.value = false;
    });

    socket.onError((error) {
      debugPrint('Socket error: $error');
    });

    socket.connect();
  }

  void disconnect() {
    socket.disconnect();
    isOnline.value = false;
  }

  void dispose() {
    socket.dispose();
    isOnline.dispose();
  }
}
