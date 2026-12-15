import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/config/api_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/widgets/cached_img.dart';
import 'home_models.dart';

class HomeRepository {
  HomeRepository._();
  static final HomeRepository instance = HomeRepository._();

  static const _diskCacheKey = 'dd_home_feed_cache_v1';

  final Dio _dio = ApiClient.instance.dio;
  HomeFeedData? _cachedFeed;
  Future<HomeFeedData>? _inFlightFeed;

  Future<HomeFeedData> fetchHomeFeed({bool forceRefresh = false}) async {
    if (!forceRefresh && _cachedFeed != null) {
      return _cachedFeed!;
    }

    if (!forceRefresh) {
      final disk = await _readDiskCache();
      if (disk != null) {
        _cachedFeed = disk;
        _prewarmFeedImages(disk);
        // Refresh silently in background for next view / update.
        unawaited(_fetchRemoteFeed());
        return disk;
      }
    }

    if (!forceRefresh && _inFlightFeed != null) {
      return _inFlightFeed!;
    }

    final future = _fetchRemoteFeed();
    _inFlightFeed = future;
    try {
      return await future;
    } finally {
      _inFlightFeed = null;
    }
  }

  Future<HomeFeedData> _fetchRemoteFeed() async {
    final results = await Future.wait([
      _safeGet('/api/v1/sliders'),
      _safeGet('/api/v1/categories'),
      _safeGet('/api/v1/states'),
      _safeGet('/api/v1/offers'),
      _safeGet('/api/v1/products/popular', queryParameters: {'limit': 12}),
      _safeGet('/api/v1/addresses'),
      _safeGet('/api/v1/notifications'),
    ]);

    final sliderMaps = _extractList(results[0]);
    final categoryMaps = _extractList(results[1]);
    final stateMaps = _extractList(results[2]);
    final offerMaps = _extractList(results[3]);
    var productMaps = _extractList(results[4]);

    if (productMaps.isEmpty) {
      final fallback = await _safeGet(
        '/api/v1/products',
        queryParameters: {'per_page': 12},
      );
      productMaps = _extractList(fallback);
    }

    String? locationLabel;
    final addresses = _extractList(results[5]);
    if (addresses.isNotEmpty) {
      final def = addresses.firstWhere(
        (a) => a['is_default'] == 1 || a['is_default'] == true,
        orElse: () => addresses.first,
      );
      locationLabel = _formatLocation(def['city'], def['pincode']);
    }

    if (locationLabel == null) {
      final geo = await _safeGet('/api/v1/geo');
      final geoData = geo is Map<String, dynamic> ? geo['data'] : null;
      if (geoData is Map<String, dynamic>) {
        locationLabel = _formatLocation(geoData['city'], geoData['pincode']);
      }
    }

    final notifications = _extractList(results[6]);

    final feed = HomeFeedData(
      sliders: sliderMaps.map(SliderItem.fromJson).toList(),
      categories: categoryMaps.map(CategoryItem.fromJson).toList(),
      states: stateMaps.map(IndianStateItem.fromJson).toList(),
      offers: offerMaps.map(OfferItem.fromJson).toList(),
      popularProducts: productMaps.map(ProductItem.fromJson).toList(),
      locationLabel: locationLabel,
      hasUnreadNotifications: notifications.isNotEmpty,
    );

    if (categoryMaps.isNotEmpty || productMaps.isNotEmpty) {
      _cachedFeed = feed;
      unawaited(
        _writeDiskCache({
          'sliders': sliderMaps,
          'categories': categoryMaps,
          'states': stateMaps,
          'offers': offerMaps,
          'products': productMaps,
          'locationLabel': locationLabel,
          'hasUnreadNotifications': notifications.isNotEmpty,
        }),
      );
    }
    _prewarmFeedImages(feed);
    return feed;
  }

  void _prewarmFeedImages(HomeFeedData feed) {
    final urls = <String>[
      ...feed.sliders.map((s) => ApiConfig.resolveImageUrl(s.image)),
      ...feed.categories.take(12).map((c) => ApiConfig.resolveImageUrl(c.image)),
      ...feed.states.take(12).map((s) => ApiConfig.resolveImageUrl(s.image)),
      ...feed.offers.take(8).map((o) => ApiConfig.resolveImageUrl(o.image)),
      ...feed.popularProducts
          .take(12)
          .map((p) => ApiConfig.resolveImageUrl(p.image)),
    ];
    CachedImg.precacheUrls(urls, width: 400);
  }

  Future<HomeFeedData?> _readDiskCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_diskCacheKey);
      if (raw == null || raw.isEmpty) return null;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      List<Map<String, dynamic>> asList(String key) =>
          (map[key] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();

      return HomeFeedData(
        sliders: asList('sliders').map(SliderItem.fromJson).toList(),
        categories: asList('categories').map(CategoryItem.fromJson).toList(),
        states: asList('states').map(IndianStateItem.fromJson).toList(),
        offers: asList('offers').map(OfferItem.fromJson).toList(),
        popularProducts: asList('products').map(ProductItem.fromJson).toList(),
        locationLabel: map['locationLabel']?.toString(),
        hasUnreadNotifications: map['hasUnreadNotifications'] == true,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeDiskCache(Map<String, dynamic> payload) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_diskCacheKey, jsonEncode(payload));
    } catch (_) {}
  }

  Future<List<CategoryItem>> fetchCategoriesForState(String? stateSlug) async {
    final res = await _safeGet(
      '/api/v1/categories',
      queryParameters: stateSlug != null && stateSlug.isNotEmpty
          ? {'state': stateSlug}
          : null,
    );
    return _extractList(res).map(CategoryItem.fromJson).toList();
  }

  Future<PaginatedProducts> fetchProductsPage({
    int page = 1,
    int perPage = 24,
    String? query,
    int? categoryId,
    String? stateSlug,
    double? priceMin,
    double? priceMax,
    bool inStockOnly = false,
    String? sort,
  }) async {
    try {
      final params = <String, dynamic>{
        'page': page,
        'per_page': perPage.clamp(1, 100),
      };
      if (query != null && query.trim().isNotEmpty) {
        params['search'] = query.trim();
      }
      if (categoryId != null) params['category_id'] = categoryId;
      if (stateSlug != null && stateSlug.isNotEmpty) {
        params['state'] = stateSlug;
      }
      if (priceMin != null) params['price_min'] = priceMin;
      if (priceMax != null) params['price_max'] = priceMax;
      if (inStockOnly) params['in_stock'] = 1;
      if (sort != null && sort.isNotEmpty) params['sort'] = sort;

      final res = await _dio.get('/api/v1/products', queryParameters: params);
      final body = res.data;
      final rows = _extractList(body).map(ProductItem.fromJson).toList();
      CachedImg.precacheUrls(
        rows.take(36).map((p) => ApiConfig.resolveImageUrl(p.image)),
        width: 360,
      );
      final data = body is Map<String, dynamic> ? body['data'] : null;
      if (data is Map<String, dynamic>) {
        return PaginatedProducts(
          rows: rows,
          total: (data['total'] as num?)?.toInt() ?? rows.length,
          page: (data['page'] as num?)?.toInt() ?? page,
          perPage: (data['perPage'] as num?)?.toInt() ?? perPage,
          totalPages: (data['totalPages'] as num?)?.toInt() ?? 1,
        );
      }
      return PaginatedProducts(
        rows: rows,
        total: rows.length,
        page: page,
        perPage: perPage,
        totalPages: 1,
      );
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<List<ProductItem>> fetchAllMatchingProducts({
    String? query,
    int? categoryId,
    String? stateSlug,
    double? priceMin,
    double? priceMax,
    bool inStockOnly = false,
    String? sort,
  }) async {
    final first = await fetchProductsPage(
      page: 1,
      perPage: 100,
      query: query,
      categoryId: categoryId,
      stateSlug: stateSlug,
      priceMin: priceMin,
      priceMax: priceMax,
      inStockOnly: inStockOnly,
      sort: sort,
    );
    if (!first.hasMore) return first.rows;

    final all = List<ProductItem>.from(first.rows);
    for (var p = 2; p <= first.totalPages; p++) {
      final next = await fetchProductsPage(
        page: p,
        perPage: 100,
        query: query,
        categoryId: categoryId,
        stateSlug: stateSlug,
        priceMin: priceMin,
        priceMax: priceMax,
        inStockOnly: inStockOnly,
        sort: sort,
      );
      all.addAll(next.rows);
    }
    return all;
  }

  Future<Map<String, String>?> reverseGeocodeDetails({
    double? lat,
    double? lon,
  }) async {
    try {
      final params = <String, dynamic>{};
      if (lat != null && lon != null) {
        params['lat'] = lat;
        params['lon'] = lon;
      }
      final res = await _dio.get('/api/v1/geo', queryParameters: params);
      final body = res.data;
      if (body is Map<String, dynamic>) {
        final data = body['data'];
        if (data is Map<String, dynamic>) {
          return {
            'city': data['city']?.toString().trim() ?? '',
            'pincode': data['pincode']?.toString().trim() ?? '',
            'state': data['state']?.toString().trim() ?? '',
          };
        }
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> reverseGeocode({double? lat, double? lon}) async {
    final data = await reverseGeocodeDetails(lat: lat, lon: lon);
    if (data == null) return null;
    return _formatLocation(data['city'], data['pincode']) ??
        (data['state']?.isNotEmpty == true ? data['state'] : null);
  }

  String? _formatLocation(dynamic cityRaw, dynamic pinRaw) {
    final city = cityRaw?.toString().trim() ?? '';
    final pin = pinRaw?.toString().trim() ?? '';
    if (city.isNotEmpty && pin.isNotEmpty) return '$city, $pin';
    if (city.isNotEmpty) return city;
    if (pin.isNotEmpty) return pin;
    return null;
  }

  Future<dynamic> _safeGet(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final res = await _dio.get(path, queryParameters: queryParameters);
      return res.data;
    } catch (_) {
      return null;
    }
  }

  List<Map<String, dynamic>> _extractList(dynamic body) {
    if (body is! Map<String, dynamic>) return const [];
    final data = body['data'];
    if (data is List) {
      return data.whereType<Map<String, dynamic>>().toList();
    }
    if (data is Map<String, dynamic>) {
      final rows = data['rows'] ?? data['items'] ?? data['notifications'];
      if (rows is List) {
        return rows.whereType<Map<String, dynamic>>().toList();
      }
    }
    return const [];
  }
}
