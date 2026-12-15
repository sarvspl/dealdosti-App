import 'package:flutter/material.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cached_img.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../home/data/home_models.dart';
import '../../../home/presentation/screens/main_shell_screen.dart';
import '../../../product/presentation/screens/product_detail_screen.dart';
import '../../data/cart_repository.dart';
import '../../data/orders_repository.dart';
import 'checkout_screen.dart';

enum CartTabFilter { ongoing, canceled, delivered, bag }

class CartOrdersScreen extends StatefulWidget {
  final CartTabFilter? initialTab;
  final bool embeddedInShell;
  final ValueChanged<int>? onTabSelected;

  const CartOrdersScreen({
    super.key,
    this.initialTab,
    this.embeddedInShell = false,
    this.onTabSelected,
  });

  @override
  State<CartOrdersScreen> createState() => _CartOrdersScreenState();
}

class _CartOrdersScreenState extends State<CartOrdersScreen> {
  late CartTabFilter _activeTab;
  List<OrderSummary> _orders = const [];
  bool _isLoading = true;
  String _sortBy = 'default'; // 'default', 'price_asc', 'price_desc'
  String _paymentFilter = 'all'; // 'all', 'cod', 'online'

  bool get _hasActiveFilter =>
      _sortBy != 'default' || _paymentFilter != 'all';

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab ?? CartTabFilter.bag;
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait([
        OrdersRepository.instance.fetchOrders(),
        CartStore.instance.load(),
      ]);
      if (!mounted) return;
      setState(() {
        _orders = results[0] as List<OrderSummary>;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAuthSnackBar(context, e.message);
    }
  }

  Future<void> _openCheckout() async {
    final items = CartStore.instance.items;
    if (items.isEmpty) return;

    final orderId = await Navigator.of(context).push<int>(
      MaterialPageRoute(builder: (_) => const CheckoutScreen()),
    );

    if (orderId != null && orderId > 0 && mounted) {
      setState(() => _activeTab = CartTabFilter.ongoing);
      await _loadData();
      if (!mounted) return;
      showAuthSnackBar(
        context,
        'Order #$orderId placed successfully!',
        isError: false,
      );
    }
  }

  List<OrderSummary> get _filteredOrders {
    Iterable<OrderSummary> list;
    switch (_activeTab) {
      case CartTabFilter.ongoing:
        list = _orders.where((o) => o.isOngoing);
      case CartTabFilter.canceled:
        list = _orders.where((o) => o.isCanceled);
      case CartTabFilter.delivered:
        list = _orders.where((o) => o.isDelivered);
      case CartTabFilter.bag:
        return const [];
    }
    if (_paymentFilter == 'cod') {
      list = list.where((o) => o.paymentMethod.toLowerCase().contains('cod'));
    } else if (_paymentFilter == 'online') {
      list = list.where((o) => !o.paymentMethod.toLowerCase().contains('cod'));
    }
    final res = list.toList();
    if (_sortBy == 'price_asc') {
      res.sort((a, b) => a.finalTotal.compareTo(b.finalTotal));
    } else if (_sortBy == 'price_desc') {
      res.sort((a, b) => b.finalTotal.compareTo(a.finalTotal));
    }
    return res;
  }

  List<CartItem> get _sortedBagItems {
    final items = List<CartItem>.from(CartStore.instance.items);
    if (_sortBy == 'price_asc') {
      items.sort(
        (a, b) => (a.effectivePrice * a.qty).compareTo(b.effectivePrice * b.qty),
      );
    } else if (_sortBy == 'price_desc') {
      items.sort(
        (a, b) => (b.effectivePrice * b.qty).compareTo(a.effectivePrice * a.qty),
      );
    }
    return items;
  }

  Future<void> _openFilterSheet() async {
    var tempTab = _activeTab;
    var tempSort = _sortBy;
    var tempPayment = _paymentFilter;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          Widget chip({
            required String label,
            required bool selected,
            required VoidCallback onTap,
          }) {
            return GestureDetector(
              onTap: onTap,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? AppColors.splashCream : AppColors.inputFill,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: selected
                        ? AppColors.splashOrange
                        : const Color(0xFFE5E7EB),
                  ),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected
                        ? AppColors.splashOrange
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            );
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Filter & Sort',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setSheetState(() {
                            tempTab = CartTabFilter.bag;
                            tempSort = 'default';
                            tempPayment = 'all';
                          });
                        },
                        child: const Text(
                          'Reset',
                          style: TextStyle(
                            color: AppColors.splashOrange,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Section',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      chip(
                        label: 'Bag',
                        selected: tempTab == CartTabFilter.bag,
                        onTap: () =>
                            setSheetState(() => tempTab = CartTabFilter.bag),
                      ),
                      chip(
                        label: 'On Going',
                        selected: tempTab == CartTabFilter.ongoing,
                        onTap: () =>
                            setSheetState(() => tempTab = CartTabFilter.ongoing),
                      ),
                      chip(
                        label: 'Canceled',
                        selected: tempTab == CartTabFilter.canceled,
                        onTap: () => setSheetState(
                          () => tempTab = CartTabFilter.canceled,
                        ),
                      ),
                      chip(
                        label: 'Delivered',
                        selected: tempTab == CartTabFilter.delivered,
                        onTap: () => setSheetState(
                          () => tempTab = CartTabFilter.delivered,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Sort By',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      chip(
                        label: 'Newest',
                        selected: tempSort == 'default',
                        onTap: () =>
                            setSheetState(() => tempSort = 'default'),
                      ),
                      chip(
                        label: 'Price: Low to High',
                        selected: tempSort == 'price_asc',
                        onTap: () =>
                            setSheetState(() => tempSort = 'price_asc'),
                      ),
                      chip(
                        label: 'Price: High to Low',
                        selected: tempSort == 'price_desc',
                        onTap: () =>
                            setSheetState(() => tempSort = 'price_desc'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Payment Method (Orders)',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      chip(
                        label: 'All',
                        selected: tempPayment == 'all',
                        onTap: () =>
                            setSheetState(() => tempPayment = 'all'),
                      ),
                      chip(
                        label: 'Cash on Delivery',
                        selected: tempPayment == 'cod',
                        onTap: () =>
                            setSheetState(() => tempPayment = 'cod'),
                      ),
                      chip(
                        label: 'Online',
                        selected: tempPayment == 'online',
                        onTap: () =>
                            setSheetState(() => tempPayment = 'online'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  AuthPrimaryButton(
                    label: 'Apply Filters',
                    onPressed: () {
                      Navigator.pop(ctx);
                      setState(() {
                        _activeTab = tempTab;
                        _sortBy = tempSort;
                        _paymentFilter = tempPayment;
                      });
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openTracking(OrderSummary order) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FutureBuilder<List<Map<String, dynamic>>>(
        future: OrdersRepository.instance.fetchOrderTracking(order.id),
        builder: (ctx, snap) {
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Track Order #${order.id}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Current Status: ${order.statusLabel}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.splashOrange,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (snap.connectionState == ConnectionState.waiting)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(
                          color: AppColors.splashOrange,
                        ),
                      ),
                    )
                  else if (snap.data == null || snap.data!.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'Shipment tracking will appear here once the seller dispatches your order.',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 320),
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: snap.data!.length,
                        itemBuilder: (_, idx) {
                          final sh = snap.data![idx];
                          final awb = sh['awb']?.toString() ??
                              sh['tracking_number']?.toString() ??
                              '';
                          final courier =
                              sh['courier_name']?.toString() ?? 'Courier';
                          final status =
                              sh['current_status']?.toString() ?? order.statusLabel;
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const CircleAvatar(
                              backgroundColor: AppColors.splashCream,
                              child: Icon(
                                Icons.local_shipping_outlined,
                                color: AppColors.splashOrange,
                              ),
                            ),
                            title: Text('$courier — $status'),
                            subtitle: awb.isNotEmpty ? Text('AWB: $awb') : null,
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openDetails(OrderSummary order) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => FutureBuilder<Map<String, dynamic>>(
        future: OrdersRepository.instance.fetchOrderDetail(order.id),
        builder: (ctx, snap) {
          final detail = snap.data;
          final items =
              (detail?['items'] as List? ?? const []).whereType<Map<String, dynamic>>().toList();
          final address = detail?['address']?.toString() ?? '';
          final canCancel = order.status == 'awaiting' ||
              order.status == 'received' ||
              order.status == 'processed';

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Order #${order.id}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '₹${order.finalTotal.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.splashOrange,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Placed on ${order.formattedDate} • ${order.paymentMethodLabel}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (address.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Delivery: $address',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ],
                  const SizedBox(height: 14),
                  if (snap.connectionState == ConnectionState.waiting)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(
                          color: AppColors.splashOrange,
                        ),
                      ),
                    )
                  else if (items.isNotEmpty)
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const Divider(height: 14),
                        itemBuilder: (_, idx) {
                          final it = items[idx];
                          final img = ApiConfig.resolveImageUrl(
                            it['product_image']?.toString(),
                          );
                          return Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 50,
                                  height: 50,
                                  child: CachedImg(url: img, memCacheWidth: 160),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      it['product_name']?.toString() ?? 'Item',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                      ),
                                    ),
                                    Text(
                                      'Qty: ${it['quantity'] ?? 1} • ₹${it['sub_total'] ?? it['price'] ?? ''}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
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
                  if (canCancel) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: OutlinedButton(
                        onPressed: () async {
                          try {
                            await OrdersRepository.instance.cancelOrder(order.id);
                            if (!ctx.mounted) return;
                            Navigator.pop(ctx);
                            _loadData();
                            if (!mounted) return;
                            showAuthSnackBar(
                              context,
                              'Order #${order.id} cancelled.',
                              isError: false,
                            );
                          } on ApiException catch (e) {
                            if (!mounted) return;
                            showAuthSnackBar(context, e.message);
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.forgotRed,
                          side: const BorderSide(color: AppColors.forgotRed),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Cancel Order'),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orders = _filteredOrders;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Row(
                    children: [
                      if (!widget.embeddedInShell) ...[
                        const AuthBackButton(),
                        const SizedBox(width: 14),
                      ],
                      const Text(
                        'Cart',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: 42,
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    children: [
                      GestureDetector(
                        onTap: _openFilterSheet,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppColors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _hasActiveFilter
                                      ? AppColors.splashOrange
                                      : const Color(0xFFD5D5D5),
                                ),
                              ),
                              child: const Icon(
                                Icons.tune_rounded,
                                size: 20,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (_hasActiveFilter)
                              Positioned(
                                top: -2,
                                right: -2,
                                child: Container(
                                  width: 9,
                                  height: 9,
                                  decoration: const BoxDecoration(
                                    color: AppColors.splashOrange,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      ListenableBuilder(
                        listenable: CartStore.instance,
                        builder: (context, _) => _statusTab(
                          label: 'Bag (${CartStore.instance.totalCount})',
                          dotColor: AppColors.splashOrange,
                          selected: _activeTab == CartTabFilter.bag,
                          onTap: () =>
                              setState(() => _activeTab = CartTabFilter.bag),
                        ),
                      ),
                      const SizedBox(width: 10),
                      _statusTab(
                        label: 'On Going',
                        dotColor: const Color(0xFF34A853),
                        selected: _activeTab == CartTabFilter.ongoing,
                        onTap: () =>
                            setState(() => _activeTab = CartTabFilter.ongoing),
                      ),
                      const SizedBox(width: 10),
                      _statusTab(
                        label: 'Canceled',
                        dotColor: AppColors.forgotRed,
                        selected: _activeTab == CartTabFilter.canceled,
                        onTap: () =>
                            setState(() => _activeTab = CartTabFilter.canceled),
                      ),
                      const SizedBox(width: 10),
                      _statusTab(
                        label: 'Delivered',
                        dotColor: const Color(0xFF9E9E9E),
                        selected: _activeTab == CartTabFilter.delivered,
                        onTap: () =>
                            setState(() => _activeTab = CartTabFilter.delivered),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: _activeTab == CartTabFilter.bag
                      ? _buildActiveBagList()
                      : _activeTab == CartTabFilter.ongoing
                          ? _buildOngoingTab(orders)
                          : _isLoading
                              ? const Center(
                                  child: CircularProgressIndicator(
                                    color: AppColors.splashOrange,
                                  ),
                                )
                              : orders.isEmpty
                                  ? RefreshIndicator(
                                      color: AppColors.splashOrange,
                                      onRefresh: _loadData,
                                      child: ListView(
                                        padding: const EdgeInsets.all(32),
                                        children: [
                                          const SizedBox(height: 60),
                                          const Icon(
                                            Icons.receipt_long_outlined,
                                            size: 52,
                                            color: AppColors.textHint,
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            'No ${_activeTab.name} orders found.',
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : RefreshIndicator(
                                      color: AppColors.splashOrange,
                                      onRefresh: _loadData,
                                      child: ListView.separated(
                                        padding: const EdgeInsets.fromLTRB(
                                          16,
                                          4,
                                          16,
                                          110,
                                        ),
                                        itemCount: orders.length,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(height: 16),
                                        itemBuilder: (context, idx) {
                                          final order = orders[idx];
                                          return _OrderCard(
                                            order: order,
                                            onTrack: () => _openTracking(order),
                                            onDetails: () =>
                                                _openDetails(order),
                                          );
                                        },
                                      ),
                                    ),
                ),
              ],
            ),
            if (!widget.embeddedInShell)
              Positioned(
                left: 20,
                right: 20,
                bottom: 18,
                child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE5CC),
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _navCircle(
                        icon: Icons.home_outlined,
                        active: false,
                        onTap: () {
                          MainShellScreen.switchToTab(0);
                          Navigator.of(context).popUntil((r) => r.isFirst);
                        },
                      ),
                      _navCircle(
                        icon: Icons.grid_view_rounded,
                        active: false,
                        onTap: () {
                          MainShellScreen.switchToTab(1);
                          Navigator.of(context).popUntil((r) => r.isFirst);
                        },
                      ),
                      _navCircle(
                        icon: Icons.shopping_bag_outlined,
                        active: true,
                        onTap: () {},
                      ),
                      _navCircle(
                        icon: Icons.person_outline_rounded,
                        active: false,
                        onTap: () {
                          MainShellScreen.switchToTab(3);
                          Navigator.of(context).popUntil((r) => r.isFirst);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOngoingTab(List<OrderSummary> ongoingOrders) {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.splashOrange),
      );
    }
    if (ongoingOrders.isEmpty) {
      return RefreshIndicator(
        color: AppColors.splashOrange,
        onRefresh: _loadData,
        child: ListView(
          padding: const EdgeInsets.all(32),
          children: const [
            SizedBox(height: 60),
            Icon(
              Icons.receipt_long_outlined,
              size: 52,
              color: AppColors.textHint,
            ),
            SizedBox(height: 12),
            Text(
              'No ongoing orders found.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.splashOrange,
      onRefresh: _loadData,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
        itemCount: ongoingOrders.length,
        separatorBuilder: (_, _) => const SizedBox(height: 16),
        itemBuilder: (_, idx) {
          final order = ongoingOrders[idx];
          return _OrderCard(
            order: order,
            onTrack: () => _openTracking(order),
            onDetails: () => _openDetails(order),
          );
        },
      ),
    );
  }

  Widget _buildActiveBagList() {
    return ListenableBuilder(
      listenable: CartStore.instance,
      builder: (context, _) {
        final items = _sortedBagItems;
        if (items.isEmpty) {
          return const Center(
            child: Text(
              'Your bag is empty.',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          );
        }
        return Column(
          children: [
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (_, idx) => _buildBagItemCard(items[idx]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              child: GestureDetector(
                onTap: _openCheckout,
                child: Container(
                  width: double.infinity,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: AppColors.splashButtonGradient,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'Proceed to Buy (₹${CartStore.instance.subtotal.toStringAsFixed(0)})',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.white,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBagItemCard(CartItem item) {
    final lineTotal = item.effectivePrice * item.qty;
    return Container(
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: AppColors.splashOrange,
                        width: 1.2,
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: const BoxDecoration(
                            color: AppColors.splashOrange,
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(12.5),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 7,
                                height: 7,
                                decoration: const BoxDecoration(
                                  color: Color(0xFF34A853),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Item #${item.productId}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'Unit Price : ₹${item.effectivePrice.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  Text(
                                    'Qty : ${item.qty.toString().padLeft(2, '0')}',
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      color: AppColors.textPrimary,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  GestureDetector(
                                    onTap: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => ProductDetailScreen(
                                            productId: item.productId,
                                            preview: ProductItem(
                                              id: item.productId,
                                              name: item.name,
                                              slug: '${item.productId}',
                                              image: item.image,
                                              price: item.price,
                                              specialPrice: item.specialPrice,
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(12),
                                      child: SizedBox(
                                        width: 96,
                                        height: 96,
                                        child: CachedImg(
                                          url: ApiConfig.resolveImageUrl(
                                            item.image,
                                          ),
                                          memCacheWidth: 240,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Row(
                                          children: [
                                            GestureDetector(
                                              onTap: () => CartStore.instance
                                                  .decrement(item.productId),
                                              child: const Icon(
                                                Icons.remove_circle_outline,
                                                size: 20,
                                              ),
                                            ),
                                            Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                              ),
                                              child: Text(
                                                '${item.qty}',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 14,
                                                ),
                                              ),
                                            ),
                                            GestureDetector(
                                              onTap: () => CartStore.instance
                                                  .increment(item.productId),
                                              child: const Icon(
                                                Icons.add_circle,
                                                color: AppColors.splashOrange,
                                                size: 20,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Item : ${item.qty.toString().padLeft(2, '0')}',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Total : ₹${lineTotal.toStringAsFixed(0)}',
                                          style: const TextStyle(
                                            fontSize: 17,
                                            fontWeight: FontWeight.w800,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: SizedBox(
                                      height: 44,
                                      child: OutlinedButton(
                                        onPressed: () =>
                                            CartStore.instance.updateQty(
                                          item.productId,
                                          0,
                                        ),
                                        style: OutlinedButton.styleFrom(
                                          side: const BorderSide(
                                            color: AppColors.textPrimary,
                                            width: 1,
                                          ),
                                          shape: const StadiumBorder(),
                                          foregroundColor:
                                              AppColors.textPrimary,
                                        ),
                                        child: const Text(
                                          'Remove',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: GestureDetector(
                                      onTap: _openCheckout,
                                      child: Container(
                                        height: 44,
                                        decoration: BoxDecoration(
                                          gradient:
                                              AppColors.splashButtonGradient,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        alignment: Alignment.center,
                                        child: const Text(
                                          'Buy Now',
                                          style: TextStyle(
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
  }

  Widget _statusTab({
    required String label,
    required Color dotColor,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? AppColors.splashCream : AppColors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.splashOrange : const Color(0xFFD5D5D5),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navCircle({
    required IconData icon,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          color: active ? AppColors.splashOrange : AppColors.white,
          shape: BoxShape.circle,
        ),
        child: Icon(
          icon,
          size: 22,
          color: active ? AppColors.white : AppColors.textPrimary,
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  final OrderSummary order;
  final VoidCallback onTrack;
  final VoidCallback onDetails;

  const _OrderCard({
    required this.order,
    required this.onTrack,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    final thumbUrl = order.thumbnails.isNotEmpty
        ? ApiConfig.resolveImageUrl(order.thumbnails.first)
        : '';
    final dotColor = order.isCanceled
        ? AppColors.forgotRed
        : order.isDelivered
            ? const Color(0xFF9E9E9E)
            : const Color(0xFF34A853);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.splashOrange, width: 1.2),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: const BoxDecoration(
              color: AppColors.splashOrange,
              borderRadius: BorderRadius.vertical(top: Radius.circular(12.5)),
            ),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Order Id #${order.id}',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Purchased on ${order.formattedDate}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Text(
                      order.paymentMethodLabel,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 96,
                        height: 96,
                        child: CachedImg(url: thumbUrl, memCacheWidth: 240),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Order #${order.id} — ${order.statusLabel}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Payment : ${order.paymentMethodLabel}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Item : ${order.itemsCount.toString().padLeft(2, '0')}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Total : ₹${order.finalTotal.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 44,
                        child: OutlinedButton(
                          onPressed: onTrack,
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(
                              color: AppColors.textPrimary,
                              width: 1,
                            ),
                            shape: const StadiumBorder(),
                            foregroundColor: AppColors.textPrimary,
                          ),
                          child: const Text(
                            'Track Order',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: onDetails,
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            gradient: AppColors.splashButtonGradient,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'Details',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
