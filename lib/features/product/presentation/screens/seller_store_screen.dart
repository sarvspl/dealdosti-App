import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cached_img.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../cart/data/cart_repository.dart';
import '../../../home/data/home_models.dart';
import '../../../home/data/home_repository.dart';
import '../../data/product_detail_repository.dart';
import 'product_detail_screen.dart';

class SellerStoreScreen extends StatefulWidget {
  final String? sellerSlug;
  final int? sellerId;
  final String sellerName;

  const SellerStoreScreen({
    super.key,
    this.sellerSlug,
    this.sellerId,
    required this.sellerName,
  });

  @override
  State<SellerStoreScreen> createState() => _SellerStoreScreenState();
}

class _SellerStoreScreenState extends State<SellerStoreScreen> {
  StoreDetails? _store;
  List<ProductItem> _products = const [];
  List<IndianStateItem> _states = const [];
  List<CategoryItem> _categories = const [];
  String? _selectedStateSlug;
  int? _selectedCategoryId;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    final slug = widget.sellerSlug;

    // Load filter dropdown options in background without blocking product grid
    HomeRepository.instance.fetchHomeFeed().then((feed) {
      if (!mounted) return;
      setState(() {
        _states = feed.states;
        _categories = feed.categories;
      });
    }).catchError((_) {});

    // Load store header info independently
    if (slug != null && slug.isNotEmpty) {
      ProductDetailRepository.instance.fetchStore(slug).then((s) {
        if (!mounted || s == null) return;
        setState(() => _store = s);
      }).catchError((_) {});
    }

    try {
      final rows = await ProductDetailRepository.instance.fetchStoreProducts(
        storeSlug: slug,
        sellerId: widget.sellerId,
        searchFallback: (slug == null || slug.isEmpty) ? widget.sellerName : null,
        stateSlug: _selectedStateSlug,
        categoryId: _selectedCategoryId,
      );
      if (!mounted) return;
      setState(() {
        _products = rows;
        _loading = false;
      });
      for (final p in rows.take(8)) {
        final url = ApiConfig.resolveImageUrl(p.image);
        if (url.isNotEmpty) {
          precacheImage(
            ResizeImage(CachedNetworkImageProvider(url), width: 320),
            context,
          );
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAuthSnackBar(context, e.message);
    }
  }

  Future<void> _reloadProducts() async {
    setState(() => _loading = true);
    try {
      final slug = widget.sellerSlug;
      final rows = await ProductDetailRepository.instance.fetchStoreProducts(
        storeSlug: slug,
        sellerId: widget.sellerId,
        searchFallback: (slug == null || slug.isEmpty) ? widget.sellerName : null,
        stateSlug: _selectedStateSlug,
        categoryId: _selectedCategoryId,
      );
      if (!mounted) return;
      setState(() {
        _products = rows;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAuthSnackBar(context, e.message);
    }
  }

  Future<void> _shareStore() async {
    final storeName = _store?.storeName.isNotEmpty == true
        ? _store!.storeName
        : widget.sellerName;
    final slug = _store?.slug ?? widget.sellerSlug ?? '';
    final url = slug.isNotEmpty
        ? 'https://dealdosti.co.in/store/$slug'
        : 'https://dealdosti.co.in';
    await SharePlus.instance.share(
      ShareParams(text: 'Explore $storeName on DealDosti!\n$url'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storeName = _store?.storeName.isNotEmpty == true
        ? _store!.storeName
        : widget.sellerName;
    final initial =
        storeName.isNotEmpty ? storeName[0].toUpperCase() : 'D';
    final logoUrl = ApiConfig.resolveImageUrl(_store?.logo);

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Row(
                children: [
                  const AuthBackButton(),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      storeName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.splashOrange,
                onRefresh: _loadAll,
                child: CustomScrollView(
                  slivers: [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEBD6),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 58,
                                    height: 58,
                                    decoration: BoxDecoration(
                                      color: AppColors.white,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: logoUrl.isNotEmpty
                                        ? ClipRRect(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            child: CachedImg(
                                              url: logoUrl,
                                              memCacheWidth: 160,
                                            ),
                                          )
                                        : Center(
                                            child: Text(
                                              initial,
                                              style: const TextStyle(
                                                fontSize: 26,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.splashOrange,
                                              ),
                                            ),
                                          ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          storeName,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFE0F2FE),
                                                borderRadius:
                                                    BorderRadius.circular(999),
                                              ),
                                              child: const Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons
                                                        .verified_user_outlined,
                                                    size: 12,
                                                    color: Color(0xFF0369A1),
                                                  ),
                                                  SizedBox(width: 4),
                                                  Text(
                                                    'Registered Seller',
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: Color(0xFF0369A1),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            if ((_store?.stateName ?? '')
                                                .isNotEmpty)
                                              Text(
                                                _store!.stateName!,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                            Text(
                                              '${_products.length} products',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color: AppColors.textSecondary,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if ((_store?.storeDescription ?? '')
                                  .trim()
                                  .isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Text(
                                  _store!.storeDescription!.trim(),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    height: 1.4,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: _shareStore,
                                icon: const Icon(
                                  Icons.ios_share_rounded,
                                  size: 15,
                                  color: AppColors.textPrimary,
                                ),
                                label: const Text(
                                  'Share store',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: AppColors.white,
                                  side: const BorderSide(
                                    color: Color(0xFFE5E7EB),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: _filterDropdown<String?>(
                                value: _selectedStateSlug,
                                hint: 'All States',
                                items: [
                                  const DropdownMenuItem<String?>(
                                    value: null,
                                    child: Text('All States'),
                                  ),
                                  ..._states.map(
                                    (s) => DropdownMenuItem<String?>(
                                      value: s.slug,
                                      child: Text(
                                        s.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) {
                                  setState(() => _selectedStateSlug = val);
                                  _reloadProducts();
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _filterDropdown<int?>(
                                value: _selectedCategoryId,
                                hint: 'All Categories',
                                items: [
                                  const DropdownMenuItem<int?>(
                                    value: null,
                                    child: Text('All Categories'),
                                  ),
                                  ..._categories.map(
                                    (c) => DropdownMenuItem<int?>(
                                      value: c.id,
                                      child: Text(
                                        c.name,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) {
                                  setState(() => _selectedCategoryId = val);
                                  _reloadProducts();
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_loading)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: CircularProgressIndicator(
                            color: AppColors.splashOrange,
                          ),
                        ),
                      )
                    else if (_products.isEmpty)
                      const SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Text(
                            'No products found for this seller.',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        sliver: SliverGrid(
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 0.72,
                          ),
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final p = _products[index];
                              return ListenableBuilder(
                                listenable: CartStore.instance,
                                builder: (context, _) {
                                  final qty = CartStore.instance.qtyFor(p.id);
                                  return _StoreProductCard(
                                    product: p,
                                    cartQty: qty,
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
                                    onAdd: () =>
                                        CartStore.instance.addProduct(p),
                                    onInc: () =>
                                        CartStore.instance.increment(p.id),
                                    onDec: () =>
                                        CartStore.instance.decrement(p.id),
                                  );
                                },
                              );
                            },
                            childCount: _products.length,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filterDropdown<T>({
    required T value,
    required String hint,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFD5D5D5)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          hint: Text(hint, style: const TextStyle(fontSize: 12.5)),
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

class _StoreProductCard extends StatelessWidget {
  final ProductItem product;
  final int cartQty;
  final VoidCallback onTap;
  final VoidCallback onAdd;
  final VoidCallback onInc;
  final VoidCallback onDec;

  const _StoreProductCard({
    required this.product,
    required this.cartQty,
    required this.onTap,
    required this.onAdd,
    required this.onInc,
    required this.onDec,
  });

  @override
  Widget build(BuildContext context) {
    final img = ApiConfig.resolveImageUrl(product.image);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE5E7EB)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(13)),
                child: SizedBox(
                  width: double.infinity,
                  child: CachedImg(url: img, memCacheWidth: 320),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if ((product.sellerStoreName ?? '').isNotEmpty)
                    Text(
                      product.sellerStoreName!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF16A34A),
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
                  Row(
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
                      if (cartQty == 0)
                        GestureDetector(
                          onTap: onAdd,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.splashOrange,
                              borderRadius: BorderRadius.circular(999),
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
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: AppColors.splashOrange),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              GestureDetector(
                                onTap: onDec,
                                child: const Icon(
                                  Icons.remove,
                                  size: 14,
                                  color: AppColors.splashOrange,
                                ),
                              ),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: Text(
                                  '$cartQty',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: onInc,
                                child: const Icon(
                                  Icons.add,
                                  size: 14,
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
