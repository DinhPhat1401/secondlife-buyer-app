import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_buyer/core/utils/display_formatters.dart';
import 'package:secondlife_app_buyer/features/inspection/domain/inspection_models.dart';
import 'package:secondlife_app_buyer/features/shipments/domain/shipment_models.dart';
import 'package:secondlife_app_buyer/features/shipments/domain/tamper_seal_model.dart';
import 'package:secondlife_app_buyer/shared/widgets/sl_badge.dart';

void main() {
  group('formatVehicleTypeLabel', () {
    test('formats Lalamove and standard vehicle codes into Vietnamese', () {
      expect(formatVehicleTypeLabel('LD_TRUCK_500'), 'Xe tải 500kg');
      expect(formatVehicleTypeLabel('TRUCK_500'), 'Xe tải 500kg');
      expect(formatVehicleTypeLabel('TRUCK550'), 'Xe tải 500kg');
      expect(formatVehicleTypeLabel('TRUCK_1000'), 'Xe tải 1 tấn');
      expect(formatVehicleTypeLabel('LD_TRUCK_1500'), 'Xe tải 1,5 tấn');
      expect(formatVehicleTypeLabel('LD_TRUCK_2000'), 'Xe tải 2 tấn');
      expect(formatVehicleTypeLabel('VAN'), 'Xe Van');
      expect(formatVehicleTypeLabel('LD_VAN_500'), 'Xe Van 500kg');
      expect(formatVehicleTypeLabel('VAN1000'), 'Xe Van 1 tấn');
      expect(formatVehicleTypeLabel('MOTORCYCLE'), 'Xe máy');
      expect(formatVehicleTypeLabel('SEDAN'), 'Xe 4 chỗ');
      expect(formatVehicleTypeLabel('MINIVAN'), 'Xe 7 chỗ');
      expect(formatVehicleTypeLabel('PICKUP'), 'Xe bán tải');
    });

    test('never leaks unknown raw enum codes', () {
      expect(formatVehicleTypeLabel('UNKNOWN_VEHICLE_XYZ'), 'Xe vận chuyển');
      expect(formatVehicleTypeLabel(''), 'Xe vận chuyển');
      expect(formatVehicleTypeLabel(null), 'Xe vận chuyển');
    });
  });

  group('formatCarrierLabel', () {
    test('formats carrier codes cleanly', () {
      expect(formatCarrierLabel('LALAMOVE'), 'Lalamove');
      expect(formatCarrierLabel('GHN'), 'Giao Hàng Nhanh');
      expect(formatCarrierLabel('GHTK'), 'Giao Hàng Tiết Kiệm');
      expect(formatCarrierLabel('UNKNOWN_CARRIER_CODE'), 'Đối tác vận chuyển');
    });
  });

  group('dispute localization helpers', () {
    test('formats responsible party, status, and resolution action without raw enums', () {
      expect(formatResponsiblePartyLabel('SELLER'), 'Người bán');
      expect(formatResponsiblePartyLabel('BUYER'), 'Người mua');
      expect(formatResponsiblePartyLabel('CARRIER'), 'Đơn vị vận chuyển');
      expect(formatResponsiblePartyLabel('UNKNOWN_PARTY'), 'Chưa xác định');

      expect(formatDisputeStatusLabel('OPEN'), 'Chờ tiếp nhận');
      expect(formatDisputeStatusLabel('IN_REVIEW'), 'Đang thẩm định');
      expect(formatDisputeStatusLabel('CONFIRMED'), 'Đã xác nhận vi phạm');
      expect(formatDisputeStatusLabel('DISMISSED'), 'Đã bác bỏ');
      expect(formatDisputeStatusLabel('NEW_UNMAPPED_STATUS'), 'Đang xử lý');

      expect(
        formatDisputeResolutionActionLabel('RETURN_AND_REFUND'),
        'Hoàn hàng và hoàn tiền',
      );
      expect(
        formatDisputeResolutionActionLabel('FULL_REFUND'),
        'Hoàn tiền 100% cho người mua',
      );
      expect(
        formatDisputeResolutionActionLabel('UNMAPPED_ACTION'),
        'Đang cập nhật',
      );
    });
  });

  group('model & widget status fallbacks never leak raw enums', () {
    test('formatEscrowStatusLabel never returns raw unknown enum', () {
      expect(formatEscrowStatusLabel('HELD'), 'Đang giữ an toàn trong Escrow');
      expect(formatEscrowStatusLabel('RELEASED'), 'Đã giải ngân cho người bán');
      expect(formatEscrowStatusLabel('UNKNOWN_ESCROW_STATE'), 'Đang cập nhật');
    });

    test('SlBadge.fromStatus translates common enums and hides raw fallbacks', () {
      expect(SlBadge.fromStatus('ACTIVE').label, 'Đang bán');
      expect(SlBadge.fromStatus('ACCEPTED').label, 'Đã duyệt');
      expect(SlBadge.fromStatus('SHIPPING').label, 'Đang giao hàng');
      expect(SlBadge.fromStatus('RETURNED').label, 'Đã hoàn hàng');
      expect(SlBadge.fromStatus('UNMAPPED_RAW_ENUM').label, 'Đang xử lý');
    });

    test('InspectionSealLogModel.stageLabel never returns raw unknown enum', () {
      final log = InspectionSealLogModel(
        id: '1',
        stage: 'SOME_FUTURE_STAGE',
        scannedAt: DateTime(2026, 1, 1),
      );
      expect(log.stageLabel, 'Cập nhật trạm quét');
    });

    test('InspectionOrderModel.statusLabel never returns raw unknown enum', () {
      final order = InspectionOrderModel(
        id: 'insp-1',
        postId: 'post-1',
        postTitle: 'Test',
        postPrice: 1000000,
        buyerId: 'b1',
        buyerName: 'Buyer',
        sellerId: 's1',
        sellerName: 'Seller',
        orderType: InspectionOrderType.atHome,
        feePayer: InspectionFeePayer.split5050,
        status: 'SOME_FUTURE_STATUS',
        createdAt: DateTime(2026, 1, 1),
      );
      expect(order.statusLabel, 'Đang Xử Lý Kiểm Định');
    });
  });
}
