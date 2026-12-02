import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_buyer/core/network/api_client.dart';
import 'package:secondlife_app_buyer/core/network/api_endpoints.dart';
import 'package:secondlife_app_buyer/core/network/error_handler.dart';
import 'package:secondlife_app_buyer/features/auth/presentation/auth_providers.dart';
import '../domain/shipment_models.dart';
import '../domain/tamper_seal_model.dart';

final shipmentRepositoryProvider = Provider<ShipmentRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return ShipmentRepository(client: client);
});

final orderShipmentsProvider = FutureProvider.autoDispose
    .family<List<ShipmentTrackingModel>, String>((ref, orderId) async {
      if (orderId.trim().isEmpty) return const [];
      return ref.watch(shipmentRepositoryProvider).getOrderShipments(orderId);
    });

final shipmentTrackingBundleProvider = FutureProvider.autoDispose
    .family<ShipmentTrackingBundle, String>((ref, shipmentId) async {
      final repo = ref.watch(shipmentRepositoryProvider);
      final tracking = await repo.getTracking(shipmentId);
      List<ShipmentTimelineEvent> events = tracking.timeline;
      if (events.isEmpty) {
        try {
          events = await repo.getShipmentEvents(shipmentId);
        } catch (_) {}
      }
      return ShipmentTrackingBundle(
        tracking: tracking,
        events: deduplicateShipmentEvents(events),
        groupedEvents: groupShipmentEvents(events),
        rawEventCount: events.length,
        fetchedAt: DateTime.now(),
      );
    });

class ShipmentRepository {
  final ApiClient client;

  ShipmentRepository({required this.client});

  List<Map<String, dynamic>> _extractList(dynamic raw) {
    if (raw == null) return [];
    if (raw is List) {
      return raw.whereType<Map<String, dynamic>>().toList();
    }
    if (raw is Map<String, dynamic>) {
      final inner = raw['data'] ?? raw['items'] ?? raw['content'] ?? raw['shipments'] ?? raw['events'];
      if (inner is List) {
        return inner.whereType<Map<String, dynamic>>().toList();
      }
    }
    return [];
  }

  Future<ShipmentTrackingModel> getTracking(String shipmentId) async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.shipmentTracking(shipmentId),
    );
    if (response.data == null) {
      throw AppException(message: 'Không tìm thấy thông tin vận chuyển cho đơn $shipmentId');
    }
    final payload = response.data!['data'] ?? response.data!;
    return ShipmentTrackingModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<ShipmentTrackingModel> syncTracking(String shipmentId) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.shipmentSync(shipmentId),
    );
    if (response.data == null) {
      throw AppException(message: 'Đồng bộ hành trình vận chuyển thất bại');
    }
    final payload = response.data!['data'] ?? response.data!;
    return ShipmentTrackingModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<List<ShipmentTrackingModel>> getInspectionShipments(String inspectionOrderId) async {
    final response = await client.get<dynamic>(
      ApiEndpoints.inspectionOrderShipments(inspectionOrderId),
    );
    final list = _extractList(response.data);
    return list.map(ShipmentTrackingModel.fromJson).toList();
  }

  Future<List<ShipmentTrackingModel>> getOrderShipments(String orderId) async {
    final response = await client.get<dynamic>(
      ApiEndpoints.orderShipments(orderId),
    );
    final list = _extractList(response.data);
    return list.map(ShipmentTrackingModel.fromJson).toList();
  }

  /// POST /api/v1/orders/{orderId}/shipments (e.g. leg: BUYER_TO_SELLER for approved return)
  Future<ShipmentTrackingModel> createOrderShipment(
    String orderId, {
    required String requestId,
    required String leg,
    String? reportId,
    String? reason,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.orderShipments(orderId),
      data: <String, dynamic>{
        'requestId': requestId,
        'leg': leg,
        if (reportId != null && reportId.trim().isNotEmpty)
          'reportId': reportId.trim(),
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
      },
    );
    if (response.data == null) {
      throw AppException(message: 'Hệ thống chưa phản hồi vận đơn mới.');
    }
    final payload = response.data!['data'] ?? response.data!;
    return ShipmentTrackingModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<List<ShipmentTimelineEvent>> getShipmentEvents(String shipmentId) async {
    final response = await client.get<dynamic>(
      ApiEndpoints.shipmentEvents(shipmentId),
    );
    final list = _extractList(response.data);
    return list.map(ShipmentTimelineEvent.fromJson).toList();
  }

  Future<TamperSealModel?> verifyTamperSeal(String sealId) async {
    final cleanId = sealId.trim();
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.inspectionSealLookup(cleanId),
    );
    if (response.data == null) {
      throw AppException(
        message: 'Không tìm thấy thông tin tem niêm phong $cleanId',
      );
    }
    final data = response.data!['data'] ?? response.data!;
    return TamperSealModel.fromJson(data as Map<String, dynamic>);
  }

  /// POST /api/v1/inspection/seal/scan
  Future<void> recordSealScan({
    required String tamperSealId,
    String scanStage = 'DELIVERED_BUYER',
    required String sealCondition, // INTACT | TAMPERED
    String? locationText,
    double? latitude,
    double? longitude,
    String? note,
  }) async {
    await client.post<Map<String, dynamic>>(
      ApiEndpoints.inspectionSealScan,
      data: <String, dynamic>{
        'tamperSealId': tamperSealId.trim(),
        'scanStage': scanStage,
        'sealCondition': sealCondition,
        if (locationText != null && locationText.trim().isNotEmpty)
          'locationText': locationText.trim(),
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
  }
}
