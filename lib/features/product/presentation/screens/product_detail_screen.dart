import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cached_img.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../cart/data/cart_repository.dart';
import '../../../cart/presentation/screens/cart_orders_screen.dart';
import '../../../cart/presentation/screens/checkout_screen.dart';
import '../../../home/data/home_models.dart';
import '../../../home/data/home_repository.dart';
import '../../data/product_detail_repository.dart';
import 'seller_store_screen.dart';

class ProductDetailScreen extends StatefulWidget {
  final int productId;
  final ProductItem? preview;

  const ProductDetailScreen({
    super.key,
    required this.productId,
    this.preview,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final _galleryCtrl = PageController();

  ProductDetailModel? _product;
  ProductRatingsData? _ratings;
  List<ProductItem> _bestSelling = const [];
  bool _isLoading = true;
  bool _isWishlisted = false;
  int _selectedImageIdx = 0;
  bool _descExpanded = false;
  int _reviewFilter = 0; // 0 = All, 1 = Photo/Video, 2 = With Description
  int _reviewPage = 1;
  final Map<int, int> _selectedAttrs = {};

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  @override
  void dispose() {
    _galleryCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    // Load main product immediately without waiting on ratings/feed
    final productFuture = ProductDetailRepository.instance.fetchProduct(
      widget.productId,
    );
    final ratingsFuture = ProductDetailRepository.instance.fetchRatings(
      widget.productId,
    );
    final wishFuture = ProductDetailRepository.instance.fetchWishlistIds();
    final feedFuture = HomeRepository.instance.fetchHomeFeed();

    try {
      final detail = await productFuture;
      if (!mounted) return;

      // Default to cheapest active variant (matches website & catalog card price)
      if (detail.variants.isNotEmpty) {
        final cheapest = detail.variants.reduce(
          (a, b) => a.effectivePrice <= b.effectivePrice ? a : b,
        );
        for (final opt in detail.attributeOptions) {
          final match = opt.values
              .where((v) => cheapest.attributeValueIds.contains(v.id))
              .toList();
          if (match.isNotEmpty) {
            _selectedAttrs[opt.id] = match.first.id;
          }
        }
      }

      setState(() {
        _product = detail;
        _isLoading = false;
      });
      _precacheGallery();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAuthSnackBar(context, e.message);
    }

    // Hydrate secondary data asynchronously
    final secondary = await Future.wait([ratingsFuture, wishFuture, feedFuture]);
    if (!mounted) return;
    final ratings = secondary[0] as ProductRatingsData;
    final wishIds = secondary[1] as Set<int>;
    final feed = secondary[2] as HomeFeedData;

    setState(() {
      _ratings = ratings;
      _isWishlisted = wishIds.contains(widget.productId);
      _bestSelling = feed.popularProducts
          .where((p) => p.id != widget.productId)
          .take(6)
          .toList();
    });
  }

  void _precacheGallery() {
    if (!mounted) return;
    for (final raw in _galleryImages) {
      final url = ApiConfig.resolveImageUrl(raw);
      if (url.isNotEmpty) {
        precacheImage(
          ResizeImage(CachedNetworkImageProvider(url), width: 400),
          context,
        );
      }
    }
  }

  static bool _isSizeAttr(String name) {
    final lower = name.trim().toLowerCase();
    return const {
      'kg',
      'gram',
      'grams',
      'gm',
      'g',
      'ml',
      'l',
      'ltr',
      'litre',
      'liter',
      'pcs',
      'pc',
      'pack',
      'size',
      'weight',
      'unit',
      'quantity',
    }.contains(lower);
  }

  static String _formatSizeLabel(String value, String unitName) {
    final v = value.trim();
    if (v.isEmpty) return unitName;
    if (RegExp(r'[a-zA-Z]').hasMatch(v)) return v;
    final u = unitName.trim();
    return u.isEmpty ? v : '$v $u';
  }

  ProductVariantModel? get _activeVariant {
    final p = _product;
    if (p == null || p.variants.isEmpty) return null;
    if (_selectedAttrs.isEmpty) {
      return p.variants.reduce(
        (a, b) => a.effectivePrice <= b.effectivePrice ? a : b,
      );
    }
    final picked = _selectedAttrs.values.toSet();
    for (final v in p.variants) {
      if (v.attributeValueIds.toSet().containsAll(picked)) {
        return v;
      }
    }
    return p.variants.first;
  }

  List<String> get _galleryImages {
    final p = _product;
    if (p == null) {
      return widget.preview != null && widget.preview!.image.isNotEmpty
          ? [widget.preview!.image]
          : const [];
    }
    final vImgs = _activeVariant?.images ?? const [];
    final base = <String>[
      ...vImgs,
      if (p.image.isNotEmpty) p.image,
      ...p.otherImages,
    ];
    return base.where((s) => s.trim().isNotEmpty).toSet().toList();
  }

  String _cleanHtml(String? raw) {
    if (raw == null || raw.isEmpty) return '';
    return raw
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&nbsp;', ' ')
        .replaceAll('&amp;', '&')
        .trim();
  }

  List<String> _parseHighlights(String? raw) {
    final cleaned = _cleanHtml(raw);
    if (cleaned.isEmpty) return const [];
    return cleaned
        .split(RegExp(r'\r?\n|•'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
  }

  void _goToSlide(int index, int total) {
    if (index < 0 || index >= total) return;
    setState(() => _selectedImageIdx = index);
    if (_galleryCtrl.hasClients) {
      _galleryCtrl.animateToPage(
        index,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeInOut,
      );
    }
  }

  Future<void> _toggleWishlist() async {
    final id = _product?.id ?? widget.productId;
    try {
      final next = await ProductDetailRepository.instance.toggleWishlist(
        id,
        _isWishlisted,
      );
      if (!mounted) return;
      setState(() => _isWishlisted = next);
      showAuthSnackBar(
        context,
        next ? 'Added to wishlist' : 'Removed from wishlist',
        isError: false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthSnackBar(context, e.message);
    }
  }

  Future<void> _shareProduct() async {
    final name = _product?.name ?? widget.preview?.name ?? 'DealDosti Product';
    final slug = _product?.slug ?? widget.preview?.slug ?? '${widget.productId}';
    final url = 'https://dealdosti.co.in/product/$slug';
    await SharePlus.instance.share(
      ShareParams(text: 'Check out $name on DealDosti!\n$url'),
    );
  }

  Future<void> _addToCart({bool buyNow = false}) async {
    final baseItem = _product?.toProductItem() ?? widget.preview;
    if (baseItem == null) return;
    final activeVar = _activeVariant;
    final item = activeVar != null
        ? ProductItem(
            id: baseItem.id,
            name: baseItem.name,
            slug: baseItem.slug,
            image: baseItem.image,
            price: activeVar.price > 0 ? activeVar.price : baseItem.price,
            specialPrice: activeVar.specialPrice,
            brandName: baseItem.brandName,
            sellerStoreName: baseItem.sellerStoreName,
            shortDescription: baseItem.shortDescription,
            rating: baseItem.rating,
            noOfRatings: baseItem.noOfRatings,
          )
        : baseItem;
    try {
      final alreadyInCart = CartStore.instance.qtyFor(widget.productId) > 0;
      if (!buyNow || !alreadyInCart) {
        await CartStore.instance.addProduct(
          item,
          variantId: activeVar?.id,
        );
      }
      if (!mounted) return;
      if (buyNow) {
        final orderId = await Navigator.of(context).push<int>(
          MaterialPageRoute(builder: (_) => const CheckoutScreen()),
        );
        if (orderId != null && orderId > 0 && mounted) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => const CartOrdersScreen(
                initialTab: CartTabFilter.ongoing,
              ),
            ),
          );
        }
      } else {
        showAuthSnackBar(context, 'Added to cart', isError: false);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthSnackBar(context, e.message);
    }
  }

  void _openCartPage() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const CartOrdersScreen(initialTab: CartTabFilter.bag),
      ),
    );
  }

  Future<void> _voteReview(ProductReviewItem review, int vote) async {
    final nextVote = review.userVote == vote ? 0 : vote;
    try {
      final updated = await ProductDetailRepository.instance.voteReview(
        productId: widget.productId,
        review: review,
        vote: nextVote,
      );
      if (!mounted || _ratings == null) return;
      final rows = List<ProductReviewItem>.from(_ratings!.rows);
      final idx = rows.indexWhere((r) => r.id == review.id);
      if (idx >= 0) rows[idx] = updated;
      setState(() {
        _ratings = ProductRatingsData(
          avgRating: _ratings!.avgRating,
          total: _ratings!.total,
          starCounts: _ratings!.starCounts,
          rows: rows,
        );
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthSnackBar(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _product;
    final gallery = _galleryImages;
    final activeVar = _activeVariant;
    final price = activeVar != null && activeVar.price > 0
        ? activeVar.price
        : (p?.price ?? widget.preview?.price ?? 0);
    final special = activeVar != null && activeVar.specialPrice > 0
        ? activeVar.specialPrice
        : (p?.specialPrice ?? widget.preview?.specialPrice ?? 0);
    final effectivePrice = special > 0 && special < price ? special : price;
    final hasDiscount = price > 0 && special > 0 && special < price;

    final avgRating = (_ratings?.total ?? 0) > 0
        ? _ratings!.avgRating
        : (p?.rating ?? widget.preview?.rating ?? 0);
    final totalReviews =
        _ratings?.total ?? p?.noOfRatings ?? widget.preview?.noOfRatings ?? 0;

    final allReviews = _ratings?.rows ?? const [];
    final filteredReviews = allReviews.where((r) {
      if (_reviewFilter == 1) return r.mediaUrls.isNotEmpty;
      if (_reviewFilter == 2) return r.comment.trim().isNotEmpty;
      return true;
    }).toList();
    const pageSize = 3;
    final totalReviewPages =
        filteredReviews.isEmpty ? 1 : (filteredReviews.length / pageSize).ceil();
    final safePage = _reviewPage.clamp(1, totalReviewPages);
    final pagedReviews = filteredReviews
        .skip((safePage - 1) * pageSize)
        .take(pageSize)
        .toList();

    final descText = _cleanHtml(p?.description);
    final shortDesc = _cleanHtml(
      p?.shortDescription ?? widget.preview?.shortDescription,
    );
    final highlights = _parseHighlights(p?.highlights);

    final detailRows = <(String, String)>[
      if (p?.originPlace != null) ('Origin', p!.originPlace!),
      if (p?.deliveryFrom != null) ('Delivery from', p!.deliveryFrom!),
      if (p?.brandName != null) ('Brand', p!.brandName!),
      if (p?.categoryName != null) ('Category', p!.categoryName!),
      if (p?.sellerFssai != null) ('FSSAI Lic. No.', p!.sellerFssai!),
      if (p?.madeIn != null) ('Made in', p!.madeIn!),
      if (p?.weightKg != null) ('Weight', '${p!.weightKg} kg'),
      if (p?.netQuantity != null) ('Net Quantity', p!.netQuantity!),
      if (p?.warrantyPeriod != null) ('Warranty', p!.warrantyPeriod!),
      if (p?.guaranteePeriod != null) ('Guarantee', p!.guaranteePeriod!),
    ];

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const AuthBackButton(),
                  ListenableBuilder(
                    listenable: CartStore.instance,
                    builder: (context, _) {
                      final count = CartStore.instance.totalCount;
                      return GestureDetector(
                        onTap: _openCartPage,
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: const BoxDecoration(
                            color: AppColors.backButtonGrey,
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
                                      color: AppColors.splashOrange,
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
                ],
              ),
            ),
            Expanded(
              child: _isLoading && p == null && widget.preview == null
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.splashOrange,
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: AspectRatio(
                              aspectRatio: 1,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (gallery.isEmpty)
                                    Container(color: AppColors.inputFill)
                                  else
                                    PageView.builder(
                                      controller: _galleryCtrl,
                                      itemCount: gallery.length,
                                      onPageChanged: (i) =>
                                          setState(() => _selectedImageIdx = i),
                                      itemBuilder: (_, idx) => CachedImg(
                                        url: ApiConfig.resolveImageUrl(
                                          gallery[idx],
                                        ),
                                        fit: BoxFit.contain,
                                        memCacheWidth: 400,
                                      ),
                                    ),
                                  if (gallery.length > 1 && _selectedImageIdx > 0)
                                    Positioned(
                                      left: 10,
                                      top: 0,
                                      bottom: 0,
                                      child: Center(
                                        child: _circleAction(
                                          icon: Icons.chevron_left_rounded,
                                          onTap: () => _goToSlide(
                                            _selectedImageIdx - 1,
                                            gallery.length,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (gallery.length > 1 &&
                                      _selectedImageIdx < gallery.length - 1)
                                    Positioned(
                                      right: 10,
                                      top: 0,
                                      bottom: 0,
                                      child: Center(
                                        child: _circleAction(
                                          icon: Icons.chevron_right_rounded,
                                          onTap: () => _goToSlide(
                                            _selectedImageIdx + 1,
                                            gallery.length,
                                          ),
                                        ),
                                      ),
                                    ),
                                  Positioned(
                                    top: 12,
                                    right: 12,
                                    child: Column(
                                      children: [
                                        _circleAction(
                                          icon: Icons.ios_share_rounded,
                                          onTap: _shareProduct,
                                        ),
                                        const SizedBox(height: 10),
                                        _circleAction(
                                          icon: _isWishlisted
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          iconColor: _isWishlisted
                                              ? AppColors.forgotRed
                                              : AppColors.textPrimary,
                                          onTap: _toggleWishlist,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (gallery.length > 1) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              height: 68,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: gallery.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 10),
                                itemBuilder: (context, idx) {
                                  final selected = idx == _selectedImageIdx;
                                  return GestureDetector(
                                    onTap: () => _goToSlide(idx, gallery.length),
                                    child: Container(
                                      width: 68,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: selected
                                              ? AppColors.splashOrange
                                              : const Color(0xFFE5E7EB),
                                          width: selected ? 2 : 1,
                                        ),
                                      ),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: CachedImg(
                                          url: ApiConfig.resolveImageUrl(
                                            gallery[idx],
                                          ),
                                          memCacheWidth: 200,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                          if (shortDesc.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            Text(
                              shortDesc,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                                height: 1.4,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  p?.name ?? widget.preview?.name ?? '',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    color: Color(0xFFFFC107),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 3),
                                  Text(
                                    avgRating.toStringAsFixed(1),
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (hasDiscount) ...[
                                Text(
                                  '₹${price.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    color: AppColors.textSecondary,
                                    decoration: TextDecoration.lineThrough,
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Text(
                                '₹${effectivePrice.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(width: 12),
                              if ((p?.sellerStoreName ?? '').isNotEmpty)
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => SellerStoreScreen(
                                            sellerSlug: p.sellerSlug,
                                            sellerId: p.sellerId,
                                            sellerName: p.sellerStoreName!,
                                          ),
                                        ),
                                      );
                                    },
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.end,
                                      children: [
                                        const Text(
                                          'Sold by:',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          mainAxisAlignment:
                                              MainAxisAlignment.end,
                                          children: [
                                            Flexible(
                                              child: Text(
                                                p!.sellerStoreName!,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                textAlign: TextAlign.right,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w700,
                                                  color: AppColors.splashOrange,
                                                  decoration:
                                                      TextDecoration.underline,
                                                  decorationColor:
                                                      AppColors.splashOrange,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 2),
                                            const Icon(
                                              Icons.chevron_right_rounded,
                                              size: 16,
                                              color: AppColors.splashOrange,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          if (p != null && p.attributeOptions.isNotEmpty) ...[
                            const SizedBox(height: 16),
                            ...() {
                              final sizeOpts = p.attributeOptions
                                  .where((o) => _isSizeAttr(o.name))
                                  .toList();
                              final otherOpts = p.attributeOptions
                                  .where((o) => !_isSizeAttr(o.name))
                                  .toList();
                              final widgets = <Widget>[];

                              if (sizeOpts.isNotEmpty) {
                                final entries =
                                    <({ProductAttrOption opt, ProductAttrValue val})>[];
                                for (final o in sizeOpts) {
                                  for (final v in o.values) {
                                    entries.add((opt: o, val: v));
                                  }
                                }
                                widgets.add(
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Size',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: Row(
                                            children: entries.map((entry) {
                                              final selected =
                                                  _selectedAttrs[entry.opt.id] ==
                                                      entry.val.id;
                                              return Padding(
                                                padding: const EdgeInsets.only(
                                                  right: 8,
                                                ),
                                                child: GestureDetector(
                                                  onTap: () => setState(() {
                                                    for (final sOpt in sizeOpts) {
                                                      _selectedAttrs
                                                          .remove(sOpt.id);
                                                    }
                                                    _selectedAttrs[entry.opt.id] =
                                                        entry.val.id;
                                                    _selectedImageIdx = 0;
                                                  }),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 14,
                                                      vertical: 8,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: selected
                                                          ? AppColors.splashCream
                                                          : AppColors.inputFill,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        10,
                                                      ),
                                                      border: Border.all(
                                                        color: selected
                                                            ? AppColors
                                                                .splashOrange
                                                            : const Color(
                                                                0xFFE5E7EB,
                                                              ),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      _formatSizeLabel(
                                                        entry.val.value,
                                                        entry.opt.name,
                                                      ),
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: selected
                                                            ? AppColors
                                                                .splashOrange
                                                            : AppColors
                                                                .textPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }

                              for (final opt in otherOpts) {
                                widgets.add(
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          opt.name,
                                          style: const TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: Row(
                                            children: opt.values.map((val) {
                                              final selected =
                                                  _selectedAttrs[opt.id] ==
                                                      val.id;
                                              return Padding(
                                                padding: const EdgeInsets.only(
                                                  right: 8,
                                                ),
                                                child: GestureDetector(
                                                  onTap: () => setState(() {
                                                    _selectedAttrs[opt.id] =
                                                        val.id;
                                                    _selectedImageIdx = 0;
                                                  }),
                                                  child: Container(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 14,
                                                      vertical: 8,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: selected
                                                          ? AppColors.splashCream
                                                          : AppColors.inputFill,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                        10,
                                                      ),
                                                      border: Border.all(
                                                        color: selected
                                                            ? AppColors
                                                                .splashOrange
                                                            : const Color(
                                                                0xFFE5E7EB,
                                                              ),
                                                      ),
                                                    ),
                                                    child: Text(
                                                      val.value,
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: selected
                                                            ? AppColors
                                                                .splashOrange
                                                            : AppColors
                                                                .textPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }
                              return widgets;
                            }(),
                          ],
                          if (p != null) ...[
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _assuranceBadge(
                                  p.isReturnable
                                      ? Icons.assignment_return_outlined
                                      : Icons.block_outlined,
                                  p.isReturnable ? 'Returnable' : 'Final Sale',
                                ),
                                if (p.onlineAllowed)
                                  _assuranceBadge(
                                    Icons.credit_card_outlined,
                                    'Online Payment',
                                  ),
                                if (p.codAllowed)
                                  _assuranceBadge(
                                    Icons.local_shipping_outlined,
                                    'Cash on Delivery',
                                  ),
                                if (p.partialCodAllowed)
                                  _assuranceBadge(
                                    Icons.payments_outlined,
                                    'Partial + COD',
                                  ),
                              ],
                            ),
                          ],
                          if (descText.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            const Text(
                              'Description:',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              descText,
                              maxLines: _descExpanded ? null : 4,
                              overflow: _descExpanded
                                  ? TextOverflow.visible
                                  : TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                                height: 1.5,
                              ),
                            ),
                            if (descText.length > 140)
                              GestureDetector(
                                onTap: () => setState(
                                    () => _descExpanded = !_descExpanded),
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    _descExpanded ? 'See Less' : 'See More...',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                          if (highlights.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            const Text(
                              'Highlights:',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            ...highlights.map(
                              (h) => Padding(
                                padding: const EdgeInsets.only(bottom: 5),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      '•  ',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.splashOrange,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        h,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                          height: 1.4,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                          if (detailRows.isNotEmpty) ...[
                            const SizedBox(height: 18),
                            const Text(
                              'Product details:',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE5E7EB),
                                ),
                              ),
                              child: Column(
                                children: List.generate(detailRows.length, (i) {
                                  final row = detailRows[i];
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color: i.isEven
                                          ? AppColors.inputFill
                                          : AppColors.white,
                                      borderRadius: BorderRadius.vertical(
                                        top: i == 0
                                            ? const Radius.circular(11)
                                            : Radius.zero,
                                        bottom: i == detailRows.length - 1
                                            ? const Radius.circular(11)
                                            : Radius.zero,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          flex: 4,
                                          child: Text(
                                            row.$1,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.textSecondary,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                        Expanded(
                                          flex: 6,
                                          child: Text(
                                            row.$2,
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.textPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ),
                            ),
                          ],
                          const SizedBox(height: 22),
                          const Text(
                            'Product Reviews',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 12),
                          _ReviewSummaryCard(
                            avgRating: avgRating,
                            total: totalReviews,
                            starCounts:
                                _ratings?.starCounts ?? const [0, 0, 0, 0, 0],
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Review Lists',
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _reviewFilterChip('All Reviews', 0),
                              _reviewFilterChip('With Photo & Video', 1),
                              _reviewFilterChip('With Description', 2),
                            ],
                          ),
                          const SizedBox(height: 12),
                          if (pagedReviews.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 18),
                              child: Text(
                                'No reviews yet.',
                                style: TextStyle(color: AppColors.textSecondary),
                              ),
                            )
                          else
                            ...pagedReviews.map(
                              (rev) => _ReviewCard(
                                review: rev,
                                onVote: (v) => _voteReview(rev, v),
                              ),
                            ),
                          if (totalReviewPages > 1) ...[
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(totalReviewPages, (i) {
                                final pNum = i + 1;
                                final active = pNum == safePage;
                                return GestureDetector(
                                  onTap: () => setState(() => _reviewPage = pNum),
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    width: 32,
                                    height: 32,
                                    decoration: BoxDecoration(
                                      color: active
                                          ? AppColors.white
                                          : AppColors.inputFill,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: active
                                            ? AppColors.textPrimary
                                            : const Color(0xFFE5E7EB),
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Text(
                                      '$pNum',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: active
                                            ? AppColors.textPrimary
                                            : AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ],
                          if (_bestSelling.isNotEmpty) ...[
                            const SizedBox(height: 22),
                            const Text(
                              'Our Best Selling Products',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SizedBox(
                              height: 210,
                              child: ListView.separated(
                                scrollDirection: Axis.horizontal,
                                itemCount: _bestSelling.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 12),
                                itemBuilder: (context, idx) {
                                  final bp = _bestSelling[idx];
                                  return GestureDetector(
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => ProductDetailScreen(
                                            productId: bp.id,
                                            preview: bp,
                                          ),
                                        ),
                                      );
                                    },
                                    child: SizedBox(
                                      width: 150,
                                      child: Container(
                                        decoration: BoxDecoration(
                                          color: AppColors.white,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: const Color(0xFFEEEEEE),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: ClipRRect(
                                                borderRadius:
                                                    const BorderRadius.vertical(
                                                  top: Radius.circular(13),
                                                ),
                                                child: CachedImg(
                                                  url:
                                                      ApiConfig.resolveImageUrl(
                                                    bp.image,
                                                  ),
                                                  memCacheWidth: 320,
                                                ),
                                              ),
                                            ),
                                            Padding(
                                              padding: const EdgeInsets.all(8),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    bp.name,
                                                    maxLines: 2,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                                  ),
                                                  const SizedBox(height: 4),
                                                  Text(
                                                    '₹${bp.effectivePrice.toStringAsFixed(0)}',
                                                    style: const TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w700,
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
                                },
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              decoration: const BoxDecoration(
                color: AppColors.white,
                border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
              ),
              child: ListenableBuilder(
                listenable: CartStore.instance,
                builder: (context, _) {
                  final qty = CartStore.instance.qtyFor(widget.productId);
                  return Row(
                    children: [
                      Expanded(
                        child: qty <= 0
                            ? SizedBox(
                                height: 50,
                                child: OutlinedButton(
                                  onPressed: () => _addToCart(),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(
                                      color: AppColors.textPrimary,
                                    ),
                                    shape: const StadiumBorder(),
                                    foregroundColor: AppColors.textPrimary,
                                  ),
                                  child: const Text(
                                    'Add to Cart',
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                            : Container(
                                height: 50,
                                decoration: BoxDecoration(
                                  color: AppColors.splashCream,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: AppColors.splashOrange,
                                  ),
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    IconButton(
                                      onPressed: () => CartStore.instance
                                          .decrement(widget.productId),
                                      icon: const Icon(
                                        Icons.remove_rounded,
                                        color: AppColors.splashOrange,
                                      ),
                                    ),
                                    Text(
                                      '$qty',
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () => CartStore.instance
                                          .increment(widget.productId),
                                      icon: const Icon(
                                        Icons.add_rounded,
                                        color: AppColors.splashOrange,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: ElevatedButton(
                            onPressed: () => _addToCart(buyNow: true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.splashOrange,
                              foregroundColor: AppColors.white,
                              elevation: 0,
                              shape: const StadiumBorder(),
                            ),
                            child: const Text(
                              'Buy Now',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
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
  }

  Widget _assuranceBadge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.inputFill,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.splashOrange),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _circleAction({
    required IconData icon,
    Color iconColor = AppColors.textPrimary,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: AppColors.white.withValues(alpha: 0.92),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 6,
            ),
          ],
        ),
        child: Icon(icon, size: 20, color: iconColor),
      ),
    );
  }

  Widget _reviewFilterChip(String label, int idx) {
    final active = _reviewFilter == idx;
    return GestureDetector(
      onTap: () => setState(() {
        _reviewFilter = idx;
        _reviewPage = 1;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: active ? AppColors.inputFill : AppColors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: active ? AppColors.textPrimary : const Color(0xFFE5E7EB),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _ReviewSummaryCard extends StatelessWidget {
  final double avgRating;
  final int total;
  final List<int> starCounts;

  const _ReviewSummaryCard({
    required this.avgRating,
    required this.total,
    required this.starCounts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.splashOrange, width: 3.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  avgRating.toStringAsFixed(1),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: List.generate(
                      5,
                      (i) => Icon(
                        i < avgRating.round()
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        size: 18,
                        color: const Color(0xFFFFA726),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'from $total reviews',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...List.generate(5, (i) {
            final star = 5 - i;
            final count = starCounts[i];
            final ratio = total > 0 ? count / total : 0.0;
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Text(
                    '$star.0',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.star_rounded,
                    size: 14,
                    color: Color(0xFFFFA726),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 6,
                        backgroundColor: const Color(0xFFEEEEEE),
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 28,
                    child: Text(
                      '$count',
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final ProductReviewItem review;
  final ValueChanged<int> onVote;

  const _ReviewCard({
    required this.review,
    required this.onVote,
  });

  @override
  Widget build(BuildContext context) {
    final avatarUrl = ApiConfig.resolveImageUrl(review.userImage);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFF0F0F0))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(
              5,
              (i) => Icon(
                i < review.rating
                    ? Icons.star_rounded
                    : Icons.star_border_rounded,
                size: 16,
                color: const Color(0xFFFFA726),
              ),
            ),
          ),
          if (review.comment.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              review.comment,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          if (review.mediaUrls.isNotEmpty) ...[
            const SizedBox(height: 8),
            SizedBox(
              height: 56,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: review.mediaUrls.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, idx) => ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 56,
                    child: CachedImg(
                      url: ApiConfig.resolveImageUrl(review.mediaUrls[idx]),
                      memCacheWidth: 160,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (review.dateAdded.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              review.dateAdded,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Row(
            children: [
              ClipOval(
                child: SizedBox(
                  width: 26,
                  height: 26,
                  child: CachedImg(
                    url: avatarUrl,
                    memCacheWidth: 80,
                    fallback: Container(
                      color: AppColors.splashCream,
                      alignment: Alignment.center,
                      child: Text(
                        review.username.isNotEmpty
                            ? review.username[0].toUpperCase()
                            : 'U',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.splashOrange,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  review.username,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              GestureDetector(
                onTap: () => onVote(1),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: review.userVote == 1
                          ? const Color(0xFF34A853)
                          : const Color(0xFFE5E7EB),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.thumb_up_alt_outlined,
                        size: 14,
                        color: review.userVote == 1
                            ? const Color(0xFF34A853)
                            : AppColors.textPrimary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${review.likeCount}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              GestureDetector(
                onTap: () => onVote(-1),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: review.userVote == -1
                          ? AppColors.forgotRed
                          : const Color(0xFFE5E7EB),
                    ),
                  ),
                  child: Icon(
                    Icons.thumb_down_alt_outlined,
                    size: 14,
                    color: review.userVote == -1
                        ? AppColors.forgotRed
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
