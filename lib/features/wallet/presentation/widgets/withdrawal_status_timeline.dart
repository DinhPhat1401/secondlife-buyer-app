import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/wallet_models.dart';

String _historyActionLabel(String action) {
  switch (action.trim().toUpperCase()) {
    case 'REQUESTED':
    case 'CREATED':
      return 'Gửi yêu cầu rút tiền';
    case 'CLAIM':
    case 'ACCEPT':
      return 'Nhân viên tiếp nhận xử lý';
    case 'UNCLAIM':
      return 'Trả lại hàng đợi chờ tiếp nhận';
    case 'REASSIGN':
      return 'Bàn giao cho nhân viên khác';
    case 'UPLOAD_EVIDENCE':
      return 'Tải lên ảnh biên lai chuyển khoản';
    case 'CONFIRM_TRANSFER':
    case 'APPROVE':
      return 'Xác nhận đã chuyển khoản';
    case 'TRANSFER_FAILED':
      return 'Ghi nhận chuyển khoản thất bại';
    case 'REJECT':
    case 'CANCEL':
      return 'Từ chối yêu cầu rút tiền';
    case 'USER_CANCEL':
      return 'Chủ ví hủy yêu cầu';
    case 'USER_CONFIRM_RECEIPT':
    case 'CONFIRM_RECEIPT':
    case 'OWNER_CONFIRMED':
      return 'Chủ ví xác nhận đã nhận tiền';
    case 'OWNER_CLOSED_DISPUTE_CONFIRMED':
      return 'Chủ ví đóng báo cáo và xác nhận đã nhận tiền';
    case 'USER_DISPUTE':
    case 'DISPUTED':
      return 'Chủ ví báo cáo sự cố';
    case 'START_DISPUTE_REVIEW':
      return 'Bắt đầu xác minh báo cáo sự cố';
    case 'RESOLVE_DISPUTE':
      return 'Giải quyết báo cáo sự cố';
    case 'USER_EXCEPTION_REQUEST':
      return 'Chủ ví gửi yêu cầu hỗ trợ ngoại lệ';
    case 'AUTO_COMPLETE':
      return 'Hệ thống tự động hoàn tất sau 48 giờ';
    default:
      return action.trim().isNotEmpty ? action.trim() : 'Cập nhật trạng thái';
  }
}

Color _statusDotColor(String statusCode) {
  switch (statusCode.trim().toUpperCase()) {
    case 'COMPLETED':
    case 'DISPUTE_RESOLVED':
      return const Color(0xFF10B981);
    case 'TRANSFERRED_AWAITING_REVIEW':
      return const Color(0xFF6366F1);
    case 'PROCESSING':
      return const Color(0xFF0EA5E9);
    case 'DISPUTED':
    case 'DISPUTE_PROCESSING':
      return const Color(0xFFF97316);
    case 'REJECTED':
    case 'TRANSFER_FAILED':
      return const Color(0xFFF43F5E);
    case 'CANCELLED':
      return const Color(0xFF94A3B8);
    default:
      return const Color(0xFFF59E0B);
  }
}

String? _formatHistoryReason(String? reason) {
  if (reason == null) return null;
  final trimmed = reason.trim();
  if (trimmed.isEmpty) return null;
  return kWithdrawalDisputeTypes[trimmed.toUpperCase()] ?? trimmed;
}

class WithdrawalStatusTimeline extends StatelessWidget {
  final List<WithdrawalStatusHistoryModel> items;
  final DateFormat dateFormatter;

  const WithdrawalStatusTimeline({
    super.key,
    required this.items,
    required this.dateFormatter,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return const Text(
        'Chưa có lịch sử chuyển trạng thái chi tiết.',
        style: TextStyle(fontSize: 12, color: Colors.grey),
      );
    }

    final indexed = items.asMap().entries.toList()
      ..sort((a, b) {
        final cmp = b.value.createdAt.compareTo(a.value.createdAt);
        return cmp != 0 ? cmp : b.key.compareTo(a.key);
      });

    return Column(
      children: List.generate(indexed.length, (idx) {
        final h = indexed[idx].value;
        final isLatest = idx == 0;
        final isLast = idx == indexed.length - 1;
        final dotColor = _statusDotColor(h.newStatus);
        final newLabel = WithdrawalStatus.fromCode(h.newStatus).label;
        final oldLabel = (h.oldStatus != null && h.oldStatus!.isNotEmpty)
            ? WithdrawalStatus.fromCode(h.oldStatus!).label
            : null;
        final reasonText = _formatHistoryReason(h.reason);

        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 22,
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: dotColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: dotColor.withValues(alpha: 0.25),
                            spreadRadius: 3,
                          ),
                        ],
                      ),
                    ),
                    if (!isLast)
                      Expanded(
                        child: Container(
                          width: 1.5,
                          margin: const EdgeInsets.only(top: 4),
                          color: const Color(0xFFE2E8F0),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  margin: EdgeInsets.only(bottom: isLast ? 0 : 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isLatest
                          ? const Color(0xFF24263E).withValues(alpha: 0.3)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            _historyActionLabel(h.action),
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          if (isLatest)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF24263E),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Hiện tại',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateFormatter.format(h.createdAt),
                        style: const TextStyle(
                          fontSize: 10.5,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (oldLabel != null && oldLabel != newLabel) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                oldLabel,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                            const Text(
                              '→',
                              style: TextStyle(
                                fontSize: 10,
                                color: Color(0xFF94A3B8),
                              ),
                            ),
                          ],
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: dotColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: dotColor.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Text(
                              newLabel,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: dotColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (reasonText != null) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFFF1F5F9),
                            ),
                          ),
                          child: Text(
                            'Ghi chú: $reasonText',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
