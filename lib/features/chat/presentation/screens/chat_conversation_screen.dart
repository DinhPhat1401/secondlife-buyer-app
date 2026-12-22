import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../domain/chat_models.dart';
import '../../domain/chat_safety_models.dart';
import '../../data/chat_repository.dart';
import '../chat_providers.dart';
import '../widgets/chat_safety_widgets.dart';
import '../../../negotiations/domain/negotiation_model.dart';
import '../../../negotiations/presentation/negotiation_providers.dart';
import '../../../negotiations/presentation/widgets/make_offer_dialog.dart';
import '../../../inspection/domain/inspection_models.dart';
import '../../../inspection/presentation/inspection_providers.dart';
import '../../../marketplace/presentation/marketplace_providers.dart';
import '../widgets/inspection_proposal_composer_dialog.dart';
import '../../../trust/presentation/buyer_trust_providers.dart';
import '../../../trust/presentation/widgets/buyer_trust_status_banner.dart';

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

  static bool isOwnMessage(ChatMessageModel msg, String? currentUserId) {
    if (msg.senderId == 'ME') return true;
    return currentUserId != null &&
        currentUserId.isNotEmpty &&
        msg.senderId.toLowerCase() == currentUserId.toLowerCase();
  }

  static bool isLegacySyntheticNegotiationId(String negotiationId) {
    return negotiationId.startsWith('seller-offer-') ||
        negotiationId.startsWith('seller-sug-');
  }

  static DateTime? parseExpiryLocal(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    return DateTime.tryParse(raw.trim())?.toLocal();
  }

  static bool isOfferExpired(NegotiationModel? neg, ChatMessageModel? msg) {
    if (neg != null && neg.isEffectivelyExpired) return true;
    final exp = neg?.expiredAtLocal ?? parseExpiryLocal(msg?.offerExpiredAt);
    return exp != null && DateTime.now().isAfter(exp);
  }

  static List<ChatMessageModel> deduplicateMessages(
    List<ChatMessageModel> messages,
  ) {
    if (messages.isEmpty) return const [];

    // Older app versions sent a text summary immediately after the proposal
    // card. The card already contains that information, so hide the duplicate.
    final legacyInspectionSummary = RegExp(
      r'^Mình đề xuất kiểm định (tại nhà người bán|tại Hub|tại trung tâm kiểm định) với tổng phí dự kiến .+; phương án chia phí: .+\. Mình chưa thanh toán, nhờ bạn xem và phản hồi giúp nhé\.$',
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

    // Deduplicate duplicate/consecutive offer & inspection messages (keep latest)
    final List<ChatMessageModel> filtered = [];
    final Set<String> seenKeys = {};

    for (final msg in messagesWithoutLegacySummaries.reversed) {
      if (msg.isSystem && msg.isOffer) {
        final price = msg.offerPrice ?? 0.0;
        final negId = msg.offerNegotiationId ?? '';
        final key = negId.isNotEmpty ? negId : 'p_${price.toStringAsFixed(0)}';
        if (seenKeys.contains(key)) {
          continue;
        }
        seenKeys.add(key);
      }
      if (msg.isSystem && msg.isInspectionProposal) {
        final orderId = msg.inspectionProposalOrderId ?? '';
        final key = orderId.isNotEmpty ? 'insp_$orderId' : 'insp_${msg.sentAt}';
        if (seenKeys.contains(key)) {
          continue;
        }
        seenKeys.add(key);
      }
      filtered.add(msg);
    }
    return filtered.reversed.toList();
  }

  static bool computeHasPendingOffer({
    required List<NegotiationModel> postNegotiations,
    required List<ChatMessageModel> displayMessages,
  }) {
    if (postNegotiations.any((n) => n.isPending && !n.isEffectivelyExpired)) {
      return true;
    }

    final negById = {for (final n in postNegotiations) n.id: n};
    for (final msg in displayMessages) {
      if (!msg.isSystem || !msg.isOffer) continue;
      final negId = msg.offerNegotiationId;
      final matchedNeg =
          (negId != null && negId.isNotEmpty) ? negById[negId] : null;
      final effectiveStatus =
          (matchedNeg?.status ?? msg.offerStatus ?? '').toUpperCase();
      if (effectiveStatus == 'PENDING' && !isOfferExpired(matchedNeg, msg)) {
        return true;
      }
    }
    return false;
  }

  static bool computeHasAcceptedOrCompletedOffer({
    required List<NegotiationModel> postNegotiations,
    required List<ChatMessageModel> displayMessages,
  }) {
    if (postNegotiations.any(
      (n) => (n.isAccepted && !n.isEffectivelyExpired) || n.isCompleted,
    )) {
      return true;
    }

    final negById = {for (final n in postNegotiations) n.id: n};
    for (final msg in displayMessages) {
      if (!msg.isSystem || !msg.isOffer) continue;
      final negId = msg.offerNegotiationId;
      final matchedNeg =
          (negId != null && negId.isNotEmpty) ? negById[negId] : null;
      final effectiveStatus =
          (matchedNeg?.status ?? msg.offerStatus ?? '').toUpperCase();
      if (effectiveStatus == 'COMPLETED') return true;
      if (effectiveStatus == 'ACCEPTED' && !isOfferExpired(matchedNeg, msg)) {
        return true;
      }
    }
    return false;
  }

  /// Unified Buyer negotiation eligibility (syncs with Web FE & BE).
  static bool computeCanNegotiate({
    required double price,
    required String status,
    required bool hasPendingOffer,
    required bool hasAcceptedOrCompletedOffer,
  }) {
    final normStatus = status.trim().toUpperCase();
    return price > 0 &&
        normStatus == 'ACTIVE' &&
        !hasPendingOffer &&
        !hasAcceptedOrCompletedOffer;
  }

  /// Unified Buyer purchase eligibility (syncs with Web FE & BE).
  static bool computeCanBuy({
    required double price,
    required String status,
    String? acceptedNegId,
  }) {
    final normStatus = status.trim().toUpperCase();
    final hasAcceptedNeg =
        acceptedNegId != null && acceptedNegId.trim().isNotEmpty;
    return price > 0 &&
        (normStatus == 'ACTIVE' ||
            (normStatus == 'RESERVED' && hasAcceptedNeg));
  }

  @override
  ConsumerState<ChatConversationScreen> createState() =>
      _ChatConversationScreenState();
}

class _ChatConversationScreenState extends ConsumerState<ChatConversationScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;
  bool _isRespondingOffer = false;
  bool _didOpenInspectionDraft = false;
  bool _inspectionDraftSubmitted = false;
  InspectionProposalDraft? _inspectionDraft;
  int _lastDisplayedMessageCount = 0;
  ChatSafetyStatus? _safetyStatus;
  int _remainingMuteSeconds = 0;
  Timer? _muteTimer;

  final NumberFormat _currencyFormatter =
      NumberFormat.currency(locale: 'vi_VN', symbol: 'đ', decimalDigits: 0);

  @override
  void initState() {
    super.initState();
    _inspectionDraft = widget.initialInspectionDraft;
    Future.microtask(() async {
      if (!mounted) return;
      if (widget.room == null &&
          ref.read(chatRoomsNotifierProvider).rooms.isEmpty) {
        await ref.read(chatRoomsNotifierProvider.notifier).fetchRooms();
        if (!mounted) return;
      }
      await ref
          .read(chatMessagesNotifierProvider.notifier)
          .fetchMessages(widget.roomId);
      if (!mounted) return;
      await ref
          .read(chatRoomsNotifierProvider.notifier)
          .markRoomAsRead(widget.roomId);
      if (!mounted) return;
      ref.read(buyerNegotiationsNotifierProvider.notifier).fetchNegotiations();
      final resolvedPostId = _readResolvedRoom()?.postId ?? '';
      bool postLocked = false;
      if (resolvedPostId.isNotEmpty) {
        ref.invalidate(postDetailProvider(resolvedPostId));
        try {
          final freshDetail =
              await ref.read(postDetailProvider(resolvedPostId).future);
          if (!mounted) return;
          final freshSt = freshDetail.status.trim().toUpperCase();
          postLocked = freshSt == 'INACTIVE' || freshSt == 'RETURNING';
        } catch (_) {}
      }
      if (mounted && widget.initialInspectionDraft != null && !postLocked) {
        _openInspectionProposal(widget.initialInspectionDraft!);
      }
      await _initChatSafety();
    });
  }

  Future<void> _initChatSafety() async {
    try {
      final status = await ref.read(chatRepositoryProvider).getSafetyStatus();
      if (!mounted) return;
      setState(() {
        _safetyStatus = status;
        _remainingMuteSeconds = status.muted ? status.remainingMuteSeconds : 0;
      });
      if (_remainingMuteSeconds > 0) {
        _startMuteCountdown();
      }
    } catch (_) {}

    if (!mounted) return;
    final acked = await ChatSafetyAckStore.hasAcknowledged(widget.roomId);
    if (!mounted || acked) return;
    await showChatNewRoomWarningDialog(
      context,
      status: _safetyStatus,
      roomIdToAcknowledge: widget.roomId,
    );
  }

  void _startMuteCountdown() {
    _muteTimer?.cancel();
    if (_remainingMuteSeconds <= 0) return;
    _muteTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_remainingMuteSeconds <= 1) {
        timer.cancel();
        setState(() => _remainingMuteSeconds = 0);
      } else {
        setState(() => _remainingMuteSeconds -= 1);
      }
    });
  }

  ChatRoomModel? _readResolvedRoom() {
    if (widget.room != null) return widget.room;
    final rooms = ref.read(chatRoomsNotifierProvider).rooms;
    return rooms.where((r) => r.id == widget.roomId).firstOrNull;
  }

  ChatRoomModel? get _resolvedRoom {
    if (widget.room != null) return widget.room;
    final rooms = ref.watch(chatRoomsNotifierProvider).rooms;
    return rooms.where((r) => r.id == widget.roomId).firstOrNull;
  }

  Future<void> _openInspectionProposal(InspectionProposalDraft draft) async {
    if (_didOpenInspectionDraft || !mounted) return;
    _didOpenInspectionDraft = true;

    try {
      final proposalContext = await ref
          .read(inspectionRepositoryProvider)
          .getProposalContext(draft.request.postId);
      if (!mounted) {
        _didOpenInspectionDraft = false;
        return;
      }
      if (!proposalContext.inspectionSupported) {
        final itemLabel = (proposalContext.itemName?.trim().isNotEmpty ?? false)
            ? proposalContext.itemName!.trim()
            : 'này';
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Không hỗ trợ kiểm định'),
            content: Text(
              'Loại sản phẩm "$itemLabel" không áp dụng kiểm định kỹ thuật. Bạn có thể trao đổi và mua trực tiếp qua ví bảo vệ Escrow.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Đã hiểu'),
              ),
            ],
          ),
        );
        _didOpenInspectionDraft = false;
        return;
      }
      if (proposalContext.buyerAlreadyProposedOnPost) {
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Đã có đề xuất kiểm định'),
            content: const Text(
              'Bạn đã gửi đề xuất kiểm định đang chờ xử lý cho sản phẩm này. Vui lòng chờ phản hồi hoặc hoàn tất/hủy đề xuất hiện tại.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Đã hiểu'),
              ),
            ],
          ),
        );
        _didOpenInspectionDraft = false;
        return;
      }
      if (proposalContext.otherPendingProposalsCount > 0) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Đang có yêu cầu kiểm định khác'),
            content: Text(
              'Sản phẩm này hiện đang có ${proposalContext.otherPendingProposalsCount} yêu cầu kiểm định khác đang thương lượng với người bán. Ai hoàn tất đóng phí kiểm định vào Escrow trước sẽ được giữ hàng và các đề xuất khác sẽ tự động hủy. Bạn vẫn muốn tiếp tục gửi đề xuất chứ?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Quay lại'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Vẫn tiếp tục'),
              ),
            ],
          ),
        );
        if (confirmed != true) {
          _didOpenInspectionDraft = false;
          return;
        }
      }
    } catch (_) {
      // Non-blocking pre-check: BE vẫn kiểm soát khi submit đề xuất
    }

    if (!mounted) {
      _didOpenInspectionDraft = false;
      return;
    }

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
    _muteTimer?.cancel();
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
    if (text.isEmpty || _isSending || _remainingMuteSeconds > 0) return;

    setState(() => _isSending = true);
    _messageController.clear();

    try {
      final success = await ref
          .read(chatMessagesNotifierProvider.notifier)
          .sendMessage(widget.roomId, text);

      if (!mounted) return;
      setState(() => _isSending = false);

      if (success) {
        _scrollToBottom();
      } else {
        _messageController.text = text;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Không thể gửi tin nhắn. Vui lòng thử lại.')),
        );
      }
    } on ChatSafetyBlockedException catch (blocked) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        if (blocked.blockedMessage == null) {
          _messageController.text = text;
        }
        if (blocked.remainingMuteSeconds > 0) {
          _remainingMuteSeconds = blocked.remainingMuteSeconds;
        }
      });
      if (blocked.blockedMessage != null) {
        _scrollToBottom();
      }
      if (_remainingMuteSeconds > 0) {
        _startMuteCountdown();
      }
      if (blocked.isMuted || _remainingMuteSeconds > 0) {
        await showChatBlockedWarningDialog(
          context,
          blocked: blocked,
          remainingMuteSeconds: _remainingMuteSeconds,
        );
      }
    }
  }

  Future<void> _openMakeOfferDialog({
    double? lastOfferPrice,
    String? lastOfferStatus,
  }) async {
    final room = _readResolvedRoom();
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

  Future<void> _handleRespondSellerOffer(
    String negotiationId,
    bool accept,
    double price,
  ) async {
    if (_isRespondingOffer) return;
    setState(() => _isRespondingOffer = true);
    try {
      bool success = false;
      final isLegacySynthetic =
          ChatConversationScreen.isLegacySyntheticNegotiationId(negotiationId);
      if (isLegacySynthetic) {
        final statusStr = accept ? 'ACCEPTED' : 'REJECTED';
        final systemText =
            'SYSTEM: {"type":"OFFER","status":"$statusStr","price":${price.round()},"negotiationId":"$negotiationId","senderRole":"seller"}';
        success = await ref
            .read(chatMessagesNotifierProvider.notifier)
            .sendMessage(widget.roomId, systemText);
      } else {
        final notifier = ref.read(buyerNegotiationsNotifierProvider.notifier);
        success = accept
            ? await notifier.acceptOffer(negotiationId)
            : await notifier.rejectOffer(negotiationId);
      }

      if (mounted) {
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                accept
                    ? 'Đã chấp nhận mức giá đề xuất!'
                    : 'Đã từ chối mức giá đề xuất.',
              ),
              backgroundColor:
                  accept ? AppColors.success : AppColors.textSecondary,
            ),
          );
          await ref
              .read(buyerNegotiationsNotifierProvider.notifier)
              .fetchNegotiations();
          await ref
              .read(chatMessagesNotifierProvider.notifier)
              .fetchMessages(widget.roomId);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Không thể phản hồi đề xuất giá. Vui lòng thử lại!'),
              backgroundColor: AppColors.error,
            ),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isRespondingOffer = false);
      }
    }
  }

  bool get _isSellerInRoom {
    final myId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
    final room = _resolvedRoom;
    if (myId == null || myId.isEmpty || room == null) return false;
    final myLower = myId.toLowerCase();
    if (room.buyerId.isNotEmpty && room.buyerId.toLowerCase() == myLower) {
      return false;
    }
    if (room.sellerId.isNotEmpty && room.sellerId.toLowerCase() == myLower) {
      return true;
    }
    return false;
  }

  bool get _isBuyerInRoom => !_isSellerInRoom;

  String get _partnerName {
    final room = _resolvedRoom;
    if (room != null) {
      if (_isSellerInRoom) {
        return room.buyerName.isNotEmpty ? room.buyerName : 'Người mua';
      }
      return room.sellerName.isNotEmpty ? room.sellerName : 'Người bán';
    }
    return 'Người bán';
  }

  String? get _partnerAvatar {
    final room = _resolvedRoom;
    if (room != null) {
      if (_isSellerInRoom) {
        return room.buyerAvatar;
      }
      return room.sellerAvatar;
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
      final postId = _resolvedRoom?.postId;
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
    final negotiationsState = ref.watch(buyerNegotiationsNotifierProvider);
    final room = _resolvedRoom;
    final displayMessages =
        ChatConversationScreen.deduplicateMessages(messagesState.messages);
    final postId = room?.postId ?? '';
    final freshPost = postId.isNotEmpty
        ? ref.watch(postDetailProvider(postId)).asData?.value
        : null;
    final effectivePostStatus =
        (freshPost?.status ?? room?.postStatus ?? 'ACTIVE').trim().toUpperCase();
    final effectivePostPrice = freshPost?.price ?? room?.postPrice ?? 0.0;
    final isReturningListing = effectivePostStatus == 'RETURNING';
    final isPausedListing = effectivePostStatus == 'INACTIVE';
    final isListingLocked = isReturningListing || isPausedListing;

    final postNegotiations = postId.isNotEmpty
        ? negotiationsState.negotiations
            .where((n) => n.postId == postId)
            .toList()
        : negotiationsState.negotiations;
    final hasPendingOffer = ChatConversationScreen.computeHasPendingOffer(
      postNegotiations: postNegotiations,
      displayMessages: displayMessages,
    );
    final hasAcceptedOrCompletedOffer =
        ChatConversationScreen.computeHasAcceptedOrCompletedOffer(
      postNegotiations: postNegotiations,
      displayMessages: displayMessages,
    );
    final acceptedNeg = postNegotiations
        .where((n) => n.isAccepted && !n.isEffectivelyExpired)
        .firstOrNull;
    final canNegotiate = _isBuyerInRoom &&
        ChatConversationScreen.computeCanNegotiate(
          price: effectivePostPrice,
          status: effectivePostStatus,
          hasPendingOffer: hasPendingOffer,
          hasAcceptedOrCompletedOffer: hasAcceptedOrCompletedOffer,
        );
    final canBuy = _isBuyerInRoom &&
        ChatConversationScreen.computeCanBuy(
          price: effectivePostPrice,
          status: effectivePostStatus,
          acceptedNegId: acceptedNeg?.id,
        );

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
                  Text(
                    _isSellerInRoom
                        ? 'Người mua SecondLife'
                        : 'Người bán SecondLife',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.success,
                      fontWeight: FontWeight.w500,
                    ),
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
              if (postId.isNotEmpty) {
                ref.invalidate(postDetailProvider(postId));
              }
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (room?.postTitle != null)
            _buildProductBanner(
              room!,
              canNegotiate: canNegotiate,
              canBuy: canBuy,
              acceptedNegId: acceptedNeg?.id,
            ),
          ChatSafetyPinnedBanner(
            status: _safetyStatus,
            remainingMuteSeconds: _remainingMuteSeconds,
            onTapRules: () => showChatNewRoomWarningDialog(
              context,
              status: _safetyStatus,
            ),
          ),
          if (isReturningListing || isPausedListing)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: isPausedListing
                    ? const Color(0xFFFFFBEB)
                    : const Color(0xFFEEF2FF),
                border: Border(
                  bottom: BorderSide(
                    color: isPausedListing
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFFC7D2FE),
                  ),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    isPausedListing
                        ? Icons.pause_circle_outline_rounded
                        : Icons.assignment_return_outlined,
                    size: 16,
                    color: isPausedListing
                        ? const Color(0xFFB45309)
                        : const Color(0xFF4338CA),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isPausedListing
                          ? 'Sản phẩm đang tạm ngừng bán'
                          : 'Đang hoàn hàng về người bán',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isPausedListing
                            ? const Color(0xFF92400E)
                            : const Color(0xFF3730A3),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Consumer(
            builder: (context, ref, _) {
              final trustStatus =
                  ref.watch(buyerTrustStatusProvider).asData?.value;
              if (trustStatus == null || !trustStatus.cooldownActive) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: BuyerTrustStatusBanner(
                  status: trustStatus,
                  compact: true,
                ),
              );
            },
          ),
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
            child: _buildMessagesList(
              messagesState,
              displayMessages: displayMessages,
              hasPendingOffer: hasPendingOffer,
              hasAcceptedOrCompletedOffer: hasAcceptedOrCompletedOffer,
              canNegotiate: canNegotiate,
              canBuy: canBuy,
            ),
          ),
          _buildInputBar(
            canMakeNewOffer: canNegotiate,
            isListingLocked: isListingLocked,
          ),
        ],
      ),
    );
  }

  Widget _buildMessagesList(
    ChatMessagesState messagesState, {
    required List<ChatMessageModel> displayMessages,
    required bool hasPendingOffer,
    required bool hasAcceptedOrCompletedOffer,
    required bool canNegotiate,
    required bool canBuy,
  }) {
    if (messagesState.isLoading) {
      return const Center(child: CircularProgressIndicator(color: AppColors.primary));
    }

    if (messagesState.errorMessage != null) {
      return Center(
        child: Text('Lỗi tải tin nhắn: ${messagesState.errorMessage}',
            style: const TextStyle(color: AppColors.textSecondary)),
      );
    }

    if (messagesState.messages.isEmpty) {
      _lastDisplayedMessageCount = 0;
      return Center(
        child: Text(
          'Chưa có tin nhắn nào. Hãy gửi lời chào đến $_partnerName!',
          style: const TextStyle(color: AppColors.textMuted, fontSize: 13),
        ),
      );
    }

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
        return _buildMessageItem(
          msg,
          hasPendingOffer: hasPendingOffer,
          hasAcceptedOrCompletedOffer: hasAcceptedOrCompletedOffer,
          canNegotiate: canNegotiate,
          canBuy: canBuy,
        );
      },
    );
  }

  Widget _buildProductBanner(
    ChatRoomModel room, {
    required bool canNegotiate,
    required bool canBuy,
    String? acceptedNegId,
  }) {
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
                final postId = room.postId;
                if (postId.isNotEmpty) {
                  context.push('/products/$postId');
                }
              },
              borderRadius: BorderRadius.circular(8),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: room.postImageUrl != null
                        ? Image.network(
                            room.postImageUrl!,
                            width: 38,
                            height: 38,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                _buildPlaceholderSquare(),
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
                          room.postTitle!,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (room.postPrice != null)
                          Text(
                            _currencyFormatter.format(room.postPrice),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (canNegotiate) ...[
            const SizedBox(width: 6),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.handshake_rounded, size: 13),
              label: const Text('Trả Giá', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
              onPressed: () => _openMakeOfferDialog(),
            ),
          ] else if (canBuy && room.postId.isNotEmpty) ...[
            const SizedBox(width: 6),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.success,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.shopping_bag_outlined, size: 13),
              label: const Text('Mua Ngay', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
              onPressed: () {
                final negQuery =
                    (acceptedNegId != null && acceptedNegId.isNotEmpty)
                        ? '&negotiationId=${Uri.encodeComponent(acceptedNegId)}'
                        : '';
                context.push(
                  '/checkout?postId=${Uri.encodeComponent(room.postId)}$negQuery',
                );
              },
            ),
          ],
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

  Widget _buildMessageItem(
    ChatMessageModel msg, {
    required bool hasPendingOffer,
    required bool hasAcceptedOrCompletedOffer,
    required bool canNegotiate,
    required bool canBuy,
  }) {
    if (msg.isBlocked) {
      final parsedDt = DateTime.tryParse(msg.sentAt)?.toLocal();
      final timeLabel =
          parsedDt != null ? DateFormat('HH:mm').format(parsedDt) : '';
      return ChatBlockedMessageBubble(
        text: msg.messageContent,
        timeLabel: timeLabel,
        violationCode: msg.safetyWarningCode,
        blockedReason: msg.blockedReason,
        onEditDraft: () {
          setState(() {
            _messageController.text = msg.messageContent;
            _messageController.selection = TextSelection.fromPosition(
              TextPosition(offset: _messageController.text.length),
            );
          });
        },
        onTapRules: () => showChatNewRoomWarningDialog(
          context,
          status: _safetyStatus,
        ),
      );
    }

    if (msg.isSystem) {
      if (msg.isInspectionProposal) {
        return _buildInspectionProposalBubble(msg);
      }
      if (msg.isOffer) {
        return _buildSystemOfferBubble(
          msg,
          hasPendingOffer: hasPendingOffer,
          hasAcceptedOrCompletedOffer: hasAcceptedOrCompletedOffer,
          canNegotiate: canNegotiate,
          canBuy: canBuy,
        );
      }
      return _buildGenericSystemBubble(msg);
    }

    final myId = ref.watch(authNotifierProvider.select((s) => s.user?.id));
    final isMe = ChatConversationScreen.isOwnMessage(msg, myId);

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
    final orderId = payload['orderId']?.toString() ?? '';
    final liveOrders =
        ref.watch(myBuyerInspectionOrdersProvider).asData?.value ?? const [];
    final liveOrder = orderId.isNotEmpty
        ? liveOrders.where((o) => o.id == orderId).firstOrNull
        : null;

    final status =
        (liveOrder?.status ?? payload['status']?.toString() ?? 'PENDING')
            .toUpperCase();
    final method =
        liveOrder?.orderType.code ?? payload['method']?.toString() ?? 'AT_CENTER';
    final isAtHome = method.toUpperCase() == 'AT_HOME';
    final feeSplit =
        (liveOrder?.feePayer.code ?? payload['feeSplit'] ?? payload['feePayer'])
            ?.toString()
            .toUpperCase() ??
        'BUYER_100';
    final rawFee =
        payload['estimatedFeeVnd'] ??
        payload['totalAtCenterFee'] ??
        payload['baseInspectionFee'];
    final totalFee = liveOrder != null && liveOrder.inspectionFee > 0
        ? (liveOrder.inspectionFee +
              liveOrder.travelFee +
              liveOrder.shippingFee +
              liveOrder.returnShippingReserveFee)
        : (rawFee is num
              ? rawFee.toDouble()
              : (rawFee is String ? double.tryParse(rawFee) ?? 0.0 : 0.0));
    final rawBuyerPercent = liveOrder?.buyerFeePercent ?? payload['buyerFeePercent'];
    final buyerFeePercent = rawBuyerPercent is num
        ? rawBuyerPercent.toInt()
        : (rawBuyerPercent is String ? int.tryParse(rawBuyerPercent) : null);
    final buyerFeeShare =
        liveOrder != null && liveOrder.buyerFeeShare > 0
            ? liveOrder.buyerFeeShare
            : (payload['buyerFeeShare'] as num?)?.toDouble();
    final centerName =
        liveOrder?.inspectionCenterName ?? payload['centerName']?.toString();

    final isAccepted =
        status == 'ACCEPTED' ||
        status == 'PASSED' ||
        status == 'COMPLETED' ||
        status == 'SCHEDULED' ||
        status == 'INSPECTING' ||
        status == 'SHIPPING_TO_CENTER' ||
        status == 'CONFIRMED_PENDING_DISPATCH';
    final isRejected = status == 'REJECTED' || status == 'FAILED';
    final isCancelled = status == 'CANCELLED' || status == 'PAYMENT_EXPIRED';
    final isWaitingBuyerApproval = status == 'WAITING_BUYER_APPROVAL';
    final isWaitingFee = status == 'WAITING_FEE_PAYMENT';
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
      statusLabel = liveOrder?.statusLabel ?? 'Đã chấp thuận';
      statusTextColor = const Color(0xFF15803D);
      statusBgColor = const Color(0xFFDCFCE7);
    } else if (isWaitingBuyerApproval) {
      bgColor = const Color(0xFFEEF2FF);
      borderColor = const Color(0xFFC7D2FE);
      accentColor = const Color(0xFF4F46E5);
      statusLabel = 'Chờ bạn phản hồi đề xuất';
      statusTextColor = const Color(0xFF3730A3);
      statusBgColor = const Color(0xFFE0E7FF);
    } else if (isWaitingFee) {
      bgColor = const Color(0xFFFFF7ED);
      borderColor = const Color(0xFFFDBA74);
      accentColor = const Color(0xFFC2410C);
      statusLabel = 'Chờ thanh toán phí kiểm định';
      statusTextColor = const Color(0xFF9A3412);
      statusBgColor = const Color(0xFFFFEDD5);
    } else if (isRejected) {
      bgColor = const Color(0xFFFFF1F2);
      borderColor = const Color(0xFFFECDD3);
      accentColor = const Color(0xFFE11D48);
      statusLabel = liveOrder?.statusLabel ?? 'Đã từ chối';
      statusTextColor = const Color(0xFFBE123C);
      statusBgColor = const Color(0xFFFFE4E6);
    } else if (isCancelled) {
      bgColor = const Color(0xFFF9FAFB);
      borderColor = const Color(0xFFE5E7EB);
      accentColor = AppColors.textMuted;
      statusLabel = liveOrder?.statusLabel ?? 'Đã hủy';
      statusTextColor = AppColors.textSecondary;
      statusBgColor = const Color(0xFFF3F4F6);
    } else {
      bgColor = const Color(0xFFEFF6FF);
      borderColor = const Color(0xFFBFDBFE);
      accentColor = const Color(0xFF2563EB);
      statusLabel = 'Chờ người bán duyệt';
      statusTextColor = const Color(0xFF1D4ED8);
      statusBgColor = const Color(0xFFDBEAFE);
    }

    final feeSplitText = liveOrder != null
        ? liveOrder.feeSplitLabel
        : (buyerFeePercent != null
              ? 'Người mua $buyerFeePercent% / Người bán ${100 - buyerFeePercent}%'
              : (feeSplit == 'BUYER_100' || feeSplit == 'BUYER_PAYS')
              ? 'Người mua chịu 100%'
              : (feeSplit == 'SELLER_100' || feeSplit == 'SELLER_PAYS')
              ? 'Người bán chịu 100%'
              : 'Hai bên chia đôi 50/50');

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
                              ? 'Kỹ thuật viên kiểm định tại nhà'
                              : 'Tại trung tâm kiểm định (${centerName ?? 'Trung tâm kiểm định SecondLife'})',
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
                        Flexible(
                          child: Text(
                            _currencyFormatter.format(buyerFeeShare),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: accentColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            if (isWaitingBuyerApproval) ...[
              const SizedBox(height: 8),
              const Text(
                'Người bán đã đề xuất lại phương án chia phí kiểm định. Mở chi tiết để Đồng ý, Đề xuất lại hoặc Từ chối.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF3730A3),
                  height: 1.35,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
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
                  isWaitingBuyerApproval
                      ? 'Phản Hồi Đề Xuất Kiểm Định'
                      : isPending
                          ? 'Theo Dõi Đơn Kiểm Định'
                          : 'Xem Chi Tiết Đơn Kiểm Định',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                ),
                onPressed: () => context.push(
                  orderId.isNotEmpty
                      ? '/buyer/inspections/${Uri.encodeComponent(orderId)}'
                      : '/inspection-orders',
                ),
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

  Widget _buildSystemOfferBubble(
    ChatMessageModel msg, {
    required bool hasPendingOffer,
    required bool hasAcceptedOrCompletedOffer,
    required bool canNegotiate,
    required bool canBuy,
  }) {
    final negotiationsState = ref.watch(buyerNegotiationsNotifierProvider);
    final room = _resolvedRoom;
    final neg = _findNegotiationForMessage(msg, negotiationsState.negotiations);
    final status = (neg?.status ?? msg.offerStatus ?? 'PENDING').toUpperCase();
    final offeredPrice = neg?.offeredPrice ?? msg.offerPrice ?? 0.0;
    final originalPrice = neg?.originalPrice ?? room?.postPrice;
    final savings = (originalPrice != null && originalPrice > offeredPrice)
        ? (originalPrice - offeredPrice)
        : null;
    final DateTime? expiredAtLocal = neg?.expiredAtLocal ??
        ChatConversationScreen.parseExpiryLocal(msg.offerExpiredAt);

    final isRejected = status == 'REJECTED';
    final isCompleted = status == 'COMPLETED';
    final isExpired =
        status == 'EXPIRED' ||
        ((status == 'ACCEPTED' || status == 'PENDING') &&
            ChatConversationScreen.isOfferExpired(neg, msg));
    final isAccepted = status == 'ACCEPTED' && !isExpired;
    final isPending = status == 'PENDING' && !isExpired;
    final isCancelled = status == 'CANCELLED';

    final bool isSellerOffer = msg.isSellerOffer ||
        (neg != null && neg.isSellerProposed) ||
        (isPending &&
            room != null &&
            room.sellerId.isNotEmpty &&
            msg.senderId.toLowerCase() == room.sellerId.toLowerCase());
    final bool isProposerMe = isSellerOffer ? _isSellerInRoom : _isBuyerInRoom;
    final bool isRecipientMe = isSellerOffer ? _isBuyerInRoom : _isSellerInRoom;

    final postIdForRoom = room?.postId ?? neg?.postId ?? '';
    final postNegotiations = postIdForRoom.isNotEmpty
        ? negotiationsState.negotiations
            .where((n) => n.postId == postIdForRoom)
            .toList()
        : negotiationsState.negotiations;
    final int rejectedCount =
        postNegotiations.where((n) => n.isRejected).length;
    final bool isMaxRejectionsReached = rejectedCount >= 3;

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

    final String bodyText;
    if (isPending && isRecipientMe) {
      bodyText = isSellerOffer
          ? 'Người bán đề xuất giá ưu đãi cho bạn. Bạn có muốn đồng ý mua?'
          : 'Người mua gửi đề xuất giá cho sản phẩm của bạn. Vui lòng phản hồi:';
    } else if (isPending && isProposerMe) {
      bodyText = 'Đề xuất đã được gửi tới người bán, đang chờ phản hồi...';
    } else if (isRejected && isProposerMe) {
      bodyText =
          'Mức giá đề xuất chưa phù hợp với người bán. Bạn có thể gửi lại mức giá khác hợp lý hơn.';
    } else if (isRejected) {
      bodyText = 'Bạn đã từ chối mức giá đề xuất này.';
    } else if (isCompleted) {
      bodyText =
          'Bạn đã đặt mua sản phẩm thành công theo mức giá thương lượng này.';
    } else if (isAccepted) {
      bodyText = isSellerOffer
          ? 'Chưa giữ hàng · Ai thanh toán trước được hàng. Bạn đã đồng ý mức giá này, có thể đặt mua qua Escrow hoặc đề xuất kiểm định.'
          : 'Chưa giữ hàng · Ai thanh toán trước được hàng. Người bán đã đồng ý mức giá này, bạn có thể đặt mua qua Escrow hoặc đề xuất kiểm định.';
    } else if (isExpired) {
      bodyText = 'Đề xuất thương lượng này đã hết hiệu lực.';
    } else if (isCancelled) {
      bodyText = isProposerMe
          ? 'Bạn đã hủy yêu cầu thương lượng giá này.'
          : 'Đối phương đã hủy yêu cầu thương lượng giá này.';
    } else {
      bodyText = 'Đề xuất đã được gửi tới người bán, đang chờ phản hồi...';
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
                  Flexible(
                    child: Text(
                      'ĐỀ XUẤT GIÁ ĐÃ BỊ TỪ CHỐI',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFFBE123C),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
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
                  Flexible(
                    child: Text(
                      'ĐÃ MUA THEO GIÁ CHỐT',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF0F766E),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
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
                  Flexible(
                    child: Text(
                      'THỎA THUẬN CHỐT GIÁ THÀNH CÔNG',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Color(0xFF15803D),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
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
                  Flexible(
                    child: Text(
                      'THỎA THUẬN ĐÃ HẾT HẠN',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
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
                  Flexible(
                    child: Text(
                      'ĐỀ XUẤT GIÁ ĐÃ ĐƯỢC HỦY',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.local_offer_outlined, color: Color(0xFFD97706), size: 15),
                  const SizedBox(width: 4),
                  const Icon(Icons.handshake_rounded, color: Color(0xFFD97706), size: 15),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      isSellerOffer
                          ? 'NGƯỜI BÁN ĐỀ XUẤT GIÁ MỚI'
                          : 'ĐỀ XUẤT THƯƠNG LƯỢNG GIÁ MỚI',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF92400E),
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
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
              bodyText,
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

            if ((isPending || isAccepted) && expiredAtLocal != null) ...[
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 13,
                    color: isAccepted
                        ? const Color(0xFF15803D)
                        : const Color(0xFFB45309),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Hiệu lực đến ${DateFormat('HH:mm dd/MM').format(expiredAtLocal)}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: isAccepted
                          ? const Color(0xFF15803D)
                          : const Color(0xFFB45309),
                    ),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 12),

            // Action Buttons
            if (isRejected) ...[
              if (canNegotiate && !isMaxRejectionsReached)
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
                ),
            ] else if (isCompleted)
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
            else if (isAccepted) ...[
              if (canBuy)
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
                        : (room?.postId ?? '');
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
                    final isSyntheticSellerId = nId.startsWith('seller-offer-') ||
                        nId.startsWith('seller-sug-');
                    final checkoutNegId =
                        (nId.isNotEmpty && !isSyntheticSellerId) ? nId : '';
                    final query = checkoutNegId.isNotEmpty
                        ? 'postId=${Uri.encodeComponent(postId)}&negotiationId=${Uri.encodeComponent(checkoutNegId)}'
                        : 'postId=${Uri.encodeComponent(postId)}';
                    context.push('/checkout?$query');
                  },
                ),
            ] else if (isExpired)
              if (canNegotiate && room?.postId.isNotEmpty == true)
                TextButton.icon(
                  onPressed: () => _openMakeOfferDialog(),
                  icon: const Icon(Icons.refresh_rounded, size: 15),
                  label: const Text(
                    'Gửi đề xuất giá mới',
                    style: TextStyle(fontSize: 12),
                  ),
                )
              else
                TextButton(
                  onPressed: () => context.push('/negotiations'),
                  child: const Text(
                    'Xem danh sách trả giá',
                    style: TextStyle(fontSize: 12),
                  ),
                )
            else if (isPending && isRecipientMe)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF059669),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 15),
                    label: const Text(
                      'Chấp nhận giá này',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: _isRespondingOffer
                        ? null
                        : () {
                            final nId = neg?.id ?? msg.offerNegotiationId ?? '';
                            if (nId.isNotEmpty) {
                              _handleRespondSellerOffer(
                                nId,
                                true,
                                offeredPrice,
                              );
                            } else {
                              context.push('/negotiations');
                            }
                          },
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFFE11D48),
                      side: const BorderSide(color: Color(0xFFFECDD3)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(20),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                    ),
                    icon: const Icon(Icons.close_rounded, size: 15),
                    label: const Text(
                      'Từ chối',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    onPressed: _isRespondingOffer
                        ? null
                        : () {
                            final nId = neg?.id ?? msg.offerNegotiationId ?? '';
                            if (nId.isNotEmpty) {
                              _handleRespondSellerOffer(
                                nId,
                                false,
                                offeredPrice,
                              );
                            } else {
                              context.push('/negotiations');
                            }
                          },
                  ),
                ],
              )
            else if (isPending && isProposerMe)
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

  Widget _buildInputBar({
    required bool canMakeNewOffer,
    required bool isListingLocked,
  }) {
    final room = _resolvedRoom;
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
            if (room != null && room.postId.isNotEmpty && canMakeNewOffer)
              IconButton(
                icon: const Icon(Icons.handshake_outlined, color: AppColors.primary, size: 22),
                tooltip: 'Đề xuất giá',
                onPressed: () => _openMakeOfferDialog(),
              ),
            if (_inspectionDraft != null && !isListingLocked)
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
                  enabled: _remainingMuteSeconds <= 0,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _handleSendMessage(),
                  decoration: InputDecoration(
                    hintText: _remainingMuteSeconds > 0
                        ? 'Tài khoản đang tạm khóa gửi tin nhắn...'
                        : 'Nhắn tin thương lượng...',
                    hintStyle: const TextStyle(fontSize: 14, color: AppColors.textMuted),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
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
                  : Icon(
                      Icons.send_rounded,
                      color: _remainingMuteSeconds > 0 ? AppColors.textMuted : AppColors.primary,
                    ),
              onPressed: _remainingMuteSeconds > 0 ? null : _handleSendMessage,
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
