import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../wallet/presentation/wallet_providers.dart';
import '../../domain/inspection_models.dart';
import '../inspection_providers.dart';

class InspectionReturnFeeCard extends ConsumerStatefulWidget {
  final InspectionOrderModel order;
  final bool hasReturnShipment;

  const InspectionReturnFeeCard({
    super.key,
    required this.order,
    this.hasReturnShipment = false,
  });

  @override
  ConsumerState<InspectionReturnFeeCard> createState() =>
      _InspectionReturnFeeCardState();
}

class _InspectionReturnFeeCardState
    extends ConsumerState<InspectionReturnFeeCard> {
  static final _currencyFormat = NumberFormat.currency(
    locale: 'vi_VN',
    symbol: '₫',
    decimalDigits: 0,
  );

  bool _isPaying = false;
  InspectionReturnFeeModel? _optimisticFee;

  String _formatAmount(double? amount) =>
      amount == null ? 'Chưa có dữ liệu' : _currencyFormat.format(amount);

  Future<void> _handlePayReturnFee(
    double amountToPay, {
    double? walletBalance,
  }) async {
    if (_isPaying || amountToPay <= 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận nộp bổ sung cước hoàn'),
        content: Text(
          'Hệ thống sẽ khấu trừ ${_currencyFormat.format(amountToPay)} từ Ví SecondLife của bạn để thanh toán phần cước hoàn hàng phát sinh.${walletBalance != null ? '\n\nSố dư ví hiện tại: ${_currencyFormat.format(walletBalance)}' : ''}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE11D48),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xác nhận nộp'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isPaying = true);
    try {
      final updated = await ref
          .read(inspectionSubmissionNotifierProvider.notifier)
          .payReturnFee(widget.order.id, maxAmount: amountToPay);
      if (!mounted) return;
      if (updated != null) {
        setState(() => _optimisticFee = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã nộp bổ sung cước hoàn từ ví thành công.'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      } else {
        final err =
            ref.read(inspectionSubmissionNotifierProvider).errorMessage ??
            'Không thể nộp cước hoàn từ ví lúc này. Vui lòng kiểm tra lại số dư ví.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(err), backgroundColor: Colors.red.shade700),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPaying = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final shouldCheck =
        widget.order.isAtCenter &&
        widget.order.id.isNotEmpty &&
        (widget.hasReturnShipment || widget.order.shouldCheckReturnFee);
    if (!shouldCheck) return const SizedBox.shrink();

    final feeAsync = ref.watch(inspectionReturnFeeProvider(widget.order.id));
    final returnFee = _optimisticFee ?? feeAsync.asData?.value;
    if (returnFee == null || !returnFee.hasAnyAdjustment) {
      return const SizedBox.shrink();
    }

    final myShare = returnFee.buyer;
    final collectedTopUp =
        returnFee.returnTopUpCollected ?? widget.order.returnTopUpCollected;
    final hasDebt = myShare.outstanding > 0;
    final walletState = ref.watch(sellerWalletNotifierProvider);
    final walletBalance = walletState.wallet?.balance;
    final needsTopUp =
        walletBalance != null && walletBalance < myShare.outstanding;

    final subtitle = returnFee.actualFee != null
        ? 'Đã chốt cước thực tế sau khi hoàn hàng.'
        : (returnFee.quotedFee != null
              ? 'Đang thu bù theo báo giá chuyến hoàn Lalamove.'
              : 'Chuyến hoàn trước đó đã hủy; phần đã thu sẽ được cấn trừ khi đặt lại hoặc khi quyết toán.');

    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: hasDebt ? const Color(0xFFFFF1F2) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasDebt ? const Color(0xFFFECDD3) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: hasDebt
                      ? const Color(0xFFE11D48)
                      : const Color(0xFF1E293B),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_outlined,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Đối Soát & Công Nợ Cước Hoàn Từ Trung Tâm Kiểm Định',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF475569),
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: hasDebt
                  ? const Color(0xFFFFE4E6)
                  : const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: hasDebt
                    ? const Color(0xFFFDA4AF)
                    : const Color(0xFFA7F3D0),
              ),
            ),
            child: Text(
              hasDebt
                  ? 'Cần nộp thêm ${_currencyFormat.format(myShare.outstanding)}'
                  : 'Đã hoàn tất phần cước của bạn',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w800,
                color: hasDebt
                    ? const Color(0xFF9F1239)
                    : const Color(0xFF065F46),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              children: [
                _buildMetricRow(
                  'Dự phòng ban đầu:',
                  _formatAmount(returnFee.reserveFee),
                  const Color(0xFF0F172A),
                ),
                const SizedBox(height: 4),
                _buildMetricRow(
                  'Báo giá chuyến hoàn:',
                  returnFee.quotedFee != null
                      ? _currencyFormat.format(returnFee.quotedFee)
                      : 'Chưa áp dụng / Đã hủy',
                  const Color(0xFF0F172A),
                ),
                const SizedBox(height: 4),
                _buildMetricRow(
                  'Cước thực tế:',
                  returnFee.actualFee != null
                      ? _currencyFormat.format(returnFee.actualFee)
                      : 'Chờ xác nhận sau giao hàng',
                  const Color(0xFFB45309),
                ),
                if (collectedTopUp != null && collectedTopUp > 0) ...[
                  const SizedBox(height: 4),
                  _buildMetricRow(
                    'Đã thu bổ sung cước hoàn:',
                    _currencyFormat.format(collectedTopUp),
                    const Color(0xFF047857),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          _buildShareBox(
            title: 'Phần người mua (${returnFee.buyer.percent}%)',
            isCurrentUser: true,
            share: returnFee.buyer,
          ),
          const SizedBox(height: 6),
          _buildShareBox(
            title: 'Phần người bán (${returnFee.seller.percent}%)',
            isCurrentUser: false,
            share: returnFee.seller,
          ),
          if (hasDebt) ...[
            const SizedBox(height: 10),
            Text(
              'Số dư ví hiện tại: ${_formatAmount(walletBalance)}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Color(0xFF9F1239),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (needsTopUp)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF78350F),
                      backgroundColor: const Color(0xFFFFFBEB),
                      side: const BorderSide(color: Color(0xFFFCD34D)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => context.push('/wallet'),
                    icon: const Icon(Icons.add_card_outlined, size: 15),
                    label: const Text(
                      'Nạp thêm vào ví',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE11D48),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    visualDensity: VisualDensity.compact,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: (_isPaying || (walletBalance != null && walletBalance <= 0))
                      ? null
                      : () => _handlePayReturnFee(
                            myShare.outstanding,
                            walletBalance: walletBalance,
                          ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_isPaying)
                        const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      else
                        const Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 15,
                        ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          _isPaying
                              ? 'Đang nộp từ ví...'
                              : 'Nộp thêm từ ví (${_currencyFormat.format(myShare.outstanding)})',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMetricRow(String label, String value, Color valueColor) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.bold,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildShareBox({
    required String title,
    required bool isCurrentUser,
    required InspectionReturnFeeShareModel share,
  }) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              if (isCurrentUser)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    'Bạn',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1D4ED8),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  'Đã thu thêm từ ví:',
                  style: TextStyle(fontSize: 11, color: Color(0xFF475569)),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _currencyFormat.format(share.collected),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF047857),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Flexible(
                child: Text(
                  'Còn phải nộp:',
                  style: TextStyle(fontSize: 11, color: Color(0xFF475569)),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                _currencyFormat.format(share.outstanding),
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: share.outstanding > 0
                      ? const Color(0xFFBE123C)
                      : const Color(0xFF334155),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
