import 'package:flutter/material.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../data/cart_repository.dart';
import '../../data/orders_repository.dart';
import '../widgets/checkout_widgets.dart';
import 'order_accepted_screen.dart';

class PaymentScreen extends StatefulWidget {
  final Map<String, dynamic> address;
  final double grandTotal;
  final String? promoCode;
  final String? courier;
  final String? initialPaymentMethod;
  final ({bool online, bool cod, bool partial, Set<int> partialIds})?
      initialFlags;
  final ({int partialPercent, double partialCodCharge, double codCharge})?
      initialSettings;
  final ({double online, double? cod, double? partialCod})? initialShipping;

  const PaymentScreen({
    super.key,
    required this.address,
    required this.grandTotal,
    this.promoCode,
    this.courier,
    this.initialPaymentMethod,
    this.initialFlags,
    this.initialSettings,
    this.initialShipping,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  late final Razorpay _razorpay;
  bool _loading = true;
  bool _submitting = false;

  bool _onlineAllowed = true;
  bool _codAllowed = true;
  bool _partialAllowed = false;
  Set<int> _partialIds = const {};
  int _partialPercent = 20;
  double _partialCodCharge = 0;
  double _codCharge = 0;
  double _onlineDelivery = 0;
  double? _codDelivery;
  double? _partialCodDelivery;
  double _walletBalance = 0;
  bool _useWallet = false;

  // 'online', 'partial_cod', 'cod', 'wallet'
  String _selectedMethod = 'cod';
  final TextEditingController _advanceCtrl = TextEditingController();
  double? _customAdvance;

  String _pendingMethod = 'online';
  double _pendingDueOnDelivery = 0;
  List<Map<String, dynamic>> _pendingItems = const [];

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);

    final f = widget.initialFlags;
    final s = widget.initialSettings;
    final sh = widget.initialShipping;
    if (f != null && s != null && sh != null) {
      _onlineAllowed = f.online;
      _codAllowed = f.cod;
      _partialAllowed = f.partial && f.online;
      _partialIds = f.partialIds;
      _partialPercent = s.partialPercent;
      _partialCodCharge = s.partialCodCharge;
      _codCharge = s.codCharge;
      _onlineDelivery = sh.online;
      _codDelivery = sh.cod;
      _partialCodDelivery = sh.partialCod;
      _applyInitialMethod();
      _loading = false;
      _loadWalletOnly();
    } else {
      _loadPaymentOptions();
    }
  }

  void _applyInitialMethod() {
    final initM = widget.initialPaymentMethod;
    if (initM == 'partial_cod' && _partialAllowed) {
      _selectedMethod = 'partial_cod';
    } else if (initM == 'cod' && _codAllowed) {
      _selectedMethod = 'cod';
    } else if (initM == 'online' && _onlineAllowed) {
      _selectedMethod = 'online';
    } else if (_onlineAllowed) {
      _selectedMethod = 'online';
    } else if (_codAllowed) {
      _selectedMethod = 'cod';
    } else if (_partialAllowed) {
      _selectedMethod = 'partial_cod';
    }
  }

  Future<void> _loadWalletOnly() async {
    final balance = await OrdersRepository.instance.fetchWalletBalance();
    if (!mounted) return;
    setState(() => _walletBalance = balance);
  }

  @override
  void dispose() {
    _razorpay.clear();
    _advanceCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPaymentOptions() async {
    final items = CartStore.instance.items;
    final ids = items.map((e) => e.productId).toList();
    final pin = widget.address['pincode']?.toString().trim() ?? '';
    final quoteItems = items
        .map((e) => {
              'id': e.productId,
              'qty': e.qty,
              if (e.variantId != null) 'variant_id': e.variantId,
            })
        .toList();

    final results = await Future.wait([
      OrdersRepository.instance.fetchPaymentFlags(ids),
      OrdersRepository.instance.fetchWalletBalance(),
      OrdersRepository.instance.fetchPaymentSettings(),
      if (pin.length == 6 && quoteItems.isNotEmpty)
        OrdersRepository.instance.quoteShippingMethods(
          pincode: pin,
          items: quoteItems,
          courier: widget.courier,
        )
      else
        Future.value((online: 0.0, cod: null, partialCod: null)),
    ]);
    if (!mounted) return;
    final flags = results[0]
        as ({bool online, bool cod, bool partial, Set<int> partialIds});
    final balance = results[1] as double;
    final settings = results[2]
        as ({int partialPercent, double partialCodCharge, double codCharge});
    final shipping = results[3]
        as ({double online, double? cod, double? partialCod});

    setState(() {
      _onlineAllowed = flags.online;
      _codAllowed = flags.cod;
      _partialAllowed = flags.partial && flags.online;
      _partialIds = flags.partialIds;
      _partialPercent = settings.partialPercent;
      _partialCodCharge = settings.partialCodCharge;
      _codCharge = settings.codCharge;
      _onlineDelivery = shipping.online;
      _codDelivery = shipping.cod;
      _partialCodDelivery = shipping.partialCod;
      _walletBalance = balance;
      final initM = widget.initialPaymentMethod;
      if (initM == 'partial_cod' && _partialAllowed) {
        _selectedMethod = 'partial_cod';
      } else if (initM == 'cod' && _codAllowed) {
        _selectedMethod = 'cod';
      } else if (initM == 'online' && _onlineAllowed) {
        _selectedMethod = 'online';
      } else if (_onlineAllowed) {
        _selectedMethod = 'online';
      } else if (_codAllowed) {
        _selectedMethod = 'cod';
      } else if (_partialAllowed) {
        _selectedMethod = 'partial_cod';
      }
      _loading = false;
    });
  }

  double _totalForMethod(String method) {
    if (method == 'partial_cod') {
      final deliv = _partialCodDelivery ?? _onlineDelivery;
      return (widget.grandTotal - _onlineDelivery + deliv + _partialCodCharge)
          .clamp(0.0, 9e9);
    }
    if (method == 'cod') {
      final deliv = _codDelivery ?? _onlineDelivery;
      return (widget.grandTotal - _onlineDelivery + deliv + _codCharge)
          .clamp(0.0, 9e9);
    }
    return widget.grandTotal;
  }

  double get _activeGrandTotal =>
      _totalForMethod(_walletCoversFull ? 'wallet' : _selectedMethod);

  double get _walletApplied =>
      _useWallet ? _walletBalance.clamp(0.0, _activeGrandTotal) : 0.0;

  double get _remainingPayable =>
      (_activeGrandTotal - _walletApplied).clamp(0.0, 9e9);

  bool get _walletCoversFull =>
      _useWallet && _walletBalance >= widget.grandTotal;

  ({double advanceNow, double dueOnDelivery, double minAdvance, double maxAdvance})
      get _partialSplit {
    final totalForPartial = _totalForMethod('partial_cod');
    final walletUsed =
        _useWallet ? _walletBalance.clamp(0.0, totalForPartial) : 0.0;
    final payable = (totalForPartial - walletUsed).clamp(0.0, 9e9);

    double eligibleGoods = 0;
    for (final item in CartStore.instance.items) {
      if (_partialIds.contains(item.productId)) {
        eligibleGoods += item.effectivePrice * item.qty;
      }
    }
    final cappedEligible = eligibleGoods.clamp(0.0, payable);
    final mustPayNow = ((payable - cappedEligible) * 100).round() / 100;
    final splitAdvance = cappedEligible <= 0
        ? 0.0
        : ((cappedEligible * _partialPercent) / 100)
            .roundToDouble()
            .clamp(1.0, cappedEligible);
    final maxAdv = ((mustPayNow + splitAdvance) * 100).round() / 100;
    final minAdv = mustPayNow <= 0
        ? 1.0
        : mustPayNow.ceilToDouble().clamp(1.0, maxAdv);
    final chosen = (_customAdvance != null &&
            _customAdvance! >= minAdv &&
            _customAdvance! <= maxAdv)
        ? _customAdvance!
        : maxAdv;
    final dueCod = ((payable - chosen) * 100).clamp(0.0, 9e9).round() / 100;
    return (
      advanceNow: chosen,
      dueOnDelivery: dueCod,
      minAdvance: minAdv,
      maxAdvance: maxAdv,
    );
  }

  double get _activeDeliveryCharge {
    final m = _walletCoversFull ? 'wallet' : _selectedMethod;
    if (m == 'partial_cod') return _partialCodDelivery ?? _onlineDelivery;
    if (m == 'cod') return _codDelivery ?? _onlineDelivery;
    return _onlineDelivery;
  }

  double get _activeCodCharge {
    final m = _walletCoversFull ? 'wallet' : _selectedMethod;
    if (m == 'partial_cod') return _partialCodCharge;
    if (m == 'cod') return _codCharge;
    return 0;
  }

  double get _payNowOnline {
    if (_walletCoversFull) return 0;
    if (_selectedMethod == 'cod') return 0;
    if (_selectedMethod == 'partial_cod') return _partialSplit.advanceNow;
    return _remainingPayable;
  }

  double get _payOnDelivery {
    if (_walletCoversFull) return 0;
    if (_selectedMethod == 'cod') return _remainingPayable;
    if (_selectedMethod == 'partial_cod') return _partialSplit.dueOnDelivery;
    return 0;
  }

  double _payableForMethod(String method) {
    final tot = _totalForMethod(method);
    final w = _useWallet ? _walletBalance.clamp(0.0, tot) : 0.0;
    return (tot - w).clamp(0.0, 9e9);
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse res) async {
    if (!mounted) return;
    final addr = widget.address;
    setState(() => _submitting = true);
    try {
      final orderId = await OrdersRepository.instance.placeOrder(
        name: addr['name']?.toString() ?? '',
        mobile: addr['mobile']?.toString() ?? '',
        address: addr['address']?.toString() ?? '',
        city: addr['city']?.toString() ?? '',
        state: addr['state']?.toString() ?? '',
        zip: addr['pincode']?.toString() ?? '',
        paymentMethod: _pendingMethod,
        useWallet: _useWallet,
        promoCode: widget.promoCode,
        courier: widget.courier,
        advanceAmount: _pendingMethod == 'partial_cod'
            ? _partialSplit.advanceNow
            : null,
        razorpayOrderId: res.orderId,
        razorpayPaymentId: res.paymentId,
        razorpaySignature: res.signature,
        items: _pendingItems,
      );
      await CartStore.instance.load();
      if (!mounted) return;
      if (_pendingDueOnDelivery > 0) {
        showAuthSnackBar(
          context,
          'Advance paid! Remaining ₹${_pendingDueOnDelivery.toStringAsFixed(0)} is payable via Cash on Delivery.',
          isError: false,
        );
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OrderAcceptedScreen(
            orderId: orderId,
            dueOnDelivery: _pendingDueOnDelivery,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showAuthSnackBar(context, e.message);
    }
  }

  void _handlePaymentError(PaymentFailureResponse res) {
    if (!mounted) return;
    setState(() => _submitting = false);
    final msg = (res.message?.trim().isNotEmpty ?? false)
        ? res.message!.trim()
        : 'Payment cancelled or failed. Please try again.';
    showAuthSnackBar(context, msg);
  }

  void _handleExternalWallet(ExternalWalletResponse res) {
    if (!mounted) return;
    setState(() => _submitting = false);
    showAuthSnackBar(
      context,
      'Selected wallet: ${res.walletName ?? 'External Wallet'}',
      isError: false,
    );
  }

  Future<void> _confirmAndPay() async {
    final items = CartStore.instance.items;
    if (items.isEmpty) return;

    final itemPayload = items
        .map((e) => {
              'id': e.productId,
              'qty': e.qty,
              'price': e.effectivePrice,
              'name': e.name,
              'image': e.image,
              if (e.variantId != null) 'variant_id': e.variantId,
            })
        .toList();

    final addr = widget.address;
    final effectiveMethod = _walletCoversFull ? 'wallet' : _selectedMethod;

    if (effectiveMethod == 'partial_cod' && _advanceCtrl.text.trim().isNotEmpty) {
      final typed = double.tryParse(_advanceCtrl.text.trim());
      final split = _partialSplit;
      if (typed == null ||
          typed < split.minAdvance ||
          typed > split.maxAdvance) {
        showAuthSnackBar(
          context,
          'Advance amount must be between ₹${split.minAdvance.toStringAsFixed(0)} and ₹${split.maxAdvance.toStringAsFixed(0)}.',
        );
        return;
      }
    }

    setState(() => _submitting = true);
    try {
      if (effectiveMethod == 'cod' || effectiveMethod == 'wallet') {
        final orderId = await OrdersRepository.instance.placeOrder(
          name: addr['name']?.toString() ?? '',
          mobile: addr['mobile']?.toString() ?? '',
          address: addr['address']?.toString() ?? '',
          city: addr['city']?.toString() ?? '',
          state: addr['state']?.toString() ?? '',
          zip: addr['pincode']?.toString() ?? '',
          paymentMethod: effectiveMethod,
          useWallet: _useWallet,
          promoCode: widget.promoCode,
          courier: widget.courier,
          items: itemPayload,
        );
        await CartStore.instance.load();
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => OrderAcceptedScreen(orderId: orderId),
          ),
        );
        return;
      }

      // Online or Partial+COD: initialize real Razorpay order on backend
      final initRes = await OrdersRepository.instance.initOnlinePayment(
        name: addr['name']?.toString() ?? '',
        mobile: addr['mobile']?.toString() ?? '',
        address: addr['address']?.toString() ?? '',
        city: addr['city']?.toString() ?? '',
        state: addr['state']?.toString() ?? '',
        zip: addr['pincode']?.toString() ?? '',
        paymentMethod: effectiveMethod,
        useWallet: _useWallet,
        promoCode: widget.promoCode,
        courier: widget.courier,
        advanceAmount: effectiveMethod == 'partial_cod'
            ? _partialSplit.advanceNow
            : null,
        items: itemPayload,
      );
      if (!mounted) return;

      if (initRes.keyId.isEmpty || initRes.razorpayOrderId.isEmpty) {
        setState(() => _submitting = false);
        showAuthSnackBar(
          context,
          'Razorpay is not configured on the server yet.',
        );
        return;
      }

      if (initRes.dueOnDelivery > 0) {
        showAuthSnackBar(
          context,
          'Pay ₹${initRes.amountDue.toStringAsFixed(0)} online now. Remaining ₹${initRes.dueOnDelivery.toStringAsFixed(0)} via Cash on Delivery.',
          isError: false,
        );
      }

      _pendingMethod = effectiveMethod;
      _pendingDueOnDelivery = initRes.dueOnDelivery;
      _pendingItems = itemPayload;

      _razorpay.open({
        'key': initRes.keyId,
        'amount': (initRes.amountDue * 100).round(),
        'order_id': initRes.razorpayOrderId,
        'name': 'DealDosti',
        'description': initRes.dueOnDelivery > 0
            ? '$_partialPercent% Advance (₹${initRes.dueOnDelivery.toStringAsFixed(0)} COD on delivery)'
            : 'DealDosti Order Payment',
        'prefill': {
          'contact': addr['mobile']?.toString() ?? '',
          'name': addr['name']?.toString() ?? '',
        },
        'theme': {'color': '#FF6B00'},
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      showAuthSnackBar(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final addr = widget.address;
    final itemCount = CartStore.instance.totalCount;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: const [
                  AuthBackButton(),
                  SizedBox(width: 12),
                  Text(
                    'Payment Options',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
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
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DashedBorderCard(
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Delivering to ${addr['name'] ?? ''}',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${addr['city'] ?? ''}, ${addr['state'] ?? ''} - ${addr['pincode'] ?? ''} • $itemCount ${itemCount == 1 ? 'item' : 'items'}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  '₹${_activeGrandTotal.toStringAsFixed(0)}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF16A34A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_walletBalance > 0) ...[
                            const SizedBox(height: 16),
                            DashedBorderCard(
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.account_balance_wallet_outlined,
                                    color: AppColors.splashOrange,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'DealDosti Wallet',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14,
                                          ),
                                        ),
                                        Text(
                                          'Available Balance: ₹${_walletBalance.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch(
                                    value: _useWallet,
                                    activeThumbColor: AppColors.splashOrange,
                                    onChanged: (v) =>
                                        setState(() => _useWallet = v),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          if (!_walletCoversFull) ...[
                            const SizedBox(height: 18),
                            const Text(
                              'Choose Your Payment Method',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 10),
                            _paymentOptionCard(
                              id: 'online',
                              enabled: _onlineAllowed,
                              icon: Icons.qr_code_scanner_rounded,
                              title: 'Pay online',
                              subtitle: _onlineAllowed
                                  ? 'UPI, cards, net banking or wallets. Pay ₹${_payableForMethod('online').toStringAsFixed(0)} now.'
                                  : 'Not available for items in your cart',
                            ),
                            const SizedBox(height: 10),
                            _paymentOptionCard(
                              id: 'partial_cod',
                              enabled: _partialAllowed,
                              icon: Icons.payments_outlined,
                              title: _partialAllowed
                                  ? 'Pay ₹${_partialSplit.advanceNow.toStringAsFixed(0)} now, ₹${_partialSplit.dueOnDelivery.toStringAsFixed(0)} on delivery'
                                  : '$_partialPercent% Advance + Balance COD',
                              subtitle: _partialAllowed
                                  ? 'Products without part payment are paid in full now; up to $_partialPercent% advance on the rest, balance in cash or UPI at your doorstep.${_partialCodCharge > 0 ? ' Includes ₹${_partialCodCharge.toStringAsFixed(0)} COD charge.' : ''}'
                                  : 'Not available for items in your cart',
                              extraChild: (_partialAllowed &&
                                      _selectedMethod == 'partial_cod')
                                  ? Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Advance amount to pay now (₹)',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          TextField(
                                            controller: _advanceCtrl,
                                            keyboardType: TextInputType.number,
                                            decoration: InputDecoration(
                                              hintText: _partialSplit
                                                  .maxAdvance
                                                  .toStringAsFixed(0),
                                              filled: true,
                                              fillColor: AppColors.white,
                                              contentPadding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 10,
                                              ),
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                borderSide: const BorderSide(
                                                  color: Color(0xFFD0D5DD),
                                                ),
                                              ),
                                              enabledBorder: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                borderSide: const BorderSide(
                                                  color: Color(0xFFD0D5DD),
                                                ),
                                              ),
                                            ),
                                            onChanged: (v) {
                                              final n = double.tryParse(
                                                v.trim(),
                                              );
                                              setState(() {
                                                _customAdvance = n;
                                              });
                                            },
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'Between ₹${_partialSplit.minAdvance.toStringAsFixed(0)} and ₹${_partialSplit.maxAdvance.toStringAsFixed(0)}.',
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 10),
                            _paymentOptionCard(
                              id: 'cod',
                              enabled: _codAllowed,
                              icon: Icons.local_shipping_outlined,
                              title: 'Full Cash on Delivery',
                              subtitle: _codAllowed
                                  ? 'Pay ₹${_payableForMethod('cod').toStringAsFixed(0)} in cash or UPI at your doorstep.${_codCharge > 0 ? ' Includes ₹${_codCharge.toStringAsFixed(0)} COD charge.' : ''}'
                                  : 'Cash on Delivery is unavailable for some items',
                            ),
                          ],
                          const SizedBox(height: 16),
                          DashedBorderCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Order Summary',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                _orderSummaryRow(
                                  'Subtotal ($itemCount ${itemCount == 1 ? 'item' : 'items'})',
                                  '₹${CartStore.instance.subtotal.toStringAsFixed(0)}',
                                ),
                                _orderSummaryRow(
                                  (_selectedMethod == 'partial_cod' ||
                                              _selectedMethod == 'cod') &&
                                          !_walletCoversFull &&
                                          _activeDeliveryCharge >
                                              _onlineDelivery
                                      ? 'Delivery Charges (incl. COD fee)'
                                      : 'Delivery Charges',
                                  '₹${_activeDeliveryCharge.toStringAsFixed(0)}',
                                ),
                                if (_activeCodCharge > 0)
                                  _orderSummaryRow(
                                    'COD Charges',
                                    '₹${_activeCodCharge.toStringAsFixed(0)}',
                                  ),
                                if (_useWallet && _walletApplied > 0)
                                  _orderSummaryRow(
                                    'Wallet Used',
                                    '-₹${_walletApplied.toStringAsFixed(0)}',
                                    valueColor: const Color(0xFF16A34A),
                                  ),
                                const DashedDivider(verticalPadding: 10),
                                _orderSummaryRow(
                                  'Total Payable',
                                  '₹${_remainingPayable.toStringAsFixed(0)}',
                                  bold: true,
                                ),
                                const SizedBox(height: 4),
                                _orderSummaryRow(
                                  'Pay now (online)',
                                  '₹${_payNowOnline.toStringAsFixed(0)}',
                                  valueColor: const Color(0xFF16A34A),
                                  bold: true,
                                ),
                                if (_payOnDelivery > 0)
                                  _orderSummaryRow(
                                    'Pay on delivery',
                                    '₹${_payOnDelivery.toStringAsFixed(0)}',
                                    bold: true,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: const BoxDecoration(
                color: AppColors.white,
                border: Border(top: BorderSide(color: Color(0xFFEEEEEE))),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _walletCoversFull
                              ? 'Wallet : ₹${widget.grandTotal.toStringAsFixed(0)}'
                              : (_selectedMethod == 'partial_cod'
                                  ? 'Pay Now : ₹${_partialSplit.advanceNow.toStringAsFixed(0)}'
                                  : 'Payable : ₹${_remainingPayable.toStringAsFixed(0)}'),
                          style: const TextStyle(
                            fontSize: 17.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        if (_selectedMethod == 'partial_cod' && !_walletCoversFull)
                          Text(
                            'COD on delivery: ₹${_partialSplit.dueOnDelivery.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.splashOrange,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        if (_useWallet && !_walletCoversFull)
                          Text(
                            'Wallet used: ₹${_walletApplied.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFF16A34A),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: _submitting ? null : _confirmAndPay,
                      child: Container(
                        height: 48,
                        decoration: BoxDecoration(
                          gradient: AppColors.splashButtonGradient,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        alignment: Alignment.center,
                        child: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    AppColors.white,
                                  ),
                                ),
                              )
                            : Text(
                                (_walletCoversFull || _selectedMethod == 'cod')
                                    ? 'Place Order'
                                    : 'Pay Now',
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.white,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _orderSummaryRow(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: bold ? 14.5 : 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: bold ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 15 : 13.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _paymentOptionCard({
    required String id,
    required bool enabled,
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? extraChild,
  }) {
    final selected = _selectedMethod == id && enabled;
    return GestureDetector(
      onTap: enabled ? () => setState(() => _selectedMethod = id) : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? AppColors.splashCream : AppColors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color:
                  selected ? AppColors.splashOrange : const Color(0xFFD0D5DD),
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: selected
                    ? AppColors.splashOrange
                    : AppColors.textPrimary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (extraChild != null) extraChild,
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: selected
                    ? AppColors.splashOrange
                    : AppColors.textHint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
