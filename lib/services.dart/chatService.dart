import 'dart:convert';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:vancroft/models/chat_model.dart';
import 'package:vancroft/services.dart/apiClient.dart';

final ApiClient _api = ApiClient();

class ChatService {
  static final String _baseUrl = Platform.isAndroid
      ? 'http://10.0.2.2:2000'
      : 'http://localhost:2000'; // adjust

  Future<List<ChatRoom>> listChats() async {
    final res = await http.get(Uri.parse('$_baseUrl/chatList'));
    if (res.statusCode != 200) {
      throw Exception(_extractError(res));
    }
    final List<dynamic> data = jsonDecode(res.body);
    return data.map((e) => ChatRoom.fromJson(e)).toList();
  }

  /// Finds an existing thread by lawyer_id+client_id, or creates one.
  /// Returns the room WITH its full messages array already parsed.
  Future<ChatRoom> createOrTouchChat({
    int? lawyer_id,
    int? client_id,
    String? lawyerName,
    String? clientName,
  }) async {
    print('lawyer name $lawyerName');
    print('client name $clientName');
    final res = await http.post(
      Uri.parse('$_baseUrl/chat'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        if (lawyer_id != null) 'lawyer_id': lawyer_id,
        'client_id': client_id,
        'lawyer_name': lawyerName,
        'client_name': clientName,
      }),
    );
    if (res.statusCode != 200 && res.statusCode != 201) {
      throw Exception(_extractError(res));
    }
    final json = jsonDecode(res.body) as Map<String, dynamic>;
    return ChatRoom.fromJson(json);
  }

  Future<List<Map<dynamic, dynamic>>> getChatMessages(
    String chatId, {
    String? currentUserId,
  }) async {
    final res = await http.get(
      Uri.parse('$_baseUrl/chatList/$chatId/messages'),
    );
    if (res.statusCode != 200) {
      throw Exception(_extractError(res));
    }
    final List<Map<dynamic, dynamic>> data = jsonDecode(res.body);
    return data;
  }

  Future<Map<dynamic, dynamic>> sendChatMessage(
    String? chatId, {
    String? senderId,
    String? text,
    String? fileName,
    int? fileSizeBytes,
    String? lawyerName,
    String? clientName,
    String? fileBase64,
    String? fileUrl,
    String? currentUserId,
  }) async {
    print('send chat message $text');
    final res = await http.post(
      Uri.parse('$_baseUrl/chatList/createChat'),
      //headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        //  'chat_id': chatId,
        'lawyer_name': lawyerName,
        'client_name': clientName,
        'lawyer_id': 12,
        'client_id': 4,
        'client_message': text ?? '',
        'message': text,
      }),
    );
    if (res.statusCode != 200 || res.statusCode != 201) {
      throw Exception(_extractError(res));
    }
    final json = jsonDecode(text ?? '{}') as Map<String, dynamic>;
    return json;
  }

  String _extractError(http.Response res) {
    try {
      final body = jsonDecode(res.body);
      return body['error']?.toString() ?? 'Request failed (${res.statusCode})';
    } catch (_) {
      return 'Request failed (${res.statusCode})';
    }
  }
}
