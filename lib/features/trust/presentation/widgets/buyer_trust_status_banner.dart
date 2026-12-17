import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/buyer_trust_models.dart';

/// 1:1 Field & Order Parity with Web FE `BuyerTrustStatusBanner.tsx`:
/// 1. Cooldown / Status header + Wallet purchase note
/// 2. Active pending caps (VietQR -> Inspection -> Accepted Negotiations)
/// 3. Trust score & Vietnamese risk level label
/// 4. Lazy Locking reservation rule copy
class BuyerTrustStatusBanner extends StatelessWidget {
  final BuyerTrustStatusModel status;
  final bool compact;

  const BuyerTrustStatusBanner({
    super.key,
    required this.status,
    this.compact = false,
  });

  String _formatDateTimeVi(DateTime? dt) {
    if (dt == null) return '';
    return DateFormat('HH:mm dd/MM/yyyy').format(dt.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final isCooldown = status.cooldownActive;
    final isRiskElevated =
        status.riskLevel.toUpperCase() != 'NORMAL' || status.fraudFlagged;

    final Color bgColor = isCooldown
        ? const Color(0xFFFFF1F2)
        : isRiskElevated
        ? const Color(0xFFFFFBEB)
        : const Color(0xFFF8FAFC);

    final Color borderColor = isCooldown
        ? const Color(0xFFFECDD3)
        : isRiskElevated
        ? const Color(0xFFFDE68A)
        : const Color(0xFFE2E8F0);

    final Color riskBgColor;
    final Color riskTextColor;
    final Color riskBorderColor;
    switch (status.riskLevel.toUpperCase()) {
      case 'HIGH_RISK':
        riskBgColor = const Color(0xFFFFE4E6);
        riskTextColor = const Color(0xFF9F1239);
        riskBorderColor = const Color(0xFFFECDD3);
        break;
      case 'WATCH':
        riskBgColor = const Color(0xFFFEF3C7);
        riskTextColor = const Color(0xFF92400E);
        riskBorderColor = const Color(0xFFFDE68A);
        break;
      default:
        riskBgColor = const Color(0xFFD1FAE5);
        riskTextColor = const Color(0xFF065F46);
        riskBorderColor = const Color(0xFFA7F3D0);
        break;
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(compact ? 10 : 12),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Cooldown / Status Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                isCooldown
                    ? Icons.gpp_bad_outlined
                    : Icons.verified_user_outlined,
                size: 16,
                color: isCooldown
                    ? const Color(0xFFE11D48)
                    : const Color(0xFF059669),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isCooldown
                          ? 'Tài khoản đang tạm hạn chế đến ${_formatDateTimeVi(status.cooldownUntil)}'
                          : 'Trạng thái hạn mức giao dịch của bạn',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isCooldown
                            ? const Color(0xFF881337)
                            : const Color(0xFF1E293B),
                        height: 1.3,
                      ),
                    ),
                    if (isCooldown) ...[
                      const SizedBox(height: 3),
                      Text(
                        '${(status.cooldownReason != null && status.cooldownReason!.trim().isNotEmpty) ? '${status.cooldownReason!.trim()} ' : ''}Vẫn có thể mua ngay bằng Ví SecondLife.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Color(0xFF9F1239),
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 2. Active Pending Caps (Exact Order: VietQR -> Inspection -> Accepted Negotiations)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildCapChip(
                'Đơn VietQR chờ: ${status.activePendingBankTransferOrders}/${status.maxPendingBankTransferOrders}',
              ),
              _buildCapChip(
                'Kiểm định chờ phí: ${status.activeUnpaidInspectionRequests}/${status.maxUnpaidInspectionRequests}',
              ),
              _buildCapChip(
                'Chốt giá chờ mua: ${status.activeUnpaidAcceptedNegotiations}/${status.maxUnpaidAcceptedNegotiations}',
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 3. Trust Score & Vietnamese Risk Level
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text.rich(
                TextSpan(
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF334155),
                  ),
                  children: [
                    const TextSpan(text: 'Điểm uy tín: '),
                    TextSpan(
                      text: '${status.trustScore}/100',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: riskBgColor,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: riskBorderColor),
                ),
                child: Text(
                  status.riskLevelLabel,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: riskTextColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // 4. Lazy Locking Reservation Rule Copy
          Container(
            padding: const EdgeInsets.only(top: 6),
            decoration: const BoxDecoration(
              border: Border(
                top: BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: Color(0xFF94A3B8),
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Bài đăng chỉ được giữ chỗ khi thanh toán thành công hoặc đóng phí kiểm định vào Escrow.',
                    style: TextStyle(
                      fontSize: 11,
                      color: Color(0xFF475569),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCapChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Color(0xFF334155),
        ),
      ),
    );
  }
}
