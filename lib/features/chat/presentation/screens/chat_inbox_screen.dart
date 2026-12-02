import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../domain/chat_models.dart';
import '../chat_providers.dart';

class ChatInboxScreen extends ConsumerStatefulWidget {
  const ChatInboxScreen({super.key});

  @override
  ConsumerState<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends ConsumerState<ChatInboxScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatRoomsNotifierProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Flexible(
              child: Text(
                'Tin Nhắn & Đàm Phán',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
            ),
            if (chatState.unreadCount > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${chatState.unreadCount}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ],
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.handshake_outlined, color: AppColors.primary),
            tooltip: 'Yêu cầu trả giá',
            onPressed: () => context.push('/negotiations'),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () =>
                ref.read(chatRoomsNotifierProvider.notifier).fetchRooms(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search bar
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Tìm người bán, sản phẩm hoặc nội dung tin nhắn...',
                hintStyle: const TextStyle(fontSize: 13),
                prefixIcon: const Icon(Icons.search_rounded, size: 20),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      )
                    : null,
                isDense: true,
                filled: true,
                fillColor: const Color(0xFFF3F4F6),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // Banner directing to Negotiations
          InkWell(
            onTap: () => context.push('/negotiations'),
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFFF3E0), Color(0xFFFFE0B2)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFCC80)),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.local_offer_outlined,
                    color: Color(0xFFE65100),
                    size: 24,
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Yêu Cầu Thương Lượng Giá',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFE65100),
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          'Xem các đề xuất trả giá bạn đã gửi cho người bán',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF795548),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: Color(0xFFE65100)),
                ],
              ),
            ),
          ),
          Expanded(child: _buildInboxContent(chatState)),
        ],
      ),
    );
  }

  Widget _buildInboxContent(ChatRoomsState chatState) {
    if (chatState.isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (chatState.errorMessage != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48, color: AppColors.error),
            const SizedBox(height: 12),
            Text(
              'Lỗi: ${chatState.errorMessage}',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () =>
                  ref.read(chatRoomsNotifierProvider.notifier).fetchRooms(),
              child: const Text('Thử lại'),
            ),
          ],
        ),
      );
    }

    final query = _searchController.text.trim().toLowerCase();
    final filteredRooms = query.isEmpty
        ? chatState.rooms
        : chatState.rooms.where((room) {
            return room.sellerName.toLowerCase().contains(query) ||
                room.buyerName.toLowerCase().contains(query) ||
                (room.postTitle ?? '').toLowerCase().contains(query) ||
                room.displayLastMessage.toLowerCase().contains(query);
          }).toList();

    if (filteredRooms.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 64,
                color: AppColors.textMuted.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 12),
              Text(
                chatState.rooms.isEmpty
                    ? 'Chưa có tin nhắn nào'
                    : 'Không tìm thấy cuộc trò chuyện phù hợp',
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                chatState.rooms.isEmpty
                    ? 'Khi bạn liên hệ hỏi mua sản phẩm từ người bán, cuộc trò chuyện sẽ hiện ở đây'
                    : 'Thử tìm với tên người bán hoặc tên sản phẩm khác.',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () =>
          ref.read(chatRoomsNotifierProvider.notifier).fetchRooms(),
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        itemCount: filteredRooms.length,
        separatorBuilder: (context, index) =>
            const Divider(height: 1, indent: 68),
        itemBuilder: (context, index) {
          final room = filteredRooms[index];
          final isUnread = chatState.isRoomUnread(room);
          return _buildRoomTile(context, room, isUnread: isUnread);
        },
      ),
    );
  }

  Widget _buildRoomTile(
    BuildContext context,
    ChatRoomModel room, {
    required bool isUnread,
  }) {
    final myId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
    final isMeSeller = myId != null &&
        myId.isNotEmpty &&
        room.sellerId.isNotEmpty &&
        myId.toLowerCase() == room.sellerId.toLowerCase();
    final displayName = isMeSeller
        ? (room.buyerName.isNotEmpty ? room.buyerName : 'Người mua')
        : (room.sellerName.isNotEmpty ? room.sellerName : 'Người bán');
    final partnerAvatar = isMeSeller ? room.buyerAvatar : room.sellerAvatar;

    return ListTile(
      tileColor: isUnread ? const Color(0xFFFFFBF9) : null,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      onTap: () {
        ref.read(chatRoomsNotifierProvider.notifier).markRoomAsRead(room.id);
        context.push('/chats/${room.id}', extra: room);
      },
      leading: Stack(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
            backgroundImage:
                partnerAvatar != null && partnerAvatar.isNotEmpty
                ? NetworkImage(partnerAvatar)
                : null,
            child: (partnerAvatar == null || partnerAvatar.isEmpty)
                ? Text(
                    displayName.isNotEmpty ? displayName[0].toUpperCase() : 'B',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                    ),
                  )
                : null,
          ),
          if (room.postImageUrl != null && room.postImageUrl!.isNotEmpty)
            Positioned(
              right: 0,
              bottom: 0,
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 1.5),
                  image: DecorationImage(
                    image: NetworkImage(room.postImageUrl!),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
        ],
      ),
      title: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              displayName,
              style: TextStyle(
                fontWeight: isUnread ? FontWeight.w800 : FontWeight.bold,
                fontSize: 14,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (room.updatedAt != null)
            Text(
              _formatTime(room.updatedAt!),
              style: TextStyle(
                fontSize: 11,
                color: isUnread ? AppColors.primary : AppColors.textMuted,
                fontWeight: isUnread ? FontWeight.bold : FontWeight.normal,
              ),
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (room.postTitle != null) ...[
            const SizedBox(height: 2),
            Text(
              'Tin: ${room.postTitle}',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.primary,
                fontWeight: FontWeight.w500,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 2),
          Row(
            children: [
              Expanded(
                child: Text(
                  room.displayLastMessage,
                  style: TextStyle(
                    fontSize: 13,
                    color: isUnread
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontWeight: isUnread ? FontWeight.w600 : FontWeight.normal,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isUnread) ...[
                const SizedBox(width: 8),
                Container(
                  width: 9,
                  height: 9,
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  String _formatTime(String raw) {
    try {
      final date = DateTime.parse(raw).toLocal();
      final now = DateTime.now();
      if (date.day == now.day &&
          date.month == now.month &&
          date.year == now.year) {
        return DateFormat('HH:mm').format(date);
      }
      return DateFormat('dd/MM').format(date);
    } catch (_) {
      return '';
    }
  }
}
