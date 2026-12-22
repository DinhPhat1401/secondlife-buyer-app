import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../domain/chat_safety_models.dart';

class ChatSafetyAckStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(resetOnError: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );
  static final Set<String> _memoryAckedRooms = <String>{};

  static Future<bool> hasAcknowledged(String roomId) async {
    if (roomId.trim().isEmpty) return true;
    if (_memoryAckedRooms.contains(roomId)) return true;
    try {
      final val = await _storage.read(key: 'chat_safety_ack_$roomId');
      if (val == '1') {
        _memoryAckedRooms.add(roomId);
        return true;
      }
    } catch (_) {}
    return false;
  }

  static Future<void> markAcknowledged(String roomId) async {
    if (roomId.trim().isEmpty) return;
    _memoryAckedRooms.add(roomId);
    try {
      await _storage.write(key: 'chat_safety_ack_$roomId', value: '1');
    } catch (_) {}
  }
}

class ChatSafetyPinnedBanner extends StatelessWidget {
  final ChatSafetyStatus? status;
  final int remainingMuteSeconds;
  final VoidCallback? onTapRules;

  const ChatSafetyPinnedBanner({
    super.key,
    required this.status,
    required this.remainingMuteSeconds,
    this.onTapRules,
  });

  @override
  Widget build(BuildContext context) {
    final isMuted = remainingMuteSeconds > 0;
    if (isMuted) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          border: Border(
            bottom: BorderSide(color: Colors.red.shade200),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline_rounded, size: 16, color: Colors.red.shade700),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Tài khoản đang bị tạm khóa gửi tin nhắn do vi phạm quy tắc giao dịch ngoài sàn. Còn lại ${formatChatMuteCountdown(remainingMuteSeconds)}.',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.red.shade900,
                  height: 1.3,
                ),
                softWrap: true,
              ),
            ),
          ],
        ),
      );
    }

    final bannerText = status?.bannerMessage ?? defaultChatSafetyBannerMessage;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        border: Border(
          bottom: BorderSide(color: Colors.amber.shade200),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.gpp_maybe_outlined, size: 16, color: Colors.amber.shade900),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              bannerText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: Colors.amber.shade900,
                height: 1.3,
              ),
              softWrap: true,
            ),
          ),
          if (onTapRules != null) ...[
            const SizedBox(width: 6),
            GestureDetector(
              onTap: onTapRules,
              child: Text(
                'Quy tắc',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.amber.shade900,
                  decoration: TextDecoration.underline,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> showChatNewRoomWarningDialog(
  BuildContext context, {
  ChatSafetyStatus? status,
  String? roomIdToAcknowledge,
}) async {
  final title = status?.newRoomDialogTitle ?? 'Lưu ý an toàn trước khi trò chuyện';
  final rules = (status != null && status.newRoomRules.isNotEmpty)
      ? status.newRoomRules
      : defaultChatSafetyRules;

  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
      contentPadding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
      title: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(Icons.shield_outlined, size: 20, color: Colors.amber.shade900),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: Color(0xFF24263E),
              ),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Bảo vệ giao dịch qua Quỹ bảo lãnh SecondLife Escrow',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Color(0xFFB45309),
              ),
            ),
            const SizedBox(height: 12),
            ...rules.map(
              (rule) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 16,
                      color: Color(0xFFC34C36),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        rule,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF334155),
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF24263E),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
            },
            child: const Text(
              'Tôi đã hiểu và đồng ý',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );

  if (roomIdToAcknowledge != null && roomIdToAcknowledge.isNotEmpty) {
    await ChatSafetyAckStore.markAcknowledged(roomIdToAcknowledge);
  }
}

Future<void> showChatBlockedWarningDialog(
  BuildContext context, {
  required ChatSafetyBlockedException blocked,
  required int remainingMuteSeconds,
}) async {
  final isMuted = blocked.isMuted || remainingMuteSeconds > 0;
  final violationLabel = getChatViolationLabel(blocked.violationCode);
  final effectiveMuteSecs =
      remainingMuteSeconds > 0 ? remainingMuteSeconds : blocked.remainingMuteSeconds;

  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
      contentPadding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isMuted ? Icons.lock_outline_rounded : Icons.warning_amber_rounded,
              size: 20,
              color: Colors.red.shade700,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  blocked.warningTitle,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w700,
                    color: Colors.red.shade900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  violationLabel,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              blocked.warningMessage,
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF334155),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Mức cảnh báo hiện tại',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF475569),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Text(
                    isMuted
                        ? 'Tạm khóa (${formatChatMuteCountdown(effectiveMuteSecs)})'
                        : 'Vi phạm ${blocked.strikeCount}/${blocked.maxStrikesBeforeMute}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isMuted ? Colors.red.shade700 : Colors.amber.shade900,
                    ),
                  ),
                ],
              ),
            ),
            if (!isMuted) ...[
              const SizedBox(height: 10),
              const Text(
                'Nội dung tin nhắn vẫn được giữ lại trong ô nhập để bạn chỉnh sửa và gửi lại đúng quy định.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Color(0xFF64748B),
                  height: 1.35,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFC34C36),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              isMuted ? 'Đã hiểu' : 'Đã hiểu, quay lại chỉnh sửa',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    ),
  );
}

class ChatBlockedMessageBubble extends StatelessWidget {
  final String text;
  final String timeLabel;
  final String? violationCode;
  final String? blockedReason;
  final VoidCallback? onEditDraft;
  final VoidCallback? onTapRules;

  const ChatBlockedMessageBubble({
    super.key,
    required this.text,
    required this.timeLabel,
    this.violationCode,
    this.blockedReason,
    this.onEditDraft,
    this.onTapRules,
  });

  @override
  Widget build(BuildContext context) {
    final violationLabel = getChatViolationLabel(violationCode);
    final reasonText = (blockedReason != null && blockedReason!.trim().isNotEmpty)
        ? blockedReason!.trim()
        : 'Tin nhắn chứa nội dung vi phạm quy tắc giao dịch an toàn nên không được gửi tới đối phương.';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Tooltip(
                message: 'Tin nhắn bị chặn - không gửi tới đối phương',
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: const BoxDecoration(
                    color: Color(0xFFDC2626),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.priority_high_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF2F2),
                        border: Border.all(color: const Color(0xFFFCA5A5)),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(16),
                          topRight: Radius.circular(16),
                          bottomLeft: Radius.circular(16),
                          bottomRight: Radius.circular(4),
                        ),
                      ),
                      child: Text(
                        text,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: Color(0xFF7F1D1D),
                          fontWeight: FontWeight.w500,
                          height: 1.35,
                        ),
                        softWrap: true,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Không thể gửi',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFDC2626),
                          ),
                        ),
                        if (timeLabel.isNotEmpty) ...[
                          const Text(
                            ' • ',
                            style: TextStyle(fontSize: 10.5, color: Color(0xFF94A3B8)),
                          ),
                          Text(
                            timeLabel,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.warning_amber_rounded,
                      size: 16,
                      color: Colors.red.shade700,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        violationLabel,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.red.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  reasonText,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF7F1D1D),
                    height: 1.35,
                  ),
                  softWrap: true,
                ),
                const SizedBox(height: 4),
                Text(
                  'Chỉ mình bạn nhìn thấy tin nhắn bị chặn này; đối phương hoàn toàn không nhận được.',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: Colors.red.shade700,
                  ),
                  softWrap: true,
                ),
                if (onEditDraft != null || onTapRules != null) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      if (onEditDraft != null)
                        GestureDetector(
                          onTap: onEditDraft,
                          child: const Text(
                            'Đưa lại vào ô nhập để sửa',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFB91C1C),
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                      if (onTapRules != null)
                        GestureDetector(
                          onTap: onTapRules,
                          child: const Text(
                            'Xem quy tắc',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                              decoration: TextDecoration.underline,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
