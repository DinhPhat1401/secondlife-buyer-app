class AddressFormatter {
  /// Rút gọn địa chỉ chi tiết, chỉ hiển thị Tỉnh/Thành phố
  /// Ví dụ:
  /// "Student Station Coffee, ..., Thành phố Dĩ An, ..., Thành phố Hồ Chí Minh"
  /// -> "Thành phố Hồ Chí Minh"
  static String formatProvinceOnly(String? fullAddress) {
    if (fullAddress == null || fullAddress.trim().isEmpty) {
      return 'Chưa cập nhật địa chỉ';
    }

    final trimmed = fullAddress.trim();

    // Tách các phân đoạn theo dấu phẩy
    final parts = trimmed
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    if (parts.isEmpty) return trimmed;

    // Nếu phần tử cuối là tên quốc gia (Việt Nam, Vietnam, VN), bỏ qua
    if (parts.length > 1) {
      final last = parts.last.toLowerCase();
      if (last == 'việt nam' || last == 'vietnam' || last == 'vn') {
        parts.removeLast();
      }
    }

    if (parts.isEmpty) return trimmed;

    var candidate = parts.last;

    // Nếu phân đoạn là mã bưu chính / mã viết tắt (ví dụ: BI 00084, 70000), lấy phân đoạn trước đó
    if (RegExp(r'^[0-9A-Za-z\s]{2,10}$').hasMatch(candidate) && parts.length > 1) {
      parts.removeLast();
      candidate = parts.last;
    }

    return candidate;
  }
}
