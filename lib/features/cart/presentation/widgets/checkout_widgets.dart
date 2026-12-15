import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../../core/config/api_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/cached_img.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../home/data/home_repository.dart';
import '../../../home/presentation/widgets/location_permission_dialog.dart';
import '../../../product/presentation/screens/product_detail_screen.dart';
import '../../../profile/data/profile_repository.dart';
import '../../data/cart_repository.dart';
import '../../data/orders_repository.dart';

class DashedBorderCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color borderColor;

  const DashedBorderCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius = 14,
    this.borderColor = const Color(0xFFD0D5DD),
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRRectPainter(
        color: borderColor,
        radius: borderRadius,
      ),
      child: Container(
        width: double.infinity,
        padding: padding,
        child: child,
      ),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedRRectPainter({
    required this.color,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.15
      ..style = PaintingStyle.stroke;

    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);

    const dashWidth = 5.0;
    const dashSpace = 4.0;
    for (final metric in path.computeMetrics()) {
      double distance = 0;
      while (distance < metric.length) {
        final next = math.min(distance + dashWidth, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashWidth + dashSpace;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

class DashedDivider extends StatelessWidget {
  final double verticalPadding;
  final Color color;

  const DashedDivider({
    super.key,
    this.verticalPadding = 10,
    this.color = const Color(0xFFD0D5DD),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: verticalPadding),
      child: SizedBox(
        width: double.infinity,
        height: 1,
        child: CustomPaint(
          painter: _DashedLinePainter(color: color),
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  final Color color;

  const _DashedLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0;

    const dashWidth = 5.0;
    const dashSpace = 4.0;
    double x = 0;
    while (x < size.width) {
      final end = math.min(x + dashWidth, size.width);
      canvas.drawLine(Offset(x, 0), Offset(end, 0), paint);
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class CouponGradientBanner extends StatelessWidget {
  final String? appliedCode;
  final VoidCallback onTap;

  const CouponGradientBanner({
    super.key,
    required this.appliedCode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasCoupon = appliedCode != null && appliedCode!.trim().isNotEmpty;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [Color(0xFF480000), Color(0xFF8C0000)],
          ),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const _OctagonPercentBadge(),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                hasCoupon ? appliedCode! : 'Apply Coupon',
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ),
            Text(
              hasCoupon ? 'Coupon Applied' : 'Apply',
              style: const TextStyle(
                color: AppColors.white,
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OctagonPercentBadge extends StatelessWidget {
  const _OctagonPercentBadge();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 24,
      height: 24,
      child: CustomPaint(
        painter: _OctagonPainter(),
        child: const Center(
          child: Text(
            '%',
            style: TextStyle(
              color: Color(0xFF480000),
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              height: 1.0,
            ),
          ),
        ),
      ),
    );
  }
}

class _OctagonPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.white
      ..style = PaintingStyle.fill;

    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = size.width / 2;
    final path = Path();
    for (int i = 0; i < 8; i++) {
      final angle = (math.pi / 8) + (i * math.pi / 4);
      final x = cx + r * math.cos(angle);
      final y = cy + r * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class CheckoutItemsCard extends StatelessWidget {
  final List<CartItem> items;

  const CheckoutItemsCard({
    super.key,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return DashedBorderCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${items.length} items',
            style: const TextStyle(
              fontSize: 13.5,
              color: AppColors.textSecondary,
            ),
          ),
          const DashedDivider(verticalPadding: 10),
          ...List.generate(items.length, (idx) {
            final item = items[idx];
            final lineTotal = item.effectivePrice * item.qty;
            return Padding(
              padding: EdgeInsets.only(
                bottom: idx == items.length - 1 ? 0 : 14,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ProductDetailScreen(
                            productId: item.productId,
                          ),
                        ),
                      );
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 86,
                        height: 96,
                        child: CachedImg(
                          url: ApiConfig.resolveImageUrl(item.image),
                          memCacheWidth: 240,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Fulfilled by',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const Text(
                          'DealDosti',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.splashOrange,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Container(
                              height: 30,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: const Color(0xFFD5D5D5),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  GestureDetector(
                                    onTap: () => CartStore.instance
                                        .decrement(item.productId),
                                    child: const Icon(
                                      Icons.remove,
                                      size: 16,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: Text(
                                      item.qty.toString().padLeft(2, '0'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  GestureDetector(
                                    onTap: () => CartStore.instance
                                        .increment(item.productId),
                                    child: const Icon(
                                      Icons.add,
                                      size: 16,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            GestureDetector(
                              onTap: () => CartStore.instance.updateQty(
                                item.productId,
                                0,
                              ),
                              child: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.textSecondary,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Unit Price : ₹${item.effectivePrice.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          'Total : ₹${lineTotal.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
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

const List<String> kIndianStates = [
  'Andaman and Nicobar Islands',
  'Andhra Pradesh',
  'Arunachal Pradesh',
  'Assam',
  'Bihar',
  'Chandigarh',
  'Chhattisgarh',
  'Dadra and Nagar Haveli and Daman and Diu',
  'Delhi',
  'Goa',
  'Gujarat',
  'Haryana',
  'Himachal Pradesh',
  'Jammu and Kashmir',
  'Jharkhand',
  'Karnataka',
  'Kerala',
  'Ladakh',
  'Lakshadweep',
  'Madhya Pradesh',
  'Maharashtra',
  'Manipur',
  'Meghalaya',
  'Mizoram',
  'Nagaland',
  'Odisha',
  'Puducherry',
  'Punjab',
  'Rajasthan',
  'Sikkim',
  'Tamil Nadu',
  'Telangana',
  'Tripura',
  'Uttar Pradesh',
  'Uttarakhand',
  'West Bengal',
];

String? matchIndianState(String? raw) {
  final target = raw?.trim().toLowerCase() ?? '';
  if (target.isEmpty) return null;
  for (final s in kIndianStates) {
    if (s.toLowerCase() == target) return s;
  }
  for (final s in kIndianStates) {
    if (s.toLowerCase().contains(target) || target.contains(s.toLowerCase())) {
      return s;
    }
  }
  return raw?.trim();
}

Future<Map<String, String>?> fetchLiveLocationDetails(
  BuildContext context, {
  bool askPermissionDialog = true,
}) async {
  if (askPermissionDialog) {
    final choice = await LocationPermissionDialog.show(context);
    if (choice == null || choice == LocationChoice.deny) return null;
  }

  final serviceEnabled = await Geolocator.isLocationServiceEnabled();
  if (!serviceEnabled) {
    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (dCtx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Turn On GPS / Location',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
          content: const Text(
            'Please enable Location Services (GPS) on your device to automatically detect your city, state, and PIN code.',
            style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dCtx);
                await Geolocator.openLocationSettings();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.splashOrange,
                foregroundColor: AppColors.white,
                shape: const StadiumBorder(),
              ),
              child: const Text('Open GPS Settings'),
            ),
          ],
        ),
      );
    }
    return null;
  }

  var permission = await Geolocator.checkPermission();
  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }
  if (permission == LocationPermission.deniedForever) {
    if (context.mounted) {
      await showDialog<void>(
        context: context,
        builder: (dCtx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Location Permission Required',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
          content: const Text(
            'Location permission is permanently denied. Please enable it in App Settings to use Live Location.',
            style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dCtx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(dCtx);
                await Geolocator.openAppSettings();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.splashOrange,
                foregroundColor: AppColors.white,
                shape: const StadiumBorder(),
              ),
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
    }
    return null;
  }
  if (permission == LocationPermission.denied) {
    if (context.mounted) {
      showAuthSnackBar(context, 'Location permission denied.');
    }
    return null;
  }

  Position? pos;
  try {
    pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.medium,
        timeLimit: Duration(seconds: 12),
      ),
    );
  } catch (_) {
    pos = await Geolocator.getLastKnownPosition();
  }
  if (pos == null) {
    if (context.mounted) {
      showAuthSnackBar(
        context,
        'Unable to get GPS signal. Please move near a window or enter manually.',
      );
    }
    return null;
  }

  final details = await HomeRepository.instance.reverseGeocodeDetails(
    lat: pos.latitude,
    lon: pos.longitude,
  );
  if (details == null ||
      ((details['city'] ?? '').isEmpty &&
          (details['pincode'] ?? '').isEmpty &&
          (details['state'] ?? '').isEmpty)) {
    if (context.mounted) {
      showAuthSnackBar(context, 'Could not resolve city/PIN from GPS.');
    }
    return null;
  }
  return details;
}

Future<Map<String, dynamic>?> showDeliveryAddressSheet({
  required BuildContext context,
  required String title,
  Map<String, dynamic>? initialAddress,
  List<Map<String, dynamic>> savedAddresses = const [],
  List<String> typeOptions = const ['Home', 'Office', 'Other'],
  bool showEmailField = false,
  bool saveToServer = true,
}) {
  final addr = initialAddress;
  var editingId = (addr?['id'] as num?)?.toInt();
  final nameCtrl = TextEditingController(
    text: addr?['name']?.toString() ?? '',
  );
  final mobileCtrl = TextEditingController(
    text: addr?['mobile']?.toString() ?? '',
  );
  final emailCtrl = TextEditingController(
    text: addr?['email']?.toString() ?? '',
  );
  final pinCtrl = TextEditingController(
    text: addr?['pincode']?.toString() ?? '',
  );
  final landmarkCtrl = TextEditingController(
    text: addr?['landmark']?.toString() ?? '',
  );
  final lineCtrl = TextEditingController(
    text: addr?['address']?.toString() ?? '',
  );
  final cityCtrl = TextEditingController(
    text: addr?['city']?.toString() ?? '',
  );
  final instructionsCtrl = TextEditingController(
    text: addr?['delivery_instructions']?.toString() ?? '',
  );
  var selectedType = addr?['type']?.toString().trim().isNotEmpty == true
      ? addr!['type'].toString().trim()
      : typeOptions.first;
  if (!typeOptions.contains(selectedType)) {
    selectedType = typeOptions.first;
  }
  var selectedState = matchIndianState(addr?['state']?.toString());
  var isDefault = addr?['is_default'] == 1 ||
      addr?['is_default'] == true ||
      savedAddresses.isEmpty;
  var fetchingLive = false;
  var saving = false;
  String? liveError;
  final formKey = GlobalKey<FormState>();

  String? validateMobile(String? v) {
    final digits = (v ?? '').replaceAll(RegExp(r'\D'), '');
    final ten = digits.length > 10 && digits.startsWith('91')
        ? digits.substring(digits.length - 10)
        : digits;
    if (!RegExp(r'^[6-9]\d{9}$').hasMatch(ten)) {
      return 'Enter a valid 10-digit Indian mobile number';
    }
    return null;
  }

  return showModalBottomSheet<Map<String, dynamic>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final stateItems = List<String>.from(kIndianStates);
        if (selectedState != null &&
            selectedState!.isNotEmpty &&
            !stateItems.contains(selectedState)) {
          stateItems.insert(0, selectedState!);
        }

        return SafeArea(
          top: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              18,
              20,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: fetchingLive
                            ? null
                            : () async {
                                setSheetState(() {
                                  fetchingLive = true;
                                  liveError = null;
                                });
                                try {
                                  final details =
                                      await fetchLiveLocationDetails(
                                    ctx,
                                    askPermissionDialog: false,
                                  );
                                  if (details != null && ctx.mounted) {
                                    setSheetState(() {
                                      if ((details['city'] ?? '').isNotEmpty) {
                                        cityCtrl.text = details['city']!;
                                      }
                                      if ((details['pincode'] ?? '')
                                          .isNotEmpty) {
                                        pinCtrl.text = details['pincode']!;
                                      }
                                      final matchedState =
                                          matchIndianState(details['state']);
                                      if (matchedState != null &&
                                          matchedState.isNotEmpty) {
                                        selectedState = matchedState;
                                      }
                                      if ((lineCtrl.text.trim()).isEmpty &&
                                          (details['city'] ?? '').isNotEmpty) {
                                        lineCtrl.text = details['city']!;
                                      }
                                    });
                                  } else if (ctx.mounted) {
                                    setSheetState(() {
                                      liveError =
                                          'Please enable GPS & location permission to auto-fill.';
                                    });
                                  }
                                } finally {
                                  if (ctx.mounted) {
                                    setSheetState(() => fetchingLive = false);
                                  }
                                }
                              },
                        icon: fetchingLive
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.splashOrange,
                                ),
                              )
                            : const Icon(
                                Icons.my_location_rounded,
                                size: 17,
                                color: AppColors.splashOrange,
                              ),
                        label: Text(
                          fetchingLive ? 'Fetching...' : 'Live Location',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.splashOrange,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (liveError != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      liveError!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.forgotRed,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                  if (savedAddresses.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 74,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: savedAddresses.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (_, idx) {
                          final a = savedAddresses[idx];
                          final typeLabel =
                              a['type']?.toString().trim() ?? 'Home';
                          return GestureDetector(
                            onTap: () => Navigator.pop(ctx, a),
                            child: Container(
                              width: 220,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.splashCream,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: AppColors.splashOrange,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          a['name']?.toString() ?? '',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.splashOrange,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          typeLabel,
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.white,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${a['city'] ?? ''}, ${a['pincode'] ?? ''} • ${a['mobile'] ?? ''}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const AuthFieldLabel('Address Type'),
                  Wrap(
                    spacing: 8,
                    children: typeOptions.map((t) {
                      final active = selectedType == t;
                      return ChoiceChip(
                        label: Text(
                          t,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: active
                                ? AppColors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                        selected: active,
                        selectedColor: AppColors.splashOrange,
                        backgroundColor: AppColors.inputFill,
                        showCheckmark: false,
                        side: BorderSide(
                          color: active
                              ? AppColors.splashOrange
                              : const Color(0xFFE5E7EB),
                        ),
                        onSelected: (_) {
                          setSheetState(() {
                            selectedType = t;
                            final tLow = t.toLowerCase();
                            Map<String, dynamic>? match;
                            for (final a in savedAddresses) {
                              final aType =
                                  (a['type']?.toString().trim() ?? '')
                                      .toLowerCase();
                              if (aType == tLow ||
                                  ((tLow == 'work' || tLow == 'office') &&
                                      (aType == 'work' ||
                                          aType == 'office'))) {
                                match = a;
                                break;
                              }
                            }
                            if (match != null) {
                              editingId = (match['id'] as num?)?.toInt();
                              nameCtrl.text = match['name']?.toString() ?? '';
                              mobileCtrl.text =
                                  match['mobile']?.toString() ?? '';
                              emailCtrl.text = match['email']?.toString() ?? '';
                              pinCtrl.text = match['pincode']?.toString() ?? '';
                              landmarkCtrl.text =
                                  match['landmark']?.toString() ?? '';
                              lineCtrl.text =
                                  match['address']?.toString() ?? '';
                              cityCtrl.text = match['city']?.toString() ?? '';
                              instructionsCtrl.text =
                                  match['delivery_instructions']?.toString() ??
                                      '';
                              selectedState =
                                  matchIndianState(match['state']?.toString());
                              isDefault = match['is_default'] == 1 ||
                                  match['is_default'] == true;
                            } else {
                              editingId = null;
                              pinCtrl.clear();
                              landmarkCtrl.clear();
                              lineCtrl.clear();
                              cityCtrl.clear();
                              instructionsCtrl.clear();
                              selectedState = null;
                              isDefault = false;
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  AuthTextField(
                    controller: nameCtrl,
                    hintText: 'Full Name *',
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  AuthTextField(
                    controller: mobileCtrl,
                    hintText: '10-digit Phone Number *',
                    keyboardType: TextInputType.phone,
                    validator: validateMobile,
                  ),
                  if (showEmailField) ...[
                    const SizedBox(height: 10),
                    AuthTextField(
                      controller: emailCtrl,
                      hintText: 'Email (optional)',
                      keyboardType: TextInputType.emailAddress,
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AuthTextField(
                          controller: pinCtrl,
                          hintText: '6-digit Pincode *',
                          keyboardType: TextInputType.number,
                          validator: (v) => (v == null ||
                                  !RegExp(r'^[1-9]\d{5}$').hasMatch(v.trim()))
                              ? 'Valid 6-digit PIN'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: AuthTextField(
                          controller: landmarkCtrl,
                          hintText: 'Landmark (Optional)',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AuthTextField(
                    controller: lineCtrl,
                    hintText: 'Address (House No, Building, Street, Area) *',
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? 'Required' : null,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: AuthTextField(
                          controller: cityCtrl,
                          hintText: 'City / District *',
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: selectedState,
                          isExpanded: true,
                          decoration: InputDecoration(
                            hintText: 'State *',
                            hintStyle: const TextStyle(
                              color: AppColors.textHint,
                              fontSize: 14,
                            ),
                            filled: true,
                            fillColor: AppColors.inputFill,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 16,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: BorderSide.none,
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                              borderSide: const BorderSide(
                                color: AppColors.splashOrange,
                                width: 1.4,
                              ),
                            ),
                          ),
                          items: stateItems
                              .map(
                                (s) => DropdownMenuItem<String>(
                                  value: s,
                                  child: Text(
                                    s,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13.5),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) =>
                              setSheetState(() => selectedState = v),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'Required'
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  AuthTextField(
                    controller: instructionsCtrl,
                    hintText: 'Delivery Instructions (e.g. Leave at gate)',
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Checkbox(
                        value: isDefault,
                        activeColor: AppColors.splashOrange,
                        onChanged: (v) =>
                            setSheetState(() => isDefault = v ?? false),
                      ),
                      const Expanded(
                        child: Text(
                          'Set this as my default delivery address',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  AuthPrimaryButton(
                    label: saving
                        ? 'Saving...'
                        : (editingId != null
                            ? 'Update Address'
                            : 'Save Address'),
                    onPressed: saving
                        ? () {}
                        : () async {
                            if (!(formKey.currentState?.validate() ?? false)) {
                              return;
                            }
                            final digits = mobileCtrl.text
                                .replaceAll(RegExp(r'\D'), '');
                            final cleanMobile = digits.length > 10 &&
                                    digits.startsWith('91')
                                ? digits.substring(digits.length - 10)
                                : digits;
                            final payload = <String, dynamic>{
                              if (editingId != null) 'id': editingId,
                              'type': selectedType,
                              'name': nameCtrl.text.trim(),
                              'mobile': cleanMobile,
                              if (emailCtrl.text.trim().isNotEmpty)
                                'email': emailCtrl.text.trim(),
                              'pincode': pinCtrl.text.trim(),
                              if (landmarkCtrl.text.trim().isNotEmpty)
                                'landmark': landmarkCtrl.text.trim(),
                              'address': lineCtrl.text.trim(),
                              'city': cityCtrl.text.trim(),
                              'state': (selectedState ?? '').trim(),
                              if (instructionsCtrl.text.trim().isNotEmpty)
                                'delivery_instructions':
                                    instructionsCtrl.text.trim(),
                              'is_default': isDefault,
                            };

                            if (!saveToServer) {
                              Navigator.pop(ctx, payload);
                              return;
                            }

                            setSheetState(() {
                              saving = true;
                              liveError = null;
                            });
                            try {
                              final currentEditingId = editingId;
                              final savedId = currentEditingId != null
                                  ? await ProfileRepository.instance
                                      .updateAddress(currentEditingId, payload)
                                  : await ProfileRepository.instance
                                      .createAddress(payload);
                              payload['id'] = savedId;
                              if (!ctx.mounted) return;
                              Navigator.pop(ctx, payload);
                            } catch (e) {
                              if (!ctx.mounted) return;
                              setSheetState(() {
                                saving = false;
                                liveError = e.toString();
                              });
                            }
                          },
                  ),
                ],
              ),
            ),
          ),
        ),
        );
      },
    ),
  );
}

class CourierSelectorCard extends StatefulWidget {
  final List<ShippingCourierOption> couriers;
  final String? selectedMode;
  final String paymentMethod;
  final bool loading;
  final String? error;
  final ValueChanged<ShippingCourierOption> onSelect;

  const CourierSelectorCard({
    super.key,
    required this.couriers,
    required this.selectedMode,
    required this.onSelect,
    this.paymentMethod = 'online',
    this.loading = false,
    this.error,
  });

  @override
  State<CourierSelectorCard> createState() => _CourierSelectorCardState();
}

class _CourierSelectorCardState extends State<CourierSelectorCard> {
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    if (widget.loading) {
      return const DashedBorderCard(
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: AppColors.splashOrange,
              ),
            ),
            SizedBox(width: 12),
            Text(
              'Fetching available couriers...',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    if (widget.error != null && widget.error!.isNotEmpty) {
      return DashedBorderCard(
        borderColor: AppColors.forgotRed,
        child: Text(
          widget.error!,
          style: const TextStyle(
            fontSize: 12.5,
            color: AppColors.forgotRed,
            fontWeight: FontWeight.w600,
          ),
        ),
      );
    }

    final m = widget.paymentMethod;
    final every = widget.couriers
        .where((c) => c.chargeFor(m) != null)
        .toList()
      ..sort((a, b) {
        final cmp = (a.chargeFor(m) ?? 0).compareTo(b.chargeFor(m) ?? 0);
        return cmp != 0 ? cmp : a.tatSort.compareTo(b.tatSort);
      });

    if (every.length < 2 && every.isEmpty) {
      return const SizedBox.shrink();
    }

    final cheapestMode = every.first.mode;
    final byTat = List<ShippingCourierOption>.from(every)
      ..sort((a, b) {
        final cmp = a.tatSort.compareTo(b.tatSort);
        return cmp != 0
            ? cmp
            : (a.chargeFor(m) ?? 0).compareTo(b.chargeFor(m) ?? 0);
      });
    final fastestMode = byTat.first.tatSort < every.first.tatSort
        ? byTat.first.mode
        : null;

    final seenCompanies = <String>{};
    final grouped = <ShippingCourierOption>[];
    for (final c in every) {
      if (!seenCompanies.contains(c.companyKey) ||
          c.mode == fastestMode ||
          c.mode == widget.selectedMode) {
        seenCompanies.add(c.companyKey);
        grouped.add(c);
      }
    }
    final short = grouped.take(4).toList();
    if (widget.selectedMode != null &&
        !short.any((c) => c.mode == widget.selectedMode)) {
      final mine = every.where((c) => c.mode == widget.selectedMode).toList();
      if (mine.isNotEmpty) short.add(mine.first);
    }

    final visible = _showAll ? every : short;
    final hasMore = every.length > short.length;

    return DashedBorderCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Choose Courier',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          if (m == 'partial_cod' || m == 'cod') ...[
            const SizedBox(height: 3),
            Text(
              'Prices include the courier\'s cash-collection fee for ${m == 'partial_cod' ? 'part payment' : 'COD'}. Pay online for a lower delivery charge.',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                height: 1.3,
              ),
            ),
          ],
          const SizedBox(height: 8),
          ...List.generate(visible.length, (i) {
            final c = visible[i];
            final selected = widget.selectedMode == c.mode ||
                (widget.selectedMode == null && i == 0);
            final isCheapest = c.mode == cheapestMode;
            final isFastest = c.mode == fastestMode && !isCheapest;
            final price = c.chargeFor(m) ?? 0;
            return InkWell(
              onTap: () => widget.onSelect(c),
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 20,
                      color: selected
                          ? AppColors.splashOrange
                          : AppColors.textHint,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  _showAll ? c.fullTitle : c.shortName,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              if (isCheapest) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'CHEAPEST',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF15803D),
                                    ),
                                  ),
                                ),
                              ],
                              if (isFastest) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDBEAFE),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Text(
                                    'FASTEST',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF1D4ED8),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          if (c.etaLabel.isNotEmpty)
                            Text(
                              c.etaLabel,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    Text(
                      price <= 0 ? 'FREE' : '₹${price.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
          if (hasMore || _showAll) ...[
            const SizedBox(height: 4),
            GestureDetector(
              onTap: () => setState(() => _showAll = !_showAll),
              child: Text(
                _showAll ? 'Show fewer' : 'Show all couriers (${every.length})',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.splashOrange,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
