import 'package:dio/dio.dart';
import 'chat_models.dart';

class ChatSafetyStatus {
  final bool moderationEnabled;
  final bool muted;
  final DateTime? mutedUntil;
  final int remainingMuteSeconds;
  final int recentStrikeCount;
  final int maxStrikesBeforeMute;
  final int muteDurationMinutes;
  final String bannerMessage;
  final String newRoomDialogTitle;
  final List<String> newRoomRules;

  const ChatSafetyStatus({
    required this.moderationEnabled,
    required this.muted,
    this.mutedUntil,
    required this.remainingMuteSeconds,
    required this.recentStrikeCount,
    required this.maxStrikesBeforeMute,
    required this.muteDurationMinutes,
    required this.bannerMessage,
    required this.newRoomDialogTitle,
    required this.newRoomRules,
  });

  factory ChatSafetyStatus.fromJson(Map<String, dynamic> json) {
    final rawRules = json['newRoomRules'];
    final rules = rawRules is List
        ? rawRules.map((e) => e.toString()).where((e) => e.trim().isNotEmpty).toList()
        : <String>[];
    final rawMutedUntil = json['mutedUntil']?.toString();
    return ChatSafetyStatus(
      moderationEnabled: json['moderationEnabled'] != false,
      muted: json['muted'] == true,
      mutedUntil: rawMutedUntil != null ? DateTime.tryParse(rawMutedUntil) : null,
      remainingMuteSeconds: (json['remainingMuteSeconds'] as num?)?.toInt() ?? 0,
      recentStrikeCount: (json['recentStrikeCount'] as num?)?.toInt() ?? 0,
      maxStrikesBeforeMute: (json['maxStrikesBeforeMute'] as num?)?.toInt() ?? 3,
      muteDurationMinutes: (json['muteDurationMinutes'] as num?)?.toInt() ?? 15,
      bannerMessage: (json['bannerMessage']?.toString().trim().isNotEmpty ?? false)
          ? json['bannerMessage'].toString().trim()
          : defaultChatSafetyBannerMessage,
      newRoomDialogTitle: (json['newRoomDialogTitle']?.toString().trim().isNotEmpty ?? false)
          ? json['newRoomDialogTitle'].toString().trim()
          : 'Lưu ý an toàn trước khi trò chuyện',
      newRoomRules: rules.isNotEmpty ? rules : defaultChatSafetyRules,
    );
  }
}

class ChatSafetyBlockedException implements Exception {
  final String code;
  final String violationCode;
  final String warningTitle;
  final String warningMessage;
  final int strikeCount;
  final int maxStrikesBeforeMute;
  final DateTime? mutedUntil;
  final int remainingMuteSeconds;
  final ChatMessageModel? blockedMessage;

  const ChatSafetyBlockedException({
    required this.code,
    required this.violationCode,
    required this.warningTitle,
    required this.warningMessage,
    required this.strikeCount,
    required this.maxStrikesBeforeMute,
    this.mutedUntil,
    required this.remainingMuteSeconds,
    this.blockedMessage,
  });

  bool get isMuted => code == 'CHAT_USER_MUTED' || remainingMuteSeconds > 0;

  static ChatSafetyBlockedException? tryFromDio(DioException err) {
    final data = err.response?.data;
    if (data is! Map) return null;
    final code = data['code']?.toString();
    if (code != 'CHAT_SAFETY_BLOCKED' && code != 'CHAT_USER_MUTED') {
      return null;
    }
    final details = data['details'] is Map ? Map<String, dynamic>.from(data['details'] as Map) : <String, dynamic>{};
    final rawMutedUntil = details['mutedUntil']?.toString();
    final rawBlockedMsg = details['blockedMessage'];
    final blockedMsg = rawBlockedMsg is Map
        ? ChatMessageModel.fromJson(Map<String, dynamic>.from(rawBlockedMsg))
        : null;
    return ChatSafetyBlockedException(
      code: code!,
      violationCode: details['violationCode']?.toString() ??
          (code == 'CHAT_USER_MUTED' ? 'USER_TEMPORARILY_MUTED' : 'OFF_PLATFORM_TRANSACTION_INTENT'),
      warningTitle: details['warningTitle']?.toString() ??
          (code == 'CHAT_USER_MUTED'
              ? 'Tài khoản đang tạm khóa gửi tin nhắn'
              : 'Tin nhắn đã bị chặn vì lý do an toàn'),
      warningMessage: details['warningMessage']?.toString() ??
          data['message']?.toString() ??
          'Tin nhắn chứa dấu hiệu trao đổi thông tin liên lạc hoặc giao dịch ngoài sàn nên không được phép gửi đi.',
      strikeCount: (details['strikeCount'] as num?)?.toInt() ?? 1,
      maxStrikesBeforeMute: (details['maxStrikesBeforeMute'] as num?)?.toInt() ?? 3,
      mutedUntil: rawMutedUntil != null ? DateTime.tryParse(rawMutedUntil) : null,
      remainingMuteSeconds: (details['remainingMuteSeconds'] as num?)?.toInt() ?? 0,
      blockedMessage: blockedMsg,
    );
  }

  @override
  String toString() => warningMessage;
}

const String defaultChatSafetyBannerMessage =
    'Giao dịch an toàn qua SecondLife Escrow: Không chia sẻ SĐT, số tài khoản, Zalo/Facebook hoặc chuyển khoản ngoài sàn. Hệ thống tự động chặn tin nhắn vi phạm.';

const List<String> defaultChatSafetyRules = [
  'Không chia sẻ số điện thoại, số tài khoản ngân hàng, email hoặc liên kết mạng xã hội (Zalo, Facebook, Telegram...) trong khung chat.',
  'Mọi giao dịch thanh toán và đặt cọc cần thực hiện qua Quỹ bảo lãnh Escrow và kiểm định của SecondLife để đảm bảo quyền lợi khi phát sinh tranh chấp.',
  'Hệ thống tự động quét và chặn các tin nhắn vi phạm (bao gồm viết không dấu, nói lái hoặc tách nhỏ tin nhắn). Vi phạm nhiều lần liên tiếp sẽ bị tạm khóa gửi tin.',
];

String getChatViolationLabel(String? code) {
  switch (code) {
    case 'PHONE_NUMBER_DETECTED':
      return 'Chia sẻ số điện thoại / ngụy trang SĐT';
    case 'BANK_ACCOUNT_DETECTED':
      return 'Số tài khoản ngân hàng / chuyển khoản ngoài';
    case 'SOCIAL_LINK_OR_HANDLE_DETECTED':
      return 'Liên kết ngoài / mạng xã hội (Zalo, FB...)';
    case 'OFF_PLATFORM_TRANSACTION_INTENT':
      return 'Lôi kéo giao dịch / cọc ngoài nền tảng';
    case 'SPLIT_MESSAGE_BYPASS':
      return 'Tách nhỏ SĐT / STK qua nhiều tin nhắn';
    case 'USER_TEMPORARILY_MUTED':
      return 'Đang trong thời gian tạm khóa gửi tin';
    default:
      return 'Vi phạm quy tắc an toàn chat';
  }
}

String formatChatMuteCountdown(int seconds) {
  final safe = seconds < 0 ? 0 : seconds;
  final mins = safe ~/ 60;
  final secs = safe % 60;
  return '${mins.toString().padLeft(2, '0')}:${secs.toString().padLeft(2, '0')}';
}
