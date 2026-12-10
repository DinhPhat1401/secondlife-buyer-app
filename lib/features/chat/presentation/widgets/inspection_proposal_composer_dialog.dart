import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../inspection/domain/inspection_models.dart';

class InspectionProposalComposerDialog extends StatefulWidget {
  final InspectionProposalDraft draft;
  final Future<InspectionOrderModel?> Function(InspectionBuyRequestModel request)
  onSubmit;

  const InspectionProposalComposerDialog({
    super.key,
    required this.draft,
    required this.onSubmit,
  });

  @override
  State<InspectionProposalComposerDialog> createState() =>
      _InspectionProposalComposerDialogState();
}

class _InspectionProposalComposerDialogState
    extends State<InspectionProposalComposerDialog> {
  late int _buyerFeePercent = _initialPercent(widget.draft.request);
  bool _isSubmitting = false;
  String? _error;

  static int _initialPercent(InspectionBuyRequestModel req) {
    if (req.buyerFeePercent != null) {
      return req.buyerFeePercent!.clamp(0, 100);
    }
    return switch (req.feePayer) {
      InspectionFeePayer.buyerPays => 100,
      InspectionFeePayer.sellerPays => 0,
      InspectionFeePayer.split5050 => 50,
    };
  }

  InspectionFeePayer get _derivedFeePayer {
    if (_buyerFeePercent >= 100) return InspectionFeePayer.buyerPays;
    if (_buyerFeePercent <= 0) return InspectionFeePayer.sellerPays;
    return InspectionFeePayer.split5050;
  }

  final _currency = NumberFormat.currency(
    locale: 'vi_VN',
    symbol: 'đ',
    decimalDigits: 0,
  );

  Future<void> _submit() async {
    if (_isSubmitting) return;
    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final order = await widget.onSubmit(
        widget.draft.request.copyWith(
          feePayer: _derivedFeePayer,
          buyerFeePercent: _buyerFeePercent,
        ),
      );
      if (!mounted) return;
      if (order == null) {
        setState(() {
          _isSubmitting = false;
          _error = 'Không thể gửi đề xuất kiểm định. Vui lòng thử lại.';
        });
        return;
      }
      if (mounted) Navigator.of(context).pop(order);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = error.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final request = widget.draft.request;
    final totalFee = widget.draft.quote.getTotalFee(request.orderType);
    final buyerShare = (totalFee * _buyerFeePercent) / 100.0;
    final sellerPct = 100 - _buyerFeePercent;

    return PopScope<InspectionOrderModel>(
      canPop: !_isSubmitting,
      child: AlertDialog(
        titlePadding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
        contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
        title: Row(
          children: [
            const Icon(Icons.verified_outlined, color: Color(0xFF0D9488)),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Đề xuất kiểm định',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
            IconButton(
              tooltip: 'Đóng',
              onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                request.orderType == InspectionOrderType.atHome
                    ? 'Kiểm định tại nhà người bán'
                    : 'Kiểm định tại ${widget.draft.centerName ?? 'Trung tâm kiểm định SecondLife'}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 12),
              Text('Tổng phí dự kiến: ${_currency.format(totalFee)}'),
              const SizedBox(height: 10),
              const Text(
                'Tỷ lệ chia phí bạn đề xuất',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDFA),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Bạn chịu: $_buyerFeePercent%',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                    Text(
                      'Người bán: $sellerPct%',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Slider(
                value: _buyerFeePercent.toDouble(),
                min: 0,
                max: 100,
                divisions: 20,
                label: '$_buyerFeePercent%',
                activeColor: const Color(0xFF0D9488),
                onChanged: _isSubmitting
                    ? null
                    : (val) => setState(() => _buyerFeePercent = val.round()),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [100, 70, 50, 30, 0].map((pct) {
                  return ChoiceChip(
                    label: Text(
                      pct == 100
                          ? 'Bạn 100%'
                          : (pct == 0
                                ? 'Người bán 100%'
                                : 'Bạn $pct% / NB ${100 - pct}%'),
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected: _buyerFeePercent == pct,
                    onSelected: _isSubmitting
                        ? null
                        : (_) => setState(() => _buyerFeePercent = pct),
                  );
                }).toList(),
              ),
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFFDE68A)),
                ),
                child: Text(
                  'Phần phí dự kiến của bạn: ${_currency.format(buyerShare)}. Đây chỉ là đề xuất, chưa thu tiền. Người bán có thể chấp nhận hoặc gửi phương án khác; chỉ ký quỹ sau khi hai bên thống nhất.',
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: Color(0xFF78350F),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.error, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
            child: const Text('Hủy'),
          ),
          ElevatedButton.icon(
            onPressed: _isSubmitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
            icon: _isSubmitting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded, size: 17),
            label: Text(_isSubmitting ? 'Đang gửi...' : 'Gửi đề xuất'),
          ),
        ],
      ),
    );
  }
}
