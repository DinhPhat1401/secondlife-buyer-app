import 'package:intl/intl.dart';
import '../../../core/utils/display_formatters.dart';

class ShipmentTimelineEvent {
  final String timestamp;
  final String rawStatus;
  final String eventType;
  final String title;
  final String? description;
  final String? location;
  final bool isCompleted;

  const ShipmentTimelineEvent({
    required this.timestamp,
    this.rawStatus = '',
    this.eventType = '',
    required this.title,
    this.description,
    this.location,
    this.isCompleted = true,
  });

  String get formattedTimestamp => formatShipmentTimestamp(timestamp);

  String get normalizedCode =>
      (rawStatus.isNotEmpty
              ? rawStatus
              : (eventType.isNotEmpty ? eventType : title))
          .trim()
          .toUpperCase();

  String get localizedTitle {
    final code = rawStatus.isNotEmpty ? rawStatus : title;
    final mapped = mapShipmentStatusTitle(code);
    if (mapped != null) return mapped;
    final trimmed = title.trim();
    if (trimmed.isEmpty || looksLikeRawEnumCode(trimmed)) {
      return 'Cập nhật hành trình';
    }
    return trimmed;
  }

  String? get localizedSubtitle {
    final desc = cleanReasonText(description);
    if (desc != null) return desc;
    final code = rawStatus.isNotEmpty ? rawStatus : title;
    return mapShipmentStatusSubtitle(code);
  }

  factory ShipmentTimelineEvent.fromJson(Map<String, dynamic> json) {
    final rawTime =
        (json['occurredAt'] ??
                json['timestamp'] ??
                json['createdAt'] ??
                json['eventTime'] ??
                '')
            .toString();
    final rawStatus = (json['status'] ?? '').toString().trim();
    final eventType =
        (json['type'] ?? json['eventType'] ?? '').toString().trim();
    final rawTitle =
        (json['title'] ??
                (rawStatus.isNotEmpty ? rawStatus : null) ??
                (eventType.isNotEmpty ? eventType : null) ??
                'Cập nhật trạng thái')
            .toString();
    final rawDesc =
        (json['description'] ?? json['reason'] ?? json['message'])?.toString();

    return ShipmentTimelineEvent(
      timestamp: rawTime,
      rawStatus: rawStatus,
      eventType: eventType,
      title: rawTitle,
      description: rawDesc,
      location: json['location']?.toString(),
      isCompleted: json['isCompleted'] as bool? ?? true,
    );
  }
}

class GroupedShipmentEvent {
  final String key;
  final String status;
  final String title;
  final String description;
  final String firstOccurredAt;
  final String lastOccurredAt;
  final int count;
  final String? reason;
  final bool isLatest;

  const GroupedShipmentEvent({
    required this.key,
    required this.status,
    required this.title,
    required this.description,
    required this.firstOccurredAt,
    required this.lastOccurredAt,
    required this.count,
    this.reason,
    required this.isLatest,
  });

  bool get isPositive {
    final s = status.toUpperCase();
    return s == 'COMPLETED' || s == 'DELIVERED';
  }

  bool get isError {
    final s = status.toUpperCase();
    return s.contains('CANCEL') ||
        s == 'REJECTED' ||
        s == 'EXPIRED' ||
        s == 'FAILED';
  }

  String get formattedTimeDisplay {
    if (count > 1 &&
        firstOccurredAt.isNotEmpty &&
        lastOccurredAt.isNotEmpty &&
        firstOccurredAt != lastOccurredAt) {
      final start = formatShipmentTimeOnly(firstOccurredAt);
      final end = formatShipmentTimeOnly(lastOccurredAt);
      if (start.isNotEmpty && end.isNotEmpty && start != end) {
        return 'Bắt đầu: $start • Lần cuối: $end';
      }
    }
    return formatShipmentTimestamp(
      lastOccurredAt.isNotEmpty ? lastOccurredAt : firstOccurredAt,
    );
  }
}

String? cleanReasonText(String? raw) {
  final desc = raw?.trim();
  if (desc == null ||
      desc.isEmpty ||
      desc == 'null' ||
      desc.startsWith('{') ||
      desc.startsWith('[')) {
    return null;
  }
  return desc;
}

/// Mirrors Web FE `getLalamoveStatusDetails` titles.
String? mapShipmentStatusTitle(String? raw) {
  final s = (raw ?? '').trim().toUpperCase();
  if (s.isEmpty) return null;
  if (s == 'ASSIGNING_DRIVER') return 'Đang tìm kiếm tài xế Lalamove';
  if (s == 'CREATING' || s == 'PENDING' || s == 'READY_TO_PICK') {
    return 'Đã tạo vận đơn Lalamove';
  }
  if (s == 'CREATION_UNCERTAIN') return 'Đang xác minh tạo vận đơn';
  if (s == 'ASSIGNED' || s == 'ON_GOING') {
    return 'Tài xế đã nhận chuyến & đang di chuyển';
  }
  if (s == 'PICKED' || s == 'PICKED_UP' || s == 'SHIPPED' || s == 'IN_TRANSIT' || s == 'DELIVERING') {
    return 'Tài xế đã lấy kiện hàng';
  }
  if (s == 'DELIVERED' || s == 'COMPLETED') return 'Đã giao hàng thành công';
  if (s.contains('CANCEL')) return 'Vận đơn đã bị hủy';
  if (s == 'REJECTED') return 'Lalamove đã từ chối chuyến';
  if (s == 'EXPIRED') return 'Đã hết hạn tìm tài xế';
  if (s == 'FAILED') return 'Vận đơn thất bại';
  if (s == 'RETURNING') return 'Đang hoàn hàng về người gửi';
  if (s == 'RETURNED') return 'Đã hoàn hàng về người gửi';
  return null;
}

/// Mirrors Web FE `getLalamoveStatusDetails` descriptions.
String? mapShipmentStatusSubtitle(String? raw) {
  final s = (raw ?? '').trim().toUpperCase();
  if (s.isEmpty) return null;
  if (s == 'ASSIGNING_DRIVER') {
    return 'Hệ thống đang phát chuyến và kết nối tài xế khu vực gần điểm lấy kiện hàng.';
  }
  if (s == 'CREATING' || s == 'PENDING' || s == 'READY_TO_PICK') {
    return 'Yêu cầu vận chuyển đã được gửi đến hệ thống đối tác Lalamove.';
  }
  if (s == 'CREATION_UNCERTAIN') {
    return 'Hệ thống đang xác minh kết quả tạo vận đơn với đối tác vận chuyển.';
  }
  if (s == 'ASSIGNED' || s == 'ON_GOING') {
    return 'Tài xế đối tác Lalamove đã nhận đơn và đang trên đường đến điểm lấy kiện hàng từ người gửi.';
  }
  if (s == 'PICKED' || s == 'PICKED_UP' || s == 'SHIPPED' || s == 'IN_TRANSIT' || s == 'DELIVERING') {
    return 'Tài xế đã nhận kiện hàng từ người gửi và đang trên lộ trình di chuyển tới người nhận.';
  }
  if (s == 'DELIVERED' || s == 'COMPLETED') {
    return 'Kiện hàng đã được bàn giao tận tay người nhận thành công.';
  }
  if (s.contains('CANCEL')) {
    return 'Vận đơn giao hàng qua đối tác Lalamove đã được hủy.';
  }
  if (s == 'REJECTED') {
    return 'Lalamove đã dừng tìm tài xế cho chuyến này.';
  }
  if (s == 'EXPIRED') {
    return 'Chuyến Lalamove đã hết thời gian chờ tài xế nhận đơn.';
  }
  if (s == 'FAILED') {
    return 'Chuyến Lalamove đã dừng do sự cố vận chuyển.';
  }
  if (s == 'RETURNING') {
    return 'Kiện hàng đang được vận chuyển hoàn trả về người gửi.';
  }
  if (s == 'RETURNED') {
    return 'Kiện hàng đã được hoàn trả thành công về người gửi.';
  }
  return null;
}

String formatEscrowStatusLabel(String? raw) {
  switch ((raw ?? '').trim().toUpperCase()) {
    case 'HELD':
    case 'HELD_IN_ESCROW':
      return 'Đang giữ an toàn trong Escrow';
    case 'RELEASED':
    case 'COMPLETED_RELEASED':
      return 'Đã giải ngân cho người bán';
    case 'FROZEN':
      return 'Đang tạm đóng băng (Chờ xử lý)';
    case 'REFUNDED':
    case 'REFUNDED_TO_BUYER':
      return 'Đã hoàn tiền về ví người mua';
    case 'PENDING':
    case 'AWAITING_PAYMENT':
      return 'Chờ thanh toán ký quỹ';
    default:
      return 'Đang cập nhật';
  }
}

String formatShipmentTimestamp(String? raw) {
  final value = (raw ?? '').trim();
  if (value.isEmpty) return '';
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return value;
  final local = parsed.toLocal();
  return DateFormat('HH:mm:ss dd/MM/yyyy').format(local);
}

String formatShipmentTimeOnly(String? raw) {
  final value = (raw ?? '').trim();
  if (value.isEmpty) return '';
  final parsed = DateTime.tryParse(value);
  if (parsed == null) return value;
  return DateFormat('HH:mm:ss').format(parsed.toLocal());
}

/// Groups consecutive events with identical status (exact parity with Web FE `groupedEvents`).
List<GroupedShipmentEvent> groupShipmentEvents(
  List<ShipmentTimelineEvent> events,
) {
  if (events.isEmpty) return const [];

  final sorted = [...events]
    ..sort((a, b) {
      final ta = DateTime.tryParse(a.timestamp)?.millisecondsSinceEpoch ?? 0;
      final tb = DateTime.tryParse(b.timestamp)?.millisecondsSinceEpoch ?? 0;
      return ta.compareTo(tb);
    });

  final groups = <({
    String key,
    String status,
    String firstOccurredAt,
    String lastOccurredAt,
    int count,
    String? reason,
  })>[];

  for (final ev in sorted) {
    final currentStatus = ev.normalizedCode.isNotEmpty ? ev.normalizedCode : 'UNKNOWN';
    final reason = cleanReasonText(ev.description);

    if (groups.isNotEmpty && groups.last.status == currentStatus) {
      final prev = groups.last;
      groups[groups.length - 1] = (
        key: prev.key,
        status: prev.status,
        firstOccurredAt: prev.firstOccurredAt.isNotEmpty ? prev.firstOccurredAt : ev.timestamp,
        lastOccurredAt: ev.timestamp.isNotEmpty ? ev.timestamp : prev.lastOccurredAt,
        count: prev.count + 1,
        reason: prev.reason ?? reason,
      );
    } else {
      groups.add((
        key: '$currentStatus-${ev.timestamp}-${groups.length}',
        status: currentStatus,
        firstOccurredAt: ev.timestamp,
        lastOccurredAt: ev.timestamp,
        count: 1,
        reason: reason,
      ));
    }
  }

  final reversed = groups.reversed.toList();
  return List.generate(reversed.length, (index) {
    final grp = reversed[index];
    final title = mapShipmentStatusTitle(grp.status) ?? 'Cập nhật hành trình';
    final desc = mapShipmentStatusSubtitle(grp.status) ??
        'Hệ thống ghi nhận sự kiện cập nhật từ đối tác vận chuyển Lalamove.';
    return GroupedShipmentEvent(
      key: grp.key,
      status: grp.status,
      title: title,
      description: desc,
      firstOccurredAt: grp.firstOccurredAt,
      lastOccurredAt: grp.lastOccurredAt,
      count: grp.count,
      reason: grp.reason,
      isLatest: index == 0,
    );
  });
}

List<ShipmentTimelineEvent> deduplicateShipmentEvents(
  List<ShipmentTimelineEvent> events,
) {
  if (events.isEmpty) return const [];
  final result = <ShipmentTimelineEvent>[];
  for (final event in events) {
    final normalizedKey =
        (event.rawStatus.isNotEmpty ? event.rawStatus : event.title)
            .trim()
            .toUpperCase();
    if (result.isNotEmpty) {
      final prev = result.last;
      final prevKey =
          (prev.rawStatus.isNotEmpty ? prev.rawStatus : prev.title)
              .trim()
              .toUpperCase();
      final sameReason =
          (prev.description ?? '').trim() == (event.description ?? '').trim();
      if (normalizedKey == prevKey && sameReason) {
        if (event.timestamp.isNotEmpty) {
          result[result.length - 1] = event;
        }
        continue;
      }
    }
    result.add(event);
  }
  return result.reversed.toList();
}

class ShipmentTrackingModel {
  final String shipmentId;
  final String? orderId;
  final String? inspectionOrderId;
  final String? leg;
  final String? orderCode;
  final String trackingNumber;
  final String carrier;
  final String? provider;
  final String? providerStatus;
  final String? shareLink;
  final double? quotedFee;
  final double? actualFee;
  final String? deliveredAt;
  final String? updatedAt;
  final String? lastError;
  final String? podUrl;
  final String? proofOfDeliveryStatus;
  final String? proofOfDeliveryAt;
  final bool canRebook;
  final String? senderName;
  final String? senderPhone;
  final String? senderAddress;
  final String? receiverName;
  final String? receiverPhone;
  final String? receiverAddress;
  final String? driverId;
  final String? driverName;
  final String? driverPhone;
  final String? driverPhoto;
  final String? plateNumber;
  final String? locationStatus;
  final double? driverLat;
  final double? driverLng;
  final String? driverLocationUpdatedAt;
  final String status;
  final String statusDescription;
  final String? originAddress;
  final String? destinationAddress;
  final String? estimatedDelivery;
  final List<ShipmentTimelineEvent> timeline;

  const ShipmentTrackingModel({
    required this.shipmentId,
    this.orderId,
    this.inspectionOrderId,
    this.leg,
    this.orderCode,
    required this.trackingNumber,
    required this.carrier,
    this.provider,
    this.providerStatus,
    this.shareLink,
    this.quotedFee,
    this.actualFee,
    this.deliveredAt,
    this.updatedAt,
    this.lastError,
    this.podUrl,
    this.proofOfDeliveryStatus,
    this.proofOfDeliveryAt,
    this.canRebook = false,
    this.senderName,
    this.senderPhone,
    this.senderAddress,
    this.receiverName,
    this.receiverPhone,
    this.receiverAddress,
    this.driverId,
    this.driverName,
    this.driverPhone,
    this.driverPhoto,
    this.plateNumber,
    this.locationStatus,
    this.driverLat,
    this.driverLng,
    this.driverLocationUpdatedAt,
    required this.status,
    required this.statusDescription,
    this.originAddress,
    this.destinationAddress,
    this.estimatedDelivery,
    this.timeline = const [],
  });

  /// Merges static metadata from an order-list shipment summary if `/tracking`
  /// didn't include it (e.g., before backend restart or partial payload).
  ShipmentTrackingModel mergeFallback(ShipmentTrackingModel? fallback) {
    if (fallback == null) return this;
    String? pickStr(String? primary, String? secondary) =>
        (primary != null && primary.trim().isNotEmpty) ? primary : secondary;

    return ShipmentTrackingModel(
      shipmentId: shipmentId.isNotEmpty ? shipmentId : fallback.shipmentId,
      orderId: pickStr(orderId, fallback.orderId),
      inspectionOrderId: pickStr(inspectionOrderId, fallback.inspectionOrderId),
      leg: pickStr(leg, fallback.leg),
      orderCode: pickStr(orderCode, fallback.orderCode),
      trackingNumber: trackingNumber.isNotEmpty ? trackingNumber : fallback.trackingNumber,
      carrier: carrier.isNotEmpty ? carrier : fallback.carrier,
      provider: pickStr(provider, fallback.provider),
      providerStatus: pickStr(providerStatus, fallback.providerStatus),
      shareLink: pickStr(shareLink, fallback.shareLink),
      quotedFee: quotedFee ?? fallback.quotedFee,
      actualFee: actualFee ?? fallback.actualFee,
      deliveredAt: pickStr(deliveredAt, fallback.deliveredAt),
      updatedAt: pickStr(updatedAt, fallback.updatedAt),
      lastError: pickStr(lastError, fallback.lastError),
      podUrl: pickStr(podUrl, fallback.podUrl),
      proofOfDeliveryStatus: pickStr(proofOfDeliveryStatus, fallback.proofOfDeliveryStatus),
      proofOfDeliveryAt: pickStr(proofOfDeliveryAt, fallback.proofOfDeliveryAt),
      canRebook: canRebook || fallback.canRebook,
      senderName: pickStr(senderName, fallback.senderName),
      senderPhone: pickStr(senderPhone, fallback.senderPhone),
      senderAddress: pickStr(senderAddress, fallback.senderAddress),
      receiverName: pickStr(receiverName, fallback.receiverName),
      receiverPhone: pickStr(receiverPhone, fallback.receiverPhone),
      receiverAddress: pickStr(receiverAddress, fallback.receiverAddress),
      driverId: pickStr(driverId, fallback.driverId),
      driverName: pickStr(driverName, fallback.driverName),
      driverPhone: pickStr(driverPhone, fallback.driverPhone),
      driverPhoto: pickStr(driverPhoto, fallback.driverPhoto),
      plateNumber: pickStr(plateNumber, fallback.plateNumber),
      locationStatus: pickStr(locationStatus, fallback.locationStatus),
      driverLat: driverLat ?? fallback.driverLat,
      driverLng: driverLng ?? fallback.driverLng,
      driverLocationUpdatedAt: pickStr(driverLocationUpdatedAt, fallback.driverLocationUpdatedAt),
      status: status.isNotEmpty ? status : fallback.status,
      statusDescription: statusDescription.isNotEmpty ? statusDescription : fallback.statusDescription,
      originAddress: pickStr(originAddress, fallback.originAddress),
      destinationAddress: pickStr(destinationAddress, fallback.destinationAddress),
      estimatedDelivery: pickStr(estimatedDelivery, fallback.estimatedDelivery),
      timeline: timeline.isNotEmpty ? timeline : fallback.timeline,
    );
  }

  /// Exact Web FE leg labels (`OrderTrackingModal.tsx` lines 1193–1203).
  String get legLabel {
    switch (leg?.toUpperCase()) {
      case 'SELLER_TO_CENTER':
        return 'Chặng 1: Người bán → Trung tâm kiểm định';
      case 'CENTER_TO_BUYER':
        return 'Chặng 2: Trung tâm kiểm định → Người mua';
      case 'CENTER_TO_SELLER':
        return 'Chặng 2: Hoàn trả → Người bán';
      case 'BUYER_TO_SELLER':
        return 'Hoàn hàng (Người mua → Người bán)';
      case 'SELLER_TO_BUYER':
        return 'Giao thẳng';
      default:
        return 'Giao hàng Lalamove';
    }
  }

  bool get isReturnLeg {
    final normalized = leg?.toUpperCase();
    return normalized == 'CENTER_TO_SELLER' || normalized == 'BUYER_TO_SELLER';
  }

  /// True when a BUYER_TO_SELLER return shipment is eligible for Buyer rebooking.
  bool canBuyerRebookReturn([List<ShipmentTimelineEvent> extraEvents = const []]) {
    if (leg?.trim().toUpperCase() != 'BUYER_TO_SELLER') return false;
    if (deliveredAt != null && deliveredAt!.trim().isNotEmpty) return false;
    if (orderId == null || orderId!.trim().isEmpty) return false;
    if (canRebook) return true;
    final normStatus = status.trim().toUpperCase();
    final normProvider = (providerStatus ?? '').trim().toUpperCase();
    final isRebookableFailure = normStatus == 'FAILED' &&
        (normProvider == 'REJECTED' || normProvider == 'EXPIRED');
    if (!isRebookableFailure) return false;
    final allEvents = [...timeline, ...extraEvents];
    final hasPickedOrCompleted = allEvents.any((ev) {
      final code = ev.normalizedCode;
      return code == 'PICKED_UP' ||
          code == 'PICKED' ||
          code == 'COMPLETED' ||
          code == 'DELIVERED';
    });
    return !hasPickedOrCompleted;
  }

  String? get interruptionCode {
    const interrupted = {'CANCELED', 'CANCELLED', 'REJECTED', 'EXPIRED', 'FAILED'};
    final ps = (providerStatus ?? '').trim().toUpperCase();
    if (ps.isNotEmpty && interrupted.contains(ps)) return ps;
    final s = status.trim().toUpperCase();
    if (interrupted.contains(s)) return s;
    return null;
  }

  bool get isCancelledOrInterrupted => interruptionCode != null;

  bool get isDelivered {
    final s = status.toUpperCase();
    final ps = (providerStatus ?? '').toUpperCase();
    return s == 'DELIVERED' || s == 'COMPLETED' || ps == 'COMPLETED';
  }

  bool get isTerminal => isDelivered || isCancelledOrInterrupted;

  /// Mirrors Web FE `getPendingLalamoveDeliveryProof()`.
  String? get pendingDeliveryProofLabel {
    if (isTerminal) return null;
    final pod = proofOfDeliveryStatus?.trim().toUpperCase();
    if (pod == 'SIGNED') {
      return 'Đã ký nhận · Chờ Lalamove chốt vận đơn';
    }
    if (pod == 'DELIVERED') {
      return 'Đã có bằng chứng giao · Chờ Lalamove chốt vận đơn';
    }
    return null;
  }

  String get effectiveProviderStatus {
    if (interruptionCode != null) return interruptionCode!;
    final ps = (providerStatus ?? '').trim().toUpperCase();
    if (ps.isNotEmpty) return ps;
    return status.trim().toUpperCase();
  }

  /// Mirrors Web FE `canShowDriver = effectiveProviderStatus === 'ON_GOING' || effectiveProviderStatus === 'PICKED_UP'`.
  bool get canShowDriver =>
      effectiveProviderStatus == 'ON_GOING' ||
      effectiveProviderStatus == 'PICKED_UP';

  bool get hasDriverDetails =>
      (driverName != null && driverName!.isNotEmpty) ||
      (driverPhone != null && driverPhone!.isNotEmpty) ||
      (plateNumber != null && plateNumber!.isNotEmpty) ||
      (driverPhoto != null && driverPhoto!.isNotEmpty);

  bool get hasRouteDetails =>
      (originAddress != null && originAddress!.isNotEmpty) ||
      (destinationAddress != null && destinationAddress!.isNotEmpty) ||
      (senderName != null && senderName!.isNotEmpty) ||
      (receiverName != null && receiverName!.isNotEmpty);

  bool get hasLiveLocation =>
      canShowDriver &&
      (locationStatus ?? '').toUpperCase() == 'AVAILABLE' &&
      driverLat != null &&
      driverLng != null &&
      (driverLat != 0 || driverLng != 0);

  /// Step index 0..3 matching Web FE `LalamoveProgress`.
  int get progressStepIndex {
    final s = status.toUpperCase();
    final ps = effectiveProviderStatus;
    if (isDelivered) return 3;
    if (ps == 'PICKED_UP' || s == 'PICKED' || s == 'SHIPPED') return 2;
    if (ps == 'ON_GOING' || s == 'ASSIGNED') return 1;
    return 0;
  }

  String get displayStatusTitle {
    if (isDelivered) {
      return isReturnLeg ? 'Đã hoàn hàng về người bán' : 'Lalamove: Đã giao thành công';
    }
    final interrupted = interruptionCode;
    if (interrupted != null) {
      return mapShipmentStatusTitle(interrupted) ?? 'Vận đơn bị gián đoạn';
    }
    switch (effectiveProviderStatus) {
      case 'PICKED_UP':
      case 'PICKED':
      case 'SHIPPED':
        return 'Lalamove: Đã lấy hàng & Đang giao';
      case 'ON_GOING':
      case 'ASSIGNED':
        return 'Lalamove: Tài xế đang đến lấy hàng';
      case 'ASSIGNING_DRIVER':
      case 'READY_TO_PICK':
      case 'PENDING':
      case 'CREATING':
        return 'Lalamove: Đang tìm tài xế';
      default:
        final desc = statusDescription.trim();
        return mapShipmentStatusTitle(effectiveProviderStatus) ??
            (desc.isNotEmpty && !looksLikeRawEnumCode(desc)
                ? desc
                : 'Đang vận chuyển');
    }
  }

  String get interruptionDescription {
    final code = interruptionCode;
    if (code != null) {
      return mapShipmentStatusSubtitle(code) ??
          'Vận đơn đang chờ xử lý lại do sự cố vận chuyển.';
    }
    return 'Vận đơn đang chờ xử lý lại do sự cố vận chuyển.';
  }

  String getReturnReserveMessage(double? reserveFee) {
    if (isReturnLeg) {
      if (actualFee != null && reserveFee != null && reserveFee > 0) {
        if (actualFee! < reserveFee) {
          final diff = reserveFee - actualFee!;
          return 'Cước trả hàng thực tế (${actualFee!.toStringAsFixed(0)}đ) thấp hơn quỹ dự phòng (${reserveFee.toStringAsFixed(0)}đ). Phần dư ${diff.toStringAsFixed(0)}đ được hoàn lại theo tỷ lệ chia phí của hai bên.';
        } else if (actualFee! > reserveFee) {
          final overage = actualFee! - reserveFee;
          return 'Cước trả hàng thực tế (${actualFee!.toStringAsFixed(0)}đ) vượt quỹ dự phòng (${reserveFee.toStringAsFixed(0)}đ) ${overage.toStringAsFixed(0)}đ. Phần chênh lệch được đối soát và nộp bổ sung qua ví theo tỷ lệ chia phí.';
        } else {
          return 'Cước trả hàng thực tế khớp với quỹ dự phòng (${reserveFee.toStringAsFixed(0)}đ).';
        }
      }
      if (reserveFee != null && reserveFee > 0) {
        return 'Sử dụng quỹ dự phòng trả hàng (${reserveFee.toStringAsFixed(0)}đ). Đang chờ đối soát phí thực tế từ đơn vị vận chuyển.';
      }
      return 'Vận đơn hoàn trả thiết bị về cho Người bán sau kiểm định.';
    }

    if (reserveFee != null && reserveFee > 0) {
      return 'Quỹ dự phòng vận chuyển chiều về: ${reserveFee.toStringAsFixed(0)}đ (Hoàn lại 100% nếu kiểm định ĐẠT).';
    }
    return 'Không áp dụng phí dự phòng trả hàng.';
  }

  static double? _parseNum(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static String? _cleanStr(dynamic value) {
    if (value == null) return null;
    final s = value.toString().trim();
    return s.isEmpty || s == 'null' ? null : s;
  }

  factory ShipmentTrackingModel.fromJson(Map<String, dynamic> json) {
    final rawTimeline = json['timeline'] ?? json['events'];
    List<ShipmentTimelineEvent> events = [];
    if (rawTimeline is List) {
      events = rawTimeline
          .whereType<Map<String, dynamic>>()
          .map((e) => ShipmentTimelineEvent.fromJson(e))
          .toList();
    }

    final driverMap = json['driver'] is Map
        ? Map<String, dynamic>.from(json['driver'] as Map)
        : null;
    final coordsMap = driverMap?['coordinates'] is Map
        ? Map<String, dynamic>.from(driverMap!['coordinates'] as Map)
        : null;

    final senderAddr = _cleanStr(json['senderAddress']);
    final receiverAddr =
        _cleanStr(json['receiverAddress']) ?? _cleanStr(json['recipientAddress']);
    final orderCodeVal = _cleanStr(json['orderCode']);
    final providerVal = _cleanStr(json['provider']);

    return ShipmentTrackingModel(
      shipmentId: _cleanStr(json['shipmentId']) ?? _cleanStr(json['id']) ?? '',
      orderId: _cleanStr(json['orderId']),
      inspectionOrderId: _cleanStr(json['inspectionOrderId']),
      leg: _cleanStr(json['leg']),
      orderCode: orderCodeVal,
      trackingNumber: _cleanStr(json['trackingNumber']) ??
          orderCodeVal ??
          _cleanStr(json['orderNumber']) ??
          '',
      carrier: _cleanStr(json['carrier']) ?? providerVal ?? 'LALAMOVE',
      provider: providerVal ?? _cleanStr(json['carrier']),
      providerStatus: _cleanStr(json['providerStatus']),
      shareLink: _cleanStr(json['shareLink']) ?? _cleanStr(json['trackingUrl']),
      quotedFee: _parseNum(json['quotedFee']),
      actualFee: _parseNum(json['actualFee']),
      deliveredAt: _cleanStr(json['deliveredAt']),
      updatedAt: _cleanStr(json['updatedAt']),
      lastError: _cleanStr(json['lastError']),
      podUrl: _cleanStr(json['podUrl']),
      proofOfDeliveryStatus: _cleanStr(json['proofOfDeliveryStatus']),
      proofOfDeliveryAt: _cleanStr(json['proofOfDeliveryAt']),
      canRebook: json['canRebook'] == true,
      senderName: _cleanStr(json['senderName']),
      senderPhone: _cleanStr(json['senderPhone']),
      senderAddress: senderAddr,
      receiverName:
          _cleanStr(json['receiverName']) ?? _cleanStr(json['recipientName']),
      receiverPhone:
          _cleanStr(json['receiverPhone']) ?? _cleanStr(json['recipientPhone']),
      receiverAddress: receiverAddr,
      driverId: _cleanStr(json['driverId']) ?? _cleanStr(driverMap?['driverId']),
      driverName: _cleanStr(json['driverName']) ??
          _cleanStr(json['shipperName']) ??
          _cleanStr(driverMap?['name']),
      driverPhone: _cleanStr(json['driverPhone']) ??
          _cleanStr(json['shipperPhone']) ??
          _cleanStr(driverMap?['phone']),
      driverPhoto: _cleanStr(json['driverPhoto']) ?? _cleanStr(driverMap?['photo']),
      plateNumber: _cleanStr(json['plateNumber']) ??
          _cleanStr(json['licensePlate']) ??
          _cleanStr(driverMap?['plateNumber']),
      locationStatus: _cleanStr(json['locationStatus']),
      driverLat: _parseNum(coordsMap?['lat']),
      driverLng: _parseNum(coordsMap?['lng']),
      driverLocationUpdatedAt: _cleanStr(coordsMap?['updatedAt']),
      status: _cleanStr(json['status']) ?? 'PENDING',
      statusDescription:
          _cleanStr(json['statusDescription']) ?? _cleanStr(json['statusText']) ?? '',
      originAddress: _cleanStr(json['originAddress']) ?? senderAddr,
      destinationAddress: _cleanStr(json['destinationAddress']) ?? receiverAddr,
      estimatedDelivery: _cleanStr(json['estimatedDelivery']) ??
          _cleanStr(json['expectedDeliveryTime']) ??
          _cleanStr(json['estimatedDeliveryTime']),
      timeline: events,
    );
  }
}

class ShipmentTrackingBundle {
  final ShipmentTrackingModel tracking;
  final List<ShipmentTimelineEvent> events;
  final List<GroupedShipmentEvent> groupedEvents;
  final int rawEventCount;
  final DateTime fetchedAt;

  const ShipmentTrackingBundle({
    required this.tracking,
    required this.events,
    this.groupedEvents = const [],
    this.rawEventCount = 0,
    required this.fetchedAt,
  });
}
