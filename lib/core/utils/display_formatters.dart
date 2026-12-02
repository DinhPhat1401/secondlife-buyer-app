// Clean Vietnamese UI formatters so raw backend enum codes never leak to users.

/// Returns true if [value] looks like a raw backend enum token (e.g. `LD_TRUCK_500`, `PENDING_REVIEW`).
bool looksLikeRawEnumCode(String? value) {
  final s = (value ?? '').trim();
  if (s.isEmpty) return false;
  return RegExp(r'^[A-Z0-9]+(_[A-Z0-9]+)+$').hasMatch(s) ||
      RegExp(r'^[A-Z]{3,}$').hasMatch(s);
}

/// Formats Lalamove / carrier vehicle & serviceType codes into clean Vietnamese.
String formatVehicleTypeLabel(String? raw) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty) return 'Xe vận chuyển';

  var code = trimmed.toUpperCase().replaceAll(RegExp(r'[\s\-]+'), '_');
  // Strip common Lalamove / provider prefixes (LD_, LALAMOVE_, LALA_)
  code = code.replaceFirst(RegExp(r'^(LD_|LALAMOVE_|LALA_)'), '');
  final compact = code.replaceAll('_', '');

  switch (compact) {
    case 'MOTORCYCLE':
    case 'MOTO':
    case 'MOTORBIKE':
    case 'BIKE':
    case '2WHEELER':
      return 'Xe máy';
    case 'WALKER':
      return 'Giao bộ';
    case 'SEDAN':
    case 'CAR':
    case '4SEATER':
    case 'FOURSEATER':
      return 'Xe 4 chỗ';
    case 'MINIVAN':
    case 'MPV':
    case '7SEATER':
    case 'SEVENSEATER':
      return 'Xe 7 chỗ';
    case 'PICKUP':
    case 'PICKUPTRUCK':
      return 'Xe bán tải';
    case 'VAN':
      return 'Xe Van';
    case 'VAN500':
    case 'VAN550':
      return 'Xe Van 500kg';
    case 'VAN1000':
    case 'VAN1T':
      return 'Xe Van 1 tấn';
    case 'TRUCK':
      return 'Xe tải';
    case 'TRUCK500':
    case 'TRUCK550':
      return 'Xe tải 500kg';
    case 'TRUCK1000':
    case 'TRUCK1T':
      return 'Xe tải 1 tấn';
    case 'TRUCK1250':
      return 'Xe tải 1,25 tấn';
    case 'TRUCK1500':
      return 'Xe tải 1,5 tấn';
    case 'TRUCK2000':
    case 'TRUCK2T':
      return 'Xe tải 2 tấn';
    case 'TRUCK2500':
      return 'Xe tải 2,5 tấn';
  }

  // Generic weight-suffixed VAN / TRUCK codes (e.g. TRUCK_750, VAN_800, TRUCK_3500)
  final truckMatch = RegExp(r'TRUCK(\d+)$').firstMatch(compact);
  if (truckMatch != null) {
    final weightKg = int.tryParse(truckMatch.group(1)!);
    if (weightKg != null && weightKg > 0) {
      return 'Xe tải ${_formatWeightLabel(weightKg)}';
    }
    return 'Xe tải';
  }

  final vanMatch = RegExp(r'VAN(\d+)$').firstMatch(compact);
  if (vanMatch != null) {
    final weightKg = int.tryParse(vanMatch.group(1)!);
    if (weightKg != null && weightKg > 0) {
      return 'Xe Van ${_formatWeightLabel(weightKg)}';
    }
    return 'Xe Van';
  }

  if (compact.contains('MOTO') || compact.contains('BIKE')) return 'Xe máy';
  if (compact.contains('SEDAN') || compact.contains('CAR')) return 'Xe 4 chỗ';
  if (compact.contains('VAN')) return 'Xe Van';
  if (compact.contains('TRUCK')) return 'Xe tải';

  return looksLikeRawEnumCode(trimmed) ? 'Xe vận chuyển' : trimmed;
}

String _formatWeightLabel(int weightKg) {
  if (weightKg >= 1000) {
    final tons = weightKg / 1000.0;
    if (tons == tons.roundToDouble()) {
      return '${tons.toInt()} tấn';
    }
    final formatted = tons.toStringAsFixed(2).replaceAll(RegExp(r'0+$'), '').replaceAll('.', ',');
    return '$formatted tấn';
  }
  return '${weightKg}kg';
}

/// Formats shipping provider/carrier code into clean display name.
String formatCarrierLabel(String? raw) {
  final trimmed = (raw ?? '').trim();
  if (trimmed.isEmpty) return 'Lalamove';
  switch (trimmed.toUpperCase().replaceAll(RegExp(r'[\s\-]+'), '_')) {
    case 'LALAMOVE':
    case 'LALAMOVE_VN':
      return 'Lalamove';
    case 'GHN':
      return 'Giao Hàng Nhanh';
    case 'GHTK':
      return 'Giao Hàng Tiết Kiệm';
    case 'VIETTEL_POST':
    case 'VTP':
      return 'Viettel Post';
    case 'VNPOST':
      return 'Bưu điện Việt Nam';
    case 'AHAMOVE':
      return 'Ahamove';
    case 'GRAB':
    case 'GRAB_EXPRESS':
      return 'GrabExpress';
    default:
      return looksLikeRawEnumCode(trimmed) ? 'Đối tác vận chuyển' : trimmed;
  }
}

/// Formats dispute responsible party enum into Vietnamese.
String formatResponsiblePartyLabel(String? raw) {
  switch ((raw ?? '').trim().toUpperCase()) {
    case 'SELLER':
      return 'Người bán';
    case 'BUYER':
      return 'Người mua';
    case 'CARRIER':
    case 'SHIPPER':
    case 'LALAMOVE':
      return 'Đơn vị vận chuyển';
    case 'INSPECTOR':
    case 'INSPECTION_CENTER':
    case 'CENTER':
      return 'Trung tâm kiểm định';
    case 'PLATFORM':
    case 'SYSTEM':
    case 'SECONDLIFE':
      return 'Hệ thống SecondLife';
    case 'SHARED':
    case 'BOTH':
      return 'Cả hai bên';
    case 'NONE':
    case 'NO_FAULT':
      return 'Không xác định lỗi';
    default:
      return 'Chưa xác định';
  }
}

/// Formats dispute status enum into Vietnamese.
String formatDisputeStatusLabel(String? raw) {
  switch ((raw ?? '').trim().toUpperCase()) {
    case 'OPEN':
    case 'PENDING':
      return 'Chờ tiếp nhận';
    case 'IN_REVIEW':
    case 'UNDER_REVIEW':
    case 'INVESTIGATING':
      return 'Đang thẩm định';
    case 'CONFIRMED':
    case 'RESOLVED':
    case 'APPROVED':
      return 'Đã xác nhận vi phạm';
    case 'DISMISSED':
    case 'REJECTED':
      return 'Đã bác bỏ';
    case 'CLOSED':
      return 'Đã đóng hồ sơ';
    default:
      return 'Đang xử lý';
  }
}

/// Formats dispute resolution action enum into Vietnamese.
String formatDisputeResolutionActionLabel(String? raw) {
  switch ((raw ?? '').trim().toUpperCase()) {
    case 'RETURN_AND_REFUND':
      return 'Hoàn hàng và hoàn tiền';
    case 'FULL_REFUND':
    case 'REFUND_FULL':
    case 'REFUND_TO_BUYER':
      return 'Hoàn tiền 100% cho người mua';
    case 'PARTIAL_REFUND':
      return 'Hoàn tiền một phần';
    case 'RELEASE_TO_SELLER':
    case 'RELEASE_ESCROW':
      return 'Giải ngân cho người bán';
    case 'REMOVE_LISTING':
    case 'HIDE_LISTING':
    case 'DELETE_LISTING':
      return 'Gỡ bỏ bài đăng vi phạm';
    case 'WARNING':
    case 'WARN_SELLER':
    case 'WARN_USER':
      return 'Cảnh cáo tài khoản vi phạm';
    case 'SUSPEND_USER':
    case 'BAN_USER':
      return 'Khóa tài khoản vi phạm';
    case 'NO_ACTION':
    case 'DISMISS':
      return 'Không áp dụng biện pháp xử lý';
    default:
      return 'Đang cập nhật';
  }
}
