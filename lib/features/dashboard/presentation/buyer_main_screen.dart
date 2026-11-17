import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../marketplace/presentation/screens/home_screen.dart';
import '../../marketplace/presentation/screens/search_filter_screen.dart';
import '../../orders/presentation/screens/buyer_orders_screen.dart';
import '../../profile/presentation/screens/buyer_profile_screen.dart';

class BuyerMainScreen extends ConsumerStatefulWidget {
  final int initialIndex;
  final int initialOrderTab;
  final String? initialInspectionId;

  const BuyerMainScreen({
    super.key,
    this.initialIndex = 0,
    this.initialOrderTab = 0,
    this.initialInspectionId,
  });

  @override
  ConsumerState<BuyerMainScreen> createState() => _BuyerMainScreenState();
}

class _BuyerMainScreenState extends ConsumerState<BuyerMainScreen> {
  late int _currentIndex;
  late final List<Widget> _pages;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pages = [
      const HomeScreen(),
      const SearchFilterScreen(),
      BuyerOrdersScreen(
        initialTabIndex: widget.initialOrderTab,
        initialInspectionId: widget.initialInspectionId,
      ),
      const BuyerProfileScreen(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveNavigationScaffold(
      body: IndexedStack(index: _currentIndex, children: _pages),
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
      onDestinationSelected: (index) => setState(() => _currentIndex = index),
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
