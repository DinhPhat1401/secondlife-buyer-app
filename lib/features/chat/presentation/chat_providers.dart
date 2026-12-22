import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/chat_repository.dart';
import '../domain/chat_models.dart';
import '../domain/chat_safety_models.dart';

class ChatRoomsState {
  final bool isLoading;
  final String? errorMessage;
  final List<ChatRoomModel> rooms;
  final Map<String, DateTime> lastReadByRoomId;

  const ChatRoomsState({
    this.isLoading = false,
    this.errorMessage,
    this.rooms = const [],
    this.lastReadByRoomId = const {},
  });

  bool isRoomUnread(ChatRoomModel room) {
    final rawUpdated = room.updatedAt?.trim();
    if (rawUpdated == null || rawUpdated.isEmpty) return false;
    final updatedAt = DateTime.tryParse(rawUpdated)?.toUtc();
    if (updatedAt == null) return false;
    final lastRead = lastReadByRoomId[room.id]?.toUtc();
    if (lastRead == null) {
      return room.lastMessage != null && room.lastMessage!.trim().isNotEmpty;
    }
    return updatedAt.isAfter(lastRead);
  }

  int get unreadCount => rooms.where(isRoomUnread).length;

  ChatRoomsState copyWith({
    bool? isLoading,
    String? errorMessage,
    List<ChatRoomModel>? rooms,
    Map<String, DateTime>? lastReadByRoomId,
  }) {
    return ChatRoomsState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      rooms: rooms ?? this.rooms,
      lastReadByRoomId: lastReadByRoomId ?? this.lastReadByRoomId,
    );
  }
}

final chatRoomsNotifierProvider =
    NotifierProvider<ChatRoomsNotifier, ChatRoomsState>(ChatRoomsNotifier.new);

final unreadChatCountProvider = Provider<int>((ref) {
  return ref.watch(chatRoomsNotifierProvider.select((s) => s.unreadCount));
});

class ChatRoomsNotifier extends Notifier<ChatRoomsState> {
  @override
  ChatRoomsState build() {
    final userId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => fetchRooms());
      return const ChatRoomsState(isLoading: true);
    }
    return const ChatRoomsState();
  }

  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  Future<void> fetchRooms() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final rooms = await _repository.getChatRooms();
      final userId = ref.read(authNotifierProvider).user?.id;
      Map<String, DateTime> lastReadMap = state.lastReadByRoomId;
      if (userId != null && userId.isNotEmpty) {
        try {
          final loaded = await ref
              .read(secureStorageProvider)
              .getChatRoomLastReadMap(
                roomIds: rooms.map((r) => r.id),
                userId: userId,
              );
          lastReadMap = {...lastReadMap, ...loaded};
        } catch (_) {}
      }
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoading: false,
        rooms: rooms,
        lastReadByRoomId: lastReadMap,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<void> markRoomAsRead(String roomId, {DateTime? readAt}) async {
    if (roomId.trim().isEmpty) return;
    final room = state.rooms.where((r) => r.id == roomId).firstOrNull;
    final parsedUpdated = room?.updatedAt != null
        ? DateTime.tryParse(room!.updatedAt!)?.toUtc()
        : null;
    final nowUtc = (readAt ?? DateTime.now()).toUtc();
    final effectiveReadAt =
        parsedUpdated != null && parsedUpdated.isAfter(nowUtc)
        ? parsedUpdated.add(const Duration(seconds: 1))
        : nowUtc;

    state = state.copyWith(
      lastReadByRoomId: {
        ...state.lastReadByRoomId,
        roomId: effectiveReadAt,
      },
    );

    final userId = ref.read(authNotifierProvider).user?.id;
    if (userId == null || userId.isEmpty) return;
    try {
      await ref
          .read(secureStorageProvider)
          .saveChatRoomLastRead(
            roomId: roomId,
            userId: userId,
            readAt: effectiveReadAt,
          );
    } catch (_) {}
  }
}

class ChatMessagesState {
  final bool isLoading;
  final String? errorMessage;
  final String? currentRoomId;
  final List<ChatMessageModel> messages;

  const ChatMessagesState({
    this.isLoading = false,
    this.errorMessage,
    this.currentRoomId,
    this.messages = const [],
  });

  ChatMessagesState copyWith({
    bool? isLoading,
    String? errorMessage,
    String? currentRoomId,
    List<ChatMessageModel>? messages,
  }) {
    return ChatMessagesState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      currentRoomId: currentRoomId ?? this.currentRoomId,
      messages: messages ?? this.messages,
    );
  }
}

final chatMessagesNotifierProvider =
    NotifierProvider<ChatMessagesNotifier, ChatMessagesState>(
      ChatMessagesNotifier.new,
    );

class ChatMessagesNotifier extends Notifier<ChatMessagesState> {
  @override
  ChatMessagesState build() {
    ref.onDispose(() => _readGeneration++);
    return const ChatMessagesState();
  }

  ChatRepository get _repository => ref.read(chatRepositoryProvider);

  int _readGeneration = 0;

  Future<void> fetchMessages(String roomId) async {
    final generation = ++_readGeneration;
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      currentRoomId: roomId,
    );
    try {
      final messages = await _repository.getMessages(roomId);
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(isLoading: false, messages: messages);
    } catch (e) {
      if (!ref.mounted || generation != _readGeneration) return;
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  Future<bool> sendMessage(String roomId, String content) async {
    if (content.trim().isEmpty) return false;

    final tempId = DateTime.now().millisecondsSinceEpoch.toString();
    final optimisticMsg = ChatMessageModel(
      id: tempId,
      conversationId: roomId,
      senderId: 'ME',
      messageContent: content,
      sentAt: DateTime.now().toIso8601String(),
    );

    final currentMessages = state.messages;
    state = state.copyWith(messages: [...currentMessages, optimisticMsg]);

    try {
      final sent = await _repository.sendMessage(roomId, content);
      final updated = state.messages
          .map((m) => m.id == tempId ? sent : m)
          .toList();
      state = state.copyWith(messages: updated);
      return true;
    } on ChatSafetyBlockedException catch (blocked) {
      if (blocked.blockedMessage != null) {
        final blockedMsg = blocked.blockedMessage!;
        final alreadyExists = currentMessages.any((m) => m.id == blockedMsg.id);
        final updated = alreadyExists
            ? currentMessages
            : state.messages.map((m) => m.id == tempId ? blockedMsg : m).toList();
        state = state.copyWith(messages: updated);
      } else {
        state = state.copyWith(messages: currentMessages);
      }
      rethrow;
    } catch (e) {
      state = state.copyWith(messages: currentMessages);
      return false;
    }
  }
}
