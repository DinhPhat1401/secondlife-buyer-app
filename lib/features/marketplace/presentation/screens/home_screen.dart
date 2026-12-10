import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/responsive/responsive.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/address_formatter.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../../catalog/presentation/catalog_providers.dart';
import '../../../chat/presentation/chat_providers.dart';
import '../../../checkout/domain/checkout_models.dart';
import '../../../checkout/presentation/checkout_providers.dart';
import '../../../notifications/presentation/notification_providers.dart';
import '../../../profile/presentation/widgets/saved_addresses_sheet.dart';
import '../../domain/marketplace_models.dart';
import '../marketplace_providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  final VoidCallback? onOpenSearch;

  const HomeScreen({super.key, this.onOpenSearch});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _scrollController = ScrollController();
  String? _selectedCategory;
  bool _addressReminderShown = false;

  // Pagination for pages beyond page 0 (page 0 is served by marketplacePostsProvider)
  final List<MarketplaceProductModel> _extraPosts = [];
  int _nextPage = 1;
  bool _hasMore = true;
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    _selectedCategory = ref.read(marketplaceFilterProvider).categoryId;
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkDeliveryAddress();
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (maxScroll - currentScroll < 240 && _hasMore && !_isLoadingMore) {
      final firstPage = ref.read(marketplacePostsProvider).asData?.value;
      if (firstPage != null &&
          firstPage.length >= ref.read(marketplaceFilterProvider).size) {
        _loadMorePosts(firstPage);
      }
    }
  }

  Future<void> _loadMorePosts(List<MarketplaceProductModel> firstPage) async {
    if (_isLoadingMore || !_hasMore) return;
    setState(() => _isLoadingMore = true);
    try {
      final filter = ref.read(marketplaceFilterProvider);
      final result = await ref
          .read(marketplaceRepositoryProvider)
          .getMarketplacePostsPage(
            categoryId: filter.categoryId,
            itemId: filter.itemId,
            page: _nextPage,
            size: filter.size,
          );
      if (!mounted) return;
      final existingIds = {
        ...firstPage.map((e) => e.id),
        ..._extraPosts.map((e) => e.id),
      };
      final incoming = result.items
          .where((item) => !existingIds.contains(item.id))
          .toList();
      setState(() {
        _extraPosts.addAll(incoming);
        _nextPage = result.page + 1;
        _hasMore = result.hasMore && incoming.isNotEmpty;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingMore = false);
      }
    }
  }

  void _resetPagination() {
    _extraPosts.clear();
    _nextPage = 1;
    _hasMore = true;
    _isLoadingMore = false;
  }

  Future<void> _checkDeliveryAddress() async {
    final user = ref.read(authNotifierProvider).user;
    if (user == null || user.id.isEmpty || !user.isBuyer) return;
    final notifier = ref.read(selectedDeliveryAddressProvider.notifier);
    if (ref.read(selectedDeliveryAddressProvider).isValid) return;

    DeliveryAddressModel? saved;
    try {
      saved = await ref
          .read(checkoutRepositoryProvider)
          .getSavedDeliveryAddress();
    } catch (_) {
      // Check the account-scoped local copy when the API is temporarily unavailable.
    }
    if (saved == null) {
      try {
        final raw = await ref
            .read(secureStorageProvider)
            .getDeliveryAddress(user.id);
        if (raw != null) saved = DeliveryAddressModel.fromJson(raw);
      } catch (_) {}
    }
    if (!mounted) return;
    if (saved?.isValid == true) {
      await notifier.setAddress(saved!);
      return;
    }
    if (_addressReminderShown) return;
    _addressReminderShown = true;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Chưa có địa chỉ nhận hàng'),
        content: const Text(
          'Hãy lưu địa chỉ nhận hàng để hệ thống báo phí vận chuyển chính xác. '
          'Bạn có thể cập nhật ngay hoặc tiếp tục xem sản phẩm và bổ sung trước khi thanh toán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Để sau'),
          ),
          FilledButton.icon(
            onPressed: () async {
              final selected = await context.push<DeliveryAddressModel>(
                '/checkout/address',
                extra: ref.read(selectedDeliveryAddressProvider),
              );
              if (!mounted || selected?.isValid != true) return;
              await notifier.setAddress(selected!);
              if (dialogContext.mounted) Navigator.of(dialogContext).pop();
            },
            icon: const Icon(Icons.location_on_outlined),
            label: const Text('Cập nhật địa chỉ'),
          ),
        ],
      ),
    );
  }

  void _handleLocationTap() {
    final isAuthenticated = ref.read(authNotifierProvider).isAuthenticated;
    if (!isAuthenticated) {
      context.push('/login');
      return;
    }
    SavedAddressesSheet.show(context);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final postsAsync = ref.watch(marketplacePostsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final unreadCount = ref.watch(unreadNotificationCountProvider);
    final unreadChatCount = ref.watch(unreadChatCountProvider);
    final deliveryAddress = ref.watch(selectedDeliveryAddressProvider);
    final pageSize = ref.watch(marketplaceFilterProvider.select((f) => f.size));

    return Scaffold(
      backgroundColor: const Color(0xFFF9F7F5),
      body: SafeArea(
        child: ResponsiveContent(
          maxWidth: 1440,
          mobilePadding: 0,
          widePadding: 0,
          child: RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () async {
              setState(_resetPagination);
              ref.invalidate(marketplacePostsProvider);
            },
            child: CustomScrollView(
              controller: _scrollController,
              slivers: [
                // Top Header with branding, location, search and noti
                SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    decoration: const BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        bottom: BorderSide(color: Color(0xFFEEEEEE)),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.asset(
                                'assets/images/logo.png',
                                height: 38,
                                width: 38,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'SecondLife',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: _handleLocationTap,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4,
                                    horizontal: 4,
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.location_on_outlined,
                                        size: 16,
                                        color: AppColors.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          'Giao đến: ${AddressFormatter.formatProvinceOnly(deliveryAddress.address)}',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: Colors.grey.shade700,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 16,
                                        color: Colors.grey.shade600,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Stack(
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.chat_bubble_outline_rounded,
                                    size: 23,
                                  ),
                                  tooltip: 'Tin nhắn',
                                  onPressed: () => context.push('/chats'),
                                ),
                                if (unreadChatCount > 0)
                                  Positioned(
                                    right: 6,
                                    top: 6,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        unreadChatCount > 9
                                            ? '9+'
                                            : '$unreadChatCount',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            Stack(
                              children: [
                                IconButton(
                                  icon: const Icon(
                                    Icons.notifications_none_rounded,
                                    size: 26,
                                  ),
                                  onPressed: () =>
                                      context.push('/notifications'),
                                ),
                                if (unreadCount > 0)
                                  Positioned(
                                    right: 8,
                                    top: 8,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Colors.red,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Text(
                                        unreadCount > 9 ? '9+' : '$unreadCount',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        // Search bar -> switches cleanly to Tab 1
                        GestureDetector(
                          onTap: () {
                            if (widget.onOpenSearch != null) {
                              widget.onOpenSearch!();
                            } else {
                              context.go('/search');
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF3F3F5),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.search_rounded,
                                  color: Colors.grey.shade600,
                                  size: 22,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Tìm tủ lạnh, máy giặt, nồi cơm điện...',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.grey.shade500,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary.withValues(
                                      alpha: 0.12,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Icon(
                                    Icons.tune_rounded,
                                    color: AppColors.primary,
                                    size: 18,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Banner Hero Carousel
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFC34C36), Color(0xFFE06D53)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.25),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.verified_user_outlined,
                                        size: 12,
                                        color: Colors.white,
                                      ),
                                      SizedBox(width: 4),
                                      Flexible(
                                        child: Text(
                                          'ĐÃ KIỂM ĐỊNH KỸ THUẬT',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Mua Đồ Gia Dụng Cũ\nYên Tâm Như Mới',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                const Text(
                                  'Bảo vệ thanh toán Escrow 48h. Hoàn tiền nếu sản phẩm sai mô tả.',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 80,
                            height: 80,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.verified_user_rounded,
                              color: Colors.white,
                              size: 48,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // Category Horizontal List
                SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'Danh Mục Đồ Gia Dụng',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      categoriesAsync.when(
                        data: (cats) {
                          return SizedBox(
                            height: 42,
                            child: ListView.builder(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                              ),
                              itemCount: cats.length + 1,
                              itemBuilder: (context, index) {
                                if (index == 0) {
                                  final isSelected = _selectedCategory == null;
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: FilterChip(
                                      label: const Text('Tất cả'),
                                      selected: isSelected,
                                      selectedColor: AppColors.primary,
                                      labelStyle: TextStyle(
                                        color: isSelected
                                            ? Colors.white
                                            : Colors.black87,
                                        fontWeight: isSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        fontSize: 12,
                                      ),
                                      backgroundColor: Colors.white,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(20),
                                        side: BorderSide(
                                          color: isSelected
                                              ? AppColors.primary
                                              : Colors.grey.shade300,
                                        ),
                                      ),
                                      onSelected: (_) {
                                        setState(() {
                                          _selectedCategory = null;
                                          _resetPagination();
                                        });
                                        ref
                                            .read(
                                              marketplaceFilterProvider
                                                  .notifier,
                                            )
                                            .updateFilter(
                                              (s) => s.copyWith(
                                                clearCategory: true,
                                                page: 0,
                                              ),
                                            );
                                      },
                                    ),
                                  );
                                }
                                final cat = cats[index - 1];
                                final isSelected = _selectedCategory == cat.id;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: FilterChip(
                                    label: Text(cat.name),
                                    selected: isSelected,
                                    selectedColor: AppColors.primary,
                                    labelStyle: TextStyle(
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.black87,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      fontSize: 12,
                                    ),
                                    backgroundColor: Colors.white,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                      side: BorderSide(
                                        color: isSelected
                                            ? AppColors.primary
                                            : Colors.grey.shade300,
                                      ),
                                    ),
                                    onSelected: (_) {
                                      setState(() {
                                        _selectedCategory = cat.id;
                                        _resetPagination();
                                      });
                                      ref
                                          .read(
                                            marketplaceFilterProvider.notifier,
                                          )
                                          .updateFilter(
                                            (s) => s.copyWith(
                                              categoryId: cat.id,
                                              page: 0,
                                            ),
                                          );
                                    },
                                  ),
                                );
                              },
                            ),
                          );
                        },
                        loading: () => const SizedBox(
                          height: 42,
                          child: Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        error: (_, _) => const SizedBox.shrink(),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),

                // Product Feed Header
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        const title = Text(
                          'Sản Phẩm Đang Bán',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        );
                        final shippingLabel = Text(
                          'Lalamove Ship Siêu Tốc',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.orange.shade800,
                            fontWeight: FontWeight.w600,
                          ),
                        );
                        if (constraints.maxWidth < 380) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [title, shippingLabel],
                          );
                        }
                        return Row(
                          children: [title, const Spacer(), shippingLabel],
                        );
                      },
                    ),
                  ),
                ),

                // Product Grid
                postsAsync.when(
                  data: (firstPagePosts) {
                    final seenIds = <String>{};
                    final posts = <MarketplaceProductModel>[];
                    for (final item in [...firstPagePosts, ..._extraPosts]) {
                      if (seenIds.add(item.id)) {
                        posts.add(item);
                      }
                    }
                    if (posts.isEmpty) {
                      return SliverToBoxAdapter(
                        child: Container(
                          padding: const EdgeInsets.all(40),
                          child: Column(
                            children: [
                              Icon(
                                Icons.inventory_2_outlined,
                                size: 64,
                                color: Colors.grey.shade400,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Không tìm thấy sản phẩm trong danh mục này',
                                style: TextStyle(
                                  color: Colors.grey.shade600,
                                  fontSize: 14,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final canLoadMore =
                        _hasMore && firstPagePosts.length >= pageSize;

                    return SliverMainAxisGroup(
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.symmetric(
                            horizontal: ResponsiveSpacing.of(context).page,
                          ),
                          sliver: ResponsiveSliverGrid(
                            minTileWidth: 160,
                            maxColumns: 6,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.62,
                            itemCount: posts.length,
                            itemBuilder: (context, index) {
                              final product = posts[index];
                              return _buildProductCard(context, product);
                            },
                          ),
                        ),
                        if (canLoadMore)
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                16,
                                16,
                                8,
                              ),
                              child: Center(
                                child: _isLoadingMore
                                    ? const SizedBox(
                                        height: 36,
                                        width: 36,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: AppColors.primary,
                                        ),
                                      )
                                    : OutlinedButton.icon(
                                        onPressed: () =>
                                            _loadMorePosts(firstPagePosts),
                                        icon: const Icon(
                                          Icons.expand_more_rounded,
                                        ),
                                        label: const Text('Tải thêm sản phẩm'),
                                      ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                  loading: () => const SliverFillRemaining(
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  error: (_, _) => SliverFillRemaining(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.cloud_off_outlined,
                              size: 48,
                              color: Colors.grey.shade500,
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'Không thể tải danh sách sản phẩm',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Vui lòng kiểm tra kết nối mạng rồi thử lại.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton(
                              onPressed: () {
                                setState(_resetPagination);
                                ref.invalidate(marketplacePostsProvider);
                              },
                              child: const Text('Thử lại'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProductCard(
    BuildContext context,
    MarketplaceProductModel product,
  ) {
    return GestureDetector(
      onTap: () => context.push('/products/${product.id}'),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFEEEEEE)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Thumbnail with optional Pre-Inspected badge
            AspectRatio(
              aspectRatio: 1.1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  product.primaryImage.isNotEmpty
                      ? CachedNetworkImage(
                          imageUrl: product.primaryImage,
                          fit: BoxFit.cover,
                          placeholder: (_, _) =>
                              Container(color: Colors.grey.shade200),
                          errorWidget: (_, _, _) => Container(
                            color: Colors.grey.shade200,
                            child: const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.grey,
                            ),
                          ),
                        )
                      : Container(
                          color: Colors.grey.shade200,
                          child: const Icon(
                            Icons.inventory_2_outlined,
                            color: Colors.grey,
                          ),
                        ),
                  if (product.isPreInspected)
                    Positioned(
                      top: 6,
                      left: 6,
                      right: 6,
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: product.isWithinInspectionCooldown
                                ? const Color(0xFF0F766E)
                                : const Color(0xFF475569),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.verified_rounded,
                                size: 11,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  product.isWithinInspectionCooldown
                                      ? (product.formattedInspectedDate != null
                                            ? 'KĐ ${product.formattedInspectedDate}'
                                            : 'Đã kiểm định')
                                      : 'Đã KĐ (>60 ngày)',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // Info
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1E293B),
                      height: 1.25,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.formattedPrice,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 12,
                        color: Colors.grey,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          AddressFormatter.formatProvinceOnly(
                            product.sellerAddress,
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
    );
  }
}
