import 'package:flutter/material.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cached_img.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../cart/data/orders_repository.dart';

enum MyOrdersTab { all, processing, shipped, delivered, cancelled }

class MyOrdersScreen extends StatefulWidget {
  const MyOrdersScreen({super.key});

  @override
  State<MyOrdersScreen> createState() => _MyOrdersScreenState();
}

class _MyOrdersScreenState extends State<MyOrdersScreen> {
  MyOrdersTab _activeTab = MyOrdersTab.all;
  List<OrderSummary> _orders = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() => _loading = true);
    try {
      final rows = await OrdersRepository.instance.fetchOrders();
      if (!mounted) return;
      setState(() {
        _orders = rows;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAuthSnackBar(context, e.message);
    }
  }

  List<OrderSummary> get _filtered {
    switch (_activeTab) {
      case MyOrdersTab.all:
        return _orders;
      case MyOrdersTab.processing:
        return _orders
            .where((o) =>
                o.status == 'awaiting' ||
                o.status == 'received' ||
                o.status == 'processed')
            .toList();
      case MyOrdersTab.shipped:
        return _orders
            .where((o) =>
                o.status == 'shipped' || o.status == 'out_for_delivery')
            .toList();
      case MyOrdersTab.delivered:
        return _orders.where((o) => o.isDelivered).toList();
      case MyOrdersTab.cancelled:
        return _orders.where((o) => o.isCanceled).toList();
    }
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
          final shipments = snap.data ?? const [];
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
                  else if (shipments.isEmpty)
                    const Text(
                      'Shipment tracking will appear once your order is dispatched.',
                      style: TextStyle(color: AppColors.textSecondary),
                    )
                  else
                    ...shipments.map(
                      (s) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.local_shipping_outlined,
                          color: AppColors.splashOrange,
                        ),
                        title: Text(
                          s['courier_agency']?.toString() ?? 'DealDosti Courier',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          'AWB: ${s['tracking_id'] ?? 'Pending'}',
                        ),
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
          final detail = snap.data ?? {};
          final items = (detail['items'] as List? ?? const [])
              .whereType<Map<String, dynamic>>()
              .toList();
          final canCancel = order.isOngoing &&
              order.status != 'shipped' &&
              order.status != 'out_for_delivery';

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
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: AppColors.splashOrange,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Placed on ${order.formattedDate} • ${order.paymentMethodLabel}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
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
                            _loadOrders();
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
    final list = _filtered;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
              child: Row(
                children: const [
                  AuthBackButton(),
                  SizedBox(width: 12),
                  Text(
                    'My Orders',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              decoration: const BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Color(0xFFE5E7EB), width: 1),
                ),
              ),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    _tabItem('All Orders', MyOrdersTab.all),
                    _tabItem('Processing', MyOrdersTab.processing),
                    _tabItem('Shipped', MyOrdersTab.shipped),
                    _tabItem('Delivered', MyOrdersTab.delivered),
                    _tabItem('Cancelled', MyOrdersTab.cancelled),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.splashOrange,
                      ),
                    )
                  : list.isEmpty
                      ? RefreshIndicator(
                          color: AppColors.splashOrange,
                          onRefresh: _loadOrders,
                          child: ListView(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            children: [
                              const SizedBox(height: 110),
                              Center(
                                child: Container(
                                  width: 64,
                                  height: 64,
                                  decoration: const BoxDecoration(
                                    color: AppColors.splashCream,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.shopping_bag_outlined,
                                    color: AppColors.splashOrange,
                                    size: 30,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'No orders yet',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'When you place an order, it will show up here.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Center(
                                child: GestureDetector(
                                  onTap: () => Navigator.of(context).pop(),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.splashOrange,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Text(
                                      'Start Shopping',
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
                        )
                      : RefreshIndicator(
                          color: AppColors.splashOrange,
                          onRefresh: _loadOrders,
                          child: ListView.separated(
                            padding: const EdgeInsets.all(16),
                            itemCount: list.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 14),
                            itemBuilder: (_, idx) {
                              final o = list[idx];
                              final thumb = o.thumbnails.isNotEmpty
                                  ? ApiConfig.resolveImageUrl(o.thumbnails.first)
                                  : '';
                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: const Color(0xFFE5E7EB),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          'Order #${o.id}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14.5,
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: o.isCanceled
                                                ? const Color(0xFFFEF2F2)
                                                : o.isDelivered
                                                    ? const Color(0xFFF0FDF4)
                                                    : AppColors.splashCream,
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                          child: Text(
                                            o.statusLabel,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: o.isCanceled
                                                  ? AppColors.forgotRed
                                                  : o.isDelivered
                                                      ? const Color(0xFF16A34A)
                                                      : AppColors.splashOrange,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          child: SizedBox(
                                            width: 60,
                                            height: 60,
                                            child: CachedImg(
                                              url: thumb,
                                              memCacheWidth: 160,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                '${o.itemsCount} ${o.itemsCount == 1 ? 'item' : 'items'} • ${o.paymentMethodLabel}',
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                'Placed on ${o.formattedDate}',
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Total : ₹${o.finalTotal.toStringAsFixed(0)}',
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: OutlinedButton(
                                            onPressed: () => _openTracking(o),
                                            style: OutlinedButton.styleFrom(
                                              shape: const StadiumBorder(),
                                              side: const BorderSide(
                                                color: Color(0xFFD5D5D5),
                                              ),
                                            ),
                                            child: const Text(
                                              'Track',
                                              style: TextStyle(
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: ElevatedButton(
                                            onPressed: () => _openDetails(o),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppColors.splashOrange,
                                              foregroundColor: AppColors.white,
                                              elevation: 0,
                                              shape: const StadiumBorder(),
                                            ),
                                            child: const Text('Details'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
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

  Widget _tabItem(String label, MyOrdersTab tab) {
    final selected = _activeTab == tab;
    return GestureDetector(
      onTap: () => setState(() => _activeTab = tab),
      child: Container(
        margin: const EdgeInsets.only(right: 22),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? AppColors.splashOrange : Colors.transparent,
              width: 2.2,
            ),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? AppColors.splashOrange : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}
