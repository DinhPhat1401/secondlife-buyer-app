import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/wallet_models.dart';

class _BankHistoryActionMeta {
  final String label;
  final Color dotColor;
  final Color badgeBg;
  final Color badgeBorder;
  final Color badgeText;

  const _BankHistoryActionMeta({
    required this.label,
    required this.dotColor,
    required this.badgeBg,
    required this.badgeBorder,
    required this.badgeText,
  });
}

_BankHistoryActionMeta _getBankHistoryActionMeta(String action) {
  switch (action.trim().toUpperCase()) {
    case 'CREATED':
      return const _BankHistoryActionMeta(
        label: 'Thiết lập lần đầu',
        dotColor: Color(0xFF10B981),
        badgeBg: Color(0xFFECFDF5),
        badgeBorder: Color(0xFFA7F3D0),
        badgeText: Color(0xFF047857),
      );
    case 'REPLACED':
      return const _BankHistoryActionMeta(
        label: 'Đổi sang tài khoản mới',
        dotColor: Color(0xFF0EA5E9),
        badgeBg: Color(0xFFF0F9FF),
        badgeBorder: Color(0xFFBAE6FD),
        badgeText: Color(0xFF0369A1),
      );
    case 'UPDATED':
      return const _BankHistoryActionMeta(
        label: 'Cập nhật tài khoản',
        dotColor: Color(0xFF6366F1),
        badgeBg: Color(0xFFEEF2FF),
        badgeBorder: Color(0xFFC7D2FE),
        badgeText: Color(0xFF4338CA),
      );
    case 'DELETED':
      return const _BankHistoryActionMeta(
        label: 'Xóa tài khoản',
        dotColor: Color(0xFFF43F5E),
        badgeBg: Color(0xFFFFF1F2),
        badgeBorder: Color(0xFFFECDD3),
        badgeText: Color(0xFFBE123C),
      );
    case 'MIGRATION_BACKFILL':
      return const _BankHistoryActionMeta(
        label: 'Đồng bộ từ lịch sử rút tiền',
        dotColor: Color(0xFF94A3B8),
        badgeBg: Color(0xFFF1F5F9),
        badgeBorder: Color(0xFFE2E8F0),
        badgeText: Color(0xFF334155),
      );
    default:
      final trimmed = action.trim();
      return _BankHistoryActionMeta(
        label: trimmed.isNotEmpty ? trimmed : 'Cập nhật tài khoản',
        dotColor: const Color(0xFF94A3B8),
        badgeBg: const Color(0xFFF1F5F9),
        badgeBorder: const Color(0xFFE2E8F0),
        badgeText: const Color(0xFF334155),
      );
  }
}

class BankAccountHistoryTimeline extends StatelessWidget {
  final List<BankAccountHistoryModel> items;
  final DateFormat dateFormatter;
  final VoidCallback? onCollapse;

  const BankAccountHistoryTimeline({
    super.key,
    required this.items,
    required this.dateFormatter,
    this.onCollapse,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    final indexed = items.asMap().entries.toList()
      ..sort((a, b) {
        final cmp = b.value.createdAt.compareTo(a.value.createdAt);
        return cmp != 0 ? cmp : a.key.compareTo(b.key);
      });

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.history,
                size: 15,
                color: Color(0xFF475569),
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Lịch sử thay đổi tài khoản ngân hàng',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${indexed.length}',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF475569),
                  ),
                ),
              ),
              if (onCollapse != null) ...[
                const SizedBox(width: 8),
                InkWell(
                  onTap: onCollapse,
                  borderRadius: BorderRadius.circular(6),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                    child: Text(
                      'Thu gọn',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          ...List.generate(indexed.length, (idx) {
            final h = indexed[idx].value;
            final meta = _getBankHistoryActionMeta(h.action);
            final isLatest = idx == 0;
            final isLast = idx == indexed.length - 1;
            final hasPrev = (h.previousAccountNumber ?? '').trim().isNotEmpty;
            final hasNext = (h.accountNumber ?? '').trim().isNotEmpty;

            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 22,
                    child: Column(
                      children: [
                        const SizedBox(height: 8),
                        Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: meta.dotColor,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: meta.dotColor.withValues(alpha: 0.25),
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
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: meta.badgeBg,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: meta.badgeBorder),
                                ),
                                child: Text(
                                  meta.label,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                    color: meta.badgeText,
                                  ),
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
                                    'Mới nhất',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            dateFormatter.format(h.createdAt),
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFF94A3B8),
                            ),
                          ),
                          if (hasPrev || hasNext) const SizedBox(height: 8),
                          if (hasPrev)
                            _BankSnapshotBox(
                              title: 'TÀI KHOẢN CŨ',
                              bankLabel:
                                  h.previousBankName ??
                                  h.previousBankCode ??
                                  '',
                              accountNumber: h.previousAccountNumber!,
                              accountHolderName: h.previousAccountHolderName,
                              isApplied: false,
                            ),
                          if (hasPrev && hasNext) ...[
                            const SizedBox(height: 5),
                            const Row(
                              children: [
                                SizedBox(width: 4),
                                Icon(
                                  Icons.arrow_downward_rounded,
                                  size: 13,
                                  color: Color(0xFF059669),
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'Chuyển sang',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                          ],
                          if (hasNext)
                            _BankSnapshotBox(
                              title: 'TÀI KHOẢN ÁP DỤNG',
                              bankLabel: h.bankName ?? h.bankCode ?? '',
                              accountNumber: h.accountNumber!,
                              accountHolderName: h.accountHolderName,
                              isApplied: true,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _BankSnapshotBox extends StatelessWidget {
  final String title;
  final String bankLabel;
  final String accountNumber;
  final String? accountHolderName;
  final bool isApplied;

  const _BankSnapshotBox({
    required this.title,
    required this.bankLabel,
    required this.accountNumber,
    required this.accountHolderName,
    required this.isApplied,
  });

  @override
  Widget build(BuildContext context) {
    final holder = (accountHolderName ?? '').trim().toUpperCase();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
        color: isApplied ? const Color(0xFFECFDF5) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: isApplied ? const Color(0xFFA7F3D0) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
              color: isApplied
                  ? const Color(0xFF047857)
                  : const Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 2),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (bankLabel.trim().isNotEmpty)
                Text(
                  bankLabel.trim(),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: isApplied ? FontWeight.w800 : FontWeight.w700,
                    color: isApplied
                        ? const Color(0xFF022C22)
                        : const Color(0xFF334155),
                  ),
                ),
              if (bankLabel.trim().isNotEmpty)
                Text(
                  '·',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isApplied
                        ? const Color(0xFF6EE7B7)
                        : const Color(0xFFCBD5E1),
                  ),
                ),
              Text(
                accountNumber,
                style: TextStyle(
                  fontSize: 11.5,
                  fontFamily: 'monospace',
                  fontWeight: isApplied ? FontWeight.w900 : FontWeight.w700,
                  color: isApplied
                      ? const Color(0xFF022C22)
                      : const Color(0xFF334155),
                ),
              ),
            ],
          ),
          if (holder.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              holder,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: isApplied ? FontWeight.w700 : FontWeight.w500,
                color: isApplied
                    ? const Color(0xFF065F46)
                    : const Color(0xFF64748B),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
