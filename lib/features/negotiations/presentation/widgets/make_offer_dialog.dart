import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../domain/negotiation_model.dart';
import '../negotiation_providers.dart';

class MakeOfferDialog extends ConsumerStatefulWidget {
  final String postId;
  final String productTitle;
  final double originalPrice;
  final double? lastOfferPrice;
  final String? lastOfferStatus;

  const MakeOfferDialog({
    super.key,
    required this.postId,
    required this.productTitle,
    required this.originalPrice,
    this.lastOfferPrice,
    this.lastOfferStatus,
  });

  @override
  ConsumerState<MakeOfferDialog> createState() => _MakeOfferDialogState();
}

class _MakeOfferDialogState extends ConsumerState<MakeOfferDialog> {
  late TextEditingController _priceController;
  late double _currentOffer;
  bool _isLoading = false;
  String? _serverErrorMessage;

  double? _resolvedLastPrice;
  String? _resolvedLastStatus;

  final NumberFormat _currencyFormatter =
      NumberFormat.currency(locale: 'vi_VN', symbol: 'đ', decimalDigits: 0);

  @override
  void initState() {
    super.initState();

    _resolvedLastPrice = widget.lastOfferPrice;
    _resolvedLastStatus = widget.lastOfferStatus;

    if (_resolvedLastPrice == null) {
      final existingNegs = ref
          .read(buyerNegotiationsNotifierProvider)
          .negotiations
          .where((n) => n.postId == widget.postId)
          .toList();
      if (existingNegs.isNotEmpty) {
        final lastNeg = existingNegs.first;
        _resolvedLastPrice = lastNeg.offeredPrice;
        _resolvedLastStatus = lastNeg.status;
      }
    }

    if (_resolvedLastPrice != null && _isRejected) {
      // Suggest midway between rejected offer and original price
      final diff = widget.originalPrice - _resolvedLastPrice!;
      if (diff > 20000) {
        _currentOffer = (_resolvedLastPrice! + (diff * 0.4)).roundToDouble();
      } else {
        _currentOffer = (_resolvedLastPrice! + 10000).clamp(0, widget.originalPrice - 1000);
      }
    } else {
      // Default 10% discount suggestion
      _currentOffer = (widget.originalPrice * 0.9).roundToDouble();
    }

    _priceController = TextEditingController(text: _formatRawPrice(_currentOffer));
  }

  bool get _isRejected => _resolvedLastStatus?.toUpperCase() == 'REJECTED';

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  String _formatRawPrice(double price) {
    return price.toStringAsFixed(0);
  }

  void _applyOffer(double price) {
    setState(() {
      _currentOffer = price.clamp(0, widget.originalPrice - 1000);
      _priceController.text = _formatRawPrice(_currentOffer);
      _serverErrorMessage = null;
    });
  }

  String? get _validationError {
    if (_currentOffer <= 0) {
      return 'Vui lòng nhập mức giá hợp lệ.';
    }

    if (_isRejected && _resolvedLastPrice != null && _currentOffer <= _resolvedLastPrice!) {
      return 'Mức giá mới phải cao hơn mức cũ đã bị từ chối (${_currencyFormatter.format(_resolvedLastPrice!)})';
    }

    if (_currentOffer >= widget.originalPrice) {
      return 'Mức trả giá phải thấp hơn giá niêm yết (${_currencyFormatter.format(widget.originalPrice)})';
    }

    return null;
  }

  @override
  Widget build(BuildContext context) {
    final validationError = _validationError;
    final canSubmit = validationError == null && !_isLoading;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Row(
              children: [
                const Icon(Icons.handshake_outlined, color: AppColors.primary, size: 24),
                const SizedBox(width: 8),
                Text(
                  _isRejected ? 'Đề Xuất Giá Lại' : 'Thương Lượng Giá',
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Product summary
            Text(
              widget.productTitle,
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                const Text('Giá niêm yết: ', style: TextStyle(fontSize: 13, color: Colors.grey)),
                Text(
                  _currencyFormatter.format(widget.originalPrice),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.black87),
                ),
              ],
            ),
            const Divider(height: 20),

            // Notice if previous offer was rejected
            if (_isRejected && _resolvedLastPrice != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFECDD3)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.info_outline_rounded, color: Color(0xFFE11D48), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Lần trả trước: ${_currencyFormatter.format(_resolvedLastPrice!)} (Bị từ chối)',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFFBE123C),
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'Mức trả giá mới bắt buộc phải CAO HƠN mức giá cũ này để người bán xem xét lại.',
                            style: TextStyle(fontSize: 11, color: Color(0xFF881337), height: 1.2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Server error banner
            if (_serverErrorMessage != null) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFCA5A5)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline_rounded, color: AppColors.error, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _serverErrorMessage!,
                        style: const TextStyle(fontSize: 12, color: AppColors.error, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Quick suggestion chips
            Text(
              _isRejected ? 'Gợi ý tăng thêm:' : 'Gợi ý mức giá đề xuất:',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey),
            ),
            const SizedBox(height: 8),
            Row(
              children: _isRejected && _resolvedLastPrice != null
                  ? [
                      _buildAddStepChip('+20.000 đ', 20000),
                      const SizedBox(width: 8),
                      _buildAddStepChip('+30.000 đ', 30000),
                      const SizedBox(width: 8),
                      _buildAddStepChip('+50.000 đ', 50000),
                    ]
                  : [
                      _buildDiscountChip('-5%', 0.05),
                      const SizedBox(width: 8),
                      _buildDiscountChip('-10%', 0.10),
                      const SizedBox(width: 8),
                      _buildDiscountChip('-15%', 0.15),
                    ],
            ),
            const SizedBox(height: 16),

            // Input field
            const Text(
              'Mức giá bạn muốn đề xuất:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                suffixText: 'VNĐ',
                hintText: 'Nhập số tiền...',
                prefixIcon: const Icon(Icons.attach_money_rounded, color: AppColors.primary),
                errorText: validationError,
                errorMaxLines: 2,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: AppColors.primary, width: 2),
                ),
              ),
              onChanged: (val) {
                final cleaned = val.replaceAll('.', '').replaceAll(',', '').trim();
                final parsed = double.tryParse(cleaned);
                setState(() {
                  _currentOffer = parsed ?? 0.0;
                  _serverErrorMessage = null;
                });
              },
            ),
            const SizedBox(height: 20),

            // Submit Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade300,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: canSubmit
                    ? () async {
                        setState(() {
                          _isLoading = true;
                          _serverErrorMessage = null;
                        });

                        final result = await ref
                            .read(buyerNegotiationsNotifierProvider.notifier)
                            .submitOffer(widget.postId, _currentOffer);

                        if (!mounted) return;

                        if (result.isSuccess) {
                          setState(() => _isLoading = false);
                          Navigator.of(context).pop(result.model);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Đã gửi đề xuất ${_currencyFormatter.format(_currentOffer)} đến người bán!',
                              ),
                              backgroundColor: Colors.green,
                            ),
                          );
                        } else {
                          setState(() {
                            _isLoading = false;
                            _serverErrorMessage = result.errorMessage ?? 'Không thể gửi đề xuất giá';
                          });
                        }
                      }
                    : null,
                child: _isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                      )
                    : Text(
                        _isRejected ? 'Gửi Lại Đề Xuất Giá' : 'Gửi Đề Xuất Cho Người Bán',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDiscountChip(String label, double percentage) {
    final discounted = (widget.originalPrice * (1 - percentage)).roundToDouble();
    final isSelected = (_currentOffer - discounted).abs() < 1000;

    return Expanded(
      child: GestureDetector(
        onTap: () => _applyOffer(discounted),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary.withOpacity(0.12) : const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? AppColors.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isSelected ? AppColors.primary : Colors.black87,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddStepChip(String label, double addAmount) {
    final base = _resolvedLastPrice ?? widget.originalPrice * 0.8;
    final target = (base + addAmount).roundToDouble();
    final isSelected = (_currentOffer - target).abs() < 1000;

    return Expanded(
      child: GestureDetector(
        onTap: () => _applyOffer(target),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary.withOpacity(0.12) : const Color(0xFFF3F4F6),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? AppColors.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isSelected ? AppColors.primary : Colors.black87,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
