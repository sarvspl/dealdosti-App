import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../profile/data/profile_repository.dart';
import '../../data/cart_repository.dart';
import '../../data/orders_repository.dart';
import '../widgets/checkout_widgets.dart';
import 'checkout_confirm_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _promoCtrl = TextEditingController();

  List<Map<String, dynamic>> _addresses = const [];
  Map<String, dynamic>? _selectedAddress;
  double _deliveryCharge = 0;
  String? _selectedCourierMode;
  String? _appliedPromo;
  double _promoDiscount = 0;
  bool _fetchingLocation = false;

  @override
  void initState() {
    super.initState();
    _initData();
  }

  @override
  void dispose() {
    _promoCtrl.dispose();
    super.dispose();
  }

  Future<void> _initData() async {
    try {
      final addrs = await ProfileRepository.instance.fetchAddresses();
      if (!mounted) return;
      Map<String, dynamic>? def;
      if (addrs.isNotEmpty) {
        def = addrs.firstWhere(
          (a) => a['is_default'] == 1 || a['is_default'] == true,
          orElse: () => addrs.first,
        );
      }
      setState(() {
        _addresses = addrs;
        _selectedAddress = def;
      });
      await _refreshShippingQuote();
    } catch (_) {}
  }

  Future<void> _fetchLiveLocation() async {
    if (_fetchingLocation) return;
    setState(() => _fetchingLocation = true);
    try {
      final details = await fetchLiveLocationDetails(context);
      if (!mounted || details == null) return;
      final prev = _selectedAddress ?? const <String, dynamic>{};
      setState(() {
        _selectedAddress = {
          ...prev,
          if ((details['city'] ?? '').isNotEmpty) 'city': details['city'],
          if ((details['state'] ?? '').isNotEmpty) 'state': details['state'],
          if ((details['pincode'] ?? '').isNotEmpty)
            'pincode': details['pincode'],
        };
      });
      await _refreshShippingQuote();
    } finally {
      if (mounted) setState(() => _fetchingLocation = false);
    }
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
          _selectedCourierMode = null;
        });
      }
      return;
    }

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
      _deliveryCharge = quote.deliveryCharge;
      _selectedCourierMode = quote.selectedCourierMode ??
          (quote.couriers.isNotEmpty ? quote.couriers.first.mode : null);
    });
  }

  Future<void> _openAddressEditor() async {
    final picked = await showDeliveryAddressSheet(
      context: context,
      title: 'Add New Address',
      initialAddress: _selectedAddress,
      savedAddresses: _addresses,
      typeOptions: const ['Home', 'Office', 'Other'],
    );

    if (picked != null && mounted) {
      setState(() {
        _selectedAddress = picked;
        _selectedCourierMode = null;
      });
      _refreshShippingQuote();
      ProfileRepository.instance.fetchAddresses().then((list) {
        if (mounted) setState(() => _addresses = list);
      }).catchError((_) {});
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

  Future<void> _goToConfirmPage() async {
    final items = CartStore.instance.items;
    if (items.isEmpty) return;

    final orderId = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) => CheckoutConfirmScreen(
          initialAddress: _selectedAddress,
          savedAddresses: _addresses,
          initialDeliveryCharge: _deliveryCharge,
          initialCourierMode: _selectedCourierMode,
          initialPromoCode: _appliedPromo,
          initialPromoDiscount: _promoDiscount,
        ),
      ),
    );

    if (orderId != null && orderId > 0 && mounted) {
      Navigator.of(context).pop(orderId);
    }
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
            final totalMrp = items.fold(
              0.0,
              (sum, e) => sum + ((e.price > 0 ? e.price : e.effectivePrice) * e.qty),
            );
            final subtotal = CartStore.instance.subtotal;
            final grandTotal = (subtotal - _promoDiscount).clamp(0.0, 9e9);
            final totalCount = CartStore.instance.totalCount;
            final addr = _selectedAddress;
            final hasAddr = addr != null &&
                (addr['city']?.toString().trim().isNotEmpty ?? false);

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
                        Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onTap:
                                    _fetchingLocation ? null : _fetchLiveLocation,
                                child: Row(
                                  children: [
                                    Container(
                                      width: 40,
                                      height: 40,
                                      decoration: const BoxDecoration(
                                        color: AppColors.splashCream,
                                        shape: BoxShape.circle,
                                      ),
                                      child: _fetchingLocation
                                          ? const Padding(
                                              padding: EdgeInsets.all(10),
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: AppColors.splashOrange,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.location_on,
                                              color: AppColors.splashOrange,
                                              size: 20,
                                            ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const Text(
                                            'Current Location',
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          Text(
                                            _fetchingLocation
                                                ? 'Fetching live location...'
                                                : (hasAddr
                                                    ? '${addr['city']}${(addr['pincode']?.toString().isNotEmpty ?? false) ? ', ${addr['pincode']}' : ''}'
                                                    : 'Select delivery location'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              onPressed: _openAddressEditor,
                              style: OutlinedButton.styleFrom(
                                side: const BorderSide(
                                  color: AppColors.textPrimary,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text(
                                'Change',
                                style: TextStyle(
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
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
                                    Text(
                                      'Price Summary ( $totalCount ${totalCount == 1 ? 'item' : 'items'} )',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    _priceRow(
                                      'Total MRP',
                                      '₹${totalMrp.toStringAsFixed(0)}',
                                    ),
                                    _priceRow(
                                      'Subtotal',
                                      '₹${subtotal.toStringAsFixed(0)}',
                                      valueColor: const Color(0xFF16A34A),
                                    ),
                                    if (_promoDiscount > 0)
                                      _priceRow(
                                        (_appliedPromo?.isNotEmpty ?? false)
                                            ? 'Applied Coupon ($_appliedPromo)'
                                            : 'Applied Coupon',
                                        '-₹${_promoDiscount.toStringAsFixed(0)}',
                                        valueColor: const Color(0xFF16A34A),
                                      ),
                                    const DashedDivider(verticalPadding: 10),
                                    _priceRow(
                                      'Total',
                                      '₹${grandTotal.toStringAsFixed(0)}',
                                      bold: true,
                                      valueColor: const Color(0xFF16A34A),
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
                          'Total : ₹${grandTotal.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      Expanded(
                        child: GestureDetector(
                          onTap: _goToConfirmPage,
                          child: Container(
                            height: 48,
                            decoration: BoxDecoration(
                              gradient: AppColors.splashButtonGradient,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'Check Out Now',
                              style: TextStyle(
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
            );
          },
        ),
      ),
    );
  }

  Widget _priceRow(
    String label,
    String value, {
    bool bold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
              color: bold ? AppColors.textPrimary : AppColors.textSecondary,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: bold ? 15.5 : 13.5,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: valueColor ?? AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
