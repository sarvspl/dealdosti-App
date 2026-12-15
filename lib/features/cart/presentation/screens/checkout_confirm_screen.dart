import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../data/cart_repository.dart';
import '../../data/orders_repository.dart';
import '../widgets/checkout_widgets.dart';
import 'payment_screen.dart';

class CheckoutConfirmScreen extends StatefulWidget {
  final Map<String, dynamic>? initialAddress;
  final List<Map<String, dynamic>> savedAddresses;
  final double initialDeliveryCharge;
  final String? initialCourierMode;
  final String? initialPromoCode;
  final double initialPromoDiscount;

  const CheckoutConfirmScreen({
    super.key,
    this.initialAddress,
    this.savedAddresses = const [],
    this.initialDeliveryCharge = 0,
    this.initialCourierMode,
    this.initialPromoCode,
    this.initialPromoDiscount = 0,
  });

  @override
  State<CheckoutConfirmScreen> createState() => _CheckoutConfirmScreenState();
}

class _CheckoutConfirmScreenState extends State<CheckoutConfirmScreen> {
  final _promoCtrl = TextEditingController();

  Map<String, dynamic>? _selectedAddress;
  double _deliveryCharge = 0;
  List<ShippingCourierOption> _couriers = const [];
  String? _selectedCourierMode;
  bool _shippingLoading = false;
  String? _shippingError;
  String? _appliedPromo;
  double _promoDiscount = 0;

  bool _onlineAllowed = true;
  bool _codAllowed = true;
  bool _partialAllowed = false;
  Set<int> _partialIds = const {};
  bool _metaLoaded = false;
  int _partialPercent = 20;
  double _partialCodCharge = 0;
  double _codCharge = 0;
  String _selectedMethod = 'online';

  @override
  void initState() {
    super.initState();
    _selectedAddress = widget.initialAddress;
    _deliveryCharge = widget.initialDeliveryCharge;
    _selectedCourierMode = widget.initialCourierMode;
    _appliedPromo = widget.initialPromoCode;
    _promoDiscount = widget.initialPromoDiscount;
    _loadPaymentMeta();
    _refreshShippingQuote();
  }

  Future<void> _loadPaymentMeta() async {
    final ids = CartStore.instance.items.map((e) => e.productId).toList();
    final res = await Future.wait([
      OrdersRepository.instance.fetchPaymentFlags(ids),
      OrdersRepository.instance.fetchPaymentSettings(),
    ]);
    if (!mounted) return;
    final flags = res[0]
        as ({bool online, bool cod, bool partial, Set<int> partialIds});
    final settings = res[1]
        as ({int partialPercent, double partialCodCharge, double codCharge});
    setState(() {
      _onlineAllowed = flags.online;
      _codAllowed = flags.cod;
      _partialAllowed = flags.partial && flags.online;
      _partialIds = flags.partialIds;
      _metaLoaded = true;
      _partialPercent = settings.partialPercent;
      _partialCodCharge = settings.partialCodCharge;
      _codCharge = settings.codCharge;
      if (_onlineAllowed) {
        _selectedMethod = 'online';
      } else if (_partialAllowed) {
        _selectedMethod = 'partial_cod';
      } else if (_codAllowed) {
        _selectedMethod = 'cod';
      }
    });
  }

  double get _activeDeliveryCharge {
    if (!_hasValidAddressAndPhone) return 0;
    if (_couriers.isNotEmpty) {
      final match = _couriers.where((c) => c.mode == _selectedCourierMode);
      final chosen = match.isNotEmpty ? match.first : _couriers.first;
      return chosen.chargeFor(_selectedMethod) ?? chosen.onlineCharge;
    }
    return _deliveryCharge;
  }

  double get _onlineDeliveryBase {
    if (!_hasValidAddressAndPhone) return 0;
    if (_couriers.isNotEmpty) {
      final match = _couriers.where((c) => c.mode == _selectedCourierMode);
      final chosen = match.isNotEmpty ? match.first : _couriers.first;
      return chosen.onlineCharge;
    }
    return _deliveryCharge;
  }

  double get _activeCodHandlingCharge {
    if (_selectedMethod == 'partial_cod') return _partialCodCharge;
    if (_selectedMethod == 'cod') return _codCharge;
    return 0;
  }

  @override
  void dispose() {
    _promoCtrl.dispose();
    super.dispose();
  }

  bool get _hasValidAddressAndPhone {
    final a = _selectedAddress;
    if (a == null) return false;
    final name = a['name']?.toString().trim() ?? '';
    final addr = a['address']?.toString().trim() ?? '';
    final city = a['city']?.toString().trim() ?? '';
    final pin = a['pincode']?.toString().trim() ?? '';
    final digits =
        (a['mobile']?.toString() ?? '').replaceAll(RegExp(r'\D'), '');
    final ten = digits.length > 10 && digits.startsWith('91')
        ? digits.substring(digits.length - 10)
        : digits;
    return name.isNotEmpty &&
        addr.isNotEmpty &&
        city.isNotEmpty &&
        RegExp(r'^[1-9]\d{5}$').hasMatch(pin) &&
        RegExp(r'^[6-9]\d{9}$').hasMatch(ten);
  }

  Future<void> _refreshShippingQuote() async {
    final pin = _selectedAddress?['pincode']?.toString().trim() ?? '';
    final items = CartStore.instance.items;
    if (!_hasValidAddressAndPhone || items.isEmpty) {
      if (mounted) {
        setState(() {
          _deliveryCharge = 0;
          _couriers = const [];
          _selectedCourierMode = null;
          _shippingLoading = false;
          _shippingError = null;
        });
      }
      return;
    }

    setState(() {
      _shippingLoading = true;
      _shippingError = null;
    });
    final quote = await OrdersRepository.instance.quoteShippingFull(
      pincode: pin,
      items: items
          .map((e) => {
                'id': e.productId,
                'qty': e.qty,
                if (e.variantId != null) 'variant_id': e.variantId,
              })
          .toList(),
      courier: _selectedCourierMode,
    );
    if (!mounted) return;
    setState(() {
      _shippingLoading = false;
      _deliveryCharge = quote.deliveryCharge;
      _couriers = quote.couriers;
      _selectedCourierMode = quote.selectedCourierMode ??
          (quote.couriers.isNotEmpty ? quote.couriers.first.mode : null);
      _shippingError = quote.error;
    });
  }

  Future<void> _openAddressEditor() async {
    final picked = await showDeliveryAddressSheet(
      context: context,
      title: 'Add New Address',
      initialAddress: _selectedAddress,
      savedAddresses: widget.savedAddresses,
      typeOptions: const ['Home', 'Office', 'Other'],
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedAddress = picked;
        _selectedCourierMode = null;
      });
      _refreshShippingQuote();
    }
  }

  Future<void> _openPromoDialog() async {
    _promoCtrl.text = _appliedPromo ?? '';
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            const Text(
              'Apply Promo Code',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            AuthTextField(
              controller: _promoCtrl,
              hintText: 'Enter coupon code',
            ),
            const SizedBox(height: 14),
            AuthPrimaryButton(
              label: 'Apply Coupon',
              onPressed: () async {
                final code = _promoCtrl.text.trim();
                if (code.isEmpty) {
                  setState(() {
                    _appliedPromo = null;
                    _promoDiscount = 0;
                  });
                  Navigator.pop(ctx);
                  return;
                }
                try {
                  final res = await OrdersRepository.instance.validatePromoCode(
                    code: code,
                    total: CartStore.instance.subtotal,
                  );
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  setState(() {
                    _appliedPromo = res.code;
                    _promoDiscount = res.discount;
                  });
                  if (!mounted) return;
                  showAuthSnackBar(
                    context,
                    'Coupon ${res.code} applied (-₹${res.discount.toStringAsFixed(0)})',
                    isError: false,
                  );
                } on ApiException catch (e) {
                  if (!ctx.mounted) return;
                  showAuthSnackBar(ctx, e.message);
                }
              },
            ),
          ],
        ),
      ),
      ),
    );
  }

  Future<void> _proceedToPayment(double grandTotal) async {
    final addr = _selectedAddress;
    if (addr == null ||
        (addr['name']?.toString().trim().isEmpty ?? true) ||
        (addr['pincode']?.toString().trim().length != 6)) {
      await _openAddressEditor();
      return;
    }

    if (CartStore.instance.items.isEmpty) return;

    final onlineGrandTotal = (CartStore.instance.subtotal +
            _onlineDeliveryBase -
            _promoDiscount)
        .clamp(0.0, 9e9);
    ({double online, double? cod, double? partialCod})? preShipping;
    if (_couriers.isNotEmpty) {
      final match = _couriers.where((c) => c.mode == _selectedCourierMode);
      final chosen = match.isNotEmpty ? match.first : _couriers.first;
      preShipping = (
        online: chosen.onlineCharge,
        cod: chosen.codCharge,
        partialCod: chosen.partialCodCharge,
      );
    }
    final orderId = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => PaymentScreen(
          address: addr,
          grandTotal: onlineGrandTotal,
          promoCode: _appliedPromo,
          courier: _selectedCourierMode,
          initialPaymentMethod: _selectedMethod,
          initialFlags: _metaLoaded
              ? (
                  online: _onlineAllowed,
                  cod: _codAllowed,
                  partial: _partialAllowed,
                  partialIds: _partialIds,
                )
              : null,
          initialSettings: _metaLoaded
              ? (
                  partialPercent: _partialPercent,
                  partialCodCharge: _partialCodCharge,
                  codCharge: _codCharge,
                )
              : null,
          initialShipping: preShipping,
        ),
      ),
    );
    if (orderId != null && orderId > 0 && mounted) {
      Navigator.of(context).pop(orderId);
    }
  }

  bool get _hasValidAddress {
    final a = _selectedAddress;
    if (a == null) return false;
    return (a['name']?.toString().trim().isNotEmpty ?? false) &&
        (a['address']?.toString().trim().isNotEmpty ?? false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: ListenableBuilder(
          listenable: CartStore.instance,
          builder: (context, _) {
            final items = CartStore.instance.items;
            final subtotal = CartStore.instance.subtotal;
            final grandTotal =
                (subtotal + _deliveryCharge - _promoDiscount).clamp(0.0, 9e9);
            final addr = _selectedAddress;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                  child: Row(
                    children: const [
                      AuthBackButton(),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                    child: Column(
                      children: [
                        DashedBorderCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_outlined,
                                    size: 18,
                                    color: AppColors.textPrimary,
                                  ),
                                  const SizedBox(width: 6),
                                  const Expanded(
                                    child: Text(
                                      'Deliver to This Address',
                                      style: TextStyle(
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: _openAddressEditor,
                                    child: Row(
                                      children: const [
                                        Icon(
                                          Icons.edit_outlined,
                                          size: 16,
                                          color: AppColors.textPrimary,
                                        ),
                                        SizedBox(width: 4),
                                        Text(
                                          'Edit',
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                            decoration:
                                                TextDecoration.underline,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              if (_hasValidAddress) ...[
                                Text(
                                  addr!['name']?.toString() ?? '',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${addr['address'] ?? ''}\n${addr['city'] ?? ''}, ${addr['state'] ?? ''} - ${addr['pincode'] ?? ''}',
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    height: 1.45,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                if ((addr['mobile']?.toString() ?? '')
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    addr['mobile'].toString(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 12.5,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ] else ...[
                                const Text(
                                  'No delivery address added yet.',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: _openAddressEditor,
                                  icon: const Icon(
                                    Icons.add_location_alt_outlined,
                                    size: 18,
                                    color: AppColors.splashOrange,
                                  ),
                                  label: const Text(
                                    'Add Delivery Address',
                                    style: TextStyle(
                                      color: AppColors.splashOrange,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    side: const BorderSide(
                                      color: AppColors.splashOrange,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        CheckoutItemsCard(items: items),
                        const SizedBox(height: 14),
                        CouponGradientBanner(
                          appliedCode: _appliedPromo,
                          onTap: _openPromoDialog,
                        ),
                        const SizedBox(height: 14),
                        DashedBorderCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Order Summary',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              _summaryRow(
                                'Price After Discount',
                                '₹${subtotal.toStringAsFixed(0)}',
                              ),
                              _summaryRow(
                                'Delivery Charges',
                                !_hasValidAddressAndPhone
                                    ? 'Add address & phone'
                                    : _shippingLoading
                                        ? 'Calculating...'
                                        : (_shippingError?.isNotEmpty ?? false)
                                            ? 'Not deliverable'
                                            : (_activeDeliveryCharge <= 0
                                                ? 'FREE'
                                                : '₹${_activeDeliveryCharge.toStringAsFixed(0)}'),
                                valueColor: (_hasValidAddressAndPhone &&
                                        !_shippingLoading &&
                                        (_shippingError?.isNotEmpty ?? false))
                                    ? AppColors.forgotRed
                                    : null,
                              ),
                              if (_promoDiscount > 0)
                                _summaryRow(
                                  'Coupon Discount',
                                  '-₹${_promoDiscount.toStringAsFixed(0)}',
                                ),
                              if (_activeCodHandlingCharge > 0)
                                _summaryRow(
                                  'COD Handling Charge',
                                  '₹${_activeCodHandlingCharge.toStringAsFixed(0)}',
                                ),
                              const DashedDivider(verticalPadding: 10),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Total Payable',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  Text(
                                    '₹${((subtotal + _activeDeliveryCharge - _promoDiscount + _activeCodHandlingCharge).clamp(0.0, 9e9)).toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF16A34A),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (_hasValidAddressAndPhone &&
                            (_shippingLoading ||
                                _couriers.isNotEmpty ||
                                (_shippingError?.isNotEmpty ?? false))) ...[
                          const SizedBox(height: 14),
                          CourierSelectorCard(
                            couriers: _couriers,
                            selectedMode: _selectedCourierMode,
                            paymentMethod: _selectedMethod,
                            loading: _shippingLoading,
                            error: _shippingError,
                            onSelect: (c) {
                              setState(() {
                                _selectedCourierMode = c.mode;
                                _deliveryCharge = c.onlineCharge;
                              });
                            },
                          ),
                        ],
                        const SizedBox(height: 14),
                        DashedBorderCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Select Payment Method',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              if (_onlineAllowed)
                                _methodRadioRow(
                                  id: 'online',
                                  label: 'Full Online Payment',
                                ),
                              if (_partialAllowed)
                                _methodRadioRow(
                                  id: 'partial_cod',
                                  label:
                                      '$_partialPercent% Advance + Balance COD',
                                ),
                              if (_codAllowed)
                                _methodRadioRow(
                                  id: 'cod',
                                  label: 'Full Cash on Delivery',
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
                        child: Text(
                          'Total : ₹${((subtotal + _activeDeliveryCharge - _promoDiscount + _activeCodHandlingCharge).clamp(0.0, 9e9)).toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Builder(
                          builder: (_) {
                            final blocked = _shippingLoading ||
                                (_hasValidAddressAndPhone &&
                                    (_shippingError?.isNotEmpty ?? false));
                            return GestureDetector(
                              onTap: blocked
                                  ? null
                                  : () => _proceedToPayment(grandTotal),
                              child: Container(
                                height: 48,
                                decoration: BoxDecoration(
                                  gradient: blocked
                                      ? null
                                      : AppColors.splashButtonGradient,
                                  color:
                                      blocked ? const Color(0xFFD1D5DB) : null,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  _shippingLoading
                                      ? 'Checking...'
                                      : 'Proceed to Pay',
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w700,
                                    color: blocked
                                        ? const Color(0xFF6B7280)
                                        : AppColors.white,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _methodRadioRow({required String id, required String label}) {
    final selected = _selectedMethod == id;
    return InkWell(
      onTap: () => setState(() => _selectedMethod = id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 19,
              color: selected ? AppColors.splashOrange : AppColors.textHint,
            ),
            const SizedBox(width: 10),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: valueColor ?? AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
