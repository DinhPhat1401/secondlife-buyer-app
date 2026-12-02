import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/chat/domain/chat_models.dart';
import 'package:secondlife_app_buyer/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:secondlife_app_buyer/features/negotiations/domain/negotiation_model.dart';

void main() {
  group('ChatMessageModel offer & inspection attribution', () {
    test('detects seller offer via senderRole', () {
      const msg = ChatMessageModel(
        id: 'm1',
        conversationId: 'c1',
        senderId: 'seller-uuid',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":1500000,"negotiationId":"neg-1","senderRole":"seller"}',
        sentAt: '2026-12-02T10:00:00Z',
      );

      expect(msg.isOffer, isTrue);
      expect(msg.offerSenderRole, 'seller');
      expect(msg.isSellerOffer, isTrue);
      expect(msg.offerPrice, 1500000.0);
    });

    test('detects seller offer via seller-offer- prefix', () {
      const msg = ChatMessageModel(
        id: 'm2',
        conversationId: 'c1',
        senderId: 'seller-uuid',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":"2200000","negotiationId":"seller-offer-12345"}',
        sentAt: '2026-12-02T10:00:00Z',
      );

      expect(msg.isSellerOffer, isTrue);
      expect(msg.offerPrice, 2200000.0);
    });

    test('detects seller offer via seller-sug- prefix', () {
      const msg = ChatMessageModel(
        id: 'm3',
        conversationId: 'c1',
        senderId: 'seller-uuid',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":1800000,"negotiationId":"seller-sug-999"}',
        sentAt: '2026-12-02T10:00:00Z',
      );

      expect(msg.isSellerOffer, isTrue);
    });

    test('detects seller offer via COUNTER_OFFER systemType', () {
      const msg = ChatMessageModel(
        id: 'm4',
        conversationId: 'c1',
        senderId: 'seller-uuid',
        messageContent:
            'SYSTEM: {"type":"COUNTER_OFFER","status":"PENDING","price":1900000,"negotiationId":"uuid-123"}',
        sentAt: '2026-12-02T10:00:00Z',
      );

      expect(msg.isOffer, isTrue);
      expect(msg.isSellerOffer, isTrue);
    });

    test('does not misclassify normal buyer UUID offer as seller offer', () {
      const msg = ChatMessageModel(
        id: 'm5',
        conversationId: 'c1',
        senderId: 'buyer-uuid',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":1200000,"negotiationId":"550e8400-e29b-41d4-a716-446655440000","senderRole":"buyer"}',
        sentAt: '2026-12-02T10:00:00Z',
      );

      expect(msg.isOffer, isTrue);
      expect(msg.offerSenderRole, 'buyer');
      expect(msg.isSellerOffer, isFalse);
      expect(msg.offerPrice, 1200000.0);
    });

    test('parses inspectionProposedByRole safely', () {
      const msg = ChatMessageModel(
        id: 'm6',
        conversationId: 'c1',
        senderId: 'seller-uuid',
        messageContent:
            'SYSTEM: {"type":"INSPECTION_PROPOSAL","status":"WAITING_BUYER_APPROVAL","proposedByRole":"SELLER","orderId":"ord-1"}',
        sentAt: '2026-12-02T10:00:00Z',
      );

      expect(msg.isInspectionProposal, isTrue);
      expect(msg.inspectionProposedByRole, 'seller');
      expect(msg.inspectionProposalStatus, 'WAITING_BUYER_APPROVAL');
    });
  });

  group('ChatConversationScreen.isOwnMessage', () {
    test('matches case-insensitive UUIDs and ME sentinel', () {
      const msgUpper = ChatMessageModel(
        id: 'm1',
        conversationId: 'c1',
        senderId: '550E8400-E29B-41D4-A716-446655440000',
        messageContent: 'Hello',
        sentAt: '2026-12-02T10:00:00Z',
      );
      const msgMe = ChatMessageModel(
        id: 'm2',
        conversationId: 'c1',
        senderId: 'ME',
        messageContent: 'Hi',
        sentAt: '2026-12-02T10:00:00Z',
      );
      const msgOther = ChatMessageModel(
        id: 'm3',
        conversationId: 'c1',
        senderId: '99999999-e29b-41d4-a716-446655440000',
        messageContent: 'Hey',
        sentAt: '2026-12-02T10:00:00Z',
      );

      expect(
        ChatConversationScreen.isOwnMessage(
          msgUpper,
          '550e8400-e29b-41d4-a716-446655440000',
        ),
        isTrue,
      );
      expect(ChatConversationScreen.isOwnMessage(msgMe, null), isTrue);
      expect(
        ChatConversationScreen.isOwnMessage(
          msgOther,
          '550e8400-e29b-41d4-a716-446655440000',
        ),
        isFalse,
      );
    });
  });

  group('formatChatPreview system payload previews', () {
    test('distinguishes seller offer vs buyer offer on PENDING', () {
      final sellerPreview = formatChatPreview(
        'SYSTEM: {"type":"OFFER","status":"PENDING","price":1500000,"negotiationId":"seller-offer-123","senderRole":"seller"}',
      );
      final buyerPreview = formatChatPreview(
        'SYSTEM: {"type":"OFFER","status":"PENDING","price":1500000,"negotiationId":"550e8400-e29b-41d4-a716-446655440000"}',
      );

      expect(sellerPreview, startsWith('Người bán đề xuất giá:'));
      expect(buyerPreview, startsWith('Đề xuất giá mới:'));
    });

    test('formats WAITING_BUYER_APPROVAL inspection proposal preview', () {
      final preview = formatChatPreview(
        'SYSTEM: {"type":"INSPECTION_PROPOSAL","status":"WAITING_BUYER_APPROVAL","method":"AT_CENTER","buyerFeePercent":50}',
      );

      expect(preview, 'Người bán đề xuất lại chia phí kiểm định');
    });
  });

  group('NegotiationModel proposer attribution & nested id fallback', () {
    test('falls back buyerId/sellerId from nested objects and detects seller proposer', () {
      final neg = NegotiationModel.fromJson({
        'id': 'neg-uuid-1',
        'postId': 'post-1',
        'postTitle': 'MacBook Pro',
        'buyer': {'id': 'BUYER-UUID', 'fullName': 'Buyer A'},
        'seller': {'id': 'SELLER-UUID', 'fullName': 'Seller B'},
        'proposedBy': 'seller-uuid',
        'offeredPrice': 12000000,
        'status': 'PENDING',
      });

      expect(neg.buyerId, 'BUYER-UUID');
      expect(neg.sellerId, 'SELLER-UUID');
      expect(neg.proposerId, 'seller-uuid');
      expect(neg.isSellerProposed, isTrue);
    });

    test('detects buyer-proposed negotiation accurately', () {
      final neg = NegotiationModel.fromJson({
        'id': 'neg-uuid-2',
        'postId': 'post-1',
        'postTitle': 'MacBook Pro',
        'buyerId': 'buyer-uuid',
        'sellerId': 'seller-uuid',
        'proposerRole': 'buyer',
        'offeredPrice': 11000000,
        'status': 'PENDING',
      });

      expect(neg.proposedByRole, 'BUYER');
      expect(neg.isSellerProposed, isFalse);
    });

    test('parses proposedByRole and expiresAt fallback', () {
      final neg = NegotiationModel.fromJson({
        'id': '550e8400-e29b-41d4-a716-446655440000',
        'postId': 'post-1',
        'postTitle': 'MacBook Pro',
        'proposedByRole': 'SELLER',
        'offeredPrice': 5000000,
        'status': 'PENDING',
        'expiresAt': '2030-01-01T12:00:00Z',
      });

      expect(neg.proposedByRole, 'SELLER');
      expect(neg.isSellerProposed, isTrue);
      expect(neg.expiredAt, '2030-01-01T12:00:00Z');
      expect(neg.expiredAtLocal, isNotNull);
    });
  });

  group('ChatMessageModel.offerExpiredAt', () {
    test('reads expiredAt and falls back to expiresAt', () {
      const msgExpiredAt = ChatMessageModel(
        id: 'm10',
        conversationId: 'c1',
        senderId: 'seller-uuid',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"PENDING","price":5000000,"negotiationId":"550e8400-e29b-41d4-a716-446655440000","expiredAt":"2030-05-01T10:30:00Z"}',
        sentAt: '2026-12-02T10:00:00Z',
      );
      const msgExpiresAt = ChatMessageModel(
        id: 'm11',
        conversationId: 'c1',
        senderId: 'seller-uuid',
        messageContent:
            'SYSTEM: {"type":"COUNTER_OFFER","status":"PENDING","price":5000000,"negotiationId":"550e8400-e29b-41d4-a716-446655440001","expiresAt":"2030-05-02T14:00:00Z"}',
        sentAt: '2026-12-02T10:00:00Z',
      );

      expect(msgExpiredAt.offerExpiredAt, '2030-05-01T10:30:00Z');
      expect(msgExpiresAt.offerExpiredAt, '2030-05-02T14:00:00Z');
    });
  });

  group('Offer locking & synthetic ID detection', () {
    test('distinguishes legacy synthetic IDs from real DB UUIDs', () {
      expect(
        ChatConversationScreen.isLegacySyntheticNegotiationId('seller-offer-123'),
        isTrue,
      );
      expect(
        ChatConversationScreen.isLegacySyntheticNegotiationId('seller-sug-456'),
        isTrue,
      );
      expect(
        ChatConversationScreen.isLegacySyntheticNegotiationId(
          '550e8400-e29b-41d4-a716-446655440000',
        ),
        isFalse,
      );
    });

    test('locks when DB negotiation is ACCEPTED (unexpired) or COMPLETED', () {
      final futureExpiry = DateTime.now()
          .add(const Duration(hours: 24))
          .toUtc()
          .toIso8601String();
      final pastExpiry = DateTime.now()
          .subtract(const Duration(hours: 1))
          .toUtc()
          .toIso8601String();

      final activeAccepted = NegotiationModel(
        id: 'neg-1',
        postId: 'post-1',
        postTitle: 'Item',
        offeredPrice: 5000000,
        status: 'ACCEPTED',
        expiredAt: futureExpiry,
      );
      final expiredAccepted = NegotiationModel(
        id: 'neg-2',
        postId: 'post-1',
        postTitle: 'Item',
        offeredPrice: 5000000,
        status: 'ACCEPTED',
        expiredAt: pastExpiry,
      );
      final completed = NegotiationModel(
        id: 'neg-3',
        postId: 'post-1',
        postTitle: 'Item',
        offeredPrice: 5000000,
        status: 'COMPLETED',
      );

      expect(
        ChatConversationScreen.computeHasAcceptedOrCompletedOffer(
          postNegotiations: [activeAccepted],
          displayMessages: const [],
        ),
        isTrue,
      );
      expect(
        ChatConversationScreen.computeHasAcceptedOrCompletedOffer(
          postNegotiations: [expiredAccepted],
          displayMessages: const [],
        ),
        isFalse,
      );
      expect(
        ChatConversationScreen.computeHasAcceptedOrCompletedOffer(
          postNegotiations: [completed],
          displayMessages: const [],
        ),
        isTrue,
      );
    });

    test('locks when deduplicated chat offer message is ACCEPTED or COMPLETED', () {
      const acceptedMsg = ChatMessageModel(
        id: 'm-acc',
        conversationId: 'c1',
        senderId: 'buyer-uuid',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"ACCEPTED","price":5000000,"negotiationId":"550e8400-e29b-41d4-a716-446655440000"}',
        sentAt: '2026-12-02T10:00:00Z',
      );
      const completedMsg = ChatMessageModel(
        id: 'm-comp',
        conversationId: 'c1',
        senderId: 'buyer-uuid',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"COMPLETED","price":5000000,"negotiationId":"550e8400-e29b-41d4-a716-446655440001"}',
        sentAt: '2026-12-02T10:05:00Z',
      );
      const rejectedMsg = ChatMessageModel(
        id: 'm-rej',
        conversationId: 'c1',
        senderId: 'seller-uuid',
        messageContent:
            'SYSTEM: {"type":"OFFER","status":"REJECTED","price":4500000,"negotiationId":"550e8400-e29b-41d4-a716-446655440002"}',
        sentAt: '2026-12-02T09:00:00Z',
      );

      expect(
        ChatConversationScreen.computeHasAcceptedOrCompletedOffer(
          postNegotiations: const [],
          displayMessages: const [rejectedMsg, acceptedMsg],
        ),
        isTrue,
      );
      expect(
        ChatConversationScreen.computeHasAcceptedOrCompletedOffer(
          postNegotiations: const [],
          displayMessages: const [rejectedMsg, completedMsg],
        ),
        isTrue,
      );
      expect(
        ChatConversationScreen.computeHasAcceptedOrCompletedOffer(
          postNegotiations: const [],
          displayMessages: const [rejectedMsg],
        ),
        isFalse,
      );
    });
  });
}
