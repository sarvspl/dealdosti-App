import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cached_img.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/screens/splash_screen.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../cart/data/cart_repository.dart';
import '../../../cart/presentation/screens/cart_orders_screen.dart';
import '../../../product/presentation/screens/product_detail_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import '../../data/home_models.dart';
import '../../data/home_repository.dart';
import '../widgets/location_permission_dialog.dart';
import 'catalog_screen.dart';
import 'categories_screen.dart';
import 'product_filter_screen.dart';

class HomeScreen extends StatefulWidget {
  final AuthUser user;
  final bool embeddedInShell;
  final ValueChanged<int>? onTabSelected;

  const HomeScreen({
    super.key,
    required this.user,
    this.embeddedInShell = false,
    this.onTabSelected,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _searchCtrl = TextEditingController();
  final _bannerController = PageController();

  HomeFeedData? _feed;
  bool _isLoading = true;
  int _bannerIndex = 0;
  int _navIndex = 0;
  Timer? _bannerTimer;

  // Live search & filter state
  bool _isSearching = false;
  List<ProductItem>? _searchResults;
  ProductFilterResult _activeFilter = const ProductFilterResult();

  // Live location override
  String? _locationOverride;
  bool _fetchingLocation = false;

  @override
  void initState() {
    super.initState();
    _loadFeed();
    CartStore.instance.load();
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    _searchCtrl.dispose();
    _bannerController.dispose();
    super.dispose();
  }

  Future<void> _loadFeed({bool forceRefresh = false}) async {
    if (_feed == null) setState(() => _isLoading = true);
    final feed = await HomeRepository.instance.fetchHomeFeed(
      forceRefresh: forceRefresh,
    );
    if (!mounted) return;
    setState(() {
      _feed = feed;
      _isLoading = false;
    });
    _startBannerAutoPlay(feed.sliders.length);
  }

  void _startBannerAutoPlay(int count) {
    _bannerTimer?.cancel();
    if (count < 2) return;
    _bannerTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_bannerController.hasClients) return;
      final next = (_bannerIndex + 1) % count;
      _bannerController.animateToPage(
        next,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeInOut,
      );
    });
  }

  bool get _hasActiveQueryOrFilter =>
      _searchCtrl.text.trim().isNotEmpty || _activeFilter.hasAny;

  Future<void> _runSearchOrFilter() async {
    if (!_hasActiveQueryOrFilter) {
      setState(() {
        _searchResults = null;
        _isSearching = false;
      });
      return;
    }

    setState(() => _isSearching = true);
    try {
      final results = await HomeRepository.instance.fetchAllMatchingProducts(
        query: _searchCtrl.text,
        categoryId: _activeFilter.categoryId,
        stateSlug: _activeFilter.stateSlug,
        priceMin: _activeFilter.priceMin,
        priceMax: _activeFilter.priceMax,
        inStockOnly: _activeFilter.inStockOnly,
        sort: _activeFilter.sort,
      );
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _isSearching = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isSearching = false);
      showAuthSnackBar(context, e.message);
    }
  }

  Future<void> _openFilterScreen() async {
    final result = await ProductFilterScreen.open(
      context,
      categories: _feed?.categories ?? const [],
      states: _feed?.states ?? const [],
      initial: _activeFilter,
    );
    if (result == null) return;
    setState(() => _activeFilter = result);
    await _runSearchOrFilter();
  }

  Future<void> _openCategoriesScreen() async {
    if (widget.embeddedInShell && widget.onTabSelected != null) {
      widget.onTabSelected!(1);
      return;
    }
    final res = await Navigator.of(context).push<Object?>(
      MaterialPageRoute(
        builder: (_) => CategoriesScreen(
          initialCategories: _feed?.categories ?? const [],
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _navIndex = 0);
    if (res == 'cart') {
      _openCartOrders();
    } else if (res == 'profile') {
      _openProfileScreen();
    } else if (res is CategoryItem) {
      setState(() {
        _activeFilter = ProductFilterResult(categoryId: res.id);
      });
      await _runSearchOrFilter();
    }
  }

  void _handleBannerRedirect({
    String? link,
    String? type,
    int? typeId,
    String? productSlug,
    String? categorySlug,
    String? fallbackTitle,
  }) {
    final cleanLink = (link ?? '').trim();

    if (type == 'products' && typeId != null && typeId > 0) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: typeId)),
      );
      return;
    }

    if (type == 'categories' && typeId != null && typeId > 0) {
      final cats = _feed?.categories ?? const [];
      final match = cats.where((c) => c.id == typeId).toList();
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CatalogScreen(
            title: match.isNotEmpty ? match.first.name : (fallbackTitle ?? 'Category'),
            initialCategoryId: typeId,
          ),
        ),
      );
      return;
    }

    if (productSlug != null && productSlug.isNotEmpty) {
      final idMatch = RegExp(r'^(\d+)').firstMatch(productSlug);
      if (idMatch != null) {
        final pid = int.tryParse(idMatch.group(1)!);
        if (pid != null && pid > 0) {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: pid)),
          );
          return;
        }
      }
    }

    if (cleanLink.isNotEmpty) {
      final uri = Uri.tryParse(cleanLink.startsWith('http') ? cleanLink : 'https://dealdosti.co.in$cleanLink');
      if (uri != null) {
        final path = uri.path;
        if (path.startsWith('/product/')) {
          final seg = path.substring('/product/'.length).split('/').first;
          final idMatch = RegExp(r'^(\d+)').firstMatch(seg);
          final pid = idMatch != null ? int.tryParse(idMatch.group(1)!) : null;
          if (pid != null && pid > 0) {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ProductDetailScreen(productId: pid)),
            );
            return;
          }
        }
        final catIdParam = int.tryParse(uri.queryParameters['category_id'] ?? '');
        final catSlugParam = uri.queryParameters['category'] ?? categorySlug;
        final stateParam = uri.queryParameters['state'];

        if (catIdParam != null && catIdParam > 0) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CatalogScreen(
                title: fallbackTitle ?? 'Products',
                initialCategoryId: catIdParam,
              ),
            ),
          );
          return;
        }
        if (catSlugParam != null && catSlugParam.isNotEmpty) {
          final cats = _feed?.categories ?? const [];
          final match = cats.where((c) => c.slug == catSlugParam).toList();
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CatalogScreen(
                title: match.isNotEmpty ? match.first.name : catSlugParam,
                initialCategoryId: match.isNotEmpty ? match.first.id : null,
              ),
            ),
          );
          return;
        }
        if (stateParam != null && stateParam.isNotEmpty) {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CatalogScreen(
                title: 'Shop $stateParam by category',
                initialStateSlug: stateParam,
              ),
            ),
          );
          return;
        }
      }
    }

    if (categorySlug != null && categorySlug.isNotEmpty) {
      final cats = _feed?.categories ?? const [];
      final match = cats.where((c) => c.slug == categorySlug).toList();
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => CatalogScreen(
            title: match.isNotEmpty ? match.first.name : categorySlug,
            initialCategoryId: match.isNotEmpty ? match.first.id : null,
          ),
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CatalogScreen(title: fallbackTitle ?? 'All Products'),
      ),
    );
  }

  Future<void> _openCartOrders({CartTabFilter? initialTab}) async {
    if (widget.embeddedInShell &&
        widget.onTabSelected != null &&
        initialTab == null) {
      widget.onTabSelected!(2);
      return;
    }
    final dest = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CartOrdersScreen(initialTab: initialTab),
      ),
    );
    if (!mounted) return;
    setState(() => _navIndex = 0);
    if (dest == 'categories') {
      _openCategoriesScreen();
    } else if (dest == 'profile') {
      _openProfileScreen();
    }
  }

  Future<void> _openProfileScreen() async {
    if (widget.embeddedInShell && widget.onTabSelected != null) {
      widget.onTabSelected!(3);
      return;
    }
    final dest = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => ProfileScreen(user: widget.user),
      ),
    );
    if (!mounted) return;
    setState(() => _navIndex = 0);
    if (dest == 'categories') {
      _openCategoriesScreen();
    } else if (dest == 'cart') {
      _openCartOrders();
    }
  }

  Future<void> _addToCart(ProductItem product) async {
    try {
      await CartStore.instance.addProduct(product);
      if (!mounted) return;
      showAuthSnackBar(
        context,
        '${product.name} added to cart',
        isError: false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthSnackBar(context, e.message);
    }
  }

  Future<void> _updateCartQty(int productId, int qty) async {
    try {
      await CartStore.instance.updateQty(productId, qty);
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthSnackBar(context, e.message);
    }
  }

  void _showCartSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => ListenableBuilder(
        listenable: CartStore.instance,
        builder: (ctx, _) {
          final items = CartStore.instance.items;
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Your Cart (${CartStore.instance.totalCount})',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        '₹${CartStore.instance.subtotal.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.splashOrange,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Text(
                        'Your cart is empty.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 340),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const Divider(height: 16),
                        itemBuilder: (_, idx) {
                          final item = items[idx];
                          return Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 52,
                                  height: 52,
                                  child: CachedImg(
                                    url: ApiConfig.resolveImageUrl(item.image),
                                    memCacheWidth: 160,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '₹${item.effectivePrice.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: () => _updateCartQty(
                                      item.productId,
                                      item.qty - 1,
                                    ),
                                    icon: const Icon(Icons.remove_circle_outline),
                                    iconSize: 20,
                                  ),
                                  Text(
                                    '${item.qty}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () => _updateCartQty(
                                      item.productId,
                                      item.qty + 1,
                                    ),
                                    icon: const Icon(
                                      Icons.add_circle,
                                      color: AppColors.splashOrange,
                                    ),
                                    iconSize: 20,
                                  ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _handleSelectLocation() async {
    final choice = await LocationPermissionDialog.show(context);
    if (choice == null || choice == LocationChoice.deny) return;

    setState(() => _fetchingLocation = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        showAuthSnackBar(context, 'Please turn on GPS / Location Services.');
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        showAuthSnackBar(context, 'Location permission denied.');
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );

      final resolved = await HomeRepository.instance.reverseGeocode(
        lat: pos.latitude,
        lon: pos.longitude,
      );
      if (!mounted) return;
      if (resolved != null && resolved.isNotEmpty) {
        setState(() => _locationOverride = resolved);
      } else {
        showAuthSnackBar(
          context,
          'Could not resolve city/pincode from coordinates.',
        );
      }
    } catch (_) {
      if (!mounted) return;
      showAuthSnackBar(context, 'Failed to fetch live location.');
    } finally {
      if (mounted) setState(() => _fetchingLocation = false);
    }
  }

  Future<void> _logout() async {
    await AuthRepository.instance.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const SplashScreen()),
      (_) => false,
    );
  }

  void _showProfileSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _UserAvatar(user: widget.user, radius: 30),
            const SizedBox(height: 12),
            Text(
              widget.user.name,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            if (widget.user.email != null && widget.user.email!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  widget.user.email!,
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: () {
                  Navigator.pop(ctx);
                  _logout();
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.darkButton,
                  foregroundColor: AppColors.white,
                  shape: const StadiumBorder(),
                ),
                child: const Text('Sign Out'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final feed = _feed;
    final showSearchMode = _searchResults != null || _isSearching;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: Stack(
          children: [
            RefreshIndicator(
              color: AppColors.splashOrange,
              onRefresh: () async {
                await Future.wait([
                  _loadFeed(forceRefresh: true),
                  CartStore.instance.load(),
                ]);
              },
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(child: _buildOrangeHeader(feed)),
                  if (_isLoading && feed == null)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.splashOrange,
                        ),
                      ),
                    )
                  else if (showSearchMode) ...[
                    SliverToBoxAdapter(child: _buildSearchResultsHeader()),
                    if (_isSearching)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.splashOrange,
                          ),
                        ),
                      )
                    else if (_searchResults != null && _searchResults!.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Text(
                            'No matching products found.',
                            style: TextStyle(
                              fontSize: 15,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      )
                    else if (_searchResults != null)
                      _buildProductGrid(_searchResults!),
                  ] else ...[
                    if (feed != null && feed.sliders.isNotEmpty)
                      SliverToBoxAdapter(child: _buildHeroCarousel(feed.sliders)),
                    if (feed != null && feed.categories.isNotEmpty)
                      SliverToBoxAdapter(child: _buildCategoryBand(feed.categories)),
                    if (feed != null && feed.states.isNotEmpty)
                      SliverToBoxAdapter(child: _buildStateSection(feed.states)),
                    if (feed != null && feed.offers.isNotEmpty)
                      SliverToBoxAdapter(child: _buildOffersSection(feed.offers)),
                    if (feed != null && feed.popularProducts.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _buildBestSellingHeader(),
                      ),
                    if (feed != null && feed.popularProducts.isNotEmpty)
                      _buildProductGrid(feed.popularProducts)
                    else
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(24, 48, 24, 120),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.cloud_off_rounded,
                                size: 42,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Could not load catalog from server.',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Server: ${ApiConfig.baseUrl}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 14),
                              OutlinedButton(
                                onPressed: () => _loadFeed(forceRefresh: true),
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
            if (!widget.embeddedInShell)
              Positioned(
                left: 20,
                right: 20,
                bottom: 18,
                child: SafeArea(
                  top: false,
                  child: _FloatingBottomBar(
                    selectedIndex: _navIndex,
                    onSelect: (i) {
                      setState(() => _navIndex = i);
                      if (i == 0 && _searchResults != null) {
                        _searchCtrl.clear();
                        _activeFilter = const ProductFilterResult();
                        _runSearchOrFilter();
                      } else if (i == 1) {
                        _openCategoriesScreen();
                      } else if (i == 2) {
                        _openCartOrders();
                      } else if (i == 3) {
                        _openProfileScreen();
                      }
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProductGrid(List<ProductItem> products) {
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.72,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final product = products[index];
            return ListenableBuilder(
              listenable: CartStore.instance,
              builder: (context, _) {
                final qty = CartStore.instance.qtyFor(product.id);
                return _ProductCard(
                  product: product,
                  cartQty: qty,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => ProductDetailScreen(
                          productId: product.id,
                          preview: product,
                        ),
                      ),
                    );
                  },
                  onAdd: () => _addToCart(product),
                  onIncrement: () => _updateCartQty(product.id, qty + 1),
                  onDecrement: () => _updateCartQty(product.id, qty - 1),
                );
              },
            );
          },
          childCount: products.length,
        ),
      ),
    );
  }

  Widget _buildOrangeHeader(HomeFeedData? feed) {
    final location =
        _locationOverride ?? feed?.locationLabel ?? 'Select delivery location';

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.splashOrange,
        borderRadius: BorderRadius.vertical(
          bottom: Radius.circular(24),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
          child: Column(
            children: [
              Row(
                children: [
                  GestureDetector(
                    onTap: _openProfileScreen,
                    child: _UserAvatar(user: widget.user, radius: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Hello, ${widget.user.name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.white,
                          ),
                        ),
                        const SizedBox(height: 3),
                        GestureDetector(
                          onTap: _fetchingLocation ? null : _handleSelectLocation,
                          child: Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 14,
                                color: AppColors.white,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  _fetchingLocation
                                      ? 'Fetching live location...'
                                      : location,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.white.withValues(alpha: 0.94),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 2),
                              Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 16,
                                color: AppColors.white.withValues(alpha: 0.9),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ListenableBuilder(
                    listenable: CartStore.instance,
                    builder: (context, _) {
                      final count = CartStore.instance.totalCount;
                      return GestureDetector(
                        onTap: () => _openCartOrders(),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: const BoxDecoration(
                            color: AppColors.white,
                            shape: BoxShape.circle,
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            alignment: Alignment.center,
                            children: [
                              const Icon(
                                Icons.shopping_bag_outlined,
                                color: AppColors.textPrimary,
                                size: 21,
                              ),
                              if (count > 0)
                                Positioned(
                                  top: -2,
                                  right: -2,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: const BoxDecoration(
                                      color: AppColors.darkButton,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      count > 99 ? '99+' : '$count',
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
                      );
                    },
                  ),
                  const SizedBox(width: 8),
                  Container(
                    width: 42,
                    height: 42,
                    decoration: const BoxDecoration(
                      color: AppColors.white,
                      shape: BoxShape.circle,
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        const Icon(
                          Icons.notifications_none_rounded,
                          color: AppColors.textPrimary,
                          size: 22,
                        ),
                        if (feed?.hasUnreadNotifications ?? false)
                          Positioned(
                            top: 10,
                            right: 11,
                            child: Container(
                              width: 7,
                              height: 7,
                              decoration: const BoxDecoration(
                                color: AppColors.forgotRed,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(999),
                ),
                padding: const EdgeInsets.only(left: 14, right: 5),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: _runSearchOrFilter,
                      child: const Icon(
                        Icons.search_rounded,
                        color: AppColors.textSecondary,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _runSearchOrFilter(),
                        onChanged: (val) {
                          setState(() {});
                          if (val.trim().isEmpty && !_activeFilter.hasAny) {
                            setState(() => _searchResults = null);
                          }
                        },
                        decoration: const InputDecoration(
                          hintText: 'Search',
                          hintStyle: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                        ),
                      ),
                    ),
                    if (_searchCtrl.text.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        color: AppColors.textSecondary,
                        onPressed: () {
                          _searchCtrl.clear();
                          _runSearchOrFilter();
                        },
                      ),
                    GestureDetector(
                      onTap: _openFilterScreen,
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _activeFilter.hasAny
                              ? AppColors.splashOrange
                              : Colors.transparent,
                          border: Border.all(
                            color: AppColors.splashOrange,
                            width: 1.5,
                          ),
                        ),
                        child: Icon(
                          Icons.tune_rounded,
                          size: 18,
                          color: _activeFilter.hasAny
                              ? AppColors.white
                              : AppColors.textPrimary,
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
    );
  }

  Widget _buildSearchResultsHeader() {
    final count = _searchResults?.length ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            _isSearching ? 'Searching...' : 'Results ($count)',
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          TextButton(
            onPressed: () {
              _searchCtrl.clear();
              _activeFilter = const ProductFilterResult();
              _runSearchOrFilter();
            },
            child: const Text(
              'Clear',
              style: TextStyle(color: AppColors.splashOrange),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroCarousel(List<SliderItem> sliders) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: 3 / 1,
            child: PageView.builder(
              controller: _bannerController,
              itemCount: sliders.length,
              onPageChanged: (i) => setState(() => _bannerIndex = i),
              itemBuilder: (context, index) {
                final s = sliders[index];
                final bgUrl = ApiConfig.resolveImageUrl(s.bgImage);
                final fgUrl = ApiConfig.resolveImageUrl(s.image);
                final bannerUrl = bgUrl.isNotEmpty ? bgUrl : fgUrl;

                return GestureDetector(
                  onTap: () => _handleBannerRedirect(
                    link: (s.buyNowLink ?? '').isNotEmpty ? s.buyNowLink : s.link,
                    type: s.type,
                    typeId: s.typeId,
                    fallbackTitle: s.title,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: CachedImg(
                      url: bannerUrl,
                      fit: BoxFit.fill,
                      memCacheWidth: 1080,
                      fallback: _GradientSlideFallback(slide: s),
                    ),
                  ),
                );
              },
            ),
          ),
          if (sliders.length > 1) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(sliders.length, (i) {
                final active = i == _bannerIndex;
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: active ? 16 : 6,
                  height: 5,
                  decoration: BoxDecoration(
                    color: active ? AppColors.textPrimary : const Color(0xFFD5D5D5),
                    borderRadius: BorderRadius.circular(999),
                  ),
                );
              }),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCategoryBand(List<CategoryItem> categories) {
    return Container(
      width: double.infinity,
      color: AppColors.darkButton,
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Shop by Category',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AppColors.white,
                  ),
                ),
                GestureDetector(
                  onTap: _openCategoriesScreen,
                  child: const Text(
                    'view all',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.white,
                      decoration: TextDecoration.underline,
                      decorationColor: AppColors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: categories.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final cat = categories[index];
                final imgUrl = ApiConfig.resolveImageUrl(cat.image);
                return GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CatalogScreen(
                          title: cat.name,
                          initialCategoryId: cat.id,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(5, 4, 16, 4),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ClipOval(
                          child: Container(
                            width: 36,
                            height: 36,
                            color: AppColors.inputFill,
                            child: CachedImg(
                              url: imgUrl,
                              memCacheWidth: 120,
                              fallback: const Icon(
                                Icons.category_outlined,
                                size: 18,
                                color: AppColors.splashOrange,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          cat.name,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStateSection(List<IndianStateItem> states) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Shop by State',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const CatalogScreen(
                          title: 'Shop by State',
                        ),
                      ),
                    );
                  },
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: const BoxDecoration(
                      color: AppColors.backButtonGrey,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      size: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 102,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: states.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final st = states[index];
                final imgUrl = ApiConfig.resolveImageUrl(st.image);
                return GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CatalogScreen(
                          title: 'Shop ${st.name} by category',
                          initialStateSlug: st.slug,
                        ),
                      ),
                    );
                  },
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: SizedBox(
                      width: 92,
                      height: 102,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CachedImg(
                            url: imgUrl,
                            memCacheWidth: 220,
                            fallback: Container(color: AppColors.welcomeHeaderBg),
                          ),
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              color: Colors.black.withValues(alpha: 0.45),
                              child: Text(
                                st.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOffersSection(List<OfferItem> offers) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 10),
      child: SizedBox(
        height: 136,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          scrollDirection: Axis.horizontal,
          itemCount: offers.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, index) {
            final offer = offers[index];
            final imgUrl = ApiConfig.resolveImageUrl(offer.image);
            return GestureDetector(
              onTap: () => _handleBannerRedirect(
                link: offer.link,
                type: offer.type,
                typeId: offer.typeId,
                productSlug: offer.productSlug,
                categorySlug: offer.categorySlug,
                fallbackTitle: offer.title ?? offer.categoryName,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  width: 250,
                  child: CachedImg(
                    url: imgUrl,
                    memCacheWidth: 540,
                    fallback: Container(
                      color: const Color(0xFF14532D),
                      padding: const EdgeInsets.all(14),
                      alignment: Alignment.centerLeft,
                      child: Text(
                        offer.title ?? 'Special Offer',
                        style: const TextStyle(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBestSellingHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const Text(
            'Our Best Selling Products',
            style: TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          GestureDetector(
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const CatalogScreen(
                    title: 'Best Selling Products',
                    initialSort: 'popular',
                  ),
                ),
              );
            },
            child: const Text(
              'view all',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textPrimary,
                decoration: TextDecoration.underline,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _GradientSlideFallback extends StatelessWidget {
  final SliderItem slide;

  const _GradientSlideFallback({required this.slide});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [Color(0xFFFFE6D5), Color(0xFFFFB687), Color(0xFFFB6B12)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if ((slide.title ?? '').isNotEmpty)
            Text(
              slide.title!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          if ((slide.subheading ?? '').isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              slide.subheading!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _UserAvatar extends StatelessWidget {
  final AuthUser user;
  final double radius;

  const _UserAvatar({
    required this.user,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final imgUrl = ApiConfig.resolveImageUrl(user.image);
    final initial = user.name.trim().isNotEmpty
        ? user.name.trim()[0].toUpperCase()
        : 'D';

    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.splashCream,
        border: Border.all(color: AppColors.white, width: 1.5),
      ),
      child: ClipOval(
        child: CachedImg(
          url: imgUrl,
          memCacheWidth: 160,
          fallback: Center(
            child: Text(
              initial,
              style: TextStyle(
                fontSize: radius * 0.85,
                fontWeight: FontWeight.w700,
                color: AppColors.splashOrange,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProductCard extends StatelessWidget {
  final ProductItem product;
  final int cartQty;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final VoidCallback onIncrement;
  final VoidCallback onDecrement;

  const _ProductCard({
    required this.product,
    required this.cartQty,
    required this.onTap,
    required this.onAdd,
    required this.onIncrement,
    required this.onDecrement,
  });

  @override
  Widget build(BuildContext context) {
    final imgUrl = ApiConfig.resolveImageUrl(product.image);
    final discount = product.discountPercent;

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
                  CachedImg(
                    url: imgUrl,
                    memCacheWidth: 400,
                  ),
                  if (discount > 0)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF34A853),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$discount% OFF',
                          style: const TextStyle(
                            fontSize: 10.5,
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
                Text(
                  product.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '₹${product.effectivePrice.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (discount > 0)
                            Text(
                              '₹${product.price.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if (cartQty <= 0)
                      GestureDetector(
                        onTap: onAdd,
                        child: Container(
                          width: 30,
                          height: 30,
                          decoration: const BoxDecoration(
                            color: AppColors.splashOrange,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.add_rounded,
                            color: AppColors.white,
                            size: 18,
                          ),
                        ),
                      )
                    else
                      Container(
                        height: 28,
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: AppColors.splashCream,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(color: AppColors.splashOrange),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            GestureDetector(
                              onTap: onDecrement,
                              child: const Icon(
                                Icons.remove_rounded,
                                size: 15,
                                color: AppColors.splashOrange,
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                '$cartQty',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: onIncrement,
                              child: const Icon(
                                Icons.add_rounded,
                                size: 15,
                                color: AppColors.splashOrange,
                              ),
                            ),
                          ],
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

class _FloatingBottomBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _FloatingBottomBar({
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final icons = [
      Icons.home_outlined,
      Icons.grid_view_rounded,
      Icons.shopping_bag_outlined,
      Icons.person_outline_rounded,
    ];

    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFFFFE5CC),
          borderRadius: BorderRadius.circular(999),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(icons.length, (i) {
            final active = i == selectedIndex;
            return GestureDetector(
              onTap: () => onSelect(i),
              child: Container(
                width: 48,
                height: 48,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: active ? AppColors.splashOrange : AppColors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icons[i],
                  size: 22,
                  color: active ? AppColors.white : AppColors.textPrimary,
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
