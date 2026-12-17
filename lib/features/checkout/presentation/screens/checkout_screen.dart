import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/network/error_handler.dart';
import '../../../../core/utils/display_formatters.dart';
import '../../../marketplace/presentation/marketplace_providers.dart';
import '../../../wallet/presentation/widgets/vietqr_deposit_sheet.dart';
import '../../../wallet/presentation/wallet_providers.dart';
import '../../domain/checkout_models.dart';
import '../checkout_providers.dart';
import '../../../negotiations/presentation/negotiation_providers.dart';
import '../../../inspection/domain/inspection_models.dart';
import '../../../inspection/presentation/inspection_providers.dart';
import '../../../trust/domain/buyer_trust_models.dart';
import '../../../trust/presentation/buyer_trust_providers.dart';
import '../../../trust/presentation/widgets/buyer_trust_status_banner.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  final String postId;
  final String? negotiationId;

  const CheckoutScreen({super.key, required this.postId, this.negotiationId});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  bool _requireInspection = false;
  InspectionOrderType _inspectionOrderType = InspectionOrderType.atHome;
  bool _buyerConsentZin = false;
  final TextEditingController _inspectionNoteCtrl = TextEditingController();
  String? _selectedCenterId;

  String _selectedPaymentMethod = 'WALLET'; // 'WALLET' hoặc 'BANK_TRANSFER'

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      ref.read(checkoutNotifierProvider.notifier).reset();
      ref.read(buyerNegotiationsNotifierProvider.notifier).fetchNegotiations();
    });
  }

  @override
  void didUpdateWidget(covariant CheckoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.postId != widget.postId ||
        oldWidget.negotiationId != widget.negotiationId) {
      Future.microtask(() {
        if (!mounted) return;
        ref.read(checkoutNotifierProvider.notifier).reset();
      });
    }
  }

  @override
  void dispose() {
    _inspectionNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _openDeliveryAddressPicker(
    BuildContext context,
    DeliveryAddressModel current,
  ) async {
    final selected = await context.push<DeliveryAddressModel>(
      '/checkout/address',
      extra: current,
    );
    if (selected != null) {
      await ref
          .read(selectedDeliveryAddressProvider.notifier)
          .setAddress(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final productAsync = ref.watch(postDetailProvider(widget.postId));
    final address = ref.watch(selectedDeliveryAddressProvider);
    final buyerNegs = ref.watch(buyerNegotiationsNotifierProvider).negotiations;
    final currentNeg =
        (widget.negotiationId != null && widget.negotiationId!.isNotEmpty)
        ? buyerNegs.where((n) => n.id == widget.negotiationId).firstOrNull
        : buyerNegs
              .where(
                (n) =>
                    n.postId == widget.postId &&
                    n.status.toUpperCase() == 'ACCEPTED',
              )
              .firstOrNull;
    final effectiveNegId = widget.negotiationId ?? currentNeg?.id;
    final hasNegotiation = currentNeg != null;

    final shippingQuoteParams = (
      postId: widget.postId,
      negotiationId: effectiveNegId,
    );
    final quoteAsync = address.isValid
        ? ref.watch(shippingQuoteProvider(shippingQuoteParams))
        : null;
    final inspectionCentersAsync = _requireInspection
        ? ref.watch(inspectionCentersProvider(widget.postId))
        : null;
    final quoteCenterId =
        _selectedCenterId == null || _selectedCenterId == 'AUTO'
        ? null
        : _selectedCenterId;
    final homeInspectionQuoteParams = (
      postId: widget.postId,
      address: address,
      orderType: InspectionOrderType.atHome,
      inspectionCenterId: null,
      negotiationId: effectiveNegId,
    );
    final centerInspectionQuoteParams = (
      postId: widget.postId,
      address: address,
      orderType: InspectionOrderType.atCenter,
      inspectionCenterId: quoteCenterId,
      negotiationId: effectiveNegId,
    );
    final homeInspectionQuoteAsync = _requireInspection && address.isValid
        ? ref.watch(inspectionQuoteProvider(homeInspectionQuoteParams))
        : null;
    final centerInspectionQuoteAsync = _requireInspection && address.isValid
        ? ref.watch(inspectionQuoteProvider(centerInspectionQuoteParams))
        : null;
    final centerInspectionQuote = centerInspectionQuoteAsync?.asData?.value;
    final inspectionQuoteParams =
        _inspectionOrderType == InspectionOrderType.atHome
        ? homeInspectionQuoteParams
        : centerInspectionQuoteParams;
    final inspectionQuoteAsync =
        _inspectionOrderType == InspectionOrderType.atHome
        ? homeInspectionQuoteAsync
        : centerInspectionQuoteAsync;

    final walletState = ref.watch(sellerWalletNotifierProvider);
    final walletBalance = walletState.wallet?.balance ?? 0.0;
    final checkoutState = ref.watch(checkoutNotifierProvider);

    final currencyFormatter = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF9F7F5),
      appBar: AppBar(
        title: const Text('Xác Nhận Đơn Hàng'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
      ),
      body: productAsync.when(
        data: (product) {
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Delivery Address Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEEEEEE)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on,
                            color: AppColors.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: Text(
                              'Địa chỉ nhận hàng',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                _openDeliveryAddressPicker(context, address),
                            child: Text(
                              address.isValid ? 'Điều chỉnh' : 'Chọn địa chỉ',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${address.name} | ${address.phone}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        address.isValid
                            ? address.address
                            : 'Chọn vị trí nhận hàng trên bản đồ để tính cước chính xác.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      if (address.isValid) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Đang dùng địa chỉ đã lưu. Chọn “Điều chỉnh” nếu bạn muốn đổi vị trí cho đơn này.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Product Card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFEEEEEE)),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: product.primaryImage.isNotEmpty
                            ? CachedNetworkImage(
                                imageUrl: product.primaryImage,
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                                placeholder: (context, url) =>
                                    Container(color: Colors.grey.shade200),
                                errorWidget: (context, url, error) => Container(
                                  width: 72,
                                  height: 72,
                                  color: Colors.grey.shade200,
                                  child: const Icon(
                                    Icons.broken_image,
                                    color: Colors.grey,
                                  ),
                                ),
                              )
                            : Container(
                                width: 72,
                                height: 72,
                                color: Colors.grey.shade200,
                                child: const Icon(
                                  Icons.inventory_2_outlined,
                                  color: Colors.grey,
                                ),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              product.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            if (hasNegotiation)
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    currencyFormatter.format(
                                      currentNeg.offeredPrice,
                                    ),
                                    style: const TextStyle(
                                      color: AppColors.primary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  Text(
                                    product.formattedPrice,
                                    style: const TextStyle(
                                      decoration: TextDecoration.lineThrough,
                                      color: AppColors.textMuted,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFDCFCE7),
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: const Color(0xFFBBF7D0),
                                      ),
                                    ),
                                    child: const Text(
                                      'Giá thương lượng',
                                      style: TextStyle(
                                        color: Color(0xFF15803D),
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              Text(
                                product.formattedPrice,
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            const SizedBox(height: 4),
                            Text(
                              'Người bán: ${product.sellerName}',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Paused (INACTIVE) Listing Banner
                if (product.isPaused) ...[
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.pause_circle_outline_rounded,
                          color: Color(0xFFB45309),
                          size: 22,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sản phẩm đang tạm ngừng bán',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Người bán đang tạm ẩn tin đăng này. Bạn không thể đặt mua hoặc yêu cầu kiểm định lúc này.',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFFB45309),
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // Inspection Service Section (hidden when INACTIVE or within 60-day cooldown)
                if (!product.isPaused && product.isWithinInspectionCooldown)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF0FDFA),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF5EEAD4)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.verified_rounded,
                          color: Color(0xFF0F766E),
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.formattedInspectedDate != null
                                    ? 'Đã kiểm định ${product.formattedInspectedDate} · Bảo chứng 60 ngày'
                                    : 'Sản phẩm đã qua kiểm định · Bảo chứng 60 ngày',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                  color: Color(0xFF0F766E),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${product.inspectionMethodLabel}${product.conditionGrade != null ? ' • Hạng ${product.conditionGrade}' : ''}${product.tamperSealId != null ? ' • Tem ${product.tamperSealId}' : ''}. Bạn có thể đặt mua trực tiếp mà không cần đăng ký kiểm định lại.',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF134E4A),
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  )
                else if (!product.isPaused)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _requireInspection
                            ? const Color(0xFF0D9488)
                            : const Color(0xFFEEEEEE),
                        width: _requireInspection ? 1.5 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (product.isPreInspected &&
                            !product.isWithinInspectionCooldown) ...[
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFFBEB),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: const Color(0xFFFDE68A)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.info_outline_rounded,
                                  size: 16,
                                  color: Color(0xFFB45309),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    product.formattedInspectedDate != null
                                        ? 'Lần kiểm định trước (${product.formattedInspectedDate}) đã quá 60 ngày bảo chứng. Bạn có thể bật kiểm định lại nếu muốn.'
                                        : 'Đã quá thời hạn bảo chứng kiểm định 60 ngày. Bạn có thể bật kiểm định lại nếu muốn.',
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Color(0xFF92400E),
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFCCFBF1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.verified_user_rounded,
                                color: Color(0xFF0F766E),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Expanded(
                                        child: Text(
                                          'Kiểm Định Kỹ Thuật',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF3C7),
                                          borderRadius: BorderRadius.circular(
                                            4,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFFFDE68A),
                                          ),
                                        ),
                                        child: const Text(
                                          'Khuyên dùng',
                                          style: TextStyle(
                                            color: Color(0xFF92400E),
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Hỗ trợ 2 gói: Kỹ thuật viên kiểm định tận nhà hoặc Vận chuyển kiểm định tại trung tâm kiểm định',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: _requireInspection,
                              activeColor: const Color(0xFF0D9488),
                              onChanged: (val) =>
                                  setState(() => _requireInspection = val),
                            ),
                          ],
                        ),

                      if (_requireInspection) ...[
                        const Divider(height: 24),
                        Builder(
                          builder: (context) {
                            final inspQuote =
                                inspectionQuoteAsync?.asData?.value;
                            final homeInspectionQuote =
                                homeInspectionQuoteAsync?.asData?.value;
                            final isLoadingActive =
                                inspectionQuoteAsync?.isLoading ?? false;
                            final activeError = inspectionQuoteAsync?.error;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (inspQuote == null && address.isValid)
                                  Container(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFFBEB),
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: const Color(0xFFFDE68A),
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        if (isLoadingActive)
                                          const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        else
                                          const Icon(
                                            Icons.info_outline,
                                            color: Color(0xFFB45309),
                                          ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            isLoadingActive
                                                ? 'Đang tải báo giá kiểm định từ máy chủ…'
                                                : '${_friendlyQuoteError(activeError, isInspection: true)} Không áp dụng phí ước tính.',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF92400E),
                                            ),
                                          ),
                                        ),
                                        if (!isLoadingActive)
                                          TextButton(
                                            onPressed: () {
                                              final errorMessage =
                                                  activeError is AppException
                                                  ? activeError.message
                                                        .toLowerCase()
                                                  : activeError
                                                            ?.toString()
                                                            .toLowerCase() ??
                                                        '';
                                              final selectedCenterUnavailable =
                                                  _inspectionOrderType ==
                                                      InspectionOrderType
                                                          .atCenter &&
                                                  _selectedCenterId != null &&
                                                  _selectedCenterId != 'AUTO' &&
                                                  errorMessage.contains(
                                                    'trung tâm đã chọn không khả dụng trong khu vực kho người bán',
                                                  );
                                              if (selectedCenterUnavailable) {
                                                setState(
                                                  () => _selectedCenterId =
                                                      'AUTO',
                                                );
                                              } else {
                                                ref.invalidate(
                                                  inspectionQuoteProvider(
                                                    inspectionQuoteParams,
                                                  ),
                                                );
                                              }
                                            },
                                            child: const Text('Thử lại'),
                                          ),
                                      ],
                                    ),
                                  ),
                                // Package Selection
                                const Text(
                                  '1. Chọn Hình Thức Kiểm Định:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 8),

                                // Option 1: AT_HOME
                                InkWell(
                                  onTap: () => setState(
                                    () => _inspectionOrderType =
                                        InspectionOrderType.atHome,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color:
                                          _inspectionOrderType ==
                                              InspectionOrderType.atHome
                                          ? const Color(0xFFF0FDFA)
                                          : const Color(0xFFF9FAFB),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color:
                                            _inspectionOrderType ==
                                                InspectionOrderType.atHome
                                            ? const Color(0xFF0D9488)
                                            : Colors.grey.shade300,
                                        width:
                                            _inspectionOrderType ==
                                                InspectionOrderType.atHome
                                            ? 1.5
                                            : 1,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Radio<InspectionOrderType>(
                                          value: InspectionOrderType.atHome,
                                          groupValue: _inspectionOrderType,
                                          activeColor: const Color(0xFF0D9488),
                                          onChanged: (val) => setState(
                                            () => _inspectionOrderType = val!,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Expanded(
                                                    child: Wrap(
                                                      crossAxisAlignment:
                                                          WrapCrossAlignment
                                                              .center,
                                                      spacing: 6,
                                                      runSpacing: 4,
                                                      children: [
                                                        const Text(
                                                          'Kỹ Thuật Viên Đến Tận Nhà Người Bán',
                                                          style: TextStyle(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            fontSize: 13,
                                                          ),
                                                        ),
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 5,
                                                                vertical: 1,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: const Color(
                                                              0xFFE0E7FF,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  4,
                                                                ),
                                                          ),
                                                          child: const Text(
                                                            'Tại chỗ',
                                                            style: TextStyle(
                                                              fontSize: 9,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color: Color(
                                                                0xFF3730A3,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    homeInspectionQuote == null
                                                        ? (homeInspectionQuoteAsync
                                                                      ?.hasError ==
                                                                  true
                                                              ? 'Chưa có giá'
                                                              : 'Đang báo giá…')
                                                        : currencyFormatter.format(
                                                            homeInspectionQuote
                                                                .atHomeTotalFee,
                                                          ),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 13,
                                                      color: Color(0xFF0D9488),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Kỹ thuật viên mang bộ test chuyên dụng đến tận nơi người bán, test bo mạch & dán tem niêm phong tại chỗ.',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey.shade700,
                                                  height: 1.3,
                                                ),
                                              ),
                                              const SizedBox(height: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  border: Border.all(
                                                    color: const Color(
                                                      0xFFE5E7EB,
                                                    ),
                                                  ),
                                                ),
                                                child: Text(
                                                  homeInspectionQuote == null
                                                      ? (homeInspectionQuoteAsync
                                                                    ?.hasError ==
                                                                true
                                                            ? 'Chưa có báo giá kiểm định tại nhà. Bạn có thể chọn gói tại trung tâm kiểm định.'
                                                            : 'Đang tính khoảng cách và phí kiểm định tại nhà…')
                                                      : 'Khoảng cách: ${homeInspectionQuote.travelDistanceKm.toStringAsFixed(1)} km | Cước kỹ thuật viên 2 chiều: ${currencyFormatter.format(homeInspectionQuote.travelFeeRoundTrip)} | Phí KĐ: ${currencyFormatter.format(homeInspectionQuote.baseInspectionFee)}',
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    color: Color(0xFF374151),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),

                                // Option 2: AT_CENTER
                                InkWell(
                                  onTap: () => setState(
                                    () => _inspectionOrderType =
                                        InspectionOrderType.atCenter,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color:
                                          _inspectionOrderType ==
                                              InspectionOrderType.atCenter
                                          ? const Color(0xFFF0FDFA)
                                          : const Color(0xFFF9FAFB),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color:
                                            _inspectionOrderType ==
                                                InspectionOrderType.atCenter
                                            ? const Color(0xFF0D9488)
                                            : Colors.grey.shade300,
                                        width:
                                            _inspectionOrderType ==
                                                InspectionOrderType.atCenter
                                            ? 1.5
                                            : 1,
                                      ),
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Radio<InspectionOrderType>(
                                          value: InspectionOrderType.atCenter,
                                          groupValue: _inspectionOrderType,
                                          activeColor: const Color(0xFF0D9488),
                                          onChanged: (val) => setState(
                                            () => _inspectionOrderType = val!,
                                          ),
                                        ),
                                        const SizedBox(width: 4),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Expanded(
                                                    child: Wrap(
                                                      crossAxisAlignment:
                                                          WrapCrossAlignment
                                                              .center,
                                                      spacing: 6,
                                                      runSpacing: 4,
                                                      children: [
                                                        const Text(
                                                          'Vận Chuyển Kiểm Định Tại Trung Tâm Kiểm Định',
                                                          style: TextStyle(
                                                            fontWeight:
                                                                FontWeight.bold,
                                                            fontSize: 13,
                                                          ),
                                                        ),
                                                        Container(
                                                          padding:
                                                              const EdgeInsets.symmetric(
                                                                horizontal: 5,
                                                                vertical: 1,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            color: const Color(
                                                              0xFFFEF3C7,
                                                            ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  4,
                                                                ),
                                                          ),
                                                          child: const Text(
                                                            'Gửi Shipper',
                                                            style: TextStyle(
                                                              fontSize: 9,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color: Color(
                                                                0xFF92400E,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Text(
                                                    centerInspectionQuote ==
                                                            null
                                                        ? (centerInspectionQuoteAsync
                                                                      ?.hasError ==
                                                                  true
                                                              ? 'Chưa có giá'
                                                              : 'Đang báo giá…')
                                                        : currencyFormatter.format(
                                                            centerInspectionQuote
                                                                .atCenterTotalFee,
                                                          ),
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.bold,
                                                      fontSize: 13,
                                                      color: Color(0xFF0D9488),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Shipper lấy hàng từ Người bán chuyển về Trung tâm kiểm định SecondLife để soi kính hiển vi, test buồng nhiệt, pin & bo mạch chuyên sâu.',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: Colors.grey.shade700,
                                                  height: 1.3,
                                                ),
                                              ),
                                              if (_inspectionOrderType ==
                                                      InspectionOrderType
                                                          .atCenter &&
                                                  inspectionCentersAsync !=
                                                      null)
                                                inspectionCentersAsync.when(
                                                  data: (centers) {
                                                    if (centers.isEmpty)
                                                      return const SizedBox.shrink();
                                                    if (_selectedCenterId !=
                                                            null &&
                                                        _selectedCenterId !=
                                                            'AUTO' &&
                                                        !centers.any(
                                                          (c) =>
                                                              c.id ==
                                                              _selectedCenterId,
                                                        )) {
                                                      WidgetsBinding.instance
                                                          .addPostFrameCallback((
                                                            _,
                                                          ) {
                                                            if (mounted &&
                                                                centers
                                                                    .isNotEmpty) {
                                                              setState(
                                                                () =>
                                                                    _selectedCenterId =
                                                                        'AUTO',
                                                              );
                                                            }
                                                          });
                                                    }
                                                    return Container(
                                                      margin:
                                                          const EdgeInsets.only(
                                                            top: 8,
                                                          ),
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 10,
                                                            vertical: 6,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                        border: Border.all(
                                                          color: const Color(
                                                            0xFF0D9488,
                                                          ),
                                                        ),
                                                      ),
                                                      child: Column(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          const Text(
                                                            'Chọn Trung tâm kiểm định SecondLife tiếp nhận:',
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                              color: Color(
                                                                0xFF0F766E,
                                                              ),
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            height: 4,
                                                          ),
                                                          DropdownButtonHideUnderline(
                                                            child: DropdownButton<String>(
                                                              isExpanded: true,
                                                              isDense: true,
                                                              value:
                                                                  _selectedCenterId ??
                                                                  'AUTO',
                                                              items: [
                                                                const DropdownMenuItem(
                                                                  value: 'AUTO',
                                                                  child: Text(
                                                                    'Tự động (theo khu vực kho người bán)',
                                                                    style: TextStyle(
                                                                      fontSize:
                                                                          12,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                    ),
                                                                  ),
                                                                ),
                                                                ...centers.map(
                                                                  (
                                                                    c,
                                                                  ) => DropdownMenuItem(
                                                                    value: c.id,
                                                                    child: Text(
                                                                      '${c.displayName} • ${c.city ?? "Khu vực chưa rõ"}',
                                                                      style: const TextStyle(
                                                                        fontSize:
                                                                            12,
                                                                        fontWeight:
                                                                            FontWeight.w600,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ),
                                                              ],
                                                              onChanged: (val) {
                                                                if (val != null)
                                                                  setState(
                                                                    () =>
                                                                        _selectedCenterId =
                                                                            val,
                                                                  );
                                                              },
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                  },
                                                  loading: () =>
                                                      const SizedBox.shrink(),
                                                  error: (_, __) =>
                                                      const SizedBox.shrink(),
                                                ),
                                              const SizedBox(height: 6),
                                              Container(
                                                padding: const EdgeInsets.all(
                                                  8,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white,
                                                  borderRadius:
                                                      BorderRadius.circular(6),
                                                  border: Border.all(
                                                    color: const Color(
                                                      0xFFE5E7EB,
                                                    ),
                                                  ),
                                                ),
                                                child: Column(
                                                  children: [
                                                    Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .spaceBetween,
                                                      children: [
                                                        const Expanded(
                                                          child: Text(
                                                            '• Phí dịch vụ kiểm định:',
                                                            style: TextStyle(
                                                              fontSize: 10.5,
                                                              color: Color(
                                                                0xFF374151,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        Text(
                                                          centerInspectionQuote ==
                                                                  null
                                                              ? '—'
                                                              : currencyFormatter.format(
                                                                  centerInspectionQuote
                                                                      .baseInspectionFee,
                                                                ),
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 10.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .spaceBetween,
                                                      children: [
                                                        const Expanded(
                                                          child: Text(
                                                            '• Cước Lalamove giao trung tâm kiểm định:',
                                                            style: TextStyle(
                                                              fontSize: 10.5,
                                                              color: Color(
                                                                0xFF374151,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        Text(
                                                          centerInspectionQuote ==
                                                                  null
                                                              ? '—'
                                                              : currencyFormatter.format(
                                                                  centerInspectionQuote
                                                                      .shippingToCenterFee,
                                                                ),
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 10.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 3),
                                                    Row(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment
                                                              .spaceBetween,
                                                      children: [
                                                        const Expanded(
                                                          child: Text(
                                                            '• Quỹ dự phòng trả hàng:',
                                                            style: TextStyle(
                                                              fontSize: 10.5,
                                                              color: Color(
                                                                0xFF374151,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                        Text(
                                                          centerInspectionQuote ==
                                                                  null
                                                              ? '—'
                                                              : currencyFormatter.format(
                                                                  centerInspectionQuote
                                                                      .returnShippingReserveFee,
                                                                ),
                                                          style:
                                                              const TextStyle(
                                                                fontSize: 10.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                        ),
                                                      ],
                                                    ),
                                                    const SizedBox(height: 2),
                                                    const Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: Text(
                                                        '(Sàn hoàn trả 100% về ví người mua nếu kết quả ĐẠT)',
                                                        style: TextStyle(
                                                          fontSize: 9.5,
                                                          color: Color(
                                                            0xFF059669,
                                                          ),
                                                          fontStyle:
                                                              FontStyle.italic,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),

                                // Zin-Loss Consent Checkbox (MANDATORY)
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: _buyerConsentZin
                                        ? const Color(0xFFF0FDF4)
                                        : const Color(0xFFFFFBEB),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _buyerConsentZin
                                          ? const Color(0xFF86EFAC)
                                          : const Color(0xFFFDE68A),
                                      width: 1.2,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Checkbox(
                                            value: _buyerConsentZin,
                                            activeColor: const Color(
                                              0xFF16A34A,
                                            ),
                                            onChanged: (val) => setState(
                                              () => _buyerConsentZin =
                                                  val ?? false,
                                            ),
                                          ),
                                          Expanded(
                                            child: GestureDetector(
                                              onTap: () => setState(
                                                () => _buyerConsentZin =
                                                    !_buyerConsentZin,
                                              ),
                                              child: Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 10,
                                                ),
                                                child: RichText(
                                                  text: const TextSpan(
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: Colors.black87,
                                                      height: 1.4,
                                                    ),
                                                    children: [
                                                      TextSpan(
                                                        text:
                                                            'Tôi đồng ý cho phép Kỹ thuật viên bóc tách thiết bị ',
                                                        style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                        ),
                                                      ),
                                                      TextSpan(
                                                        text:
                                                            'để kiểm tra bo mạch bên trong (chấp nhận mất tem Zin gốc của máy nếu cần tháo mở). *Bắt buộc',
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          left: 48,
                                          right: 8,
                                          bottom: 4,
                                        ),
                                        child: Text(
                                          'Quá trình mở máy được kỹ thuật viên ghi hình cận cảnh từ lúc bóc tem đến khi dán tem niêm phong mới.',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.amber.shade900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),

                                // Note for technician
                                TextField(
                                  controller: _inspectionNoteCtrl,
                                  decoration: InputDecoration(
                                    labelText:
                                        'Ghi chú cho kỹ thuật viên kiểm định (tùy chọn)',
                                    labelStyle: const TextStyle(fontSize: 12),
                                    hintText:
                                        'VD: Nhờ kỹ thuật viên soi kỹ màn hình có ám ố không...',
                                    hintStyle: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade400,
                                    ),
                                    isDense: true,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),

                // Payment Breakdown Card
                if (product.isPaused)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFCBD5E1)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.pause_circle_outline_rounded,
                              color: Color(0xFF475569),
                              size: 20,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Sản phẩm đang tạm ngừng bán và không thể thanh toán.',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => context.pop(),
                          child: const Text('Quay lại sản phẩm'),
                        ),
                      ],
                    ),
                  )
                else if (!_requireInspection || product.isWithinInspectionCooldown)
                  Builder(
                    builder: (context) {
                      if (!address.isValid) {
                        return _buildAddressErrorBox(address);
                      }
                      final quoteState = quoteAsync;
                      if (quoteState == null) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          ),
                        );
                      }
                      return quoteState.when(
                        data: (quote) {
                          final total = quote.totalPayable > 0
                              ? quote.totalPayable
                              : (quote.productPrice + quote.shippingFee);
                          final hasEnoughBalance = walletBalance >= total;

                          final normalizedStatus = product.status.toUpperCase();
                          final isListingPurchasable =
                              normalizedStatus == 'ACTIVE' ||
                              (normalizedStatus == 'RESERVED' &&
                                  hasNegotiation);

                          return _buildStandardPaymentSection(
                            context: context,
                            quote: quote,
                            total: total,
                            hasEnoughBalance: hasEnoughBalance,
                            walletBalance: walletBalance,
                            currencyFormatter: currencyFormatter,
                            checkoutState: checkoutState,
                            effectiveNegId: effectiveNegId,
                            shippingQuoteParams: shippingQuoteParams,
                            isListingPurchasable: isListingPurchasable,
                          );
                        },
                        loading: () => const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        error: (error, _) => _buildQuoteErrorBox(
                          message: _friendlyQuoteError(error),
                          onRetry: () => ref.invalidate(
                            shippingQuoteProvider(shippingQuoteParams),
                          ),
                        ),
                      );
                    },
                  )
                else
                  Builder(
                    builder: (context) {
                      if (!address.isValid)
                        return _buildAddressErrorBox(address);
                      final quoteState = inspectionQuoteAsync;
                      if (quoteState == null) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return quoteState.when(
                        data: (inspQuote) {
                          return _buildInspectionRequestSection(
                            context: context,
                            inspQuote: inspQuote,
                            productPrice:
                                currentNeg?.offeredPrice ?? product.price,
                            currencyFormatter: currencyFormatter,
                            address: address,
                            effectiveNegId: effectiveNegId,
                          );
                        },
                        loading: () => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        // The inspection card above already shows a friendly
                        // error and retry action; avoid repeating raw details here.
                        error: (_, __) => const SizedBox.shrink(),
                      );
                    },
                  ),
              ],
            ),
          );
        },
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (e, _) => _buildCheckoutLoadErrorView(context, e),
      ),
    );
  }

  Widget _buildCheckoutLoadErrorView(BuildContext context, Object error) {
    final raw = error.toString();
    final lower = raw.toLowerCase();
    final isUnavailable =
        lower.contains('not available for purchase') ||
        lower.contains('already sold') ||
        lower.contains('reserved');
    final title = isUnavailable
        ? 'Sản phẩm không còn khả dụng'
        : 'Không thể tải thông tin đơn hàng';
    final message = isUnavailable
        ? 'Sản phẩm này đã được đặt mua hoặc không còn mở bán. Nếu bạn vừa thanh toán, hãy kiểm tra mục Đơn Mua.'
        : raw;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE2E8F0)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isUnavailable
                    ? Icons.inventory_2_outlined
                    : Icons.error_outline_rounded,
                size: 48,
                color: isUnavailable ? AppColors.primary : Colors.red.shade600,
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: Color(0xFF475569),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => context.go('/orders'),
                  child: const Text(
                    'Xem Đơn Mua',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => context.go('/home'),
                  child: const Text('Về Trang Chủ'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStandardPaymentSection({
    required BuildContext context,
    required ShippingQuoteModel quote,
    required double total,
    required bool hasEnoughBalance,
    required double walletBalance,
    required NumberFormat currencyFormatter,
    required CheckoutState checkoutState,
    required String? effectiveNegId,
    required ({String postId, String? negotiationId}) shippingQuoteParams,
    required bool isListingPurchasable,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFEEEEEE)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chi Tiết Thanh Toán',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Tiền sản phẩm',
                      style: TextStyle(fontSize: 13, color: Colors.black87),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    currencyFormatter.format(quote.productPrice),
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        const Text(
                          'Cước vận chuyển ',
                          style: TextStyle(fontSize: 13, color: Colors.black87),
                        ),
                        Flexible(
                          child: Text(
                            '(${formatCarrierLabel(quote.provider)})',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    currencyFormatter.format(quote.shippingFee),
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
              if ((quote.serviceType != null &&
                      quote.serviceType!.trim().isNotEmpty) ||
                  quote.expectedDeliveryTime != null ||
                  quote.expiresAt != null) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    children: [
                      if (quote.serviceType != null &&
                          quote.serviceType!.trim().isNotEmpty)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.local_shipping_outlined,
                              size: 14,
                              color: Color(0xFF475569),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Loại xe: ${formatVehicleTypeLabel(quote.serviceType)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF334155),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (quote.expectedDeliveryTime != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.schedule_outlined,
                              size: 14,
                              color: Color(0xFF475569),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Dự kiến giao: ${DateFormat('HH:mm dd/MM').format(quote.expectedDeliveryTime!.toLocal())}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ),
                          ],
                        ),
                      if (quote.expiresAt != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.timer_outlined,
                              size: 14,
                              color: Color(0xFFB45309),
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                'Hiệu lực báo giá đến ${DateFormat('HH:mm').format(quote.expiresAt!.toLocal())}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: Color(0xFFB45309),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Tổng thanh toán',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      currencyFormatter.format(total),
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Buyer Trust & Anti-Spam Status Banner (1:1 parity with Web FE)
        Builder(
          builder: (context) {
            final trustStatus = ref.watch(buyerTrustStatusProvider).asData?.value;
            if (trustStatus != null &&
                trustStatus.isVietQrBlocked &&
                _selectedPaymentMethod == 'BANK_TRANSFER') {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted && _selectedPaymentMethod == 'BANK_TRANSFER') {
                  setState(() => _selectedPaymentMethod = 'WALLET');
                }
              });
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (trustStatus != null) ...[
                  BuyerTrustStatusBanner(status: trustStatus),
                  const SizedBox(height: 12),
                ],
                _buildPaymentMethodPicker(
                  walletBalance: walletBalance,
                  requiredAmount: total,
                  hasEnoughBalance: hasEnoughBalance,
                  currencyFormatter: currencyFormatter,
                  trustStatus: trustStatus,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),

        if (checkoutState.errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              checkoutState.errorMessage!,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
          ),

        // Standard Submit Button — hide if order already placed or listing no longer available
        if (checkoutState.successOrderId != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(Icons.check_circle, color: Color(0xFF059669), size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Đơn hàng đã được đặt thành công!',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF065F46),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => context.go('/orders'),
                  child: const Text(
                    'Xem Đơn Mua',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          )
        else if (!isListingPurchasable)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Row(
                  children: [
                    Icon(Icons.info_outline, color: Color(0xFFB91C1C), size: 20),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Sản phẩm hiện không còn khả dụng để đặt mua.',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF991B1B),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => context.go('/orders'),
                  child: const Text('Xem Đơn Mua'),
                ),
              ],
            ),
          )
        else
        SizedBox(
          width: double.infinity,
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed:
                (checkoutState.isSubmitting ||
                    (_selectedPaymentMethod == 'WALLET' && !hasEnoughBalance))
                ? null
                : () async {
                    if (quote.expiresAt != null &&
                        DateTime.now().isAfter(quote.expiresAt!.toLocal())) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Báo giá vận chuyển đã hết hạn. Đang tải lại báo giá mới...',
                          ),
                          backgroundColor: Color(0xFFB45309),
                        ),
                      );
                      ref.invalidate(
                        shippingQuoteProvider(shippingQuoteParams),
                      );
                      return;
                    }

                    final isWallet = _selectedPaymentMethod == 'WALLET';
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Xác nhận đặt hàng'),
                        content: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isWallet
                                    ? 'Hệ thống sẽ khấu trừ ${currencyFormatter.format(total)} từ Ví SecondLife của bạn và giữ an toàn trong Escrow.'
                                    : 'Bạn sẽ tạo đơn hàng với tổng thanh toán ${currencyFormatter.format(total)} qua chuyển khoản VietQR.',
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '• Tiền sản phẩm: ${currencyFormatter.format(quote.productPrice)}\n'
                                '• Phí vận chuyển: ${currencyFormatter.format(quote.shippingFee)}\n'
                                '• Tổng thanh toán: ${currencyFormatter.format(total)}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ],
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Quay lại'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                            ),
                            onPressed: () => Navigator.pop(ctx, true),
                            child: Text(
                              isWallet ? 'Thanh toán & Đặt hàng' : 'Tạo đơn VietQR',
                            ),
                          ),
                        ],
                      ),
                    );
                    if (confirmed != true || !context.mounted) return;

                    final orderId = await ref
                        .read(checkoutNotifierProvider.notifier)
                        .submitOrder(
                          postId: widget.postId,
                          shippingQuoteId: quote.quoteId,
                          negotiationId: effectiveNegId,
                          paymentMethod: _selectedPaymentMethod,
                        );

                    if (orderId != null && context.mounted) {
                      if (_selectedPaymentMethod == 'BANK_TRANSFER') {
                        context.pushReplacement(
                          '/order-bank-transfer/$orderId',
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Đặt hàng thành công! Tiền thanh toán đã được giữ an toàn trong Escrow.',
                            ),
                            backgroundColor: Color(0xFF059669),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                        context.go('/orders');
                      }
                    }
                  },
            child: checkoutState.isSubmitting
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(
                    _selectedPaymentMethod == 'BANK_TRANSFER'
                        ? 'Tiếp Tục Quét VietQR (${currencyFormatter.format(total)})'
                        : 'Xác Nhận Đặt Hàng (${currencyFormatter.format(total)})',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildInspectionRequestSection({
    required BuildContext context,
    required InspectionQuoteModel inspQuote,
    required double productPrice,
    required NumberFormat currencyFormatter,
    required DeliveryAddressModel address,
    String? effectiveNegId,
  }) {
    final quoteIsValid = _inspectionOrderType == InspectionOrderType.atHome
        ? inspQuote.isQuoteValidForAtHome
        : inspQuote.isQuoteValidForAtCenter;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Two-Step Escrow Explanation Card
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFFF0FDFA),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF99F6E4)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: const [
                  Icon(
                    Icons.shield_outlined,
                    color: Color(0xFF0F766E),
                    size: 18,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Quy Trình Kiểm Định & Ký Quỹ',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildStepItem(
                '1',
                'Gửi yêu cầu và chờ Người bán phản hồi. Chưa cần thanh toán phí ở bước này.',
              ),
              const SizedBox(height: 4),
              _buildStepItem(
                '2',
                _inspectionOrderType == InspectionOrderType.atCenter
                    ? 'Sau khi hai bên thống nhất và ký quỹ, shipper chuyển hàng đến Trung tâm kiểm định SecondLife để kiểm định.'
                    : 'Sau khi hai bên thống nhất và ký quỹ, kỹ thuật viên đến kiểm định, quay video bằng chứng và dán tem niêm phong.',
              ),
              const SizedBox(height: 4),
              _buildStepItem(
                '3',
                'Sau khi kiểm định ĐẠT: Bạn thanh toán nốt tiền mua hàng (${currencyFormatter.format(productPrice)}) trong 6h.',
              ),
              const SizedBox(height: 4),
              _buildStepItem(
                '4',
                'Nếu KHÔNG ĐẠT: Giao dịch hủy, bảo vệ 100% tiền mua hàng của bạn.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Inspection Deposit Summary Card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFEEEEEE)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Chi Phí Kiểm Định Dự Kiến',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Tổng chi phí gói kiểm định',
                      style: TextStyle(fontSize: 13, color: Colors.black87),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    quoteIsValid
                        ? currencyFormatter.format(
                            inspQuote.getTotalFee(_inspectionOrderType),
                          )
                        : 'Chưa có báo giá',
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Phí kiểm định cần thanh toán lúc này',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    '0 đ',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: Color(0xFF0D9488),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFFDE68A)),
          ),
          child: const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.info_outline, size: 16, color: Color(0xFFB45309)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Bạn sẽ chọn phương án chia phí trong chat để gửi Người bán. Chưa thu phí ở bước này; chỉ ký quỹ sau khi Người bán phản hồi và hai bên thống nhất.',
                  style: TextStyle(fontSize: 11.5, color: Color(0xFF78350F)),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        if (!quoteIsValid) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFFECACA)),
            ),
            child: const Text(
              'Chưa nhận được báo giá hợp lệ từ máy chủ. Hãy tải lại báo giá trước khi gửi yêu cầu kiểm định.',
              style: TextStyle(fontSize: 12, color: Color(0xFF991B1B)),
            ),
          ),
          const SizedBox(height: 12),
        ],

        // Submit Button for Inspection
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: 52,
            minWidth: double.infinity,
          ),
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: quoteIsValid
                ? () async {
                    if (!_buyerConsentZin) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Vui lòng tích chọn đồng ý điều khoản tháo máy để kiểm định bo mạch!',
                          ),
                          backgroundColor: Color(0xFFB45309),
                        ),
                      );
                      return;
                    }

                    final inspectionCenterId =
                        _inspectionOrderType == InspectionOrderType.atCenter
                        ? (_selectedCenterId == null ||
                                  _selectedCenterId == 'AUTO'
                              ? inspQuote.centerId
                              : _selectedCenterId)
                        : null;
                    final availableCenters = ref
                        .read(inspectionCentersProvider(widget.postId))
                        .asData
                        ?.value;
                    final selectedCenterName = inspectionCenterId == null
                        ? null
                        : availableCenters
                              ?.where(
                                (center) => center.id == inspectionCenterId,
                              )
                              .firstOrNull
                              ?.name;
                    final req = InspectionBuyRequestModel(
                      postId: widget.postId,
                      orderType: _inspectionOrderType,
                      feePayer: InspectionFeePayer.split5050,
                      buyerConsentZin: _buyerConsentZin,
                      buyerDeliveryAddress: address,
                      note: _inspectionNoteCtrl.text.trim().isEmpty
                          ? null
                          : _inspectionNoteCtrl.text.trim(),
                      negotiationId: effectiveNegId,
                      inspectionCenterId: inspectionCenterId,
                      expectedFeeProposalId: inspQuote.expectedFeeProposalId,
                      expectedChecklistTemplateId:
                          inspQuote.expectedChecklistTemplateId,
                      inspectionShippingQuoteId:
                          inspQuote.inspectionShippingQuoteId,
                    );

                    context.push(
                      '/chat?postId=${Uri.encodeComponent(widget.postId)}',
                      extra: InspectionProposalDraft(
                        request: req,
                        quote: inspQuote,
                        centerName: selectedCenterName,
                      ),
                    );
                  }
                : null,
            child: Text(
              quoteIsValid
                  ? 'Sang Chat Gửi Đề Xuất Kiểm Định'
                  : 'Chưa thể gửi khi thiếu báo giá',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildStepItem(String number, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 18,
          height: 18,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: Color(0xFF0D9488),
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 11.5,
              color: Color(0xFF134E4A),
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPaymentMethodPicker({
    required double walletBalance,
    required double requiredAmount,
    required bool hasEnoughBalance,
    required NumberFormat currencyFormatter,
    BuyerTrustStatusModel? trustStatus,
  }) {
    final isVietQrBlocked = trustStatus?.isVietQrBlocked ?? false;
    final vietQrBlockReason = trustStatus?.vietQrBlockReason ?? '';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEEEEEE)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Phương Thức Thanh Toán',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 12),

          // Direct Bank Transfer via SePay
          Opacity(
            opacity: isVietQrBlocked ? 0.65 : 1.0,
            child: InkWell(
              onTap: isVietQrBlocked
                  ? null
                  : () {
                      ref.read(checkoutNotifierProvider.notifier).clearError();
                      setState(() => _selectedPaymentMethod = 'BANK_TRANSFER');
                    },
              borderRadius: BorderRadius.circular(10),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isVietQrBlocked
                      ? const Color(0xFFF1F5F9)
                      : _selectedPaymentMethod == 'BANK_TRANSFER'
                          ? AppColors.primary.withValues(alpha: 0.05)
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: !isVietQrBlocked &&
                            _selectedPaymentMethod == 'BANK_TRANSFER'
                        ? AppColors.primary
                        : Colors.grey.shade300,
                    width: !isVietQrBlocked &&
                            _selectedPaymentMethod == 'BANK_TRANSFER'
                        ? 1.5
                        : 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Radio<String>(
                      value: 'BANK_TRANSFER',
                      groupValue: _selectedPaymentMethod,
                      activeColor: AppColors.primary,
                      onChanged: isVietQrBlocked
                          ? null
                          : (val) {
                              ref
                                  .read(checkoutNotifierProvider.notifier)
                                  .clearError();
                              setState(() => _selectedPaymentMethod = val!);
                            },
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.qr_code_2_rounded,
                                    color: isVietQrBlocked
                                        ? Colors.grey
                                        : AppColors.primary,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 5),
                                  const Text(
                                    'Chuyển khoản VietQR',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: isVietQrBlocked
                                      ? const Color(0xFFFFE4E6)
                                      : const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isVietQrBlocked
                                      ? 'Tạm khóa'
                                      : 'Tự động 24/7',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: isVietQrBlocked
                                        ? const Color(0xFF9F1239)
                                        : const Color(0xFF92400E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isVietQrBlocked
                                ? vietQrBlockReason
                                : 'Quét mã QR qua app ngân hàng, hệ thống tự động xác thực trong 15-30 giây.',
                            style: TextStyle(
                              fontSize: 11,
                              color: isVietQrBlocked
                                  ? const Color(0xFFBE123C)
                                  : Colors.grey,
                              height: 1.3,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),

          // SecondLife Escrow Wallet
          InkWell(
            onTap: () {
              ref.read(checkoutNotifierProvider.notifier).clearError();
              setState(() => _selectedPaymentMethod = 'WALLET');
            },
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _selectedPaymentMethod == 'WALLET'
                    ? AppColors.primary.withValues(alpha: 0.05)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _selectedPaymentMethod == 'WALLET'
                      ? AppColors.primary
                      : Colors.grey.shade300,
                  width: _selectedPaymentMethod == 'WALLET' ? 1.5 : 1,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Radio<String>(
                    value: 'WALLET',
                    groupValue: _selectedPaymentMethod,
                    activeColor: AppColors.primary,
                    onChanged: (val) {
                      ref.read(checkoutNotifierProvider.notifier).clearError();
                      setState(() => _selectedPaymentMethod = val!);
                    },
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.account_balance_wallet_outlined,
                              color: AppColors.primary,
                              size: 18,
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Ví SecondLife',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              currencyFormatter.format(walletBalance),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: hasEnoughBalance
                                    ? Colors.green.shade700
                                    : Colors.red.shade700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        if (!hasEnoughBalance) ...[
                          Text(
                            'Số dư không đủ (thiếu ${currencyFormatter.format(requiredAmount - walletBalance)}). Vui lòng nạp thêm hoặc chọn VietQR.',
                            style: const TextStyle(
                              fontSize: 11,
                              color: Colors.red,
                            ),
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              icon: const Icon(
                                Icons.add_card,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              label: const Text(
                                'Nạp tiền vào ví',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.primary,
                                ),
                              ),
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                  color: AppColors.primary,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                visualDensity: VisualDensity.compact,
                              ),
                              onPressed: () =>
                                  showVietQrDepositSheet(context, ref),
                            ),
                          ),
                        ] else ...[
                          const Text(
                            'Thanh toán tức thì từ số dư ví có sẵn.',
                            style: TextStyle(fontSize: 11, color: Colors.grey),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddressErrorBox(DeliveryAddressModel address) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: address.isValid
            ? const Color(0xFFFFF1F2)
            : const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: address.isValid
              ? const Color(0xFFFECDD3)
              : const Color(0xFFFDE68A),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                address.isValid
                    ? Icons.location_off_outlined
                    : Icons.location_searching,
                color: address.isValid
                    ? const Color(0xFFE11D48)
                    : const Color(0xFFB45309),
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  address.isValid
                      ? 'Ngoài phạm vi giao hàng của Lalamove'
                      : 'Chọn địa chỉ nhận hàng',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: address.isValid
                        ? const Color(0xFFBE123C)
                        : const Color(0xFF92400E),
                    fontSize: 14,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            address.isValid
                ? 'Địa chỉ nhận hàng (${address.address}) hiện ngoài phạm vi giao hàng hoặc quá xa người bán. Lalamove hỗ trợ giao hàng nội vùng Hà Nội và TP. Hồ Chí Minh.'
                : 'Chọn vị trí nhận hàng trên bản đồ hoặc tìm địa chỉ để hệ thống báo giá vận chuyển và kiểm định chính xác.',
            style: TextStyle(
              fontSize: 12,
              color: address.isValid
                  ? const Color(0xFF881337)
                  : const Color(0xFF78350F),
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(vertical: 10),
              ),
              icon: const Icon(Icons.my_location_rounded, size: 16),
              label: const Text(
                'Cập nhật địa chỉ nhận hàng',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              onPressed: () => _openDeliveryAddressPicker(context, address),
            ),
          ),
        ],
      ),
    );
  }

  String _friendlyQuoteError(Object? error, {bool isInspection = false}) {
    final message = error is AppException ? error.message : error?.toString();
    final statusCode = error is AppException ? error.statusCode : null;
    final raw = (message ?? '').toLowerCase();
    if (statusCode == 409) {
      if (isInspection &&
          raw.contains(
            'trung tâm đã chọn không khả dụng trong khu vực kho người bán',
          )) {
        return 'Trung tâm này không phục vụ khu vực kho người bán. Hãy chọn “Tự động” hoặc chọn trung tâm khác.';
      }
      if (isInspection &&
          raw.contains('chưa có trung tâm kiểm định đang hoạt động')) {
        return 'Hiện chưa có trung tâm kiểm định phục vụ khu vực kho người bán. Vui lòng thử lại sau hoặc liên hệ hỗ trợ.';
      }
      if (isInspection &&
          message != null &&
          message.trim().isNotEmpty &&
          (raw.contains('60') ||
              raw.contains('bảo chứng') ||
              raw.contains('cooldown') ||
              raw.contains('đã kiểm định') ||
              raw.contains('kiểm định lại'))) {
        return message.trim();
      }
      return isInspection
          ? 'Báo giá kiểm định vừa thay đổi hoặc hết hạn. Hãy tải lại báo giá trước khi tiếp tục.'
          : 'Báo giá vận chuyển vừa hết hạn. Hãy tải lại báo giá trước khi đặt hàng.';
    }
    if ((statusCode != null && statusCode >= 500) ||
        raw.contains('ngrok') ||
        raw.contains('localhost:') ||
        raw.contains('upstream web service') ||
        raw.contains('err_ngrok')) {
      return isInspection
          ? 'Dịch vụ báo giá kiểm định hoặc vận chuyển đang tạm gián đoạn. Vui lòng thử lại sau ít phút.'
          : 'Dịch vụ báo giá vận chuyển đang tạm gián đoạn. Vui lòng thử lại sau ít phút.';
    }
    if (message != null && message.isNotEmpty) return message;
    return isInspection
        ? 'Chưa thể tải báo giá kiểm định. Vui lòng kiểm tra kết nối và thử lại.'
        : 'Chưa thể tải báo giá vận chuyển. Vui lòng kiểm tra kết nối và thử lại.';
  }

  Widget _buildQuoteErrorBox({
    required String message,
    required VoidCallback onRetry,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.info_outline_rounded, color: Color(0xFFB45309)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Chưa thể tải báo giá',
                  style: TextStyle(
                    color: Color(0xFF78350F),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: const TextStyle(color: Color(0xFF92400E), fontSize: 12),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Thử lại'),
            ),
          ),
        ],
      ),
    );
  }
}
