import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import 'coach_models.dart';

/// Chat history state (lives for the duration of the screen).
class ChatState {
  const ChatState({
    this.messages = const [],
    this.sending = false,
    this.error,
  });
  final List<ChatMessage> messages;
  final bool sending;
  final String? error;

  ChatState copyWith({
    List<ChatMessage>? messages,
    bool? sending,
    String? error,
    bool clearError = false,
  }) =>
      ChatState(
        messages: messages ?? this.messages,
        sending: sending ?? this.sending,
        error: clearError ? null : (error ?? this.error),
      );
}

class ChatController extends StateNotifier<ChatState> {
  ChatController(this._ref) : super(const ChatState()) {
    // Welcome message
    state = state.copyWith(
      messages: [
        ChatMessage.bot(
          "Hi! I'm your CareerIQ Coach 🎯 I can help you with career choices, "
          "skill planning, interview prep, scholarships and more. "
          "What's on your mind today?",
          intent: 'greeting',
        ),
      ],
    );
  }

  final Ref _ref;

  Future<void> sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.sending) return;

    // What was said before, so that follow-up questions make sense.
    final history = [
      for (final m in state.messages.skip(1)) {'text': m.text, 'is_user': m.isUser},
    ];
    final userMsg = ChatMessage.user(trimmed);
    state = state.copyWith(
      messages: [...state.messages, userMsg],
      sending: true,
      clearError: true,
    );

    try {
      final api = _ref.read(apiClientProvider);
      final res = await api.postJson('/coach/chat', body: {
        'message': trimmed,
        'history': history.length > 8 ? history.sublist(history.length - 8) : history,
      });
      if (!mounted) return;
      final reply = ChatResponse.fromJson(res);
      state = state.copyWith(
        messages: [...state.messages, ChatMessage.bot(reply.message, intent: reply.intent, fromAi: reply.fromAi)],
        sending: false,
      );
    } catch (e) {
      if (!mounted) return;
      state = state.copyWith(
        sending: false,
        error: e.toString(),
      );
    }
  }
}

final chatControllerProvider =
    StateNotifierProvider.autoDispose<ChatController, ChatState>((ref) {
  return ChatController(ref);
});

class CoachInfo {
  const CoachInfo({required this.suggestions, required this.usesAi});
  final List<String> suggestions;

  /// True if the server has a language model connected.
  final bool usesAi;
}

final coachInfoProvider = FutureProvider.autoDispose<CoachInfo>((ref) async {
  final api = ref.watch(apiClientProvider);
  final res = await api.getJson('/coach/suggestions');
  return CoachInfo(
    suggestions: (res['items'] as List? ?? []).cast<String>(),
    usesAi: res['mode'] == 'ai',
  );
});
