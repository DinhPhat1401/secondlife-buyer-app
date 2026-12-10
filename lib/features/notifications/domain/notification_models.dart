import 'package:flutter/material.dart';

enum NotificationType {
  order('ORDER', 'Đơn hàng', Icons.local_shipping_outlined, Color(0xFF3B82F6), Color(0xFFDBEAFE)),
  negotiation('NEGOTIATION', 'Trả giá', Icons.handshake_outlined, Color(0xFF8B5CF6), Color(0xFFEDE9FE)),
  chat('CHAT', 'Tin nhắn', Icons.chat_bubble_outline_rounded, Color(0xFF10B981), Color(0xFFD1FAE5)),
  wallet('WALLET', 'Ví & Tiền', Icons.account_balance_wallet_outlined, Color(0xFFF59E0B), Color(0xFFFEF3C7)),
  inspection('INSPECTION', 'Kiểm định', Icons.verified_outlined, Color(0xFF059669), Color(0xFFCCFBF1)),
  report('REPORT', 'Khiếu nại', Icons.gavel_outlined, Color(0xFFDC2626), Color(0xFFFEE2E2)),
  listing('LISTING', 'Sản phẩm', Icons.inventory_2_outlined, Color(0xFF0284C7), Color(0xFFE0F2FE)),
  system('SYSTEM', 'Hệ thống', Icons.notifications_none_outlined, Color(0xFF6B7280), Color(0xFFF3F4F6));

  final String code;
  final String label;
  final IconData icon;
  final Color color;
  final Color bgColor;

  const NotificationType(this.code, this.label, this.icon, this.color, this.bgColor);

  static NotificationType fromCode(String? code) {
    switch (code?.toUpperCase()) {
      case 'ORDER':
      case 'SHIPPING':
        return NotificationType.order;
      case 'NEGOTIATION':
        return NotificationType.negotiation;
      case 'CHAT':
        return NotificationType.chat;
      case 'WALLET':
        return NotificationType.wallet;
      case 'INSPECTION':
        return NotificationType.inspection;
      case 'REPORT':
      case 'DISPUTE':
        return NotificationType.report;
      case 'LISTING':
        return NotificationType.listing;
      case 'SECURITY':
      case 'EKYC':
      case 'REPUTATION':
      case 'SYSTEM':
      default:
        return NotificationType.system;
    }
  }
}

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final NotificationType type;
  final bool isRead;
  final String? referenceId;
  final String? referenceType;
  final String? targetUrl;
  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.type,
    this.isRead = false,
    this.referenceId,
    this.referenceType,
    this.targetUrl,
    required this.createdAt,
  });

  NotificationModel copyWith({
    String? id,
    String? title,
    String? body,
    NotificationType? type,
    bool? isRead,
    String? referenceId,
    String? referenceType,
    String? targetUrl,
    DateTime? createdAt,
  }) {
    return NotificationModel(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      isRead: isRead ?? this.isRead,
      referenceId: referenceId ?? this.referenceId,
      referenceType: referenceType ?? this.referenceType,
      targetUrl: targetUrl ?? this.targetUrl,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id']?.toString() ?? '',
      title: formatVndAmountsInText(
        (json['title'] ?? 'Thông báo mới').toString(),
      ),
      body: formatVndAmountsInText(
        (json['message'] ?? json['body'] ?? json['content'] ?? '').toString(),
      ),
      type: NotificationType.fromCode(json['type']?.toString() ?? json['notificationType']?.toString()),
      isRead: json['isRead'] == true || json['read'] == true,
      referenceId: json['referenceId']?.toString(),
      referenceType: json['referenceType']?.toString(),
      targetUrl: (json['actionUrl'] ?? json['targetUrl'] ?? json['deepLink'])?.toString(),
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString())?.toLocal() ??
                DateTime.now())
          : DateTime.now(),
    );
  }
}

final RegExp _vndAmountInTextPattern = RegExp(
  r'([+-]?)(\d[\d,.]*)(?=\s*(?:VND|VNĐ|vnd|vnđ|đ(?![a-zA-ZÀ-ỹ])))',
);
final RegExp _viFormattedIntPattern = RegExp(r'^\d{1,3}(?:\.\d{3})+$');
final RegExp _viFormattedDecPattern = RegExp(r'^\d{1,3}(?:\.\d{3})+,\d+$');
final RegExp _rawOrUsNumberPattern = RegExp(r'^\d+(?:,\d{3})*(?:\.\d+)?$');
final RegExp _thousandsGroupPattern = RegExp(r'\B(?=(\d{3})+(?!\d))');

String formatVndAmountsInText(String text) {
  if (text.isEmpty) return text;
  return text.replaceAllMapped(_vndAmountInTextPattern, (match) {
    final sign = match.group(1) ?? '';
    final rawNum = match.group(2) ?? '';
    if (rawNum.isEmpty) return match.group(0) ?? '';

    if (_viFormattedIntPattern.hasMatch(rawNum)) {
      return '$sign$rawNum';
    }
    if (_viFormattedDecPattern.hasMatch(rawNum)) {
      final parts = rawNum.split(',');
      final trimmedDec = parts[1].replaceFirst(RegExp(r'0+$'), '');
      return trimmedDec.isNotEmpty
          ? '$sign${parts[0]},$trimmedDec'
          : '$sign${parts[0]}';
    }
    if (_rawOrUsNumberPattern.hasMatch(rawNum)) {
      final cleaned = rawNum.replaceAll(',', '');
      final parts = cleaned.split('.');
      final intPart = parts[0];
      final decPart = parts.length > 1 ? parts[1] : '';
      final formattedInt = intPart.replaceAll(_thousandsGroupPattern, '.');
      final trimmedDec = decPart.replaceFirst(RegExp(r'0+$'), '');
      return trimmedDec.isNotEmpty
          ? '$sign$formattedInt,$trimmedDec'
          : '$sign$formattedInt';
    }
    return match.group(0) ?? '';
  });
}
