import 'dart:convert';

class ChatRoom {
  final String? id;
  final String? participantId;
  final String? participantName;
  final String? participantAvatar;
  final DateTime? created_at;
  final Map? last_message;
  final String? participantRole;
  final String? lastMessage;
  final DateTime? lastMessageAt;
  final int unreadCount;
  final bool isOnline;

  ChatRoom({
    this.id,
    this.participantId,
    this.participantName,
    this.participantAvatar,
    this.created_at,
    this.last_message,

    this.participantRole,
    this.lastMessage,
    this.lastMessageAt,
    this.unreadCount = 0,
    this.isOnline = false,
  });

  factory ChatRoom.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
  }) {
    // Handle both _id and id
    final id = (json['_id'] ?? json['id'] ?? json['chatId'] ?? '').toString();

    // Determine participant from participants array or direct fields
    String pId = '';
    String pName = 'Consultant';
    String? pAvatar;
    String? pRole;
    bool online = false;

    if (json['lawyer'] is Map) {
      final lawyer = json['lawyer'] as Map<String, dynamic>;
      pId = (lawyer['_id'] ?? lawyer['id'] ?? '').toString();
      pName = lawyer['name'] ?? lawyer['username'] ?? 'Lawyer';
      pAvatar = lawyer['avatar'] ?? lawyer['image'] ?? lawyer['avatarUrl'];
      pRole = lawyer['specialization'] ?? lawyer['role'] ?? 'Legal Consultant';
      online = lawyer['isOnline'] == true;
    } else if (json['participant'] is Map) {
      final p = json['participant'] as Map<String, dynamic>;
      pId = (p['_id'] ?? p['id'] ?? '').toString();
      pName = p['name'] ?? p['username'] ?? 'User';
      pAvatar = p['avatar'] ?? p['image'] ?? p['avatarUrl'];
      pRole = p['role'] ?? 'Consultant';
      online = p['isOnline'] == true;
    } else if (json['participants'] is List) {
      final list = json['participants'] as List;
      for (final item in list) {
        if (item is Map<String, dynamic>) {
          final itemId = (item['_id'] ?? item['id'] ?? '').toString();
          if (currentUserId != null && itemId == currentUserId) continue;
          pId = itemId;
          pName = item['name'] ?? item['username'] ?? pName;
          pAvatar = item['avatar'] ?? item['image'] ?? item['avatarUrl'];
          pRole = item['role'] ?? item['specialization'] ?? pRole;
          online = item['isOnline'] == true;
          break;
        }
      }
    } else {
      pId = (json['clientId'] ?? json['lawyer_id'] ?? json['userId'] ?? '')
          .toString();
      pName =
          json['name'] ?? json['lawyerName'] ?? json['title'] ?? 'Consultation';
      pAvatar = json['avatar'] ?? json['image'];
      pRole = json['specialization'] ?? json['role'];
      online = json['isOnline'] == true;
    }

    // Last message resolution
    String? lastMsgText;
    DateTime? lastMsgTime;
    if (json['lastMessage'] is Map) {
      final lm = json['lastMessage'] as Map<String, dynamic>;
      lastMsgText = lm['text'] ?? lm['message'] ?? lm['content'];
      if (lm['createdAt'] != null) {
        lastMsgTime = DateTime.tryParse(lm['createdAt'].toString());
      }
    } else if (json['lastMessage'] is String) {
      lastMsgText = json['lastMessage'];
    }

    if (lastMsgTime == null && json['updatedAt'] != null) {
      lastMsgTime = DateTime.tryParse(json['updatedAt'].toString());
    }

    return ChatRoom(
      id: id,
      participantId: pId,
      participantName: pName.isNotEmpty ? pName : 'Lawyer Consultation',
      participantAvatar: pAvatar,
      created_at: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
      participantRole: pRole ?? 'Attorney',
      lastMessage: lastMsgText ?? json['last_message']?.toString() ?? '',
      lastMessageAt: lastMsgTime,
      unreadCount: (json['unreadCount'] ?? json['unread_count'] ?? 0) is int
          ? (json['unreadCount'] ?? json['unread_count'] ?? 0)
          : int.tryParse((json['unreadCount'] ?? 0).toString()) ?? 0,
      isOnline: online,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'participantId': participantId,
      'participantName': participantName,
      'participantAvatar': participantAvatar,
      'participantRole': participantRole,
      'lastMessage': lastMessage,
      'lastMessageAt': lastMessageAt?.toIso8601String(),
      'unreadCount': unreadCount,
      'isOnline': isOnline,
    };
  }
}

class ChatMessage {
  final String? id;
  final String? chatId;
  final String? senderId;
  final String? last_message;
  final String? fileBase64;
  final String? senderName;
  final String text;
  final String time;
  final DateTime? createdAt;
  final bool isMe;
  final String? fileName;
  final int? fileSizeBytes;
  final String? fileUrl;

  const ChatMessage({
    this.id,
    this.chatId,
    this.senderId,
    this.last_message,
    this.fileBase64,
    this.senderName,
    required this.text,
    required this.time,
    this.createdAt,
    required this.isMe,
    this.fileName,
    this.fileSizeBytes,
    this.fileUrl,
  });

  bool get isFile => fileName != null && fileName!.isNotEmpty;

  factory ChatMessage.fromJson(
    Map<String, dynamic> json, {
    String? currentUserId,
  }) {
    final sender =
        json['senderId'] ?? json['sender'] ?? json['userId'] ?? json['from'];
    String senderIdStr = '';
    String? sName;

    if (sender is Map) {
      senderIdStr = (sender['_id'] ?? sender['id'] ?? '').toString();
      sName = sender['name'] ?? sender['username'];
    } else if (sender != null) {
      senderIdStr = sender.toString();
    }

    final bool isUserSender = currentUserId != null && currentUserId.isNotEmpty
        ? senderIdStr == currentUserId
        : (json['isMe'] == true || json['isUser'] == true);

    final rawTime = json['createdAt'] ?? json['time'] ?? json['timestamp'];
    DateTime? createdDate;
    String formattedTime = '';

    if (rawTime != null) {
      createdDate = DateTime.tryParse(rawTime.toString());
      if (createdDate != null) {
        final local = createdDate.toLocal();
        final hour = local.hour == 0
            ? 12
            : (local.hour > 12 ? local.hour - 12 : local.hour);
        final minute = local.minute.toString().padLeft(2, '0');
        final period = local.hour >= 12 ? 'PM' : 'AM';
        formattedTime = '$hour:$minute $period';
      }
    }

    if (formattedTime.isEmpty) {
      formattedTime = (json['time'] ?? '').toString();
    }

    return ChatMessage(
      id: (json['_id'] ?? json['id'])?.toString(),
      chatId: (json['chatId'] ?? json['chat'])?.toString(),
      senderId: senderIdStr,
      senderName: sName ?? json['senderName'],
      text: json['text'] ?? json['message'] ?? json['content'] ?? '',
      time: formattedTime.isNotEmpty ? formattedTime : 'Just now',
      fileBase64:
          json['fileBase64'] ?? json['file_base64'] ?? json['attachmentBase64'],
      createdAt: createdDate,
      last_message: json['last_message'],
      isMe: isUserSender,
      fileName: json['fileName'] ?? json['file_name'] ?? json['attachmentName'],
      fileSizeBytes:
          json['fileSizeBytes'] ?? json['file_size'] ?? json['attachmentSize'],
      fileUrl: json['fileUrl'] ?? json['file_url'] ?? json['attachmentUrl'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'chatId': chatId,
      'senderId': senderId,
      'senderName': senderName,
      'text': text,
      'time': time,
      'createdAt': createdAt?.toIso8601String(),
      'isMe': isMe,
      'fileName': fileName,
      'fileSizeBytes': fileSizeBytes,
      'fileUrl': fileUrl,
    };
  }
}
