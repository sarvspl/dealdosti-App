import 'package:flutter/material.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cached_img.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../cart/data/cart_repository.dart';
import '../../../product/presentation/screens/product_detail_screen.dart';
import '../../data/home_models.dart';
import '../../data/home_repository.dart';

class CatalogScreen extends StatefulWidget {
  final String title;
  final int? initialCategoryId;
  final String? initialStateSlug;
  final String? initialSort;
  final String? initialSearch;

  const CatalogScreen({
    super.key,
    required this.title,
    this.initialCategoryId,
    this.initialStateSlug,
    this.initialSort,
    this.initialSearch,
  });

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  final _scrollCtrl = ScrollController();

  List<CategoryItem> _categories = const [];
  List<IndianStateItem> _states = const [];
  List<ProductItem> _products = [];

  int? _categoryId;
  String? _stateSlug;
  String? _sort;
  String _search = '';

  int _page = 1;
  int _total = 0;
  int _totalPages = 1;
  bool _isLoading = true;
  bool _isLoadingMore = false;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.initialCategoryId;
    _stateSlug = widget.initialStateSlug;
    _sort = widget.initialSort;
    _search = widget.initialSearch ?? '';
    _scrollCtrl.addListener(_onScroll);
    _init();
  }

  @override
  void dispose() {
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels >=
            _scrollCtrl.position.maxScrollExtent - 300 &&
        !_isLoadingMore &&
        _page < _totalPages) {
      _loadNextPage();
    }
  }

  Future<void> _init() async {
    await Future.wait([
      _loadMeta(),
      _loadProducts(reset: true),
    ]);
  }

  Future<void> _loadMeta() async {
    final results = await Future.wait([
      HomeRepository.instance.fetchHomeFeed(),
      if (_stateSlug != null && _stateSlug!.isNotEmpty)
        HomeRepository.instance.fetchCategoriesForState(_stateSlug),
    ]);
    if (!mounted) return;
    final feed = results[0] as HomeFeedData;
    final stateCats = results.length > 1 ? results[1] as List<CategoryItem> : null;
    setState(() {
      _states = feed.states;
      _categories = (stateCats != null && stateCats.isNotEmpty)
          ? stateCats
          : feed.categories;
    });
  }

  Future<void> _loadProducts({bool reset = false}) async {
    if (reset) {
      setState(() {
        _isLoading = true;
        _page = 1;
      });
    }
    try {
      final res = await HomeRepository.instance.fetchProductsPage(
        page: 1,
        perPage: 60,
        query: _search,
        categoryId: _categoryId,
        stateSlug: _stateSlug,
        sort: _sort,
      );
      if (!mounted) return;
      setState(() {
        _products = res.rows;
        _total = res.total;
        _page = res.page;
        _totalPages = res.totalPages;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAuthSnackBar(context, e.message);
    }
  }

  Future<void> _loadNextPage() async {
    if (_isLoadingMore || _page >= _totalPages) return;
    setState(() => _isLoadingMore = true);
    try {
      final res = await HomeRepository.instance.fetchProductsPage(
        page: _page + 1,
        perPage: 60,
        query: _search,
        categoryId: _categoryId,
        stateSlug: _stateSlug,
        sort: _sort,
      );
      if (!mounted) return;
      setState(() {
        _products = [..._products, ...res.rows];
        _total = res.total;
        _page = res.page;
        _totalPages = res.totalPages;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  Future<void> _onStateChanged(String? nextState) async {
    setState(() => _stateSlug = nextState);
    final catsFuture = nextState != null && nextState.isNotEmpty
        ? HomeRepository.instance.fetchCategoriesForState(nextState)
        : HomeRepository.instance.fetchHomeFeed().then((f) => f.categories);

    await Future.wait([
      catsFuture.then((cats) {
        if (!mounted) return;
        setState(() {
          _categories = cats;
          if (_categoryId != null && !cats.any((c) => c.id == _categoryId)) {
            _categoryId = null;
          }
        });
      }),
      _loadProducts(reset: true),
    ]);
  }

  String get _headerHeading {
    if (_stateSlug != null && _stateSlug!.isNotEmpty) {
      final match = _states.where((s) => s.slug == _stateSlug).toList();
      final name = match.isNotEmpty ? match.first.name : _stateSlug!;
      return 'Shop $name by category';
    }
    if (_categoryId != null) {
      final match = _categories.where((c) => c.id == _categoryId).toList();
      if (match.isNotEmpty) return match.first.name;
    }
    return widget.title;
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final crossAxisCount = screenWidth >= 900 ? 4 : (screenWidth >= 600 ? 3 : 2);

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const AuthBackButton(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _headerHeading,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 17.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_categories.isNotEmpty)
              SizedBox(
                height: 44,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length + 1,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      final allSelected = _categoryId == null;
                      return GestureDetector(
                        onTap: () {
                          setState(() => _categoryId = null);
                          _loadProducts(reset: true);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: allSelected
                                ? AppColors.splashCream
                                : AppColors.white,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: allSelected
                                  ? AppColors.splashOrange
                                  : const Color(0xFFE5E7EB),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            'All',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: allSelected
                                  ? AppColors.splashOrange
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ),
                      );
                    }
                    final cat = _categories[index - 1];
                    final selected = _categoryId == cat.id;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _categoryId = selected ? null : cat.id;
                        });
                        _loadProducts(reset: true);
                      },
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(6, 4, 14, 4),
                        decoration: BoxDecoration(
                          color: selected
                              ? AppColors.splashCream
                              : AppColors.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: selected
                                ? AppColors.splashOrange
                                : const Color(0xFFE5E7EB),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ClipOval(
                              child: SizedBox(
                                width: 28,
                                height: 28,
                                child: CachedImg(
                                  url: ApiConfig.resolveImageUrl(cat.image),
                                  memCacheWidth: 90,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              cat.name,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? AppColors.splashOrange
                                    : AppColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _FilterDropdown<String?>(
                      value: _states.any((s) => s.slug == _stateSlug)
                          ? _stateSlug
                          : null,
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('All States', overflow: TextOverflow.ellipsis),
                        ),
                        ..._states.map(
                          (s) => DropdownMenuItem(
                            value: s.slug,
                            child: Text(s.name, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                      onChanged: _onStateChanged,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _FilterDropdown<int?>(
                      value: _categories.any((c) => c.id == _categoryId)
                          ? _categoryId
                          : null,
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text(
                            'All Categories',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ..._categories.map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.name, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                      onChanged: (v) {
                        setState(() => _categoryId = v);
                        _loadProducts(reset: true);
                      },
                    ),
                  ),
                  if (_categoryId != null || _stateSlug != null || _sort != null)
                    TextButton(
                      onPressed: () {
                        setState(() {
                          _categoryId = null;
                          _stateSlug = null;
                          _sort = null;
                        });
                        _onStateChanged(null);
                      },
                      child: const Text(
                        'Clear',
                        style: TextStyle(
                          color: AppColors.splashOrange,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'Showing ${_products.length} of $_total products',
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.splashOrange,
                      ),
                    )
                  : _products.isEmpty
                      ? const Center(
                          child: Text(
                            'No products found for this selection.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      : RefreshIndicator(
                          color: AppColors.splashOrange,
                          onRefresh: () => _loadProducts(reset: true),
                          child: GridView.builder(
                            controller: _scrollCtrl,
                            cacheExtent: 1400,
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.65,
                            ),
                            itemCount:
                                _products.length + (_isLoadingMore ? 1 : 0),
                            itemBuilder: (context, idx) {
                              if (idx >= _products.length) {
                                return const Center(
                                  child: CircularProgressIndicator(
                                    color: AppColors.splashOrange,
                                  ),
                                );
                              }
                              final p = _products[idx];
                              return _CatalogCard(
                                product: p,
                                onTap: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ProductDetailScreen(
                                        productId: p.id,
                                        preview: p,
                                      ),
                                    ),
                                  );
                                },
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  const _FilterDropdown({
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          isDense: true,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w500,
          ),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

class _CatalogCard extends StatelessWidget {
  final ProductItem product;
  final VoidCallback onTap;

  const _CatalogCard({
    required this.product,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final imgUrl = ApiConfig.resolveImageUrl(product.image);
    final discount = product.discountPercent;
    final sub = product.sellerStoreName ?? product.brandName ?? '';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEEEEEE)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(13),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CachedImg(url: imgUrl, memCacheWidth: 380),
                    if (discount > 0)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF34A853),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$discount% OFF',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 8, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (sub.isNotEmpty)
                    Text(
                      sub,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF2E7D32),
                      ),
                    ),
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ListenableBuilder(
                    listenable: CartStore.instance,
                    builder: (context, _) {
                      final qty = CartStore.instance.qtyFor(product.id);
                      return Row(
                        children: [
                          Expanded(
                            child: Text(
                              '₹${product.effectivePrice.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          if (qty <= 0)
                            GestureDetector(
                              onTap: () => CartStore.instance.addProduct(product),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.splashOrange,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  '+ Add',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            )
                          else
                            Container(
                              height: 26,
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              decoration: BoxDecoration(
                                color: AppColors.splashCream,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: AppColors.splashOrange,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    onTap: () => CartStore.instance
                                        .decrement(product.id),
                                    child: const Icon(
                                      Icons.remove_rounded,
                                      size: 14,
                                      color: AppColors.splashOrange,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                    child: Text(
                                      '$qty',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => CartStore.instance
                                        .increment(product.id),
                                    child: const Icon(
                                      Icons.add_rounded,
                                      size: 14,
                                      color: AppColors.splashOrange,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      );
                    },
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
