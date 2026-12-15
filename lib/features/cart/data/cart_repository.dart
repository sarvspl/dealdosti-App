import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../home/data/home_models.dart';

class CartItem {
  final int productId;
  final int? variantId;
  final String name;
  final String image;
  final double price;
  final double specialPrice;
  final int qty;
  final int minQty;
  final int step;
  final int? maxQty;

  const CartItem({
    required this.productId,
    this.variantId,
    required this.name,
    required this.image,
    required this.price,
    required this.specialPrice,
    required this.qty,
    this.minQty = 1,
    this.step = 1,
    this.maxQty,
  });

  double get effectivePrice =>
      specialPrice > 0 && specialPrice < price ? specialPrice : price;

  CartItem copyWith({int? qty}) => CartItem(
        productId: productId,
        variantId: variantId,
        name: name,
        image: image,
        price: price,
        specialPrice: specialPrice,
        qty: qty ?? this.qty,
        minQty: minQty,
        step: step,
        maxQty: maxQty,
      );

  factory CartItem.fromJson(Map<String, dynamic> json) {
    double toDouble(dynamic v) {
      if (v is num) return v.toDouble();
      return double.tryParse(v?.toString() ?? '') ?? 0;
    }

    int toInt(dynamic v, int fallback) =>
        v is num ? v.toInt() : int.tryParse(v?.toString() ?? '') ?? fallback;

    final mrp = toDouble(json['mrp']);
    final apiPrice = toDouble(json['price']);
    final apiSpecial = toDouble(json['special_price']);
    final rawMax = toInt(
      json['maxQty'] ?? json['total_allowed_quantity'],
      0,
    );

    return CartItem(
      productId: (json['id'] as num?)?.toInt() ??
          (json['product_id'] as num?)?.toInt() ??
          0,
      variantId: (json['variant_id'] as num?)?.toInt(),
      name: json['name']?.toString() ?? '',
      image: json['image']?.toString() ?? '',
      price: mrp > 0 ? mrp : apiPrice,
      specialPrice: mrp > 0 ? apiPrice : apiSpecial,
      qty: toInt(json['qty'], 1),
      minQty: toInt(json['minQty'] ?? json['minimum_order_quantity'], 1)
          .clamp(1, 9999),
      step: toInt(json['step'] ?? json['quantity_step_size'], 1)
          .clamp(1, 9999),
      maxQty: rawMax > 0 ? rawMax : null,
    );
  }
}

class CartStore extends ChangeNotifier {
  CartStore._();
  static final CartStore instance = CartStore._();

  final Dio _dio = ApiClient.instance.dio;

  List<CartItem> _items = const [];
  Future<void> _opQueue = Future.value();
  int _mutationVersion = 0;

  List<CartItem> get items => _items;

  int get totalCount => _items.fold(0, (sum, item) => sum + item.qty);

  double get subtotal => _items.fold(
        0.0,
        (sum, item) => sum + (item.effectivePrice * item.qty),
      );

  int qtyFor(int productId) {
    for (final item in _items) {
      if (item.productId == productId) return item.qty;
    }
    return 0;
  }

  List<CartItem> _preserveOrder(
    List<CartItem> previous,
    List<CartItem> incoming,
  ) {
    if (previous.isEmpty) return incoming;
    final remaining = List<CartItem>.from(incoming);
    final ordered = <CartItem>[];
    for (final old in previous) {
      final idx = remaining.indexWhere(
        (n) => n.productId == old.productId && n.variantId == old.variantId,
      );
      if (idx >= 0) {
        ordered.add(remaining.removeAt(idx));
      }
    }
    ordered.addAll(remaining);
    return ordered;
  }

  Future<void> load() async {
    try {
      final res = await _dio.get('/api/v1/cart');
      final body = res.data;
      if (body is Map<String, dynamic>) {
        final data = body['data'];
        if (data is Map<String, dynamic>) {
          final raw = data['items'];
          if (raw is List) {
            final fetched = raw
                .whereType<Map<String, dynamic>>()
                .map(CartItem.fromJson)
                .toList();
            _items = _preserveOrder(_items, fetched);
            notifyListeners();
          }
        }
      }
    } catch (_) {
      // Unauthenticated or transient failure: keep current state.
    }
  }

  Future<void> addProduct(
    ProductItem product, {
    int? addQty,
    int? variantId,
  }) {
    final next = List<CartItem>.from(_items);
    final idx = next.indexWhere((e) => e.productId == product.id);
    if (idx >= 0) {
      final cur = next[idx];
      final step = addQty ?? (cur.step > 1 ? cur.step : product.step);
      var newQty = cur.qty + step;
      final maxAllowed = cur.maxQty ?? product.maxQty;
      if (maxAllowed != null && maxAllowed > 0 && newQty > maxAllowed) {
        newQty = maxAllowed;
      }
      next[idx] = CartItem(
        productId: cur.productId,
        variantId: variantId ?? cur.variantId,
        name: product.name,
        image: product.image,
        price: product.price,
        specialPrice: product.specialPrice,
        qty: newQty,
        minQty: cur.minQty > 1 ? cur.minQty : product.minQty,
        step: cur.step > 1 ? cur.step : product.step,
        maxQty: maxAllowed,
      );
    } else {
      final minQ = product.minQty > 1 ? product.minQty : 1;
      var initialQty = addQty ?? minQ;
      if (initialQty < minQ) initialQty = minQ;
      if (product.maxQty != null &&
          product.maxQty! > 0 &&
          initialQty > product.maxQty!) {
        initialQty = product.maxQty!;
      }
      next.add(
        CartItem(
          productId: product.id,
          variantId: variantId,
          name: product.name,
          image: product.image,
          price: product.price,
          specialPrice: product.specialPrice,
          qty: initialQty,
          minQty: product.minQty,
          step: product.step,
          maxQty: product.maxQty,
        ),
      );
    }
    return _enqueueSync(next);
  }

  Future<void> increment(int productId) {
    final idx = _items.indexWhere((e) => e.productId == productId);
    if (idx < 0) return Future.value();
    final item = _items[idx];
    var nextQty = item.qty + item.step;
    if (item.maxQty != null && item.maxQty! > 0 && nextQty > item.maxQty!) {
      nextQty = item.maxQty!;
    }
    if (nextQty == item.qty) return Future.value();
    return updateQty(productId, nextQty);
  }

  Future<void> decrement(int productId) {
    final idx = _items.indexWhere((e) => e.productId == productId);
    if (idx < 0) return Future.value();
    final item = _items[idx];
    final nextQty = item.qty - item.step;
    // If decrementing drops below the admin-configured minimum order quantity,
    // remove the item completely (0) just like the website bag.
    if (nextQty < item.minQty) {
      return updateQty(productId, 0);
    }
    return updateQty(productId, nextQty);
  }

  Future<void> updateQty(int productId, int qty) {
    final next = List<CartItem>.from(_items);
    if (qty <= 0) {
      next.removeWhere((e) => e.productId == productId);
    } else {
      final idx = next.indexWhere((e) => e.productId == productId);
      if (idx >= 0) {
        final item = next[idx];
        var clamped = qty;
        if (clamped < item.minQty) {
          next.removeAt(idx);
          return _enqueueSync(next);
        }
        if (item.maxQty != null && item.maxQty! > 0 && clamped > item.maxQty!) {
          clamped = item.maxQty!;
        }
        next[idx] = item.copyWith(qty: clamped);
      }
    }
    return _enqueueSync(next);
  }

  Future<void> _enqueueSync(List<CartItem> nextItems) {
    final myVersion = ++_mutationVersion;
    _items = nextItems;
    notifyListeners();

    // Serialize server writes so rapid +/- taps never overwrite newer state.
    _opQueue = _opQueue.catchError((_) {}).then((_) async {
      final snapshot = List<CartItem>.from(_items);
      final payload = snapshot
          .map((e) => {
                'id': e.productId,
                'qty': e.qty,
                if (e.variantId != null) 'variant_id': e.variantId,
              })
          .toList();
      final res = await _dio.put('/api/v1/cart', data: {'items': payload});
      // Only reconcile from server if no newer tap occurred while in flight.
      if (myVersion == _mutationVersion) {
        final body = res.data;
        if (body is Map<String, dynamic>) {
          final data = body['data'];
          if (data is Map<String, dynamic> && data['items'] is List) {
            final serverItems = (data['items'] as List)
                .whereType<Map<String, dynamic>>()
                .map(CartItem.fromJson)
                .toList();
            // Auto-enforce backend minimum_order_quantity when an item was
            // first added from a listing card without minQty metadata.
            bool needsMinBump = false;
            final adjusted = serverItems.map((item) {
              if (item.qty > 0 && item.qty < item.minQty) {
                needsMinBump = true;
                return item.copyWith(qty: item.minQty);
              }
              return item;
            }).toList();
            final ordered = _preserveOrder(_items, adjusted);
            _items = ordered;
            notifyListeners();
            if (needsMinBump) {
              final bumpedPayload = ordered
                  .map((e) => {
                        'id': e.productId,
                        'qty': e.qty,
                        if (e.variantId != null) 'variant_id': e.variantId,
                      })
                  .toList();
              await _dio.put('/api/v1/cart', data: {'items': bumpedPayload});
            }
          }
        }
      }
    });

    return _opQueue.catchError((e) {
      load();
      throw ApiClient.parseError(e);
    });
  }
}
