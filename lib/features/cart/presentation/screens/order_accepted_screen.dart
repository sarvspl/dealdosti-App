import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../home/presentation/screens/main_shell_screen.dart';
import '../../../profile/presentation/screens/my_orders_screen.dart';

class OrderAcceptedScreen extends StatefulWidget {
  final int orderId;
  final double dueOnDelivery;

  const OrderAcceptedScreen({
    super.key,
    required this.orderId,
    this.dueOnDelivery = 0,
  });

  @override
  State<OrderAcceptedScreen> createState() => _OrderAcceptedScreenState();
}

class _OrderAcceptedScreenState extends State<OrderAcceptedScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceCtrl;
  late final AnimationController _floatCtrl;

  late final Animation<double> _circleScale;
  late final Animation<double> _checkProgress;
  late final Animation<double> _ballsFade;
  late final Animation<double> _textFade;
  late final Animation<Offset> _textSlide;

  @override
  void initState() {
    super.initState();
    _entranceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    );
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat(reverse: true);

    _circleScale = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.0, 0.55, curve: Curves.easeOutBack),
    );
    _checkProgress = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.32, 0.78, curve: Curves.easeOutCubic),
    );
    _ballsFade = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.25, 0.75, curve: Curves.easeOut),
    );
    _textFade = CurvedAnimation(
      parent: _entranceCtrl,
      curve: const Interval(0.45, 1.0, curve: Curves.easeOut),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.14),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceCtrl,
        curve: const Interval(0.45, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _entranceCtrl.forward();
  }

  @override
  void dispose() {
    _entranceCtrl.dispose();
    _floatCtrl.dispose();
    super.dispose();
  }

  void _trackMyOrder() {
    MainShellScreen.switchToTab(0);
    Navigator.of(context).popUntil((route) => route.isFirst);
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const MyOrdersScreen()),
    );
  }

  void _backToHome() {
    MainShellScreen.switchToTab(0);
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _backToHome();
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: Stack(
          clipBehavior: Clip.none,
          children: [
            // Top-right 390x390 warm yellow-white gradient glow
            Positioned(
              top: -42,
              right: -138,
              child: Container(
                width: 390,
                height: 390,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment(-0.55, -0.75),
                    end: Alignment(0.75, 0.65),
                    stops: [0.2542, 0.5878, 0.7554],
                    colors: [
                      Color(0xFFFFFFFF),
                      Color(0xFFFEF6C4),
                      Color(0xFFFFCC00),
                    ],
                  ),
                ),
              ),
            ),

            // Lower-right soft cream glow behind badge & copy
            Positioned(
              top: size.height * 0.34,
              right: -60,
              child: Container(
                width: 360,
                height: 360,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment(0.55, -0.75),
                    end: Alignment(-0.55, 0.75),
                    stops: [0.174, 0.5681, 0.7315],
                    colors: [
                      Color(0xFFFFF8DA),
                      Color(0xFFFFF1E3),
                      Color(0xFFFFFFFF),
                    ],
                  ),
                ),
              ),
            ),

            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: Column(
                  children: [
                    const Spacer(flex: 2),

                    // Center 279x279 halo + floating balls/rings + orange checkmark
                    SizedBox(
                      width: 320,
                      height: 340,
                      child: Stack(
                        alignment: Alignment.center,
                        clipBehavior: Clip.none,
                        children: [
                          // Main 279x279 white circle with #FFF3DB shadow
                          ScaleTransition(
                            scale: _circleScale,
                            child: Container(
                              width: 279,
                              height: 279,
                              decoration: const BoxDecoration(
                                color: Color(0xFFFFFFFF),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(
                                    color: Color(0xFFFFF3DB),
                                    offset: Offset(3, 7),
                                    blurRadius: 4.1,
                                    spreadRadius: 4,
                                  ),
                                ],
                              ),
                              alignment: Alignment.center,
                              child: Container(
                                width: 196,
                                height: 196,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: const LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Color(0xFFFF732A),
                                      Color(0xFFFFBF2F),
                                    ],
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFFF9800)
                                          .withValues(alpha: 0.28),
                                      blurRadius: 20,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: AnimatedBuilder(
                                  animation: _checkProgress,
                                  builder: (context, _) => CustomPaint(
                                    painter: _CheckmarkPainter(
                                      progress: _checkProgress.value,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Floating decorative balls & hollow rings
                          _floatingDecor(
                            left: 96,
                            top: -12,
                            phase: 0.0,
                            amplitude: 5,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xFF11FB21),
                                    Color(0xFF0A9513),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          _floatingDecor(
                            left: 138,
                            top: 8,
                            phase: 1.2,
                            amplitude: 4,
                            child: Container(
                              width: 13,
                              height: 13,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                                    Color(0xFFFC3838),
                                    Color(0xFFDEA3A3),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          _floatingDecor(
                            left: 14,
                            top: 52,
                            phase: 2.1,
                            amplitude: 6,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFEBD362),
                                  width: 2.8,
                                ),
                              ),
                            ),
                          ),
                          _floatingDecor(
                            right: 2,
                            top: 90,
                            phase: 0.8,
                            amplitude: 5,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF845BAC),
                                  width: 2.0,
                                ),
                              ),
                            ),
                          ),
                          _floatingDecor(
                            left: 72,
                            bottom: 12,
                            phase: 1.7,
                            amplitude: 5,
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFF56C3CB),
                                  width: 2.8,
                                ),
                              ),
                            ),
                          ),
                          _floatingDecor(
                            right: 112,
                            bottom: 18,
                            phase: 2.8,
                            amplitude: 3.5,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: Color(0xFF7BE86A),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          _floatingDecor(
                            right: 78,
                            bottom: 4,
                            phase: 0.4,
                            amplitude: 5,
                            child: Container(
                              width: 16,
                              height: 16,
                              decoration: const BoxDecoration(
                                color: Color(0xFF757CF6),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Headline + subcopy
                    FadeTransition(
                      opacity: _textFade,
                      child: SlideTransition(
                        position: _textSlide,
                        child: Column(
                          children: const [
                            Text(
                              'Your Order has been\naccepted',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                                color: Color(0xFF1E232C),
                              ),
                            ),
                            SizedBox(height: 14),
                            Text(
                              'Your Items Has Been Placed And Is On\nIt’s Way To Being Processed',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                height: 1.48,
                                color: Color(0xFF6B7280),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const Spacer(flex: 2),

                    // Primary & Secondary CTAs
                    FadeTransition(
                      opacity: _textFade,
                      child: SlideTransition(
                        position: _textSlide,
                        child: Column(
                          children: [
                            GestureDetector(
                              onTap: _trackMyOrder,
                              child: Container(
                                width: double.infinity,
                                height: 54,
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.centerLeft,
                                    end: Alignment.centerRight,
                                    colors: [
                                      Color(0xFFFF732A),
                                      Color(0xFFFFBF2F),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(0xFFFF8C24)
                                          .withValues(alpha: 0.25),
                                      blurRadius: 14,
                                      offset: const Offset(0, 6),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: const Text(
                                  'Track my Order',
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            TextButton(
                              onPressed: _backToHome,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 10,
                                ),
                              ),
                              child: const Text(
                                'Back to Home',
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1E232C),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const SizedBox(height: 22),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _floatingDecor({
    double? left,
    double? right,
    double? top,
    double? bottom,
    required double phase,
    required double amplitude,
    required Widget child,
  }) {
    return Positioned(
      left: left,
      right: right,
      top: top,
      bottom: bottom,
      child: FadeTransition(
        opacity: _ballsFade,
        child: AnimatedBuilder(
          animation: _floatCtrl,
          builder: (context, _) {
            final dy = math.sin((_floatCtrl.value * math.pi * 2) + phase) *
                amplitude;
            return Transform.translate(
              offset: Offset(0, dy),
              child: child,
            );
          },
        ),
      ),
    );
  }
}

class _CheckmarkPainter extends CustomPainter {
  final double progress;

  _CheckmarkPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;

    final p1 = Offset(size.width * 0.30, size.height * 0.51);
    final p2 = Offset(size.width * 0.44, size.height * 0.64);
    final p3 = Offset(size.width * 0.71, size.height * 0.37);

    final path = Path()..moveTo(p1.dx, p1.dy);
    if (progress < 0.42) {
      final t = progress / 0.42;
      path.lineTo(
        p1.dx + (p2.dx - p1.dx) * t,
        p1.dy + (p2.dy - p1.dy) * t,
      );
    } else {
      path.lineTo(p2.dx, p2.dy);
      final t = ((progress - 0.42) / 0.58).clamp(0.0, 1.0);
      path.lineTo(
        p2.dx + (p3.dx - p2.dx) * t,
        p2.dy + (p3.dy - p2.dy) * t,
      );
    }

    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 9.0
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CheckmarkPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
