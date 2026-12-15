import 'dart:convert';

import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';
import '../../home/data/home_models.dart';

class ProductAttrValue {
  final int id;
  final String value;
  final String? swatchValue;

  const ProductAttrValue({
    required this.id,
    required this.value,
    this.swatchValue,
  });

  factory ProductAttrValue.fromJson(Map<String, dynamic> json) =>
      ProductAttrValue(
        id: (json['id'] as num?)?.toInt() ?? 0,
        value: json['value']?.toString() ?? '',
        swatchValue: json['swatche_value']?.toString(),
      );
}

class ProductAttrOption {
  final int id;
  final String name;
  final List<ProductAttrValue> values;

  const ProductAttrOption({
    required this.id,
    required this.name,
    required this.values,
  });

  factory ProductAttrOption.fromJson(Map<String, dynamic> json) {
    final rawVals = json['values'] as List? ?? const [];
    return ProductAttrOption(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      values: rawVals
          .whereType<Map<String, dynamic>>()
          .map(ProductAttrValue.fromJson)
          .toList(),
    );
  }
}

class ProductVariantModel {
  final int id;
  final List<int> attributeValueIds;
  final double price;
  final double specialPrice;
  final int? stock;
  final List<String> images;

  const ProductVariantModel({
    required this.id,
    required this.attributeValueIds,
    required this.price,
    required this.specialPrice,
    this.stock,
    this.images = const [],
  });

  double get effectivePrice =>
      specialPrice > 0 && specialPrice < price ? specialPrice : price;

  factory ProductVariantModel.fromJson(Map<String, dynamic> json) {
    double toDouble(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;

    final rawAttrIds = json['attribute_value_ids'];
    final attrIds = <int>[];
    if (rawAttrIds is List) {
      for (final x in rawAttrIds) {
        final n = (x as num?)?.toInt() ?? int.tryParse(x.toString());
        if (n != null) attrIds.add(n);
      }
    }

    final rawImgs = json['images'] as List? ?? const [];
    return ProductVariantModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      attributeValueIds: attrIds,
      price: toDouble(json['price']),
      specialPrice: toDouble(json['special_price']),
      stock: (json['stock'] as num?)?.toInt(),
      images: rawImgs
          .map((e) => e.toString().replaceAll(r'\/', '/').trim())
          .where((s) => s.isNotEmpty)
          .toList(),
    );
  }
}

class ProductDetailModel {
  final int id;
  final String name;
  final String slug;
  final String image;
  final List<String> otherImages;
  final double price;
  final double specialPrice;
  final double rating;
  final int noOfRatings;
  final String? shortDescription;
  final String? description;
  final String? highlights;
  final String? specifications;
  final int? sellerId;
  final String? sellerStoreName;
  final String? sellerSlug;
  final String? sellerFssai;
  final String? brandName;
  final String? categoryName;
  final String? originPlace;
  final String? deliveryFrom;
  final String? madeIn;
  final String? weightKg;
  final String? netQuantity;
  final String? warrantyPeriod;
  final String? guaranteePeriod;
  final bool isReturnable;
  final bool isReplaceable;
  final bool codAllowed;
  final bool partialCodAllowed;
  final bool onlineAllowed;
  final List<ProductAttrOption> attributeOptions;
  final List<ProductVariantModel> variants;

  const ProductDetailModel({
    required this.id,
    required this.name,
    required this.slug,
    required this.image,
    required this.otherImages,
    required this.price,
    required this.specialPrice,
    required this.rating,
    required this.noOfRatings,
    this.shortDescription,
    this.description,
    this.highlights,
    this.specifications,
    this.sellerId,
    this.sellerStoreName,
    this.sellerSlug,
    this.sellerFssai,
    this.brandName,
    this.categoryName,
    this.originPlace,
    this.deliveryFrom,
    this.madeIn,
    this.weightKg,
    this.netQuantity,
    this.warrantyPeriod,
    this.guaranteePeriod,
    this.isReturnable = false,
    this.isReplaceable = false,
    this.codAllowed = true,
    this.partialCodAllowed = false,
    this.onlineAllowed = true,
    this.attributeOptions = const [],
    this.variants = const [],
  });

  ProductItem toProductItem() => ProductItem(
        id: id,
        name: name,
        slug: slug,
        image: image,
        price: price,
        specialPrice: specialPrice,
        brandName: brandName,
        sellerStoreName: sellerStoreName,
        shortDescription: shortDescription,
        rating: rating,
        noOfRatings: noOfRatings,
      );

  factory ProductDetailModel.fromJson(Map<String, dynamic> json) {
    double toDouble(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;

    bool toBool(dynamic v, {bool fallback = false}) {
      if (v == null) return fallback;
      if (v is bool) return v;
      if (v is num) return v != 0;
      return v.toString() == '1' || v.toString().toLowerCase() == 'true';
    }

    String? cleanStr(dynamic v) {
      final s = v?.toString().trim();
      return (s == null || s.isEmpty || s == 'null') ? null : s;
    }

    List<String> parseOtherImages(dynamic raw) {
      if (raw == null) return const [];
      if (raw is List) {
        return raw
            .map((e) => e.toString().replaceAll(r'\/', '/').trim())
            .where((s) => s.isNotEmpty)
            .toList();
      }
      final str = raw.toString().replaceAll(r'\/', '/').trim();
      if (str.isEmpty) return const [];
      if (str.startsWith('[')) {
        try {
          final decoded = jsonDecode(str) as List;
          return decoded
              .map((e) => e.toString().replaceAll(r'\/', '/').trim())
              .where((s) => s.isNotEmpty)
              .toList();
        } catch (_) {}
      }
      return str
          .split(',')
          .map((e) => e.replaceAll('"', '').trim())
          .where((s) => s.isNotEmpty)
          .toList();
    }

    final rawOpts = json['attribute_options'] as List? ?? const [];
    final rawVars = json['variants'] as List? ?? const [];
    final variants = rawVars
        .whereType<Map<String, dynamic>>()
        .map(ProductVariantModel.fromJson)
        .toList();

    double p = toDouble(json['price']);
    double sp = toDouble(json['special_price']);
    if (variants.isNotEmpty) {
      final cheapest = variants.reduce(
        (a, b) => a.effectivePrice <= b.effectivePrice ? a : b,
      );
      if (p <= 0) p = cheapest.price;
      if (sp <= 0) sp = cheapest.specialPrice;
    }

    return ProductDetailModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      slug: json['slug']?.toString() ?? '',
      image: json['image']?.toString().replaceAll(r'\/', '/').trim() ?? '',
      otherImages: parseOtherImages(json['other_images']),
      price: p,
      specialPrice: sp,
      rating: toDouble(json['rating']),
      noOfRatings: (json['no_of_ratings'] as num?)?.toInt() ?? 0,
      shortDescription: cleanStr(json['short_description']),
      description: cleanStr(json['description']),
      highlights: cleanStr(json['highlights']),
      specifications: cleanStr(json['specifications']),
      sellerId: (json['seller_id'] as num?)?.toInt(),
      sellerStoreName: cleanStr(json['seller_store_name']) ??
          cleanStr(json['sold_by_name']),
      sellerSlug: cleanStr(json['seller_slug']),
      sellerFssai: cleanStr(json['seller_fssai']),
      brandName: cleanStr(json['brand_name']),
      categoryName: cleanStr(json['category_name']),
      originPlace: cleanStr(json['origin_place']),
      deliveryFrom: cleanStr(json['delivery_from']),
      madeIn: cleanStr(json['made_in']),
      weightKg: cleanStr(json['weight_kg']),
      netQuantity: cleanStr(json['net_quantity']),
      warrantyPeriod: cleanStr(json['warranty_period']),
      guaranteePeriod: cleanStr(json['guarantee_period']),
      isReturnable: toBool(json['is_returnable']),
      isReplaceable: toBool(json['is_replaceable']),
      codAllowed: toBool(json['cod_allowed'], fallback: true),
      partialCodAllowed: toBool(json['partial_cod_allowed']),
      onlineAllowed: toBool(json['online_allowed'], fallback: true),
      attributeOptions: rawOpts
          .whereType<Map<String, dynamic>>()
          .map(ProductAttrOption.fromJson)
          .toList(),
      variants: variants,
    );
  }
}

class ProductReviewItem {
  final int id;
  final int rating;
  final String comment;
  final String username;
  final String? userImage;
  final String dateAdded;
  final List<String> mediaUrls;
  final int likeCount;
  final int dislikeCount;
  final int userVote;

  const ProductReviewItem({
    required this.id,
    required this.rating,
    required this.comment,
    required this.username,
    this.userImage,
    required this.dateAdded,
    this.mediaUrls = const [],
    this.likeCount = 0,
    this.dislikeCount = 0,
    this.userVote = 0,
  });

  ProductReviewItem copyWith({
    int? likeCount,
    int? dislikeCount,
    int? userVote,
  }) =>
      ProductReviewItem(
        id: id,
        rating: rating,
        comment: comment,
        username: username,
        userImage: userImage,
        dateAdded: dateAdded,
        mediaUrls: mediaUrls,
        likeCount: likeCount ?? this.likeCount,
        dislikeCount: dislikeCount ?? this.dislikeCount,
        userVote: userVote ?? this.userVote,
      );

  factory ProductReviewItem.fromJson(Map<String, dynamic> json) {
    final media = <String>[];
    final rawImgs = json['images'];
    if (rawImgs is List) {
      for (final m in rawImgs) {
        if (m is Map && m['url'] != null) {
          media.add(m['url'].toString());
        } else if (m != null && m.toString().isNotEmpty) {
          media.add(m.toString());
        }
      }
    } else if (rawImgs is String && rawImgs.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(rawImgs) as List;
        for (final m in decoded) {
          if (m is Map && m['url'] != null) {
            media.add(m['url'].toString());
          } else if (m != null && m.toString().isNotEmpty) {
            media.add(m.toString());
          }
        }
      } catch (_) {}
    }

    return ProductReviewItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      rating: (json['rating'] as num?)?.toInt() ?? 5,
      comment: json['comment']?.toString() ?? '',
      username: json['username']?.toString() ?? 'Customer',
      userImage: json['user_image']?.toString(),
      dateAdded: json['data_added']?.toString() ?? '',
      mediaUrls: media,
      likeCount: (json['like_count'] as num?)?.toInt() ?? 0,
      dislikeCount: (json['dislike_count'] as num?)?.toInt() ?? 0,
      userVote: (json['user_vote'] as num?)?.toInt() ?? 0,
    );
  }
}

class ProductRatingsData {
  final double avgRating;
  final int total;
  final List<int> starCounts; // [5*, 4*, 3*, 2*, 1*]
  final List<ProductReviewItem> rows;

  const ProductRatingsData({
    required this.avgRating,
    required this.total,
    required this.starCounts,
    required this.rows,
  });
}

class ProductDetailRepository {
  ProductDetailRepository._();
  static final ProductDetailRepository instance = ProductDetailRepository._();

  final Dio _dio = ApiClient.instance.dio;

  final Map<int, ProductDetailModel> _productCache = {};
  final Map<int, ProductRatingsData> _ratingsCache = {};
  final Map<String, StoreDetails> _storeCache = {};
  final Map<String, List<ProductItem>> _storeProductsCache = {};

  ProductDetailModel? getCachedProduct(int id) => _productCache[id];

  Future<ProductDetailModel> fetchProduct(
    int id, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _productCache.containsKey(id)) {
      return _productCache[id]!;
    }
    try {
      final res = await _dio.get('/api/v1/products/$id');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>;
      final parsed = ProductDetailModel.fromJson(data);
      _productCache[id] = parsed;
      return parsed;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<ProductRatingsData> fetchRatings(int id) async {
    if (_ratingsCache.containsKey(id)) {
      return _ratingsCache[id]!;
    }
    try {
      final res = await _dio.get(
        '/api/v1/products/$id/ratings',
        queryParameters: {'limit': 30},
      );
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final summary = data['summary'] as Map<String, dynamic>? ?? {};
      final rawRows = data['rows'] as List? ?? const [];

      double toDouble(dynamic v) =>
          v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;

      final parsed = ProductRatingsData(
        avgRating: toDouble(summary['avg_rating']),
        total: (summary['total'] as num?)?.toInt() ?? 0,
        starCounts: [
          (summary['r5'] as num?)?.toInt() ?? 0,
          (summary['r4'] as num?)?.toInt() ?? 0,
          (summary['r3'] as num?)?.toInt() ?? 0,
          (summary['r2'] as num?)?.toInt() ?? 0,
          (summary['r1'] as num?)?.toInt() ?? 0,
        ],
        rows: rawRows
            .whereType<Map<String, dynamic>>()
            .map(ProductReviewItem.fromJson)
            .toList(),
      );
      _ratingsCache[id] = parsed;
      return parsed;
    } catch (_) {
      return const ProductRatingsData(
        avgRating: 0,
        total: 0,
        starCounts: [0, 0, 0, 0, 0],
        rows: [],
      );
    }
  }

  Future<List<ProductItem>> fetchWishlistItems() async {
    try {
      final res = await _dio.get('/api/v1/wishlist');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final raw = data['items'] as List? ?? const [];
      final items = <ProductItem>[];
      double toDouble(dynamic v) =>
          v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;

      for (final row in raw.whereType<Map<String, dynamic>>()) {
        final effective = toDouble(row['price']);
        final mrp = toDouble(row['list_price']);
        items.add(
          ProductItem(
            id: (row['id'] as num?)?.toInt() ?? 0,
            name: row['name']?.toString() ?? '',
            slug: row['slug']?.toString() ?? '',
            image: row['image']?.toString() ?? '',
            price: mrp > 0 ? mrp : effective,
            specialPrice: (mrp > 0 && effective > 0 && effective < mrp)
                ? effective
                : 0,
          ),
        );
      }
      return items;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Set<int>> fetchWishlistIds() async {
    try {
      final res = await _dio.get('/api/v1/wishlist');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final items = data['items'] as List? ?? const [];
      return items
          .whereType<Map<String, dynamic>>()
          .map((e) => (e['id'] as num?)?.toInt() ?? 0)
          .where((id) => id > 0)
          .toSet();
    } catch (_) {
      return {};
    }
  }

  Future<bool> toggleWishlist(int productId, bool currentlyWishlisted) async {
    try {
      if (currentlyWishlisted) {
        await _dio.delete('/api/v1/wishlist/$productId');
        return false;
      } else {
        await _dio.post('/api/v1/wishlist', data: {
          'items': [productId],
        });
        return true;
      }
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<ProductReviewItem> voteReview({
    required int productId,
    required ProductReviewItem review,
    required int vote,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/products/$productId/ratings/${review.id}/vote',
        data: {'vote': vote},
      );
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      return review.copyWith(
        likeCount: (data['like_count'] as num?)?.toInt() ?? review.likeCount,
        dislikeCount:
            (data['dislike_count'] as num?)?.toInt() ?? review.dislikeCount,
        userVote: (data['user_vote'] as num?)?.toInt() ?? vote,
      );
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<StoreDetails?> fetchStore(String slug) async {
    if (_storeCache.containsKey(slug)) return _storeCache[slug];
    try {
      final res = await _dio.get('/api/v1/stores/$slug');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'];
      if (data is Map<String, dynamic>) {
        final parsed = StoreDetails.fromJson(data);
        _storeCache[slug] = parsed;
        return parsed;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<ProductItem>> fetchStoreProducts({
    String? storeSlug,
    int? sellerId,
    String? searchFallback,
    String? stateSlug,
    int? categoryId,
    int page = 1,
    int limit = 24,
  }) async {
    final cacheKey =
        '${storeSlug ?? ''}|${sellerId ?? ''}|${searchFallback ?? ''}|${stateSlug ?? ''}|${categoryId ?? ''}|$page';
    if (_storeProductsCache.containsKey(cacheKey)) {
      return _storeProductsCache[cacheKey]!;
    }
    try {
      final params = <String, dynamic>{
        'page': page,
        'limit': limit,
        if (storeSlug != null && storeSlug.isNotEmpty) 'store': storeSlug,
        if ((storeSlug == null || storeSlug.isEmpty) &&
            sellerId != null &&
            sellerId > 0)
          'seller_id': sellerId,
        if ((storeSlug == null || storeSlug.isEmpty) &&
            (sellerId == null || sellerId <= 0) &&
            searchFallback != null &&
            searchFallback.isNotEmpty)
          'search': searchFallback,
        if (stateSlug != null && stateSlug.isNotEmpty) 'state': stateSlug,
        if (categoryId != null && categoryId > 0) 'category_id': categoryId,
      };
      final res = await _dio.get('/api/v1/products', queryParameters: params);
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final rows = data['rows'] as List? ?? const [];
      final parsed = rows
          .whereType<Map<String, dynamic>>()
          .map(ProductItem.fromJson)
          .toList();
      _storeProductsCache[cacheKey] = parsed;
      return parsed;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }
}

class StoreDetails {
  final String slug;
  final String storeName;
  final String? storeDescription;
  final String? logo;
  final double rating;
  final int noOfRatings;
  final String? sellerType;
  final String? stateName;

  const StoreDetails({
    required this.slug,
    required this.storeName,
    this.storeDescription,
    this.logo,
    this.rating = 0,
    this.noOfRatings = 0,
    this.sellerType,
    this.stateName,
  });

  factory StoreDetails.fromJson(Map<String, dynamic> json) {
    double toDouble(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;

    return StoreDetails(
      slug: json['slug']?.toString() ?? '',
      storeName: json['store_name']?.toString() ?? '',
      storeDescription: json['store_description']?.toString(),
      logo: json['logo']?.toString(),
      rating: toDouble(json['rating']),
      noOfRatings: (json['no_of_ratings'] as num?)?.toInt() ?? 0,
      sellerType: json['seller_type']?.toString(),
      stateName: json['state_name']?.toString(),
    );
  }
}
