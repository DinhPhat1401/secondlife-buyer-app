import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../marketplace/presentation/marketplace_providers.dart';
import '../../../wallet/presentation/widgets/vietqr_deposit_sheet.dart';
import '../../../wallet/presentation/wallet_providers.dart';
import '../../domain/checkout_models.dart';
import '../checkout_providers.dart';
import '../../../negotiations/presentation/negotiation_providers.dart';
import '../../../inspection/domain/inspection_models.dart';
import '../../../inspection/presentation/inspection_providers.dart';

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
  InspectionFeePayer _inspectionFeePayer = InspectionFeePayer.split5050;
  bool _buyerConsentZin = false;
  final TextEditingController _inspectionNoteCtrl = TextEditingController();
  String? _selectedCenterId;

  String _selectedPaymentMethod = 'WALLET'; // 'WALLET' hoặc 'BANK_TRANSFER'

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(buyerNegotiationsNotifierProvider.notifier).fetchNegotiations();
    });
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
      ref.read(selectedDeliveryAddressProvider.notifier).setAddress(selected);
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

    final quoteAsync = ref.watch(
      shippingQuoteProvider((
        postId: widget.postId,
        negotiationId: effectiveNegId,
      )),
    );
    final inspectionCentersAsync = _requireInspection
        ? ref.watch(inspectionCentersProvider)
        : null;
    final inspectionQuoteParams = (
      postId: widget.postId,
      address: address,
      orderType: _inspectionOrderType,
      inspectionCenterId: _selectedCenterId,
      negotiationId: effectiveNegId,
    );
    final inspectionQuoteAsync = _requireInspection
        ? ref.watch(inspectionQuoteProvider(inspectionQuoteParams))
        : null;

    final walletState = ref.watch(sellerWalletNotifierProvider);
    final walletBalance = walletState.wallet?.balance ?? 0.0;
    final checkoutState = ref.watch(checkoutNotifierProvider);
    final inspectionSubState = ref.watch(inspectionSubmissionNotifierProvider);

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
                          const Text(
                            'Địa chỉ nhận hàng',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () =>
                                _openDeliveryAddressPicker(context, address),
                            child: Text(
                              address.isValid ? 'Thay đổi' : 'Chọn địa chỉ',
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

                // Inspection Service Section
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
                                    const Text(
                                      'Kiểm Định Kỹ Thuật',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14,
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
                                        borderRadius: BorderRadius.circular(4),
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
                                  'Hỗ trợ 2 gói: KTV kiểm định tận nhà hoặc Vận chuyển kiểm định tại Hub',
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
                            if (inspQuote == null) {
                              final isLoading =
                                  inspectionQuoteAsync?.isLoading ?? false;
                              final error = inspectionQuoteAsync?.error;
                              return Container(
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
                                    if (isLoading)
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
                                        isLoading
                                            ? 'Đang tải báo giá kiểm định từ máy chủ…'
                                            : 'Không thể tải báo giá kiểm định${error == null ? '.' : ': $error'} Không áp dụng phí ước tính.',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                    ),
                                    if (!isLoading)
                                      TextButton(
                                        onPressed: () => ref.invalidate(
                                          inspectionQuoteProvider(
                                            inspectionQuoteParams,
                                          ),
                                        ),
                                        child: const Text('Thử lại'),
                                      ),
                                  ],
                                ),
                              );
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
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
                                                          'KTV Đến Tận Nhà Người Bán',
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
                                                    currencyFormatter.format(
                                                      inspQuote.atHomeTotalFee,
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
                                                  'Khoảng cách: ${inspQuote.travelDistanceKm.toStringAsFixed(1)} km | Cước KTV 2 chiều: ${currencyFormatter.format(inspQuote.travelFeeRoundTrip)} | Phí KĐ: ${currencyFormatter.format(inspQuote.baseInspectionFee)}',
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
                                                          'Vận Chuyển Kiểm Định Tại Hub',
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
                                                    currencyFormatter.format(
                                                      inspQuote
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
                                                'Shipper lấy hàng từ Người bán chuyển về Trung tâm SecondLife Hub để soi kính hiển vi, test buồng nhiệt, pin & bo mạch chuyên sâu.',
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
                                                    if (_selectedCenterId ==
                                                            null ||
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
                                                                () => _selectedCenterId =
                                                                    centers
                                                                        .first
                                                                        .id,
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
                                                            'Chọn Hub SecondLife tiếp nhận:',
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
                                                                  centers
                                                                      .first
                                                                      .id,
                                                              items: centers
                                                                  .map(
                                                                    (
                                                                      c,
                                                                    ) => DropdownMenuItem(
                                                                      value:
                                                                          c.id,
                                                                      child: Text(
                                                                        '${c.name} (${c.city ?? "TP.HCM"})',
                                                                        style: const TextStyle(
                                                                          fontSize:
                                                                              12,
                                                                          fontWeight:
                                                                              FontWeight.w600,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  )
                                                                  .toList(),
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
                                                        const Text(
                                                          '• Phí dịch vụ kiểm định:',
                                                          style: TextStyle(
                                                            fontSize: 10.5,
                                                            color: Color(
                                                              0xFF374151,
                                                            ),
                                                          ),
                                                        ),
                                                        Text(
                                                          currencyFormatter.format(
                                                            inspQuote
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
                                                        const Text(
                                                          '• Cước Lalamove giao Hub:',
                                                          style: TextStyle(
                                                            fontSize: 10.5,
                                                            color: Color(
                                                              0xFF374151,
                                                            ),
                                                          ),
                                                        ),
                                                        Text(
                                                          currencyFormatter.format(
                                                            inspQuote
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
                                                          currencyFormatter.format(
                                                            inspQuote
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

                                // Cost Split Selection
                                const Text(
                                  '2. Chọn Tỉ Lệ Phân Chia Chi Phí:',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 8),

                                Column(
                                  children: [
                                    _buildFeeSplitOption(
                                      type: InspectionFeePayer.split5050,
                                      title: 'Chia đôi 50/50 (Khuyên dùng)',
                                      description:
                                          'Bạn và Người bán mỗi bên cọc 50%. Công bằng & đôi bên cùng có trách nhiệm.',
                                      badgeText: 'Đề xuất',
                                      shareAmount: inspQuote.getBuyerShare(
                                        _inspectionOrderType,
                                        InspectionFeePayer.split5050,
                                      ),
                                      formatter: currencyFormatter,
                                    ),
                                    const SizedBox(height: 6),
                                    _buildFeeSplitOption(
                                      type: InspectionFeePayer.buyerPays,
                                      title: 'Tôi chịu 100% chi phí',
                                      description:
                                          'Bạn chi trả toàn bộ phí kiểm định để được ưu tiên xử lý ngay.',
                                      shareAmount: inspQuote.getBuyerShare(
                                        _inspectionOrderType,
                                        InspectionFeePayer.buyerPays,
                                      ),
                                      formatter: currencyFormatter,
                                    ),
                                    const SizedBox(height: 6),
                                    _buildFeeSplitOption(
                                      type: InspectionFeePayer.sellerPays,
                                      title: 'Người bán chịu 100% chi phí',
                                      description:
                                          'Bạn không cần cọc tiền kiểm định (0đ). Đơn chờ Người bán xác nhận đồng ý.',
                                      shareAmount: 0.0,
                                      formatter: currencyFormatter,
                                    ),
                                  ],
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
                                          'Quá trình mở máy được KTV ghi hình cận cảnh từ lúc bóc tem đến khi dán tem niêm phong mới.',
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
                                        'Ghi chú cho KTV kiểm định (tùy chọn)',
                                    labelStyle: const TextStyle(fontSize: 12),
                                    hintText:
                                        'VD: Nhờ KTV soi kỹ màn hình có ám ố không...',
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
                if (!_requireInspection)
                  quoteAsync.when(
                    data: (quote) {
                      final total = quote.productPrice + quote.shippingFee;
                      final hasEnoughBalance = walletBalance >= total;

                      return _buildStandardPaymentSection(
                        context: context,
                        quote: quote,
                        total: total,
                        hasEnoughBalance: hasEnoughBalance,
                        walletBalance: walletBalance,
                        currencyFormatter: currencyFormatter,
                        checkoutState: checkoutState,
                        effectiveNegId: effectiveNegId,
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
                    error: (e, _) => _buildAddressErrorBox(address),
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
                          final buyerDeposit = inspQuote.getBuyerShare(
                            _inspectionOrderType,
                            _inspectionFeePayer,
                          );
                          final hasEnoughBalance =
                              walletBalance >= buyerDeposit;
                          return _buildInspectionPaymentSection(
                            context: context,
                            inspQuote: inspQuote,
                            buyerDeposit: buyerDeposit,
                            productPrice: product.price,
                            hasEnoughBalance: hasEnoughBalance,
                            walletBalance: walletBalance,
                            currencyFormatter: currencyFormatter,
                            inspectionSubState: inspectionSubState,
                            address: address,
                            effectiveNegId: effectiveNegId,
                          );
                        },
                        loading: () => const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                        error: (error, _) => Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Chưa thể báo giá kiểm định: $error',
                              style: const TextStyle(
                                color: Colors.red,
                                fontSize: 12,
                              ),
                            ),
                            TextButton.icon(
                              onPressed: () => ref.invalidate(
                                inspectionQuoteProvider(inspectionQuoteParams),
                              ),
                              icon: const Icon(Icons.refresh),
                              label: const Text('Thử báo giá lại'),
                            ),
                          ],
                        ),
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
        error: (e, _) => Center(child: Text('Lỗi: $e')),
      ),
    );
  }

  Widget _buildFeeSplitOption({
    required InspectionFeePayer type,
    required String title,
    required String description,
    String? badgeText,
    required double shareAmount,
    required NumberFormat formatter,
  }) {
    final isSelected = _inspectionFeePayer == type;
    return InkWell(
      onTap: () => setState(() => _inspectionFeePayer = type),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFF0FDFA) : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? const Color(0xFF0D9488) : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Radio<InspectionFeePayer>(
              value: type,
              groupValue: _inspectionFeePayer,
              activeColor: const Color(0xFF0D9488),
              onChanged: (val) => setState(() => _inspectionFeePayer = val!),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 2,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                      if (badgeText != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFCCFBF1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            badgeText,
                            style: const TextStyle(
                              color: Color(0xFF0F766E),
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    description,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatter.format(shareAmount),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
                color: isSelected ? const Color(0xFF0D9488) : Colors.black87,
              ),
            ),
          ],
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
                  const Text(
                    'Tiền sản phẩm',
                    style: TextStyle(fontSize: 13, color: Colors.black87),
                  ),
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
                  Row(
                    children: [
                      const Text(
                        'Cước vận chuyển ',
                        style: TextStyle(fontSize: 13, color: Colors.black87),
                      ),
                      Text(
                        '(${quote.provider})',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    currencyFormatter.format(quote.shippingFee),
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Tổng thanh toán',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  Text(
                    currencyFormatter.format(total),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Payment Methods Card
        _buildPaymentMethodPicker(
          walletBalance: walletBalance,
          requiredAmount: total,
          hasEnoughBalance: hasEnoughBalance,
          currencyFormatter: currencyFormatter,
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

        // Standard Submit Button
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
                        context.push('/order-bank-transfer/$orderId');
                      } else {
                        showDialog(
                          context: context,
                          barrierDismissible: false,
                          builder: (_) => AlertDialog(
                            title: const Row(
                              children: [
                                Icon(Icons.check_circle, color: Colors.green),
                                SizedBox(width: 8),
                                Expanded(child: Text('Đặt Hàng Thành Công!')),
                              ],
                            ),
                            content: const Text(
                              'Đơn hàng của bạn đã được ghi nhận. Tiền thanh toán được giữ an toàn trong Escrow và sẽ chỉ chuyển cho người bán khi bạn xác nhận nhận hàng.',
                            ),
                            actions: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                ),
                                onPressed: () {
                                  Navigator.pop(context);
                                  context.go('/orders');
                                },
                                child: const Text(
                                  'Xem Đơn Mua',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                    }
                  },
            child: checkoutState.isSubmitting
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(
                    _selectedPaymentMethod == 'BANK_TRANSFER'
                        ? 'Tiếp Tục Quét VietQR (${currencyFormatter.format(total)})'
                        : 'Xác Nhận Đặt Hàng (${currencyFormatter.format(total)})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 30),
      ],
    );
  }

  Widget _buildInspectionPaymentSection({
    required BuildContext context,
    required InspectionQuoteModel inspQuote,
    required double buyerDeposit,
    required double productPrice,
    required bool hasEnoughBalance,
    required double walletBalance,
    required NumberFormat currencyFormatter,
    required InspectionSubmissionState inspectionSubState,
    required DeliveryAddressModel address,
    String? effectiveNegId,
  }) {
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
                  Text(
                    'Quy Trình Kiểm Định & Ký Quỹ 2 Bước',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Color(0xFF0F766E),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildStepItem(
                '1',
                'Ký quỹ phí kiểm định: ${currencyFormatter.format(buyerDeposit)} (Hạn 6h sau khi gửi).',
              ),
              const SizedBox(height: 4),
              _buildStepItem(
                '2',
                _inspectionOrderType == InspectionOrderType.atCenter
                    ? 'Shipper lấy hàng chuyển về Hub SecondLife, kiểm tra bo mạch & linh kiện chuyên sâu.'
                    : 'KTV SecondLife đến kiểm định, quay video bằng chứng & dán tem niêm phong.',
              ),
              const SizedBox(height: 4),
              _buildStepItem(
                '3',
                'Nếu ĐẠT: Bạn thanh toán nốt tiền mua hàng (${currencyFormatter.format(productPrice)}) trong 6h.',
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
                'Khoản Cần Ký Quỹ Ngay',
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
                    currencyFormatter.format(
                      inspQuote.getTotalFee(_inspectionOrderType),
                    ),
                    style: const TextStyle(fontSize: 13),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Tỉ lệ bạn chịu (${_inspectionFeePayer.label})',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    currencyFormatter.format(buyerDeposit),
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
                      'Tiền cọc KĐ cần nộp ngay',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    currencyFormatter.format(buyerDeposit),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      color: Color(0xFF0D9488),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Payment Method Picker (only if deposit > 0)
        if (buyerDeposit > 0) ...[
          _buildPaymentMethodPicker(
            walletBalance: walletBalance,
            requiredAmount: buyerDeposit,
            hasEnoughBalance: hasEnoughBalance,
            currencyFormatter: currencyFormatter,
          ),
          const SizedBox(height: 24),
        ] else ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF3F4F6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Row(
              children: [
                Icon(Icons.info_outline, size: 16, color: Colors.black54),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Bạn chọn Người bán chịu 100% phí kiểm định. Bạn không cần thanh toán gì lúc này. Đơn kiểm định sẽ được gửi để Người bán phê duyệt & ký quỹ.',
                    style: TextStyle(fontSize: 11.5, color: Colors.black87),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
        ],

        if (inspectionSubState.errorMessage != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              inspectionSubState.errorMessage!,
              style: const TextStyle(color: Colors.red, fontSize: 13),
            ),
          ),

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
            onPressed:
                (inspectionSubState.isSubmitting ||
                    (buyerDeposit > 0 &&
                        _selectedPaymentMethod == 'WALLET' &&
                        !hasEnoughBalance))
                ? null
                : () async {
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

                    final req = InspectionBuyRequestModel(
                      postId: widget.postId,
                      orderType: _inspectionOrderType,
                      feePayer: _inspectionFeePayer,
                      buyerConsentZin: _buyerConsentZin,
                      buyerDeliveryAddress: address,
                      note: _inspectionNoteCtrl.text.trim().isEmpty
                          ? null
                          : _inspectionNoteCtrl.text.trim(),
                      negotiationId: effectiveNegId,
                      inspectionCenterId:
                          _inspectionOrderType == InspectionOrderType.atCenter
                          ? (_selectedCenterId ?? inspQuote.centerId)
                          : null,
                      expectedFeeProposalId: inspQuote.expectedFeeProposalId,
                      expectedChecklistTemplateId:
                          inspQuote.expectedChecklistTemplateId,
                      inspectionShippingQuoteId:
                          inspQuote.inspectionShippingQuoteId,
                    );

                    final createdOrder = await ref
                        .read(inspectionSubmissionNotifierProvider.notifier)
                        .submitInspection(req);

                    if (createdOrder != null && context.mounted) {
                      // If buyer needs to pay deposit and selected wallet
                      if (buyerDeposit > 0 &&
                          _selectedPaymentMethod == 'WALLET') {
                        final paid = await ref
                            .read(inspectionSubmissionNotifierProvider.notifier)
                            .payInspectionFee(createdOrder.id);

                        if (context.mounted) {
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (_) => AlertDialog(
                              title: const Row(
                                children: [
                                  Icon(
                                    Icons.check_circle,
                                    color: Color(0xFF0D9488),
                                  ),
                                  SizedBox(width: 8),
                                  Expanded(child: Text('Ký Quỹ Thành Công!')),
                                ],
                              ),
                              content: Text(
                                paid
                                    ? 'Đã gửi yêu cầu kiểm định và trừ ${currencyFormatter.format(buyerDeposit)} tiền cọc từ Ví SecondLife.\n\nKỹ thuật viên sẽ sớm liên hệ Người bán để thực hiện kiểm định.'
                                    : 'Đã gửi yêu cầu kiểm định #${createdOrder.id.substring(0, 8)}. Vui lòng thanh toán tiền cọc trong vòng 6 giờ tại mục Đơn Kiểm Định!',
                              ),
                              actions: [
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF0D9488),
                                  ),
                                  onPressed: () {
                                    Navigator.pop(context);
                                    context.go('/orders');
                                  },
                                  child: const Text(
                                    'Xem Đơn Kiểm Định',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }
                      } else {
                        // Deposit is 0 or user will pay via VietQR / later
                        showDialog(
                          context: context,
                          barrierDismissible: false,
                          builder: (_) => AlertDialog(
                            title: const Row(
                              children: [
                                Icon(
                                  Icons.check_circle,
                                  color: Color(0xFF0D9488),
                                ),
                                SizedBox(width: 8),
                                Expanded(child: Text('Yêu Cầu Đã Gửi!')),
                              ],
                            ),
                            content: Text(
                              buyerDeposit > 0
                                  ? 'Đơn kiểm định #${createdOrder.id.substring(0, 8)} đã được tạo thành công.\n\nBạn có 6 giờ để hoàn tất chuyển khoản tiền cọc (${currencyFormatter.format(buyerDeposit)}).'
                                  : 'Đã gửi yêu cầu kiểm định cho Người bán (${createdOrder.sellerName}).\n\nNgười bán có thời gian phê duyệt và ký quỹ phí kiểm định.',
                            ),
                            actions: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0D9488),
                                ),
                                onPressed: () {
                                  Navigator.pop(context);
                                  context.go('/orders');
                                },
                                child: const Text(
                                  'Xem Đơn Kiểm Định',
                                  style: TextStyle(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                    }
                  },
            child: inspectionSubState.isSubmitting
                ? const CircularProgressIndicator(color: Colors.white)
                : Text(
                    buyerDeposit > 0
                        ? 'Gửi Yêu Cầu & Cọc Phí KĐ (${currencyFormatter.format(buyerDeposit)})'
                        : 'Gửi Yêu Cầu Kiểm Định Cho Người Bán (0₫)',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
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
  }) {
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
          InkWell(
            onTap: () =>
                setState(() => _selectedPaymentMethod = 'BANK_TRANSFER'),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _selectedPaymentMethod == 'BANK_TRANSFER'
                    ? AppColors.primary.withValues(alpha: 0.05)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _selectedPaymentMethod == 'BANK_TRANSFER'
                      ? AppColors.primary
                      : Colors.grey.shade300,
                  width: _selectedPaymentMethod == 'BANK_TRANSFER' ? 1.5 : 1,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Radio<String>(
                    value: 'BANK_TRANSFER',
                    groupValue: _selectedPaymentMethod,
                    activeColor: AppColors.primary,
                    onChanged: (val) =>
                        setState(() => _selectedPaymentMethod = val!),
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
                              children: const [
                                Icon(
                                  Icons.qr_code_2_rounded,
                                  color: AppColors.primary,
                                  size: 18,
                                ),
                                SizedBox(width: 5),
                                Text(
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
                                color: const Color(0xFFFEF3C7),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'Tự động 24/7',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Quét mã QR qua app ngân hàng, hệ thống tự động xác thực trong 15-30 giây.',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey,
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
          const SizedBox(height: 10),

          // SecondLife Escrow Wallet
          InkWell(
            onTap: () => setState(() => _selectedPaymentMethod = 'WALLET'),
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
                    onChanged: (val) =>
                        setState(() => _selectedPaymentMethod = val!),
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
                            const Text(
                              'Ví SecondLife',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                            const Spacer(),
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
                ? 'Địa chỉ nhận hàng (${address.address}) cách người bán quá xa. Lalamove chỉ hỗ trợ giao hàng nội vùng TP. Hồ Chí Minh.'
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
}
