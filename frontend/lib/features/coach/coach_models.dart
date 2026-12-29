/// Career Coach chat models (Phase 14).
class ChatMessage {
  ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.intent,
    this.fromAi = false,
  });

  final String text;
  final bool isUser;
  final DateTime timestamp;
  final String? intent;

  /// True if a language model wrote it, false for the coach's prepared answers.
  final bool fromAi;

  factory ChatMessage.user(String text) => ChatMessage(
        text: text,
        isUser: true,
        timestamp: DateTime.now(),
      );

  factory ChatMessage.bot(String text, {String? intent, bool fromAi = false}) => ChatMessage(
        text: text,
        isUser: false,
        timestamp: DateTime.now(),
        intent: intent,
        fromAi: fromAi,
      );
}

class ChatResponse {
  ChatResponse({
    required this.message,
    required this.intent,
    required this.fromAi,
  });
  final String message;
  final String intent;
  final bool fromAi;

  factory ChatResponse.fromJson(Map<String, dynamic> j) => ChatResponse(
        message: j['message'] as String? ?? '',
        intent: j['intent'] as String? ?? 'default',
        fromAi: j['source'] == 'ai',
      );
}
