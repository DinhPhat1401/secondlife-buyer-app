import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/features/chat/domain/chat_models.dart';
import 'package:secondlife_app_buyer/features/chat/presentation/screens/chat_conversation_screen.dart';
import 'package:secondlife_app_buyer/features/inspection/domain/inspection_models.dart';
import 'package:secondlife_app_buyer/features/marketplace/domain/marketplace_models.dart';
import 'package:secondlife_app_buyer/features/orders/domain/order_models.dart';
import 'package:secondlife_app_buyer/features/shipments/domain/shipment_models.dart';

void main() {
  group('1. 60-Day Reinspection Cooldown & INACTIVE Paused State', () {
    Map<String, dynamic> baseProductJson({
      String status = 'ACTIVE',
      bool isInspected = true,
      String? inspectedAt,
    }) => <String, dynamic>{
      'id': 'post-1',
      'postId': 'post-1',
      'sellerId': 'seller-1',
      'sellerName': 'Shop A',
      'title': 'Tủ lạnh Inverter',
      'description': 'Còn mới',
      'price': 3500000,
      'status': status,
      'isInspected': isInspected,
      'inspectedAt': ?inspectedAt,
    };

    test('within 60-day cooldown at 59 days', () {
      final inspectedAt = DateTime.now().subtract(const Duration(days: 59));
      final p = MarketplaceProductModel.fromJson(
        baseProductJson(inspectedAt: inspectedAt.toIso8601String()),
      );
      expect(p.isPreInspected, isTrue);
      expect(p.isWithinInspectionCooldown, isTrue);
      expect(p.canRequestReinspection, isFalse);
      expect(p.reinspectionAvailableAt, isNotNull);
      expect(
        p.reinspectionAvailableAt!.difference(p.inspectedAt!).inDays,
        60,
      );
    });

    test('outside 60-day cooldown at 61 days allows reinspection when ACTIVE', () {
      final inspectedAt = DateTime.now().subtract(const Duration(days: 61));
      final p = MarketplaceProductModel.fromJson(
        baseProductJson(inspectedAt: inspectedAt.toIso8601String()),
      );
      expect(p.isPreInspected, isTrue);
      expect(p.isWithinInspectionCooldown, isFalse);
      expect(p.canRequestReinspection, isTrue);
    });

    test('null inspectedAt on pre-inspected product stays within cooldown', () {
      final p = MarketplaceProductModel.fromJson(
        baseProductJson(isInspected: true, inspectedAt: null),
      );
      expect(p.isPreInspected, isTrue);
      expect(p.inspectedAt, isNull);
      expect(p.isWithinInspectionCooldown, isTrue);
      expect(p.canRequestReinspection, isFalse);
    });

    test('SOLD listing cannot request reinspection even after 61 days', () {
      final inspectedAt = DateTime.now().subtract(const Duration(days: 61));
      final p = MarketplaceProductModel.fromJson(
        baseProductJson(
          status: 'SOLD',
          inspectedAt: inspectedAt.toIso8601String(),
        ),
      );
      expect(p.isSold, isTrue);
      expect(p.isWithinInspectionCooldown, isFalse);
      expect(p.canRequestReinspection, isFalse);
    });

    test('INACTIVE listing sets isPaused = true', () {
      final p = MarketplaceProductModel.fromJson(
        baseProductJson(status: 'INACTIVE', isInspected: false),
      );
      expect(p.isPaused, isTrue);
      expect(p.isSold, isFalse);
      expect(p.isReturning, isFalse);
    });
  });

  group('2. OrderReturnInfo & ShipmentTrackingModel Buyer Return Rebooking', () {
    test('FAILED + EXPIRED with canRebook=null is rebookable with exact label', () {
      final info = OrderReturnInfo.fromJson(const {
        'orderId': 'ord-1',
        'reportId': 'rep-1',
        'shipmentId': 'ship-1',
        'shipmentStatus': 'FAILED',
        'providerStatus': 'EXPIRED',
      });
      expect(info.providerStatus, 'EXPIRED');
      expect(info.canRebook, isNull);
      expect(info.needsReturnShipmentBooking, isTrue);
      expect(info.canRebookReturn, isTrue);
      expect(info.hasExistingShipment, isTrue);
      expect(
        info.returnShipmentStatusLabel,
        'Vận đơn hoàn hết hạn tìm tài xế · Chờ tạo lại',
      );
    });

    test('FAILED + REJECTED with canRebook=true is rebookable with exact label', () {
      final info = OrderReturnInfo.fromJson(const {
        'orderId': 'ord-2',
        'reportId': 'rep-2',
        'shipmentId': 'ship-2',
        'shipmentStatus': 'FAILED',
        'providerStatus': 'REJECTED',
        'canRebook': true,
      });
      expect(info.needsReturnShipmentBooking, isTrue);
      expect(
        info.returnShipmentStatusLabel,
        'Lalamove từ chối vận đơn hoàn · Chờ tạo lại',
      );
    });

    test('FAILED with canRebook=false is NOT rebookable and shows reconciliation label', () {
      final info = OrderReturnInfo.fromJson(const {
        'orderId': 'ord-3',
        'reportId': 'rep-3',
        'shipmentId': 'ship-3',
        'shipmentStatus': 'FAILED',
        'providerStatus': 'EXPIRED',
        'canRebook': false,
      });
      expect(info.needsReturnShipmentBooking, isFalse);
      expect(info.returnShipmentStatusLabel, 'Vận đơn hoàn cần đối soát');
    });

    test('ShipmentTrackingModel.canBuyerRebookReturn enforces BUYER_TO_SELLER & no pickup', () {
      final rebookable = ShipmentTrackingModel.fromJson(const {
        'shipmentId': 's-1',
        'orderId': 'o-1',
        'leg': 'BUYER_TO_SELLER',
        'status': 'FAILED',
        'providerStatus': 'REJECTED',
        'timeline': [
          {'status': 'ASSIGNING_DRIVER', 'occurredAt': '2026-04-10T10:00:00Z'},
        ],
      });
      expect(rebookable.canBuyerRebookReturn(), isTrue);

      final pickedUp = ShipmentTrackingModel.fromJson(const {
        'shipmentId': 's-2',
        'orderId': 'o-2',
        'leg': 'BUYER_TO_SELLER',
        'status': 'FAILED',
        'providerStatus': 'REJECTED',
        'timeline': [
          {'status': 'PICKED_UP', 'occurredAt': '2026-04-10T10:00:00Z'},
        ],
      });
      expect(pickedUp.canBuyerRebookReturn(), isFalse);
    });
  });

  group('3. returnTopUpCollected Parsing', () {
    test('parses returnTopUpCollected on InspectionReturnFeeModel', () {
      final fee = InspectionReturnFeeModel.tryFromJson(const {
        'reserveFee': 40000,
        'quotedFee': 65000,
        'actualFee': 65000,
        'returnTopUpCollected': 25000,
        'buyer': {'percent': 50, 'collected': 12500, 'outstanding': 0},
        'seller': {'percent': 50, 'collected': 12500, 'outstanding': 0},
      });
      expect(fee, isNotNull);
      expect(fee!.returnTopUpCollected, 25000.0);
      expect(fee.hasAnyAdjustment, isTrue);
    });

    test('parses returnTopUpCollected on InspectionOrderModel', () {
      final order = InspectionOrderModel.fromJson(const {
        'id': 'insp-1',
        'postId': 'post-1',
        'postTitle': 'Máy giặt',
        'postPrice': 2000000,
        'buyerId': 'b-1',
        'buyerName': 'Buyer',
        'sellerId': 's-1',
        'sellerName': 'Seller',
        'orderType': 'AT_CENTER',
        'feePayer': 'SPLIT_50_50',
        'status': 'FAILED',
        'returnTopUpCollected': 18000,
        'createdAt': '2026-04-10T09:00:00Z',
      });
      expect(order.returnTopUpCollected, 18000.0);
      expect(order.isFailed, isTrue);
      expect(order.isPassed, isFalse);
    });
  });

  group('4. Chat SYSTEM Parsing & Unified canNegotiate / canBuy', () {
    test('parses SYSTEM: {"type":"SYSTEM","message":"..."} cleanly without raw JSON', () {
      final msg = ChatMessageModel.fromJson(const {
        'id': 'm-1',
        'conversationId': 'c-1',
        'senderId': 'system',
        'messageContent':
            'SYSTEM: {"type":"SYSTEM","message":"Đề xuất trả giá đã hết hạn sau 24 giờ."}',
        'sentAt': '2026-04-10T10:00:00Z',
      });
      expect(msg.isSystem, isTrue);
      expect(msg.isOffer, isFalse);
      expect(msg.cleanText, 'Đề xuất trả giá đã hết hạn sau 24 giờ.');
      expect(msg.cleanText.contains('{'), isFalse);
    });

    test('unified canNegotiate and canBuy respect INACTIVE, RETURNING, and RESERVED', () {
      expect(
        ChatConversationScreen.computeCanNegotiate(
          price: 1000000,
          status: 'ACTIVE',
          hasPendingOffer: false,
          hasAcceptedOrCompletedOffer: false,
        ),
        isTrue,
      );
      expect(
        ChatConversationScreen.computeCanNegotiate(
          price: 1000000,
          status: 'INACTIVE',
          hasPendingOffer: false,
          hasAcceptedOrCompletedOffer: false,
        ),
        isFalse,
      );
      expect(
        ChatConversationScreen.computeCanNegotiate(
          price: 1000000,
          status: 'RETURNING',
          hasPendingOffer: false,
          hasAcceptedOrCompletedOffer: false,
        ),
        isFalse,
      );
      expect(
        ChatConversationScreen.computeCanBuy(
          price: 1000000,
          status: 'RESERVED',
          acceptedNegId: 'neg-1',
        ),
        isTrue,
      );
      expect(
        ChatConversationScreen.computeCanBuy(
          price: 1000000,
          status: 'RESERVED',
          acceptedNegId: null,
        ),
        isFalse,
      );
      expect(
        ChatConversationScreen.computeCanBuy(
          price: 1000000,
          status: 'INACTIVE',
          acceptedNegId: 'neg-1',
        ),
        isFalse,
      );
      expect(
        ChatConversationScreen.computeCanBuy(
          price: 1000000,
          status: 'RETURNING',
          acceptedNegId: 'neg-1',
        ),
        isFalse,
      );
    });
  });
}
