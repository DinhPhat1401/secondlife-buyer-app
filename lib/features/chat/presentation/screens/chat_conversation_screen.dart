import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../domain/chat_models.dart';
import '../chat_providers.dart';
import '../../../negotiations/domain/negotiation_model.dart';
import '../../../negotiations/presentation/negotiation_providers.dart';
import '../../../negotiations/presentation/widgets/make_offer_dialog.dart';
import '../../../inspection/domain/inspection_models.dart';
import '../../../inspection/presentation/inspection_providers.dart';
import '../../../marketplace/presentation/marketplace_providers.dart';
import '../widgets/inspection_proposal_composer_dialog.dart';

class ChatConversationScreen extends ConsumerStatefulWidget {
  final String roomId;
  final ChatRoomModel? room;
  final InspectionProposalDraft? initialInspectionDraft;

  const ChatConversationScreen({
    super.key,
    required this.roomId,
    this.room,
    this.initialInspectionDraft,
  });

  @override
  ConsumerState<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends ConsumerState<ChatConversationScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;
  bool _didOpenInspectionDraft = false;
  bool _inspectionDraftSubmitted = false;
  InspectionProposalDraft? _inspectionDraft;
  int _lastDisplayedMessageCount = 0;

  final NumberFormat _currencyFormatter =
      NumberFormat.currency(locale: 'vi_VN', symbol: 'đ', decimalDigits: 0);

  @override
  void initState() {
    super.initState();
    _inspectionDraft = widget.initialInspectionDraft;
    Future.microtask(() async {
      await ref.read(chatMessagesNotifierProvider.notifier).fetchMessages(widget.roomId);
      ref.read(buyerNegotiationsNotifierProvider.notifier).fetchNegotiations();
      if (widget.initialInspectionDraft != null) {
        _openInspectionProposal(widget.initialInspectionDraft!);
      }
    });
  }

  Future<void> _openInspectionProposal(InspectionProposalDraft draft) async {
    if (_didOpenInspectionDraft || !mounted) return;
    _didOpenInspectionDraft = true;
    final order = await showDialog<InspectionOrderModel>(
      context: context,
      barrierDismissible: false,
      builder: (_) => InspectionProposalComposerDialog(
        draft: draft,
        onSubmit: (request) async {
          final created = await ref
              .read(inspectionSubmissionNotifierProvider.notifier)
              .submitInspection(request);
          if (created == null) {
            final error = ref.read(inspectionSubmissionNotifierProvider).errorMessage;
            throw Exception(error ?? 'Không thể gửi đề xuất kiểm định.');
          }
          return created;
        },
      ),
    );
    _didOpenInspectionDraft = false;

    if (order == null) {
      return;
    }
    if (!mounted) return;
    setState(() {
      _inspectionDraftSubmitted = true;
      _inspectionDraft = InspectionProposalDraft(
        request: draft.request.copyWith(feePayer: order.feePayer),
        quote: draft.quote,
        centerName: draft.centerName,
      );
    });
    final estimatedFee = draft.quote.getTotalFee(order.orderType);
    final systemPayload = <String, dynamic>{
      'type': 'INSPECTION_PROPOSAL',
      'orderId': order.id,
      'status': 'WAITING_SELLER_APPROVAL',
      'orderStatus': order.status,
      'method': order.orderType.code,
      'feeSplit': order.feePayer.code,
      'feePayer': order.feePayer.code,
      if (order.buyerFeePercent != null)
        'buyerFeePercent': order.buyerFeePercent,
      'buyerFeeShare': order.buyerFeeShare,
      'sellerFeeShare': order.sellerFeeShare,
      'estimatedFeeVnd': estimatedFee,
      'centerId': draft.request.inspectionCenterId,
      'centerName': draft.centerName,
      'proposedByRole': 'buyer',
    };
    final messages = ref.read(chatMessagesNotifierProvider.notifier);
    final systemSent = await messages.sendMessage(
      widget.roomId,
      'SYSTEM: ${jsonEncode(systemPayload)}',
    );
    if (mounted) {
      if (!systemSent) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Đề xuất đã tạo nhưng chưa gửi được vào chat. Vui lòng tải lại tin nhắn.')),
        );
        messages.fetchMessages(widget.roomId);
      } else {
        _scrollToBottom();
      }
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _handleSendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isSending) return;

    setState(() => _isSending = true);
    _messageController.clear();

    final success = await ref
        .read(chatMessagesNotifierProvider.notifier)
        .sendMessage(widget.roomId, text);

    setState(() => _isSending = false);

    if (success) {
      _scrollToBottom();
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể gửi tin nhắn. Vui lòng thử lại.')),
      );
    }
  }

  Future<void> _openMakeOfferDialog({
    double? lastOfferPrice,
    String? lastOfferStatus,
  }) async {
    final room = widget.room;
    if (room == null || room.postId.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Không tìm thấy thông tin sản phẩm để trả giá.'),
          ),
        );
      }
      return;
    }

    double? originalPrice = room.postPrice;
    String productTitle = room.postTitle ?? 'Sản phẩm';
    if (originalPrice == null || originalPrice <= 0) {
      try {
        final detail = await ref.read(postDetailProvider(room.postId).future);
        originalPrice = detail.price;
        if (detail.title.isNotEmpty) {
          productTitle = detail.title;
        }
      } catch (_) {}
    }

    if (!mounted) return;
    if (originalPrice == null || originalPrice <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không thể tải giá niêm yết của sản phẩm. Vui lòng mở lại trang sản phẩm để trả giá.',
          ),
        ),
      );
      return;
    }

    final created = await showDialog<NegotiationModel>(
      context: context,
      builder: (_) => MakeOfferDialog(
        postId: room.postId,
        productTitle: productTitle,
        originalPrice: originalPrice!,
        lastOfferPrice: lastOfferPrice,
        lastOfferStatus: lastOfferStatus,
      ),
    );

    if (created != null && mounted) {
      ref.read(chatMessagesNotifierProvider.notifier).fetchMessages(widget.roomId);
      ref.read(buyerNegotiationsNotifierProvider.notifier).fetchNegotiations();
    }
  }

  Future<void> _handleCancelOffer(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hủy đề xuất trả giá?'),
        content: const Text('Bạn có chắc chắn muốn hủy yêu cầu thương lượng mức giá này không?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Không')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hủy đề xuất', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final success = await ref.read(buyerNegotiationsNotifierProvider.notifier).cancelOffer(id);
      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã hủy đề xuất giá thành công!'), backgroundColor: AppColors.textSecondary),
          );
          ref.read(chatMessagesNotifierProvider.notifier).fetchMessages(widget.roomId);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Không thể hủy đề xuất giá. Vui lòng thử lại!'), backgroundColor: AppColors.error),
          );
        }
      }
    }
  }

  String get _partnerName {
    final myId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
    if (widget.room != null) {
      if (myId != null && myId == widget.room!.buyerId) {
        return widget.room!.sellerName.isNotEmpty ? widget.room!.sellerName : 'Người bán';
      }
      if (myId != null && myId == widget.room!.sellerId) {
        return widget.room!.buyerName.isNotEmpty ? widget.room!.buyerName : 'Người mua';
      }
      return widget.room!.sellerName.isNotEmpty ? widget.room!.sellerName : 'Người bán';
    }
    return 'Người bán';
  }

  String? get _partnerAvatar {
    final myId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
    if (widget.room != null) {
      if (myId != null && myId == widget.room!.buyerId) {
        return widget.room!.sellerAvatar;
      }
      if (myId != null && myId == widget.room!.sellerId) {
        return widget.room!.buyerAvatar;
      }
      return widget.room!.sellerAvatar;
    }
    return null;
  }

  NegotiationModel? _findNegotiationForMessage(
    ChatMessageModel msg,
    List<NegotiationModel> negotiations,
  ) {
    final negId = msg.offerNegotiationId;
    if (negId != null && negId.isNotEmpty) {
      for (final n in negotiations) {
        if (n.id == negId) return n;
      }
    }

    final price = msg.offerPrice;
    if (price != null) {
      final postId = widget.room?.postId;
      for (final n in negotiations) {
        if ((postId == null || n.postId == postId) && (n.offeredPrice - price).abs() < 1) {
          return n;
        }
      }
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final messagesState = ref.watch(chatMessagesNotifierProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primary.withValues(alpha: 0.15),
              backgroundImage: _partnerAvatar != null && _partnerAvatar!.isNotEmpty
                  ? NetworkImage(_partnerAvatar!)
                  : null,
              child: _partnerAvatar == null || _partnerAvatar!.isEmpty
                  ? Text(
                      _partnerName.isNotEmpty ? _partnerName[0].toUpperCase() : 'B',
                      style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.bold),
                    )
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _partnerName,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Text(
                    'Người bán SecondLife',
                    style: TextStyle(fontSize: 11, color: AppColors.success, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Tải lại',
            onPressed: () {
              ref.read(chatMessagesNotifierProvider.notifier).fetchMessages(widget.roomId);
              ref.read(buyerNegotiationsNotifierProvider.notifier).fetchNegotiations();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (widget.room?.postTitle != null) _buildProductBanner(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              border: Border(
                bottom: BorderSide(color: Colors.amber.shade200),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.verified_user_outlined,
                  size: 15,
                  color: Colors.amber.shade900,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Không chia sẻ SĐT/STK hoặc chuyển khoản ngoài sàn. Giao dịch qua Ví Escrow SecondLife để được bảo vệ.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Colors.amber.shade900,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _buildMessagesList(messagesState),
          ),
          _buildInputBar(),
        ],
      ),
    );
  }

  Widget _buildMessagesList(ChatMessagesState messagesState) {
    if (messagesState.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    if (messagesState.errorMessage != null) {
      return Center(
        child: Text('Lỗi tải tin nhắn: ${messagesState.errorMessage}',
            style: const TextStyle(color: AppColors.textSecondary)),
      );
    }

    final messages = messagesState.messages;

    if (messages.isEmpty) {
      _lastDisplayedMessageCount = 0;
      return Center(
        child: Text(
          'Chưa có tin nhắn nào. Hãy gửi lời chào đến $_partnerName!',
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      );
    }

    // Older app versions sent a text summary immediately after the proposal
    // card. The card already contains that information, so hide the duplicate.
    final legacyInspectionSummary = RegExp(
      r'^Mình đề xuất kiểm định (tại nhà người bán|tại Hub) với tổng phí dự kiến .+; phương án chia phí: .+\. Mình chưa thanh toán, nhờ bạn xem và phản hồi giúp nhé\.$',
    );
    final messagesWithoutLegacySummaries = <ChatMessageModel>[];
    for (var index = 0; index < messages.length; index++) {
      final message = messages[index];
      final previous = index > 0 ? messages[index - 1] : null;
      final isDuplicateInspectionSummary =
          !message.isSystem &&
          previous != null &&
          previous.isInspectionProposal &&
          previous.conversationId == message.conversationId &&
          previous.senderId == message.senderId &&
          legacyInspectionSummary.hasMatch(message.messageContent.trim());
      if (!isDuplicateInspectionSummary) {
        messagesWithoutLegacySummaries.add(message);
      }
    }

    // Deduplicate duplicate/consecutive offer messages
    final List<ChatMessageModel> filtered = [];
    final Set<String> seenOfferKeys = {};

    for (final msg in messagesWithoutLegacySummaries.reversed) {
      if (msg.isSystem && msg.isOffer) {
        final price = msg.offerPrice ?? 0.0;
        final negId = msg.offerNegotiationId ?? '';
        final key = negId.isNotEmpty ? negId : 'p_${price.toStringAsFixed(0)}';
        if (seenOfferKeys.contains(key)) {
          continue; // Skip duplicate offer bubble
        }
        seenOfferKeys.add(key);
      }
      if (msg.isSystem && msg.isInspectionProposal) {
        final orderId = msg.inspectionProposalOrderId ?? '';
        final key = orderId.isNotEmpty ? 'insp_$orderId' : 'insp_${msg.sentAt}';
        if (seenOfferKeys.contains(key)) {
          continue;
        }
        seenOfferKeys.add(key);
      }
      filtered.add(msg);
    }
    final displayMessages = filtered.reversed.toList();
    if (displayMessages.length != _lastDisplayedMessageCount) {
      _lastDisplayedMessageCount = displayMessages.length;
      _scrollToBottom();
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: displayMessages.length,
      itemBuilder: (context, index) {
        final msg = displayMessages[index];
        return _buildMessageItem(msg);
      },
    );
  }

  Widget _buildProductBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: AppColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () {
                final postId = widget.room?.postId;
                if (postId != null && postId.isNotEmpty) {
                  context.push('/products/$postId');
                }
              },
              borderRadius: BorderRadius.circular(8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: widget.room?.postImageUrl != null
                        ? Image.network(
                            widget.room!.postImageUrl!,
                            width: 38,
                            height: 38,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) => _buildPlaceholderSquare(),
                          )
                        : _buildPlaceholderSquare(),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.room!.postTitle!,
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (widget.room?.postPrice != null)
                          Text(
                            _currencyFormatter.format(widget.room!.postPrice),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.primary),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            icon: const Icon(Icons.handshake_rounded, size: 14),
            label: const Text('Trả Giá', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
            onPressed: () => _openMakeOfferDialog(),
          ),
          const SizedBox(width: 6),
          IconButton(
            icon: const Icon(Icons.history_rounded, size: 20, color: AppColors.primary),
            tooltip: 'Lịch sử trả giá',
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(),
            onPressed: () => context.push('/negotiations'),
          ),
        ],
      ),
    );
  }

  Widget _buildPlaceholderSquare() {
    return Container(
      width: 38,
      height: 38,
      color: AppColors.divider,
      child: const Icon(Icons.kitchen_outlined, size: 20, color: AppColors.textMuted),
    );
  }

  Widget _buildMessageItem(ChatMessageModel msg) {
    if (msg.isSystem) {
      if (msg.isInspectionProposal) {
        return _buildInspectionProposalBubble(msg);
      }
      if (msg.isOffer) {
        return _buildSystemOfferBubble(msg);
      }
      return _buildGenericSystemBubble(msg);
    }

    final myId = ref.read(authNotifierProvider).user?.id;
    final isMe = msg.senderId == 'ME' ||
        (myId != null && myId.isNotEmpty && msg.senderId == myId) ||
        (widget.room != null && widget.room!.buyerId.isNotEmpty && msg.senderId == widget.room!.buyerId);

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: isMe ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(14),
            topRight: const Radius.circular(14),
            bottomLeft: Radius.circular(isMe ? 14 : 2),
            bottomRight: Radius.circular(isMe ? 2 : 14),
          ),
          border: isMe ? null : Border.all(color: AppColors.divider),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Text(
              msg.messageContent,
              style: TextStyle(
                color: isMe ? Colors.white : AppColors.textPrimary,
                fontSize: 14,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _formatMessageTime(msg.sentAt),
              style: TextStyle(
                color: isMe ? Colors.white.withValues(alpha: 0.7) : AppColors.textMuted,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInspectionProposalBubble(ChatMessageModel msg) {
    final payload = msg.inspectionProposalPayload ?? {};
    final status = (payload['status']?.toString() ?? 'PENDING').toUpperCase();
    final orderId = payload['orderId']?.toString() ?? '';
    final method = payload['method']?.toString() ?? 'AT_CENTER';
    final isAtHome = method.toUpperCase() == 'AT_HOME';
    final feeSplit = (payload['feeSplit'] ?? payload['feePayer'])?.toString().toUpperCase() ?? 'BUYER_100';
    final rawFee =
        payload['estimatedFeeVnd'] ??
        payload['totalAtCenterFee'] ??
        payload['baseInspectionFee'];
    final totalFee = rawFee is num
        ? rawFee.toDouble()
        : (rawFee is String ? double.tryParse(rawFee) ?? 0.0 : 0.0);
    final rawBuyerPercent = payload['buyerFeePercent'];
    final buyerFeePercent = rawBuyerPercent is num
        ? rawBuyerPercent.toInt()
        : (rawBuyerPercent is String ? int.tryParse(rawBuyerPercent) : null);
    final buyerFeeShare = (payload['buyerFeeShare'] as num?)?.toDouble();
    final centerName = payload['centerName']?.toString();

    final isAccepted = status == 'ACCEPTED';
    final isRejected = status == 'REJECTED';
    final isCancelled = status == 'CANCELLED';
    final isPending = status == 'PENDING' || status == 'WAITING_SELLER_APPROVAL';

    final Color bgColor;
    final Color borderColor;
    final Color accentColor;
    final String statusLabel;
    final Color statusTextColor;
    final Color statusBgColor;

    if (isAccepted) {
      bgColor = const Color(0xFFF0FDF4);
      borderColor = const Color(0xFFBBF7D0);
      accentColor = const Color(0xFF16A34A);
      statusLabel = 'Đã chấp thuận';
      statusTextColor = const Color(0xFF15803D);
      statusBgColor = const Color(0xFFDCFCE7);
    } else if (isRejected) {
      bgColor = const Color(0xFFFFF1F2);
      borderColor = const Color(0xFFFECDD3);
      accentColor = const Color(0xFFE11D48);
      statusLabel = 'Đã từ chối';
      statusTextColor = const Color(0xFFBE123C);
      statusBgColor = const Color(0xFFFFE4E6);
    } else if (isCancelled) {
      bgColor = const Color(0xFFF9FAFB);
      borderColor = const Color(0xFFE5E7EB);
      accentColor = AppColors.textMuted;
      statusLabel = 'Đã hủy';
      statusTextColor = AppColors.textSecondary;
      statusBgColor = const Color(0xFFF3F4F6);
    } else {
      bgColor = const Color(0xFFEFF6FF);
      borderColor = const Color(0xFFBFDBFE);
      accentColor = const Color(0xFF2563EB);
      statusLabel = 'Chờ người bán phản hồi';
      statusTextColor = const Color(0xFF1D4ED8);
      statusBgColor = const Color(0xFFDBEAFE);
    }

    final feeSplitText = buyerFeePercent != null
        ? 'Người mua $buyerFeePercent% / Người bán ${100 - buyerFeePercent}%'
        : (feeSplit == 'BUYER_100' || feeSplit == 'BUYER_PAYS')
        ? 'Người mua chịu 100%'
        : (feeSplit == 'SELLER_100' || feeSplit == 'SELLER_PAYS')
            ? 'Người bán chịu 100%'
            : 'Hai bên chia đôi 50/50';

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.90),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(color: borderColor, width: 1.2),
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.verified_outlined, color: accentColor, size: 18),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ĐỀ XUẤT KIỂM ĐỊNH SẢN PHẨM',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: accentColor,
                          letterSpacing: 0.2,
                        ),
                      ),
                      if (orderId.isNotEmpty)
                        Text(
                          'Mã đơn: #${orderId.length > 8 ? orderId.substring(0, 8) : orderId}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: statusBgColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: statusTextColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: borderColor.withValues(alpha: 0.6)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(isAtHome ? Icons.home_outlined : Icons.storefront_outlined,
                          size: 15, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      const Text(
                        'Hình thức: ',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      Expanded(
                        child: Text(
                          isAtHome
                              ? 'KTV kiểm định tại nhà'
                              : 'Tại Hub (${centerName ?? 'Trung tâm SecondLife'})',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.pie_chart_outline_rounded,
                          size: 15, color: AppColors.textSecondary),
                      const SizedBox(width: 6),
                      const Text(
                        'Phân chia phí: ',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                      Expanded(
                        child: Text(
                          feeSplitText,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (totalFee > 0) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.payments_outlined,
                            size: 15, color: AppColors.textSecondary),
                        const SizedBox(width: 6),
                        const Text(
                          'Tổng phí dự kiến: ',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                        ),
                        Expanded(
                          child: Text(
                            _currencyFormatter.format(totalFee),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (buyerFeeShare != null && buyerFeeShare > 0) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const SizedBox(width: 21),
                        const Text(
                          'Phần bạn cần trả: ',
                          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                        Text(
                          _currencyFormatter.format(buyerFeeShare),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: accentColor,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                icon: const Icon(Icons.assignment_outlined, size: 16),
                label: Text(
                  isPending ? 'Theo Dõi Đơn Kiểm Định' : 'Xem Chi Tiết Đơn Kiểm Định',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                onPressed: () => context.push('/inspection-orders'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGenericSystemBubble(ChatMessageModel msg) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.85),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFF3F4F6),
          border: Border.all(color: const Color(0xFFE5E7EB)),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          msg.cleanText,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.textSecondary,
          ),
          softWrap: true,
        ),
      ),
    );
  }

  Widget _buildSystemOfferBubble(ChatMessageModel msg) {
    final negotiationsState = ref.watch(buyerNegotiationsNotifierProvider);
    final neg = _findNegotiationForMessage(msg, negotiationsState.negotiations);
    final status = (neg?.status ?? msg.offerStatus ?? 'PENDING').toUpperCase();
    final offeredPrice = neg?.offeredPrice ?? msg.offerPrice ?? 0.0;
    final originalPrice = neg?.originalPrice ?? widget.room?.postPrice;
    final savings = (originalPrice != null && originalPrice > offeredPrice)
        ? (originalPrice - offeredPrice)
        : null;

    final isRejected = status == 'REJECTED';
    final isCompleted = status == 'COMPLETED';
    final isExpired =
        status == 'EXPIRED' ||
        ((status == 'ACCEPTED' || status == 'PENDING') &&
            (neg?.isEffectivelyExpired ?? false));
    final isAccepted = status == 'ACCEPTED' && !isExpired;
    final isPending = status == 'PENDING' && !isExpired;
    final isCancelled = status == 'CANCELLED';

    // Container styling based on status
    final Color bgColor;
    final Color borderColor;
    if (isRejected) {
      bgColor = const Color(0xFFFFF1F2);
      borderColor = const Color(0xFFFECDD3);
    } else if (isAccepted || isCompleted) {
      bgColor = const Color(0xFFF0FDF4);
      borderColor = const Color(0xFFBBF7D0);
    } else if (isCancelled || isExpired) {
      bgColor = const Color(0xFFF9FAFB);
      borderColor = const Color(0xFFE5E7EB);
    } else {
      bgColor = const Color(0xFFFEFCE8);
      borderColor = const Color(0xFFFDE68A);
    }

    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: bgColor,
          border: Border.all(color: borderColor, width: 1.2),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.02),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header tag
            if (isRejected)
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.cancel_outlined, color: Color(0xFFE11D48), size: 16),
                  SizedBox(width: 6),
                  Text(
                    'ĐỀ XUẤT GIÁ ĐÃ BỊ TỪ CHỐI',
                    style: TextStyle(
                      color: Color(0xFFBE123C),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              )
            else if (isCompleted)
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.verified_rounded, color: Color(0xFF0F766E), size: 16),
                  SizedBox(width: 6),
                  Text(
                    'ĐỀ XUẤT GIÁ ĐÃ HOÀN TẤT ĐƠN',
                    style: TextStyle(
                      color: Color(0xFF0F766E),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              )
            else if (isAccepted)
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_rounded, color: Color(0xFF16A34A), size: 16),
                  SizedBox(width: 6),
                  Text(
                    'ĐỀ XUẤT GIÁ ĐÃ ĐƯỢC CHẤP THUẬN!',
                    style: TextStyle(
                      color: Color(0xFF15803D),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              )
            else if (isExpired)
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.timer_off_outlined, color: AppColors.textMuted, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'ĐỀ XUẤT GIÁ ĐÃ HẾT HẠN',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              )
            else if (isCancelled)
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.remove_circle_outline, color: AppColors.textMuted, size: 16),
                  SizedBox(width: 6),
                  Text(
                    'ĐỀ XUẤT GIÁ ĐÃ HỦY',
                    style: TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              )
            else
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.local_offer_outlined, color: Color(0xFFD97706), size: 15),
                  SizedBox(width: 4),
                  Icon(Icons.handshake_rounded, color: Color(0xFFD97706), size: 15),
                  SizedBox(width: 6),
                  Text(
                    'ĐỀ XUẤT THƯƠNG LƯỢNG GIÁ MỚI',
                    style: TextStyle(
                      color: Color(0xFF92400E),
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.3,
                    ),
                  ),
                ],
              ),

            const SizedBox(height: 8),

            // Price Row
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(
                  _currencyFormatter.format(offeredPrice),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: isRejected
                        ? const Color(0xFF881337)
                        : (isAccepted || isCompleted)
                            ? const Color(0xFF15803D)
                            : (isExpired || isCancelled)
                                ? AppColors.textSecondary
                                : const Color(0xFF854D0E),
                  ),
                ),
                if (originalPrice != null)
                  Text(
                    _currencyFormatter.format(originalPrice),
                    style: const TextStyle(
                      fontSize: 13,
                      decoration: TextDecoration.lineThrough,
                      color: Color(0xFF9CA3AF),
                    ),
                  ),
                if (savings != null && savings > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDCFCE7),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFBBF7D0)),
                    ),
                    child: Text(
                      'Tiết kiệm ${_currencyFormatter.format(savings)}',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 8),

            // Subtitle Description
            Text(
              isRejected
                  ? 'Mức giá đề xuất chưa phù hợp với người bán. Bạn có thể gửi lại mức giá khác hợp lý hơn.'
                  : isCompleted
                      ? 'Bạn đã đặt mua sản phẩm thành công theo mức giá thương lượng này.'
                      : isAccepted
                          ? 'Người bán đã đồng ý mức giá này. Hãy đặt mua ngay để chốt đơn!'
                          : isExpired
                              ? 'Đề xuất thương lượng này đã hết hiệu lực.'
                              : isCancelled
                                  ? 'Yêu cầu trả giá này đã được hủy bỏ.'
                                  : 'Đề xuất đã được gửi tới người bán, đang chờ phản hồi...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: isRejected
                    ? const Color(0xFF7F1D1D)
                    : (isAccepted || isCompleted)
                        ? const Color(0xFF14532D)
                        : Colors.grey.shade700,
                height: 1.3,
              ),
            ),

            const SizedBox(height: 12),

            // Action Button
            if (isRejected)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text(
                  'Đề xuất giá khác',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                onPressed: () => _openMakeOfferDialog(
                  lastOfferPrice: offeredPrice,
                  lastOfferStatus: 'REJECTED',
                ),
              )
            else if (isCompleted)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F766E),
                  side: const BorderSide(color: Color(0xFF99F6E4)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                ),
                icon: const Icon(Icons.receipt_long_outlined, size: 16),
                label: const Text(
                  'Xem đơn mua',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                onPressed: () => context.go('/orders'),
              )
            else if (isAccepted)
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.success,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                ),
                icon: const Icon(Icons.shopping_bag_outlined, size: 16),
                label: const Text(
                  'Mua ngay giá này',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                ),
                onPressed: () {
                  final postId = (neg?.postId.isNotEmpty == true)
                      ? neg!.postId
                      : (widget.room?.postId ?? '');
                  if (postId.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Không tìm thấy mã sản phẩm. Vui lòng mở đơn trả giá trong Lịch sử trả giá.',
                        ),
                      ),
                    );
                    return;
                  }
                  final nId = neg?.id ?? msg.offerNegotiationId ?? '';
                  final query = nId.isNotEmpty
                      ? 'postId=${Uri.encodeComponent(postId)}&negotiationId=${Uri.encodeComponent(nId)}'
                      : 'postId=${Uri.encodeComponent(postId)}';
                  context.push('/checkout?$query');
                },
              )
            else if (isExpired)
              TextButton.icon(
                onPressed: widget.room?.postId.isNotEmpty == true
                    ? () => _openMakeOfferDialog()
                    : () => context.push('/negotiations'),
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: Text(
                  widget.room?.postId.isNotEmpty == true
                      ? 'Gửi đề xuất giá mới'
                      : 'Xem danh sách trả giá',
                  style: const TextStyle(fontSize: 12),
                ),
              )
            else if (isPending)
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.error,
                  side: const BorderSide(color: Color(0xFFFECDD3)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                ),
                icon: const Icon(Icons.close, size: 14, color: AppColors.error),
                label: const Text(
                  'Hủy đề xuất thương lượng',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                onPressed: () {
                  final nId = neg?.id ?? msg.offerNegotiationId;
                  if (nId != null) {
                    _handleCancelOffer(nId);
                  } else {
                    context.push('/negotiations');
                  }
                },
              )
            else
              TextButton(
                onPressed: () => context.push('/negotiations'),
                child: const Text('Xem danh sách trả giá', style: TextStyle(fontSize: 12)),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputBar() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: AppColors.divider)),
        ),
        child: Row(
          children: [
            // Quick make-offer icon button
            if (widget.room != null && widget.room!.postId.isNotEmpty)
              IconButton(
                icon: const Icon(Icons.handshake_outlined, color: AppColors.primary, size: 22),
                tooltip: 'Đề xuất giá',
                onPressed: () => _openMakeOfferDialog(),
              ),
            if (_inspectionDraft != null)
              TextButton.icon(
                onPressed: () => _openInspectionProposal(_inspectionDraft!),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF0D9488),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                ),
                icon: const Icon(Icons.verified_user_outlined, size: 19),
                label: Text(_inspectionDraftSubmitted ? 'Gửi lại' : 'Kiểm định'),
              ),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(24),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: _messageController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _handleSendMessage(),
                  decoration: const InputDecoration(
                    hintText: 'Nhắn tin thương lượng...',
                    hintStyle: TextStyle(fontSize: 14, color: AppColors.textMuted),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              icon: _isSending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    )
                  : const Icon(Icons.send_rounded, color: AppColors.primary),
              onPressed: _handleSendMessage,
            ),
          ],
        ),
      ),
    );
  }

  String _formatMessageTime(String raw) {
    try {
      final date = DateTime.parse(raw).toLocal();
      return DateFormat('HH:mm').format(date);
    } catch (_) {
      return '';
    }
  }
}
