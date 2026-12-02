import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/address_formatter.dart';
import '../../../catalog/presentation/catalog_providers.dart';
import '../../domain/marketplace_models.dart';
import '../marketplace_providers.dart';

class SearchFilterScreen extends ConsumerStatefulWidget {
  const SearchFilterScreen({super.key});

  @override
  ConsumerState<SearchFilterScreen> createState() => _SearchFilterScreenState();
}

class _SearchFilterScreenState extends ConsumerState<SearchFilterScreen> {
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  Timer? _debounce;

  // 0: All, 1: <1M, 2: 1-3M, 3: 3-5M, 4: >5M
  int _selectedPriceRange = 0;

  static const _conditionOptions = <(String?, String)>[
    (null, 'Mọi tình trạng'),
    ('LIKE_NEW', 'Như mới'),
    ('USED_GOOD', 'Còn dùng tốt'),
    ('USED_FAIR', 'Còn dùng ổn'),
  ];

  static const _sortOptions = <(String, String)>[
    ('newest', 'Mới nhất'),
    ('priceAsc', 'Giá tăng dần'),
    ('priceDesc', 'Giá giảm dần'),
  ];

  @override
  void initState() {
    super.initState();
    final initialKeyword = ref.read(marketplaceSearchNotifierProvider).filter.keyword;
    if (initialKeyword != null && initialKeyword.isNotEmpty) {
      _searchController.text = initialKeyword;
    }
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (maxScroll - currentScroll < 200) {
      ref.read(marketplaceSearchNotifierProvider.notifier).loadMore();
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onKeywordChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final trimmed = value.trim();
      ref.read(marketplaceSearchNotifierProvider.notifier).updateFilter(
        (s) => trimmed.isEmpty
            ? s.copyWith(clearKeyword: true)
            : s.copyWith(keyword: trimmed),
      );
    });
  }

  void _applyPriceRange(int range) {
    setState(() => _selectedPriceRange = range);
    double? minPrice;
    double? maxPrice;
    if (range == 1) {
      maxPrice = 1000000;
    } else if (range == 2) {
      minPrice = 1000000;
      maxPrice = 3000000;
    } else if (range == 3) {
      minPrice = 3000000;
      maxPrice = 5000000;
    } else if (range == 4) {
      minPrice = 5000000;
    }
    ref.read(marketplaceSearchNotifierProvider.notifier).updateFilter(
      (s) => s.copyWith(
        minPrice: minPrice,
        clearMinPrice: minPrice == null,
        maxPrice: maxPrice,
        clearMaxPrice: maxPrice == null,
      ),
    );
  }

  void _resetAll() {
    _debounce?.cancel();
    _searchController.clear();
    setState(() => _selectedPriceRange = 0);
    ref.read(marketplaceSearchNotifierProvider.notifier).resetFilters();
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(marketplaceSearchNotifierProvider);
    final filter = searchState.filter;
    final categoriesAsync = ref.watch(categoriesProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F7F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0.5,
        title: TextField(
          controller: _searchController,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            hintText: 'Tìm tủ lạnh, máy giặt, thương hiệu...',
            border: InputBorder.none,
            prefixIcon: const Icon(Icons.search_rounded, size: 20),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear, size: 20),
                    onPressed: () {
                      _debounce?.cancel();
                      _searchController.clear();
                      setState(() {});
                      ref
                          .read(marketplaceSearchNotifierProvider.notifier)
                          .updateFilter((s) => s.copyWith(clearKeyword: true));
                    },
                  )
                : null,
          ),
          onChanged: _onKeywordChanged,
          onSubmitted: (val) {
            _debounce?.cancel();
            final trimmed = val.trim();
            ref.read(marketplaceSearchNotifierProvider.notifier).updateFilter(
              (s) => trimmed.isEmpty
                  ? s.copyWith(clearKeyword: true)
                  : s.copyWith(keyword: trimmed),
            );
          },
        ),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Sắp xếp',
            icon: const Icon(Icons.sort_rounded),
            initialValue: filter.sort,
            onSelected: (sortVal) {
              ref
                  .read(marketplaceSearchNotifierProvider.notifier)
                  .updateFilter((s) => s.copyWith(sort: sortVal));
            },
            itemBuilder: (_) => _sortOptions
                .map(
                  (opt) => PopupMenuItem<String>(
                    value: opt.$1,
                    child: Row(
                      children: [
                        Icon(
                          filter.sort == opt.$1
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          size: 16,
                          color: filter.sort == opt.$1
                              ? AppColors.primary
                              : Colors.grey,
                        ),
                        const SizedBox(width: 8),
                        Text(opt.$2),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter bar: categories, inspected, condition, price, sort
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Row 1: Category chips (cleanly clearable)
                categoriesAsync.when(
                  data: (cats) => SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: cats.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, idx) {
                        if (idx == 0) {
                          final selected = filter.categoryId == null;
                          return _buildChoiceChip(
                            label: 'Tất cả danh mục',
                            selected: selected,
                            onTap: () => ref
                                .read(
                                  marketplaceSearchNotifierProvider.notifier,
                                )
                                .updateFilter(
                                  (s) => s.copyWith(clearCategory: true),
                                ),
                          );
                        }
                        final cat = cats[idx - 1];
                        final selected = filter.categoryId == cat.id;
                        return _buildChoiceChip(
                          label: cat.name,
                          selected: selected,
                          onTap: () => ref
                              .read(marketplaceSearchNotifierProvider.notifier)
                              .updateFilter(
                                (s) => selected
                                    ? s.copyWith(clearCategory: true)
                                    : s.copyWith(categoryId: cat.id),
                              ),
                        );
                      },
                    ),
                  ),
                  loading: () => const SizedBox.shrink(),
                  error: (_, _) => const SizedBox.shrink(),
                ),
                const SizedBox(height: 8),

                // Row 2: Inspected toggle + Condition chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        avatar: Icon(
                          Icons.verified_rounded,
                          size: 16,
                          color: filter.inspected == true
                              ? Colors.white
                              : const Color(0xFF0F766E),
                        ),
                        label: const Text('Đã kiểm định'),
                        selected: filter.inspected == true,
                        selectedColor: const Color(0xFF0F766E),
                        backgroundColor: const Color(0xFFF0FDFA),
                        showCheckmark: false,
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: filter.inspected == true
                              ? Colors.white
                              : const Color(0xFF0F766E),
                        ),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        onSelected: (selected) {
                          ref
                              .read(marketplaceSearchNotifierProvider.notifier)
                              .updateFilter(
                                (s) => selected
                                    ? s.copyWith(inspected: true)
                                    : s.copyWith(clearInspected: true),
                              );
                        },
                      ),
                      const SizedBox(width: 8),
                      ..._conditionOptions.map((opt) {
                        final selected = filter.condition == opt.$1;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: _buildChoiceChip(
                            label: opt.$2,
                            selected: selected,
                            onTap: () => ref
                                .read(
                                  marketplaceSearchNotifierProvider.notifier,
                                )
                                .updateFilter(
                                  (s) => opt.$1 == null
                                      ? s.copyWith(clearCondition: true)
                                      : s.copyWith(condition: opt.$1),
                                ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Row 3: Price range chips + active sort indicator
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildPriceChip('Tất cả giá', 0),
                      const SizedBox(width: 8),
                      _buildPriceChip('< 1 triệu', 1),
                      const SizedBox(width: 8),
                      _buildPriceChip('1 - 3 triệu', 2),
                      const SizedBox(width: 8),
                      _buildPriceChip('3 - 5 triệu', 3),
                      const SizedBox(width: 8),
                      _buildPriceChip('> 5 triệu', 4),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Active result summary + Sort pill + Clear filters
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFFF8FAFC),
              border: Border(
                top: BorderSide(color: Color(0xFFE2E8F0)),
                bottom: BorderSide(color: Color(0xFFE2E8F0)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    searchState.isLoading
                        ? 'Đang tìm kiếm...'
                        : 'Tìm thấy ${searchState.totalElements} sản phẩm • ${_sortLabel(filter.sort)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (filter.hasActiveFilters)
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    onPressed: _resetAll,
                    child: const Text(
                      'Xóa bộ lọc',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // Results list
          Expanded(child: _buildResultsBody(searchState)),
        ],
      ),
    );
  }

  String _sortLabel(String sort) {
    for (final opt in _sortOptions) {
      if (opt.$1 == sort) return opt.$2;
    }
    return 'Mới nhất';
  }

  Widget _buildResultsBody(MarketplaceSearchState state) {
    if (state.isLoading && state.items.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primary),
      );
    }

    if (state.errorMessage != null && state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.cloud_off_outlined,
                size: 48,
                color: Colors.grey.shade500,
              ),
              const SizedBox(height: 12),
              Text(
                state.errorMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () => ref
                    .read(marketplaceSearchNotifierProvider.notifier)
                    .search(resetPage: true),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    if (state.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 64,
                color: Colors.grey.shade400,
              ),
              const SizedBox(height: 12),
              Text(
                'Không tìm thấy sản phẩm phù hợp',
                style: TextStyle(color: Colors.grey.shade600, fontSize: 15),
              ),
              if (state.filter.hasActiveFilters) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _resetAll,
                  child: const Text('Đặt lại bộ lọc'),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref
          .read(marketplaceSearchNotifierProvider.notifier)
          .search(resetPage: true),
      child: ListView.separated(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: state.items.length + (state.hasMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: state.isLoadingMore
                    ? const SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: AppColors.primary,
                        ),
                      )
                    : OutlinedButton.icon(
                        onPressed: () => ref
                            .read(marketplaceSearchNotifierProvider.notifier)
                            .loadMore(),
                        icon: const Icon(Icons.expand_more_rounded),
                        label: const Text('Tải thêm'),
                      ),
              ),
            );
          }

          final item = state.items[index];
          return _buildResultCard(context, item);
        },
      ),
    );
  }

  Widget _buildResultCard(BuildContext context, MarketplaceProductModel item) {
    return GestureDetector(
      onTap: () => context.push('/products/${item.id}'),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFEEEEEE)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: item.primaryImage.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: item.primaryImage,
                      width: 84,
                      height: 84,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => Container(
                        width: 84,
                        height: 84,
                        color: Colors.grey.shade200,
                      ),
                      errorWidget: (_, _, _) => Container(
                        width: 84,
                        height: 84,
                        color: Colors.grey.shade200,
                        child: const Icon(Icons.broken_image_outlined),
                      ),
                    )
                  : Container(
                      width: 84,
                      height: 84,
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
                    item.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.formattedPrice,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          item.conditionLabel,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: Color(0xFF475569),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (item.brand != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Text(
                            item.brand!,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: Color(0xFF334155),
                            ),
                          ),
                        ),
                      if (item.isPreInspected)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFCCFBF1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.verified_rounded,
                                size: 11,
                                color: Color(0xFF0F766E),
                              ),
                              SizedBox(width: 3),
                              Text(
                                'Đã kiểm định',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: Color(0xFF0F766E),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    AddressFormatter.formatProvinceOnly(item.sellerAddress),
                    style: TextStyle(color: Colors.grey.shade600, fontSize: 11),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChoiceChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : Colors.black87,
            fontWeight: selected ? FontWeight.bold : FontWeight.normal,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildPriceChip(String label, int value) {
    final isSelected = _selectedPriceRange == value;
    return _buildChoiceChip(
      label: label,
      selected: isSelected,
      onTap: () => _applyPriceRange(value),
    );
  }
}
