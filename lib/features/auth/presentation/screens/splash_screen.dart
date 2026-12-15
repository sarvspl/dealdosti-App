import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../cart/data/cart_repository.dart';
import '../../../home/data/home_repository.dart';
import '../../../home/presentation/screens/main_shell_screen.dart';
import '../../data/auth_repository.dart';
import 'welcome_back_screen.dart';
import 'welcome_landing_screen.dart';

class SplashScreen extends StatefulWidget {
  final bool enableAutoRedirect;

  const SplashScreen({
    super.key,
    this.enableAutoRedirect = true,
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  Timer? _redirectTimer;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    if (widget.enableAutoRedirect) {
      _bootstrapAndRoute();
    }
  }

  @override
  void dispose() {
    _redirectTimer?.cancel();
    super.dispose();
  }

  Future<void> _bootstrapAndRoute() async {
    // Pre-warm Home feed in the background immediately on app start.
    unawaited(
      HomeRepository.instance.fetchHomeFeed().then((_) {}, onError: (_) {}),
    );

    final tokenFuture = AuthStorage.instance.getToken();
    final cookiesFuture = AuthStorage.instance.getCookies();

    final token = await tokenFuture;
    final cookies = await cookiesFuture;
    final hasCredentials =
        (token != null && token.isNotEmpty) ||
        cookies.entries.any((e) => e.key != 'csrf_token' && e.value.isNotEmpty);

    if (hasCredentials) {
      unawaited(CartStore.instance.load());
      final cachedJson = await AuthStorage.instance.getCachedUserJson();
      if (cachedJson != null && mounted && !_navigated) {
        unawaited(
          AuthRepository.instance.fetchCurrentUserWithStatus().then((res) async {
            if (res.unauthenticated) {
              await AuthStorage.instance.clearSession();
              ApiClient.instance.onSessionExpired?.call();
            }
          }, onError: (_) {}),
        );
        _navigateTo(
          MainShellScreen(user: AuthUser.fromJson(cachedJson)),
          replaceAll: true,
        );
        return;
      }
      final res = await AuthRepository.instance.fetchCurrentUserWithStatus();
      if (!mounted || _navigated) return;
      if (res.user != null) {
        _navigateTo(MainShellScreen(user: res.user!), replaceAll: true);
        return;
      }
      if (res.unauthenticated) {
        await AuthStorage.instance.clearSession();
        if (!mounted || _navigated) return;
        _navigateTo(const WelcomeBackScreen(), replaceAll: true);
        return;
      }
    }

    if (!mounted || _navigated) return;

    _redirectTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted || _navigated) return;
      _navigateTo(const WelcomeLandingScreen());
    });
  }

  void _navigateTo(Widget page, {bool replaceAll = false}) {
    if (_navigated) return;
    _navigated = true;
    _redirectTimer?.cancel();

    final route = MaterialPageRoute(builder: (_) => page);
    if (replaceAll) {
      Navigator.of(context).pushAndRemoveUntil(route, (_) => false);
    } else {
      Navigator.of(context).pushReplacement(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final headerHeight = size.height * 0.62;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: Column(
          children: [
            ClipPath(
              clipper: const SplashBottomCurveClipper(),
              child: Container(
                width: double.infinity,
                height: headerHeight,
                decoration: const BoxDecoration(
                  gradient: AppColors.splashGradient,
                ),
                child: SafeArea(
                  bottom: false,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Container(
                        width: 205,
                        height: 205,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              Colors.white.withValues(alpha: 0.94),
                              Colors.white.withValues(alpha: 0.50),
                              Colors.white.withValues(alpha: 0.0),
                            ],
                            stops: const [0.0, 0.52, 1.0],
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Image.asset(
                          'assets/icon.png',
                          width: 145,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const Expanded(child: SizedBox.expand()),
          ],
        ),
      ),
    );
  }
}
