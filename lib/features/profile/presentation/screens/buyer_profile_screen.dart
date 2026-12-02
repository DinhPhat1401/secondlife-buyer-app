import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../../auth/presentation/change_password_dialog.dart';
import '../../../shipments/data/shipment_repository.dart';
import '../../../shipments/presentation/widgets/tamper_seal_lookup_sheet.dart';
import '../../../wallet/presentation/wallet_providers.dart';
import '../../../wallet/presentation/widgets/saved_bank_accounts_sheet.dart';
import '../../../wallet/presentation/widgets/vietqr_deposit_sheet.dart';
import '../widgets/edit_buyer_profile_sheet.dart';
import '../widgets/saved_addresses_sheet.dart';

class BuyerProfileScreen extends ConsumerStatefulWidget {
  final bool openSecurityDialog;

  const BuyerProfileScreen({super.key, this.openSecurityDialog = false});

  @override
  ConsumerState<BuyerProfileScreen> createState() => _BuyerProfileScreenState();
}

class _BuyerProfileScreenState extends ConsumerState<BuyerProfileScreen> {
  bool _securityDialogOpened = false;

  @override
  void initState() {
    super.initState();
    if (widget.openSecurityDialog) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _maybeOpenSecurityDialog();
      });
    }
  }

  Future<void> _maybeOpenSecurityDialog() async {
    if (!mounted || _securityDialogOpened) return;
    _securityDialogOpened = true;
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const ChangePasswordDialog(),
    );
    if (mounted && changed == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đổi mật khẩu thành công.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authNotifierProvider);
    final user = authState.user;
    final walletState = ref.watch(sellerWalletNotifierProvider);
    final wallet = walletState.wallet;
    final hideBalance = ref.watch(hideWalletBalanceProvider);
    final currencyFormatter = NumberFormat.currency(
      locale: 'vi_VN',
      symbol: '₫',
      decimalDigits: 0,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF9F7F5),
      appBar: AppBar(
        title: const Text('Tài Khoản & Ví'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // User header card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFEEEEEE)),
              ),
              child: Row(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(32),
                    onTap: user == null
                        ? null
                        : () async {
                            final saved = await EditBuyerProfileSheet.show(
                              context,
                              user,
                            );
                            if (saved == true && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Đã cập nhật hồ sơ thành công.'),
                                ),
                              );
                            }
                          },
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                          backgroundImage:
                              (user?.avatarUrl != null &&
                                  user!.avatarUrl!.isNotEmpty)
                              ? NetworkImage(user.avatarUrl!)
                              : null,
                          child:
                              (user?.avatarUrl == null ||
                                  user!.avatarUrl!.isEmpty)
                              ? const Icon(
                                  Icons.person,
                                  color: AppColors.primary,
                                  size: 36,
                                )
                              : null,
                        ),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.edit,
                            color: Colors.white,
                            size: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                user?.fullName.isNotEmpty == true
                                    ? user!.fullName
                                    : (user?.email.isNotEmpty == true
                                          ? user!.email
                                          : 'Chưa cập nhật tên'),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (user != null)
                              IconButton(
                                tooltip: 'Chỉnh sửa hồ sơ',
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppColors.primary,
                                ),
                                onPressed: () async {
                                  final saved =
                                      await EditBuyerProfileSheet.show(
                                        context,
                                        user,
                                      );
                                  if (saved == true && context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Đã cập nhật hồ sơ thành công.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                          ],
                        ),
                        Text(
                          user?.email ?? '',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.grey.shade600,
                          ),
                        ),
                        if (user?.phone != null && user!.phone!.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            user.phone!,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Colors.grey.shade700,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'Tài khoản Thành Viên',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.blue.shade800,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (user != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: user.emailVerified
                                      ? Colors.green.shade50
                                      : Colors.amber.shade50,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  user.emailVerified
                                      ? 'Đã xác thực Email'
                                      : 'Chưa xác thực Email',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: user.emailVerified
                                        ? Colors.green.shade800
                                        : Colors.amber.shade900,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // SecondLife Escrow Wallet Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2C3E50), Color(0xFF34495E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Số dư ví Escrow',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                      IconButton(
                        icon: Icon(
                          hideBalance
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          color: Colors.white70,
                          size: 20,
                        ),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        onPressed: () => ref
                            .read(hideWalletBalanceProvider.notifier)
                            .toggle(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hideBalance
                        ? '****** ₫'
                        : (wallet != null
                              ? currencyFormatter.format(wallet.balance)
                              : '0 ₫'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.add_card, size: 18),
                          label: const Text('Nạp tiền VietQR'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 10),
                          ),
                          onPressed: () => showVietQrDepositSheet(context, ref),
                        ),
                      ),
                      const SizedBox(width: 10),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.white60),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 10,
                            horizontal: 14,
                          ),
                        ),
                        onPressed: () => context.push('/wallet'),
                        child: const Text('Lịch sử'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Menu Section
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFEEEEEE)),
                ),
                child: Column(
                  children: [
                    _buildMenuItem(
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Tin nhắn thương lượng',
                      subtitle: 'Trò chuyện và trả giá với người bán',
                      onTap: () => context.push('/chats'),
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.handshake_outlined,
                      title: 'Lịch sử trả giá',
                      subtitle: 'Quản lý các đề xuất thương lượng giá',
                      onTap: () => context.push('/negotiations'),
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.receipt_long_outlined,
                      title: 'Đơn mua của tôi',
                      subtitle: 'Theo dõi tiến trình & bưu tá Lalamove',
                      onTap: () => context.go('/orders'),
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.gavel_outlined,
                      title: 'Khiếu nại của tôi',
                      subtitle: 'Theo dõi báo cáo đơn hàng và bài đăng',
                      onTap: () => context.push('/disputes'),
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.location_on_outlined,
                      title: 'Sổ địa chỉ nhận hàng',
                      subtitle:
                          'Quản lý địa chỉ giao hàng Lalamove và chọn mặc định',
                      onTap: () => SavedAddressesSheet.show(context),
                    ),
                    if (user != null && !user.emailVerified) ...[
                      const Divider(height: 1, indent: 56),
                      _buildMenuItem(
                        icon: Icons.mark_email_unread_outlined,
                        title: 'Xác thực địa chỉ email',
                        subtitle:
                            'Xác nhận email để bảo vệ tài khoản và nhận thông báo đơn',
                        onTap: () => context.push(
                          '/verify-email',
                          extra: user.email,
                        ),
                      ),
                    ],
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.history_rounded,
                      title: 'Lịch sử rút tiền',
                      subtitle: 'Theo dõi lệnh rút ví, biên lai chuyển khoản và đối soát 48h',
                      onTap: () => context.push('/wallet/withdrawals'),
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.account_balance_outlined,
                      title: 'Tài khoản ngân hàng nhận tiền',
                      subtitle: 'Thêm, chỉnh sửa, xóa và chọn ngân hàng mặc định khi rút ví',
                      onTap: () => SavedBankAccountsSheet.show(context),
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.lock_outline_rounded,
                      title: 'Đổi mật khẩu',
                      subtitle: 'Cập nhật mật khẩu tài khoản SecondLife',
                      onTap: () async {
                        final changed = await showDialog<bool>(
                          context: context,
                          builder: (_) => const ChangePasswordDialog(),
                        );
                        if (context.mounted && changed == true) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đổi mật khẩu thành công.'),
                            ),
                          );
                        }
                      },
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.qr_code_scanner_rounded,
                      title: 'Tra cứu tem niêm phong kỹ thuật viên',
                      subtitle: 'Xác minh độ nguyên vẹn máy kiểm định',
                      onTap: () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          shape: const RoundedRectangleBorder(
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(20),
                            ),
                          ),
                          builder: (_) => TamperSealLookupSheet(
                            repository: ref.read(shipmentRepositoryProvider),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.storefront_outlined,
                      title: 'Mở gian hàng Người Bán',
                      subtitle:
                          'Bắt đầu bán đồ gia dụng thanh lý trên SecondLife',
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Vui lòng mở ứng dụng SecondLife Seller để vận hành shop!',
                            ),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.gavel_outlined,
                      title: 'Điều khoản sử dụng & Quy chế hoạt động',
                      subtitle:
                          'Thông tin pháp lý, chính sách Escrow và kiểm định SecondLife',
                      onTap: () => context.push('/terms-of-service'),
                    ),
                    const Divider(height: 1, indent: 56),
                    _buildMenuItem(
                      icon: Icons.logout_rounded,
                      title: 'Đăng xuất',
                      titleColor: Colors.red,
                      showArrow: false,
                      onTap: () async {
                        await ref.read(authNotifierProvider.notifier).logout();
                        if (context.mounted) {
                          context.go('/login');
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    String? subtitle,
    Color? titleColor,
    bool showArrow = true,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: (titleColor ?? AppColors.primary).withOpacity(0.08),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: titleColor ?? AppColors.primary, size: 22),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: titleColor ?? const Color(0xFF1E293B),
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            )
          : null,
      trailing: showArrow
          ? const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: Colors.grey,
            )
          : null,
      onTap: onTap,
    );
  }
}
