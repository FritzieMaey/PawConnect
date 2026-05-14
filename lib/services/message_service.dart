import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/message.dart';
import 'notification_service.dart';

class MessageService {
  final CollectionReference _messagesRef =
      FirebaseFirestore.instance.collection('messages');

  String _conversationId(String userAId, String userBId, String petName) {
    final ids = [userAId, userBId]..sort();
    return '${ids[0]}_${ids[1]}_$petName';
  }

  Future<List<Message>> getMessagesForConversation(
    String currentUserId,
    String otherUserId,
    String petName,
  ) async {
    final conversationId = _conversationId(currentUserId, otherUserId, petName);
    final snapshot = await _messagesRef
        .where('conversationId', isEqualTo: conversationId)
        .orderBy('timestamp', descending: false)
        .get();
    return snapshot.docs.map((doc) => Message.fromMap(doc.data() as Map<String, dynamic>)).toList();
  }

  Future<List<Map<String, dynamic>>> getConversations(String userId) async {
    final snapshot = await _messagesRef
        .where('participants', arrayContains: userId)
        .get();

    final conversations = <String, Map<String, dynamic>>{};
    for (final doc in snapshot.docs) {
      final data = doc.data() as Map<String, dynamic>;
      final convId = data['conversationId'] as String? ?? '';
      if (convId.isEmpty) continue;

      final senderId = data['senderId'] as String? ?? '';
      final receiverId = data['receiverId'] as String? ?? '';
      final otherUserId = senderId == userId ? receiverId : senderId;
      final otherUserName = senderId == userId
          ? (data['receiverName'] as String? ?? 'Unknown')
          : (data['senderName'] as String? ?? 'Unknown');
      final petName = data['petName'] as String? ?? '';

      if (!conversations.containsKey(convId)) {
        final content = data['content'] as String? ?? '';
        final hasImage = data['imageBase64'] != null;
        conversations[convId] = {
          'conversationId': convId,
          'otherUserId': otherUserId,
          'otherUserName': otherUserName,
          'petName': petName,
          'lastMessage': content.isNotEmpty ? content : (hasImage ? 'Photo' : ''),
          'lastTimestamp': data['timestamp'] is Timestamp
              ? (data['timestamp'] as Timestamp).millisecondsSinceEpoch
              : (data['timestamp'] as int?) ?? 0,
          'unreadCount': 0,
        };
      }
    }

    final result = conversations.values.toList();
    result.sort((a, b) => (b['lastTimestamp'] as int).compareTo(a['lastTimestamp'] as int));
    return result;
  }

  bool _isSending = false;

  Future<void> sendMessage(
    String userId,
    String senderName,
    String receiverId,
    String receiverName,
    String petName,
    String content, {
    String? imageBase64,
  }) async {
    final trimmedContent = content.trim();
    final hasImage = imageBase64 != null && imageBase64.isNotEmpty;
    if (trimmedContent.isEmpty && !hasImage) return;
    if (_isSending) return;
    _isSending = true;

    try {
      final conversationId = _conversationId(userId, receiverId, petName);
      final message = Message(
        id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
        conversationId: conversationId,
        senderId: userId,
        senderName: senderName,
        receiverId: receiverId,
        receiverName: receiverName,
        petName: petName,
        content: trimmedContent,
        imageBase64: hasImage ? imageBase64 : null,
        timestamp: DateTime.now(),
      );

      await _messagesRef.add(message.toMap());

      NotificationService.showMessageNotification(
        senderName: senderName,
        message: hasImage ? '$senderName sent a photo' : trimmedContent,
      );
    } catch (_) {
    } finally {
      _isSending = false;
    }
  }

  Future<void> markConversationAsRead(
    String currentUserId,
    String otherUserId,
    String petName,
  ) async {
      // TODO: implement read receipts
  }
}
