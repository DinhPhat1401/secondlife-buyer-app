import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../../orders/presentation/buyer_order_providers.dart';
import '../../domain/bank_payment_model.dart';

void showOrderVietQrPaymentSheet(BuildContext context, WidgetRef ref, String orderId) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => _OrderVietQrPaymentSheetContent(orderId: orderId),
  );
}

class _OrderVietQrPaymentSheetContent extends ConsumerStatefulWidget {
  final String orderId;
  const _OrderVietQrPaymentSheetContent({required this.orderId});

  @override
  ConsumerState<_OrderVietQrPaymentSheetContent> createState() => _OrderVietQrPaymentSheetContentState();
}

class _OrderVietQrPaymentSheetContentState extends ConsumerState<_OrderVietQrPaymentSheetContent> {
  bool _isLoading = true;
  String? _errorMessage;
  OrderBankPaymentModel? _paymentInfo;

  Timer? _countdownTimer;
  Timer? _pollingTimer;
  Duration _remainingTime = const Duration(minutes: 15);
  bool _isSuccess = false;

  bool get _isExpired => _remainingTime.inSeconds <= 0;

  @override
  void initState() {
    super.initState();
    _fetchPaymentDetails();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _pollingTimer?.cancel();
    super.dispose();
  }

  Future<void> _fetchPaymentDetails() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final client = ref.read(apiClientProvider);
      final response = await client.get<Map<String, dynamic>>(
        ApiEndpoints.orderPayment(widget.orderId),
      );
      final data = response.data;
      if (data == null) {
        throw Exception('Không tìm thấy thông tin thanh toán cho đơn hàng');
      }
      final payload = data['data'] ?? data;
      final info = OrderBankPaymentModel.fromJson(payload as Map<String, dynamic>);

      if (mounted) {
        setState(() {
          _paymentInfo = info;
          _isLoading = false;
        });

        if (info.isPaid) {
          _handlePaymentSuccess();
        } else {
          _startCountdown();
          _startPolling();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.toString();
        });
      }
    }
  }

  void _startCountdown() {
    _countdownTimer?.cancel();
    if (_paymentInfo?.expiresAt != null) {
      final diff = _paymentInfo!.expiresAt!.difference(DateTime.now());
      _remainingTime = diff.isNegative ? Duration.zero : diff;
    } else {
      _remainingTime = const Duration(minutes: 15);
    }

    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_remainingTime.inSeconds <= 1) {
        timer.cancel();
        _pollingTimer?.cancel();
        setState(() => _remainingTime = Duration.zero);
      } else {
        setState(() => _remainingTime = _remainingTime - const Duration(seconds: 1));
      }
    });
  }

  void _startPolling() {
    _pollingTimer?.cancel();
    _pollingTimer = Timer.periodic(const Duration(seconds: 3), (timer) async {
      if (!mounted || _isExpired || _isSuccess) {
        timer.cancel();
        return;
      }
      try {
        final client = ref.read(apiClientProvider);
        final response = await client.get<Map<String, dynamic>>(
          ApiEndpoints.orderPayment(widget.orderId),
        );
        final data = response.data;
        if (data != null) {
          final payload = data['data'] ?? data;
          final updated = OrderBankPaymentModel.fromJson(payload as Map<String, dynamic>);
          if (updated.isPaid) {
            timer.cancel();
            _handlePaymentSuccess();
          }
        }
      } catch (_) {
        // Continue polling
      }
    });
  }

  void _handlePaymentSuccess() {
    _countdownTimer?.cancel();
    _pollingTimer?.cancel();
    if (!mounted) return;
    setState(() => _isSuccess = true);
    HapticFeedback.heavyImpact();
    // Refresh buyer orders list
    ref.read(buyerOrdersNotifierProvider.notifier).fetchOrders();
  }

  void _copyToClipboard(String text, String label) {
    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.lightImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã sao chép $label'),
        duration: const Duration(seconds: 2),
        backgroundColor: AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currencyFormatter = NumberFormat.currency(locale: 'vi_VN', symbol: 'đ');
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.qr_code_2_rounded, color: Color(0xFF0D9488), size: 24),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Thanh Toán Đơn Hàng VietQR',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    Text(
                      'Quét mã qua App Ngân hàng (SePay tự động)',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
          const Divider(height: 20),

          if (_isLoading)
            const Padding(
              padding: EdgeInsets.all(40.0),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_errorMessage != null)
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 40),
                  const SizedBox(height: 8),
                  Text(_errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.error, fontSize: 13)),
                  const SizedBox(height: 12),
                  ElevatedButton(onPressed: _fetchPaymentDetails, child: const Text('Thử lại')),
                ],
              ),
            )
          else if (_isSuccess)
            _buildSuccessView(context)
          else if (_paymentInfo != null)
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Countdown Banner
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: _isExpired ? AppColors.errorLight : AppColors.warningLight,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            size: 16,
                            color: _isExpired ? AppColors.error : AppColors.warning,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isExpired
                                ? 'Mã QR đã hết hiệu lực. Vui lòng đóng và mở lại'
                                : 'Hết hạn sau: ${_formatDuration(_remainingTime)}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: _isExpired ? AppColors.error : Colors.amber.shade900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // QR Image Card
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border, width: 1.5),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: CachedNetworkImage(
                          imageUrl: _paymentInfo!.qrCodeUrl,
                          width: 220,
                          height: 220,
                          fit: BoxFit.contain,
                          placeholder: (context, url) => const SizedBox(
                            width: 220,
                            height: 220,
                            child: Center(child: CircularProgressIndicator()),
                          ),
                          errorWidget: (context, url, error) => const SizedBox(
                            width: 220,
                            height: 220,
                            child: Center(
                              child: Text('Không thể tải mã QR', style: TextStyle(fontSize: 11, color: AppColors.error)),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Transfer Details
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        children: [
                          _buildDetailRow(
                            'Số tiền cần chuyển',
                            currencyFormatter.format(_paymentInfo!.remainingAmount > 0 ? _paymentInfo!.remainingAmount : _paymentInfo!.totalAmount),
                            isHighlight: true,
                            onCopy: () => _copyToClipboard(
                              (_paymentInfo!.remainingAmount > 0 ? _paymentInfo!.remainingAmount : _paymentInfo!.totalAmount).toInt().toString(),
                              'Số tiền',
                            ),
                          ),
                          const Divider(height: 16, thickness: 0.5),
                          _buildDetailRow(
                            'Nội dung chuyển khoản (Bắt buộc)',
                            _paymentInfo!.transferContent,
                            isHighlight: true,
                            onCopy: () => _copyToClipboard(_paymentInfo!.transferContent, 'Nội dung chuyển khoản'),
                          ),
                          const Divider(height: 16, thickness: 0.5),
                          _buildDetailRow(
                            'Số tài khoản',
                            _paymentInfo!.bankAccountNumber,
                            onCopy: () => _copyToClipboard(_paymentInfo!.bankAccountNumber, 'Số tài khoản'),
                          ),
                          const Divider(height: 16, thickness: 0.5),
                          _buildDetailRow(
                            'Ngân hàng',
                            _paymentInfo!.bankName,
                          ),
                          const Divider(height: 16, thickness: 0.5),
                          _buildDetailRow(
                            'Tên thụ hưởng',
                            _paymentInfo!.bankAccountName,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Polling notice
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 8),
                        Text(
                          'Đang tự động nhận diện thanh toán từ ngân hàng...',
                          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(
    String label,
    String value, {
    bool isHighlight = false,
    VoidCallback? onCopy,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              const SizedBox(height: 2),
              Text(
                value,
                style: TextStyle(
                  fontSize: isHighlight ? 14 : 13,
                  fontWeight: isHighlight ? FontWeight.bold : FontWeight.w600,
                  color: isHighlight ? AppColors.primary : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        if (onCopy != null)
          InkWell(
            onTap: onCopy,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.copy_rounded, size: 12, color: AppColors.primary),
                  SizedBox(width: 4),
                  Text('Sao chép', style: TextStyle(fontSize: 10, color: AppColors.primary, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSuccessView(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_circle_rounded, size: 60, color: AppColors.success),
          ),
          const SizedBox(height: 16),
          const Text(
            'Thanh Toán Thành Công!',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.success),
          ),
          const SizedBox(height: 6),
          const Text(
            'Đơn hàng đã được ghi nhận thanh toán ký quỹ Escrow an toàn. Người bán sẽ chuẩn bị hàng cho bạn.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Hoàn Tất', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }
}
