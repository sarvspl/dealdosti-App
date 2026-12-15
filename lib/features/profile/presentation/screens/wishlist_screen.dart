import 'package:flutter/material.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cached_img.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../cart/data/cart_repository.dart';
import '../../../home/data/home_models.dart';
import '../../../product/data/product_detail_repository.dart';
import '../../../product/presentation/screens/product_detail_screen.dart';

class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  List<ProductItem> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadWishlist();
  }

  Future<void> _loadWishlist() async {
    setState(() => _loading = true);
    try {
      final rows = await ProductDetailRepository.instance.fetchWishlistItems();
      CachedImg.precacheUrls(
        rows.take(24).map((p) => ApiConfig.resolveImageUrl(p.image)),
        width: 360,
      );
      if (!mounted) return;
      setState(() {
        _items = rows;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAuthSnackBar(context, e.message);
    }
  }

  Future<void> _removeItem(ProductItem item) async {
    final prev = List<ProductItem>.from(_items);
    setState(() => _items = _items.where((e) => e.id != item.id).toList());
    try {
      await ProductDetailRepository.instance.toggleWishlist(item.id, true);
      if (!mounted) return;
      showAuthSnackBar(context, 'Removed from wishlist', isError: false);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _items = prev);
      showAuthSnackBar(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final crossAxisCount = width > 640 ? 3 : 2;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  const AuthBackButton(),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Wishlist',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (_items.isNotEmpty)
                    Text(
                      '${_items.length} ${_items.length == 1 ? 'item' : 'items'}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.splashOrange,
                      ),
                    )
                  : _items.isEmpty
                      ? RefreshIndicator(
                          color: AppColors.splashOrange,
                          onRefresh: _loadWishlist,
                          child: ListView(
                            padding: const EdgeInsets.all(32),
                            children: const [
                              SizedBox(height: 80),
                              Icon(
                                Icons.favorite_border_rounded,
                                size: 54,
                                color: AppColors.textHint,
                              ),
                              SizedBox(height: 14),
                              Text(
                                'Your wishlist is empty',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Tap the heart icon on any product to save it here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          color: AppColors.splashOrange,
                          onRefresh: _loadWishlist,
                          child: GridView.builder(
                            cacheExtent: 1200,
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: crossAxisCount,
                              mainAxisSpacing: 12,
                              crossAxisSpacing: 12,
                              childAspectRatio: 0.64,
                            ),
                            itemCount: _items.length,
                            itemBuilder: (context, idx) {
                              final p = _items[idx];
                              return _WishlistCard(
                                product: p,
                                onTap: () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ProductDetailScreen(
                                        productId: p.id,
                                        preview: p,
                                      ),
                                    ),
                                  );
                                  _loadWishlist();
                                },
                                onRemove: () => _removeItem(p),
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

class _WishlistCard extends StatelessWidget {
  final ProductItem product;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _WishlistCard({
    required this.product,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final hasDiscount = product.discountPercent > 0;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFEEEEEE)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(14),
                    ),
                    child: SizedBox.expand(
                      child: CachedImg(
                        url: ApiConfig.resolveImageUrl(product.image),
                        memCacheWidth: 360,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: GestureDetector(
                      onTap: onRemove,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.favorite_rounded,
                          color: Colors.redAccent,
                          size: 17,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                      height: 1.2,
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
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (hasDiscount)
                              Text(
                                '₹${product.price.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textHint,
                                  decoration: TextDecoration.lineThrough,
                                ),
                              ),
                          ],
                        ),
                      ),
                      ListenableBuilder(
                        listenable: CartStore.instance,
                        builder: (context, _) {
                          final qty = CartStore.instance.qtyFor(product.id);
                          if (qty <= 0) {
                            return GestureDetector(
                              onTap: () => CartStore.instance
                                  .addProduct(product)
                                  .catchError((e) {
                                if (!context.mounted) return;
                                showAuthSnackBar(context, e.toString());
                              }),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.splashOrange,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  '+ Add',
                                  style: TextStyle(
                                    color: AppColors.white,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            );
                          }
                          return Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.splashCream,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.splashOrange),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  onTap: () => CartStore.instance
                                      .decrement(product.id),
                                  child: const Icon(
                                    Icons.remove,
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
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                GestureDetector(
                                  onTap: () => CartStore.instance
                                      .increment(product.id),
                                  child: const Icon(
                                    Icons.add,
                                    size: 14,
                                    color: AppColors.splashOrange,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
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
