import 'package:flutter_test/flutter_test.dart';
import '../lib/features/orders/domain/order_models.dart';
import '../lib/features/orders/presentation/buyer_order_providers.dart';
import '../lib/features/shipments/domain/shipment_models.dart';

void main() {
  test('Unpaid orders are distinct from escrow paid orders', () {
    final unpaid = BuyerOrderModel.fromJson({'status': 'PENDING_PAYMENT'});
    final paid = BuyerOrderModel.fromJson({'status': 'PROCESSING'});
    expect(unpaid.status.label, 'Chờ thanh toán');
    expect(paid.status, OrderStatus.confirmed);
    expect(paid.isAwaitingSellerConfirm, isTrue);
    expect(paid.displayStatusLabel, 'Chờ người bán xác nhận');
    expect(paid.canCancel, isTrue);
    expect(BuyerOrdersState(orders: [unpaid, paid], filterStatus: OrderStatus.pending).filteredOrders, [unpaid]);
  });

  test('Post-payment buyer lifecycle distinguishes carrier DELIVERED from COMPLETED escrow release', () {
    final sellerConfirmed = BuyerOrderModel.fromFeedItem({
      'order': {
        'id': 'ord-hub-1',
        'status': 'CONFIRMED',
        'escrowStatus': 'HELD',
        'sellerConfirmedAt': '2026-11-27T10:00:00Z',
      },
      'inspection': {
        'id': 'insp-1',
        'status': 'DELIVERING_TO_BUYER',
        'orderType': 'AT_CENTER',
      },
    });
    expect(sellerConfirmed.isAtCenterInspection, isTrue);
    expect(
      sellerConfirmed.displayStatusLabel,
      'Chờ trung tâm kiểm định điều phối giao',
    );

    final carrierDelivered = BuyerOrderModel.fromJson({
      'id': 'ord-deliv-1',
      'status': 'DELIVERED',
      'escrowStatus': 'HELD',
      'shippingDeliveredAt': '2026-11-27T11:30:00Z',
    });
    expect(carrierDelivered.isAwaitingBuyerReceipt, isTrue);
    expect(carrierDelivered.canConfirmDelivered, isTrue);
    expect(carrierDelivered.isCompletedReleased, isFalse);
    expect(carrierDelivered.displayStatusLabel, 'Đã giao • Chờ xác nhận');

    final completedReleased = BuyerOrderModel.fromJson({
      'id': 'ord-comp-1',
      'status': 'COMPLETED',
      'escrowStatus': 'RELEASED',
    });
    expect(completedReleased.isCompletedReleased, isTrue);
    expect(completedReleased.canConfirmDelivered, isFalse);
    expect(completedReleased.displayStatusLabel, 'Hoàn tất');
  });

  test('Approved dispute return allows buyer to create BUYER_TO_SELLER shipment', () {
    final approvedReturnOrder = BuyerOrderModel.fromJson({
      'id': 'ord-ret-1',
      'status': 'DELIVERED',
      'escrowStatus': 'FROZEN',
      'hasActiveDispute': true,
      'orderReturn': {
        'orderId': 'ord-ret-1',
        'reportId': 'rep-999',
      },
    });
    expect(approvedReturnOrder.canCreateReturnShipment, isTrue);
    expect(approvedReturnOrder.displayStatusLabel, 'Được duyệt hoàn hàng');

    final returnShipment = ShipmentTrackingModel.fromJson({
      'shipmentId': 'ship-ret-1',
      'leg': 'BUYER_TO_SELLER',
      'orderCode': 'LLM-RET-001',
      'status': 'ON_GOING',
    });
    expect(returnShipment.isReturnLeg, isTrue);
    expect(returnShipment.legLabel, contains('Người mua → Người bán'));
  });

  test('Delivery address supports object, serialized JSON and plain text', () {
    for (final address in [
      {'name': 'Test', 'phone': '123', 'address': 'Đường số 8'},
      '{"name":"Test","phone":"123","address":"Đường số 8"}',
      'Đường số 8',
    ]) {
      expect(BuyerOrderModel.fromJson({'deliveryAddress': address}).deliveryAddress, 'Đường số 8');
    }
    expect(BuyerOrderModel.fromJson({'deliveryAddress': '{broken'}).deliveryAddress, isEmpty);
  });

  test('pendingDeliveryProofLabel returns pending copy for non-terminal SIGNED/DELIVERED and null for terminal', () {
    final signedPending = ShipmentTrackingModel.fromJson({
      'shipmentId': 'ship-pod-1',
      'status': 'PICKED',
      'providerStatus': 'PICKED_UP',
      'proofOfDeliveryStatus': 'SIGNED',
      'proofOfDeliveryAt': '2026-12-02T10:00:00Z',
    });
    expect(
      signedPending.pendingDeliveryProofLabel,
      'Đã ký nhận · Chờ Lalamove chốt vận đơn',
    );

    final deliveredPending = ShipmentTrackingModel.fromJson({
      'shipmentId': 'ship-pod-2',
      'status': 'PICKED',
      'providerStatus': 'PICKED_UP',
      'proofOfDeliveryStatus': 'DELIVERED',
    });
    expect(
      deliveredPending.pendingDeliveryProofLabel,
      'Đã có bằng chứng giao · Chờ Lalamove chốt vận đơn',
    );

    final terminalDelivered = ShipmentTrackingModel.fromJson({
      'shipmentId': 'ship-pod-3',
      'status': 'DELIVERED',
      'providerStatus': 'COMPLETED',
      'proofOfDeliveryStatus': 'SIGNED',
    });
    expect(terminalDelivered.pendingDeliveryProofLabel, isNull);

    final terminalCancelled = ShipmentTrackingModel.fromJson({
      'shipmentId': 'ship-pod-4',
      'status': 'CANCELLED',
      'proofOfDeliveryStatus': 'DELIVERED',
    });
    expect(terminalCancelled.pendingDeliveryProofLabel, isNull);
  });
}
