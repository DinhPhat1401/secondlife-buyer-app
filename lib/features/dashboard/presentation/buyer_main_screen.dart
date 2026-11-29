import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../marketplace/presentation/screens/home_screen.dart';
import '../../marketplace/presentation/screens/search_filter_screen.dart';
import '../../orders/presentation/screens/buyer_orders_screen.dart';
import '../../orders/presentation/buyer_order_providers.dart';
import '../../policy/data/policy_repository.dart';
import '../../policy/presentation/policy_reacceptance_dialog.dart';
import '../../profile/presentation/screens/buyer_profile_screen.dart';

class BuyerMainScreen extends ConsumerStatefulWidget {
  final int initialIndex;
  final int initialOrderTab;
  final String? initialInspectionId;
  final String? initialOrderId;

  const BuyerMainScreen({
    super.key,
    this.initialIndex = 0,
    this.initialOrderTab = 0,
    this.initialInspectionId,
    this.initialOrderId,
  });

  @override
  ConsumerState<BuyerMainScreen> createState() => _BuyerMainScreenState();
}

class _BuyerMainScreenState extends ConsumerState<BuyerMainScreen> {
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(authNotifierProvider).isAuthenticated) {
        ref.read(policyConsentNotifierProvider.notifier).checkPendingConsent();
      }
    });
  }

  Widget _buildGuestTabPrompt({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F7F5),
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 42, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              Text(
                'Đăng nhập để xem $title',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                subtitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: 220,
                height: 46,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => context.push('/login'),
                  icon: const Icon(Icons.login_rounded, size: 18),
                  label: const Text(
                    'Đăng nhập ngay',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // If the session expires while the user is on a protected tab (Orders/Profile),
    // redirect cleanly to /login instead of stranding them on an empty tab.
    ref.listen<AuthState>(authNotifierProvider, (previous, next) {
      final wasAuthenticated = previous?.isAuthenticated == true;
      if (!wasAuthenticated && next.isAuthenticated && mounted) {
        ref
            .read(policyConsentNotifierProvider.notifier)
            .checkPendingConsent(force: true);
      } else if (wasAuthenticated && !next.isAuthenticated && mounted) {
        final onProtectedTab = _currentIndex == 2 || _currentIndex == 3;
        setState(() => _currentIndex = 0);
        if (onProtectedTab) {
          context.go('/login');
        }
      }
    });

    ref.listen<PolicyConsentState>(policyConsentNotifierProvider, (_, next) {
      if (!mounted) return;
      if (!ref.read(authNotifierProvider).isAuthenticated) return;
      if (!next.requiresBlockingModal || PolicyReacceptanceDialog.isShowing) {
        return;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (!ref.read(authNotifierProvider).isAuthenticated) return;
        if (!ref.read(policyConsentNotifierProvider).requiresBlockingModal) {
          return;
        }
        PolicyReacceptanceDialog.show(context);
      });
    });

    final isAuthenticated = ref.watch(
      authNotifierProvider.select((s) => s.isAuthenticated),
    );

    final pages = <Widget>[
      const HomeScreen(),
      const SearchFilterScreen(),
      if (isAuthenticated)
        BuyerOrdersScreen(
          initialTabIndex: widget.initialOrderTab,
          initialInspectionId: widget.initialInspectionId,
          initialOrderId: widget.initialOrderId,
        )
      else
        _buildGuestTabPrompt(
          icon: Icons.receipt_long_outlined,
          title: 'Đơn Mua Của Tôi',
          subtitle:
              'Theo dõi đơn hàng, tiến trình kiểm định kỹ thuật và vận đơn Lalamove của bạn.',
        ),
      if (isAuthenticated)
        const BuyerProfileScreen()
      else
        _buildGuestTabPrompt(
          icon: Icons.person_outline_rounded,
          title: 'Tài Khoản & Ví',
          subtitle:
              'Quản lý Ví Escrow SecondLife, thương lượng giá, khiếu nại và tài khoản ngân hàng.',
        ),
    ];

    return ResponsiveNavigationScaffold(
      body: IndexedStack(index: _currentIndex, children: pages),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront_rounded),
          label: 'Khám phá',
        ),
        NavigationDestination(
          icon: Icon(Icons.search_outlined),
          selectedIcon: Icon(Icons.search_rounded),
          label: 'Tìm kiếm',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long_rounded),
          label: 'Đơn mua',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline_rounded),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Tài khoản',
        ),
      ],
      selectedIndex: _currentIndex,
      onDestinationSelected: (index) {
        if (index == 2 && isAuthenticated) {
          ref.read(buyerOrdersNotifierProvider.notifier).fetchOrders();
        }
        setState(() => _currentIndex = index);
      },
      backgroundColor: Colors.white,
      indicatorColor: AppColors.primary.withValues(alpha: 0.12),
      mobileNavigationBar: (context, selected, onSelected) =>
          BottomNavigationBar(
            currentIndex: selected,
            onTap: onSelected,
            type: BottomNavigationBarType.fixed,
            selectedItemColor: AppColors.primary,
            unselectedItemColor: Colors.grey.shade500,
            selectedFontSize: 12,
            unselectedFontSize: 12,
            backgroundColor: Colors.white,
            elevation: 8,
            items: const [
              BottomNavigationBarItem(
                icon: Icon(Icons.storefront_outlined),
                activeIcon: Icon(Icons.storefront_rounded),
                label: 'Khám phá',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.search_outlined),
                activeIcon: Icon(Icons.search_rounded),
                label: 'Tìm kiếm',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.receipt_long_outlined),
                activeIcon: Icon(Icons.receipt_long_rounded),
                label: 'Đơn mua',
              ),
              BottomNavigationBarItem(
                icon: Icon(Icons.person_outline_rounded),
                activeIcon: Icon(Icons.person_rounded),
                label: 'Tài khoản',
              ),
            ],
          ),
    );
  }
}
