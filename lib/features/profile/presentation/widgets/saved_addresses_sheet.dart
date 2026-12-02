import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/error_handler.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../../checkout/domain/checkout_models.dart';
import '../../../checkout/presentation/checkout_providers.dart';
import '../../../checkout/presentation/screens/delivery_address_picker_screen.dart';

typedef SavedAddressEntry = ({
  String id,
  DeliveryAddressModel address,
  bool isDefault,
});

class SavedAddressesSheet extends ConsumerStatefulWidget {
  const SavedAddressesSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const SavedAddressesSheet(),
    );
  }

  @override
  ConsumerState<SavedAddressesSheet> createState() =>
      _SavedAddressesSheetState();
}

class _SavedAddressesSheetState extends ConsumerState<SavedAddressesSheet> {
  List<SavedAddressEntry> _addresses = [];
  bool _isLoading = true;
  bool _isBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final list = await ref
          .read(checkoutRepositoryProvider)
          .getDeliveryAddresses();
      if (mounted) {
        setState(() {
          _addresses = list;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e is AppException
              ? e.message
              : 'Không thể tải sổ địa chỉ nhận hàng.';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _syncSelectedAddress() async {
    final defaultEntry =
        _addresses.where((e) => e.isDefault).firstOrNull ??
        (_addresses.isNotEmpty ? _addresses.first : null);
    await ref
        .read(selectedDeliveryAddressProvider.notifier)
        .syncFromServer(preferred: defaultEntry?.address);
    ref.invalidate(shippingQuoteProvider);
  }

  Future<void> _addAddress() async {
    if (_isBusy) return;
    final user = ref.read(authNotifierProvider).user;
    final picked = await Navigator.of(context).push<DeliveryAddressModel>(
      MaterialPageRoute(
        builder: (_) => DeliveryAddressPickerScreen(
          initialAddress: DeliveryAddressModel(
            name: user?.fullName ?? '',
            phone: user?.phone ?? '',
            address: '',
            latitude: 0,
            longitude: 0,
          ),
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() => _isBusy = true);
    try {
      await ref.read(checkoutRepositoryProvider).saveDeliveryAddress(picked);
      await _loadAddresses();
      await _syncSelectedAddress();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đã lưu địa chỉ nhận hàng mới.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AppException ? e.message : 'Không thể lưu địa chỉ.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _setDefault(SavedAddressEntry entry) async {
    if (_isBusy || entry.isDefault) return;
    setState(() => _isBusy = true);
    try {
      await ref
          .read(checkoutRepositoryProvider)
          .setDefaultDeliveryAddress(entry.id);
      await _loadAddresses();
      await _syncSelectedAddress();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AppException
                  ? e.message
                  : 'Không thể đặt địa chỉ mặc định.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _deleteAddress(SavedAddressEntry entry) async {
    if (_isBusy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa địa chỉ nhận hàng?'),
        content: Text(
          'Bạn có chắc muốn xóa địa chỉ "${entry.address.address}" khỏi sổ địa chỉ?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _isBusy = true);
    try {
      await ref
          .read(checkoutRepositoryProvider)
          .deleteDeliveryAddress(entry.id);
      await _loadAddresses();
      await _syncSelectedAddress();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e is AppException ? e.message : 'Không thể xóa địa chỉ.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.of(context).size.height * 0.82;
    return Container(
      constraints: BoxConstraints(maxHeight: maxHeight),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Sổ Địa Chỉ Nhận Hàng',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: AppColors.textSecondary),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const Divider(height: 16),
          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: CircularProgressIndicator(),
            )
          else if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                children: [
                  Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.error),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _loadAddresses,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Thử lại'),
                  ),
                ],
              ),
            )
          else if (_addresses.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Chưa có địa chỉ nhận hàng nào được lưu. Thêm địa chỉ có ghim bản đồ để đặt giao nhanh Lalamove.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
              ),
            )
          else
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _addresses.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final entry = _addresses[index];
                  final addr = entry.address;
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: entry.isDefault
                          ? AppColors.primary.withValues(alpha: 0.05)
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: entry.isDefault
                            ? AppColors.primary
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${addr.name} · ${addr.phone}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                ),
                              ),
                            ),
                            if (entry.isDefault)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'Mặc định',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          addr.address,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            if (!entry.isDefault)
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                                icon: const Icon(
                                  Icons.check_circle_outline,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Đặt mặc định',
                                  style: TextStyle(fontSize: 12),
                                ),
                                onPressed: _isBusy
                                    ? null
                                    : () => _setDefault(entry),
                              ),
                            TextButton.icon(
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.error,
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: const Icon(Icons.delete_outline, size: 15),
                              label: const Text(
                                'Xóa',
                                style: TextStyle(fontSize: 12),
                              ),
                              onPressed: _isBusy
                                  ? null
                                  : () => _deleteAddress(entry),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.add_location_alt_outlined, size: 18),
              label: const Text(
                'Thêm địa chỉ nhận hàng mới',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              onPressed: _isBusy ? null : _addAddress,
            ),
          ),
        ],
      ),
    );
  }
}
