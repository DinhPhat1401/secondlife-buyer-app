import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/chat_repository.dart';
import '../../domain/chat_models.dart';
import '../../../inspection/domain/inspection_models.dart';
import 'chat_conversation_screen.dart';

class ChatPostResolverScreen extends ConsumerStatefulWidget {
  final String? postId;
  final String? roomId;
  final InspectionProposalDraft? initialInspectionDraft;

  const ChatPostResolverScreen({
    super.key,
    this.postId,
    this.roomId,
    this.initialInspectionDraft,
  });

  @override
  ConsumerState<ChatPostResolverScreen> createState() => _ChatPostResolverScreenState();
}

class _ChatPostResolverScreenState extends ConsumerState<ChatPostResolverScreen> {
  bool _isLoading = true;
  String? _error;
  ChatRoomModel? _resolvedRoom;

  @override
  void initState() {
    super.initState();
    _resolveRoom();
  }

  Future<void> _resolveRoom() async {
    if (widget.roomId != null && widget.roomId!.isNotEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
      return;
    }

    if (widget.postId == null || widget.postId!.isEmpty) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Không tìm thấy thông tin sản phẩm để chat';
        });
      }
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final repo = ref.read(chatRepositoryProvider);
      final room = await repo.getOrCreateRoom(widget.postId!);
      if (mounted) {
        setState(() {
          _resolvedRoom = room;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = 'Không thể mở cuộc trò chuyện: ${e.toString()}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Đang kết nối người bán...'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
        ),
        body: const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: 16),
              Text(
                'Đang tạo cuộc trò chuyện với người bán...',
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('Tin nhắn'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => context.pop(),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.chat_bubble_outline_rounded, size: 56, color: AppColors.textSecondary),
                const SizedBox(height: 16),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  onPressed: _resolveRoom,
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final roomId = _resolvedRoom?.id ?? widget.roomId ?? '';
    return ChatConversationScreen(
      roomId: roomId,
      room: _resolvedRoom,
      initialInspectionDraft: widget.initialInspectionDraft,
    );
  }
}
