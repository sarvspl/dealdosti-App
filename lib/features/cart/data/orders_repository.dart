import 'package:dio/dio.dart';

import '../../../core/network/api_client.dart';

class ShippingCourierOption {
  final String mode;
  final String courier;
  final String? tatDays;
  final String? edd;
  final double onlineCharge;
  final double? codCharge;
  final double? partialCodCharge;

  const ShippingCourierOption({
    required this.mode,
    required this.courier,
    this.tatDays,
    this.edd,
    required this.onlineCharge,
    this.codCharge,
    this.partialCodCharge,
  });

  static const Map<String, String> _companyNames = {
    'delhivery': 'Delhivery',
    'ekart': 'Ekart',
    'shadowfax': 'Shadowfax',
    'xpressbees': 'Xpressbees',
    'shreemaruti': 'Shree Maruti',
    'bluedart': 'Blue Dart',
    'dtdc': 'DTDC',
    'ecom': 'Ecom Express',
    'amazon': 'Amazon Shipping',
  };

  String get companyKey {
    final src = courier.isNotEmpty ? courier : mode.split(' ').first;
    return src.split('_').first.toLowerCase();
  }

  String _titleCase(String s) => s.replaceAllMapped(
        RegExp(r'\b\w'),
        (m) => m.group(0)!.toUpperCase(),
      );

  String get shortName {
    final base = _companyNames[companyKey] ?? _titleCase(companyKey);
    if (RegExp(r'\bair\b', caseSensitive: false).hasMatch(mode)) {
      return '$base Air';
    }
    if (RegExp(r'\bexpress\b', caseSensitive: false).hasMatch(mode)) {
      return '$base Express';
    }
    return base;
  }

  String get fullTitle => _titleCase(mode.replaceAll('_', ' '));

  double? chargeFor(String method) {
    if (method == 'cod') return codCharge;
    if (method == 'partial_cod') return partialCodCharge;
    return onlineCharge;
  }

  int get tatSort => int.tryParse(tatDays?.trim() ?? '') ?? 99;

  String get etaLabel {
    if (edd != null && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(edd!.trim())) {
      final d = DateTime.tryParse('${edd!.trim()}T00:00:00');
      if (d != null) {
        const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
        const months = [
          'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
          'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
        ];
        return 'Delivery by ${weekdays[d.weekday - 1]}, ${d.day} ${months[d.month - 1]}';
      }
    }
    final days = int.tryParse(tatDays?.trim() ?? '');
    if (days != null && days > 0) {
      return '$days ${days == 1 ? 'day' : 'days'}';
    }
    return '';
  }

  factory ShippingCourierOption.fromJson(Map<String, dynamic> json) {
    final charge = json['charge'] as Map<String, dynamic>? ?? {};
    double? opt(dynamic v) => v == null
        ? null
        : (v is num ? v.toDouble() : double.tryParse(v.toString()));
    return ShippingCourierOption(
      mode: json['mode']?.toString() ?? '',
      courier: json['courier']?.toString() ?? '',
      tatDays: json['tat_days']?.toString(),
      edd: json['edd']?.toString(),
      onlineCharge: opt(charge['online']) ?? 0,
      codCharge: opt(charge['cod']),
      partialCodCharge: opt(charge['partial_cod']),
    );
  }
}

class ShippingQuoteResult {
  final double deliveryCharge;
  final double? codCharge;
  final double? partialCodCharge;
  final String? selectedCourierMode;
  final String source;
  final List<ShippingCourierOption> couriers;
  final String? error;

  const ShippingQuoteResult({
    required this.deliveryCharge,
    this.codCharge,
    this.partialCodCharge,
    this.selectedCourierMode,
    this.source = 'off',
    this.couriers = const [],
    this.error,
  });
}

class OrderSummary {
  final int id;
  final double total;
  final double finalTotal;
  final String status;
  final String paymentMethod;
  final String dateAdded;
  final int itemsCount;
  final List<String> thumbnails;

  const OrderSummary({
    required this.id,
    required this.total,
    required this.finalTotal,
    required this.status,
    required this.paymentMethod,
    required this.dateAdded,
    required this.itemsCount,
    required this.thumbnails,
  });

  bool get isCanceled =>
      status == 'cancelled' || status == 'returned';

  bool get isDelivered => status == 'delivered';

  bool get isOngoing => !isCanceled && !isDelivered;

  String get formattedDate {
    if (dateAdded.isEmpty) return '';
    final parsed = DateTime.tryParse(dateAdded.replaceFirst(' ', 'T'));
    if (parsed == null) return dateAdded.split(' ').first;
    final d = parsed.day.toString().padLeft(2, '0');
    final m = parsed.month.toString().padLeft(2, '0');
    return '$d-$m-${parsed.year}';
  }

  String get statusLabel {
    switch (status) {
      case 'awaiting':
        return 'Awaiting';
      case 'received':
        return 'Received';
      case 'processed':
        return 'Processing';
      case 'shipped':
        return 'Shipped';
      case 'out_for_delivery':
        return 'Out for Delivery';
      case 'delivered':
        return 'Delivered';
      case 'cancelled':
        return 'Canceled';
      case 'returned':
        return 'Returned';
      default:
        return status;
    }
  }

  String get paymentMethodLabel {
    switch (paymentMethod.toLowerCase()) {
      case 'cod':
        return 'Cash on Delivery';
      case 'partial_cod':
        return 'Partial COD';
      case 'online':
        return 'Online';
      case 'wallet':
        return 'Wallet';
      default:
        return paymentMethod.toUpperCase();
    }
  }

  factory OrderSummary.fromJson(Map<String, dynamic> json) {
    double toDouble(dynamic v) =>
        v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;

    final rawThumbs = json['thumbnails'] as List? ?? const [];
    return OrderSummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      total: toDouble(json['total']),
      finalTotal: toDouble(json['final_total']),
      status: json['status']?.toString().toLowerCase() ?? 'awaiting',
      paymentMethod: json['payment_method']?.toString() ?? 'cod',
      dateAdded: json['date_added']?.toString() ?? '',
      itemsCount: (json['items_count'] as num?)?.toInt() ?? 1,
      thumbnails: rawThumbs
          .map((e) => e.toString())
          .where((s) => s.isNotEmpty)
          .toList(),
    );
  }
}

class OrdersRepository {
  OrdersRepository._();
  static final OrdersRepository instance = OrdersRepository._();

  final Dio _dio = ApiClient.instance.dio;

  Future<List<OrderSummary>> fetchOrders() async {
    try {
      final res = await _dio.get('/api/v1/orders');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final rows = data['rows'] as List? ?? const [];
      return rows
          .whereType<Map<String, dynamic>>()
          .map(OrderSummary.fromJson)
          .toList();
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Map<String, dynamic>> fetchOrderDetail(int orderId) async {
    try {
      final res = await _dio.get('/api/v1/orders/$orderId');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      return data['order'] as Map<String, dynamic>? ?? {};
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<List<Map<String, dynamic>>> fetchOrderTracking(int orderId) async {
    try {
      final res = await _dio.get('/api/v1/orders/$orderId/tracking');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final shipments = data['shipments'] as List? ?? const [];
      return shipments.whereType<Map<String, dynamic>>().toList();
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<void> cancelOrder(int orderId) async {
    try {
      await _dio.post('/api/v1/orders/$orderId/cancel');
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<({double discount, String code})> validatePromoCode({
    required String code,
    required double total,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/promo-codes/validate',
        data: {'code': code.trim(), 'total': total},
      );
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final disc = data['discount'];
      final discountVal = disc is num
          ? disc.toDouble()
          : double.tryParse(disc?.toString() ?? '') ?? 0;
      return (
        discount: discountVal,
        code: data['code']?.toString() ?? code.trim().toUpperCase(),
      );
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<double> quoteShipping({
    required String pincode,
    required List<Map<String, dynamic>> items,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/shipping/quote',
        data: {'pincode': pincode.trim(), 'items': items},
      );
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final dc = data['delivery_charge'];
      return dc is num ? dc.toDouble() : double.tryParse(dc?.toString() ?? '') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<ShippingQuoteResult> quoteShippingFull({
    required String pincode,
    required List<Map<String, dynamic>> items,
    String? courier,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/shipping/quote',
        data: {
          'pincode': pincode.trim(),
          'items': items,
          if (courier != null && courier.isNotEmpty) 'courier': courier,
        },
      );
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final by = data['by_method'] as Map<String, dynamic>? ?? {};
      double? toOpt(dynamic v) => v == null
          ? null
          : (v is num ? v.toDouble() : double.tryParse(v.toString()));
      final rawCouriers = data['couriers'] as List? ?? const [];
      final couriers = rawCouriers
          .whereType<Map<String, dynamic>>()
          .map(ShippingCourierOption.fromJson)
          .where((c) => c.mode.isNotEmpty && c.courier.isNotEmpty)
          .toList()
        ..sort((a, b) => a.onlineCharge.compareTo(b.onlineCharge));
      return ShippingQuoteResult(
        deliveryCharge:
            toOpt(by['online']) ?? toOpt(data['delivery_charge']) ?? 0,
        codCharge: toOpt(by['cod']),
        partialCodCharge: toOpt(by['partial_cod']),
        selectedCourierMode: data['courier']?.toString(),
        source: data['source']?.toString() ?? 'off',
        couriers: couriers,
      );
    } on DioException catch (e) {
      final err = ApiClient.parseError(e);
      return ShippingQuoteResult(deliveryCharge: 0, error: err.message);
    } catch (_) {
      return const ShippingQuoteResult(deliveryCharge: 0);
    }
  }

  Future<({double online, double? cod, double? partialCod})> quoteShippingMethods({
    required String pincode,
    required List<Map<String, dynamic>> items,
    String? courier,
  }) async {
    final q = await quoteShippingFull(
      pincode: pincode,
      items: items,
      courier: courier,
    );
    return (
      online: q.deliveryCharge,
      cod: q.codCharge,
      partialCod: q.partialCodCharge,
    );
  }

  Future<({int partialPercent, double partialCodCharge, double codCharge})>
      fetchPaymentSettings() async {
    try {
      final res = await _dio.get('/api/v1/settings');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      int toInt(dynamic v, int fallback) =>
          v is num ? v.round() : int.tryParse(v?.toString() ?? '') ?? fallback;
      double toDouble(dynamic v) =>
          v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;
      return (
        partialPercent: toInt(data['partial_cod_advance_percent'], 20).clamp(1, 90),
        partialCodCharge: toDouble(data['partial_cod_charge']),
        codCharge: toDouble(data['cod_charge']),
      );
    } catch (_) {
      return (partialPercent: 20, partialCodCharge: 0.0, codCharge: 0.0);
    }
  }

  Future<({bool online, bool cod, bool partial, Set<int> partialIds})>
      fetchPaymentFlags(
    List<int> productIds,
  ) async {
    if (productIds.isEmpty) {
      return (online: true, cod: true, partial: false, partialIds: <int>{});
    }
    try {
      final res = await _dio.get(
        '/api/v1/products/payment-flags',
        queryParameters: {'ids': productIds.join(',')},
      );
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final rawIds = data['partial_ids'] as List? ?? const [];
      final pIds = rawIds
          .map((e) => (e as num?)?.toInt() ?? int.tryParse(e.toString()) ?? 0)
          .where((id) => id > 0)
          .toSet();
      return (
        online: data['online'] != false,
        cod: data['cod'] != false,
        partial: data['partial'] == true,
        partialIds: pIds,
      );
    } catch (_) {
      return (online: true, cod: true, partial: false, partialIds: <int>{});
    }
  }

  Future<double> fetchWalletBalance() async {
    try {
      final res = await _dio.get('/api/v1/wallet');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final bal = data['balance'];
      return bal is num
          ? bal.toDouble()
          : double.tryParse(bal?.toString() ?? '') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<({String razorpayOrderId, String keyId, double amountDue, double dueOnDelivery, double finalTotal})>
      initOnlinePayment({
    required String name,
    required String mobile,
    required String address,
    required String city,
    required String state,
    required String zip,
    required List<Map<String, dynamic>> items,
    String paymentMethod = 'online',
    bool useWallet = false,
    String? promoCode,
    String? courier,
    double? advanceAmount,
  }) async {
    try {
      final res = await _dio.post('/api/v1/orders', data: {
        'name': name.trim(),
        'mobile': mobile.trim(),
        'address': address.trim(),
        'city': city.trim(),
        'state': state.trim(),
        'zip': zip.trim(),
        'payment_method': paymentMethod,
        'use_wallet': useWallet,
        'init_payment': true,
        if (promoCode != null && promoCode.isNotEmpty) 'promo_code': promoCode,
        if (courier != null && courier.isNotEmpty) 'courier': courier,
        if (advanceAmount != null && advanceAmount > 0)
          'advance_amount': advanceAmount,
        'items': items,
      });
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final rzp = data['razorpay'] as Map<String, dynamic>? ?? {};
      double toDouble(dynamic v) =>
          v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;
      return (
        razorpayOrderId: rzp['order_id']?.toString() ?? '',
        keyId: rzp['key_id']?.toString() ?? '',
        amountDue: toDouble(data['amount_due']),
        dueOnDelivery: toDouble(data['due_on_delivery']),
        finalTotal: toDouble(data['final_total']),
      );
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<int> placeOrder({
    required String name,
    required String mobile,
    required String address,
    required String city,
    required String state,
    required String zip,
    required List<Map<String, dynamic>> items,
    String paymentMethod = 'cod',
    bool useWallet = false,
    String? promoCode,
    String? courier,
    double? advanceAmount,
    String? razorpayOrderId,
    String? razorpayPaymentId,
    String? razorpaySignature,
  }) async {
    try {
      final res = await _dio.post('/api/v1/orders', data: {
        'name': name.trim(),
        'mobile': mobile.trim(),
        'address': address.trim(),
        'city': city.trim(),
        'state': state.trim(),
        'zip': zip.trim(),
        'payment_method': paymentMethod,
        if (useWallet) 'use_wallet': true,
        if (promoCode != null && promoCode.isNotEmpty) 'promo_code': promoCode,
        if (courier != null && courier.isNotEmpty) 'courier': courier,
        if (advanceAmount != null && advanceAmount > 0)
          'advance_amount': advanceAmount,
        if (razorpayOrderId != null && razorpayOrderId.isNotEmpty)
          'razorpay_order_id': razorpayOrderId,
        if (razorpayPaymentId != null && razorpayPaymentId.isNotEmpty)
          'razorpay_payment_id': razorpayPaymentId,
        if (razorpaySignature != null && razorpaySignature.isNotEmpty)
          'razorpay_signature': razorpaySignature,
        'items': items,
      });
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      return (data['orderId'] as num?)?.toInt() ?? 0;
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }
}
