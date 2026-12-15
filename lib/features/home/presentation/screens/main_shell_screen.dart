import 'package:flutter/material.dart';

import '../../../../core/notifications/push_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';
import '../../../cart/data/cart_repository.dart';
import '../../../cart/presentation/screens/cart_orders_screen.dart';
import '../../../profile/presentation/screens/profile_screen.dart';
import 'categories_screen.dart';
import 'home_screen.dart';

class MainShellScreen extends StatefulWidget {
  final AuthUser user;
  final int initialIndex;

  static void Function(int index)? _activeTabSwitcher;

  static void switchToTab(int index) {
    _activeTabSwitcher?.call(index);
  }

  const MainShellScreen({
    super.key,
    required this.user,
    this.initialIndex = 0,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  late int _currentIndex;
  bool _showPushPrompt = false;
  bool _enablingPush = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, 3);
    MainShellScreen._activeTabSwitcher = _selectTab;
    _checkPushPrompt();
  }

  @override
  void dispose() {
    if (MainShellScreen._activeTabSwitcher == _selectTab) {
      MainShellScreen._activeTabSwitcher = null;
    }
    super.dispose();
  }

  Future<void> _checkPushPrompt() async {
    final show = await PushService.instance.shouldShowPrompt();
    if (!mounted) return;
    if (show) {
      setState(() => _showPushPrompt = true);
    } else {
      PushService.instance.listenForegroundMessages(context);
    }
  }

  Future<void> _handleTurnOnPush() async {
    if (_enablingPush) return;
    setState(() => _enablingPush = true);
    final ok = await PushService.instance.enableOrderPushNotifications(context);
    if (!mounted) return;
    setState(() {
      _enablingPush = false;
      if (ok) _showPushPrompt = false;
    });
    if (ok) {
      showAuthSnackBar(
        context,
        'Order shipping & delivery notifications turned on!',
        isError: false,
      );
    }
  }

  Future<void> _handleDismissPush() async {
    await PushService.instance.dismissPrompt();
    if (!mounted) return;
    setState(() => _showPushPrompt = false);
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _currentIndex != 0) {
          setState(() => _currentIndex = 0);
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.white,
        body: Stack(
          children: [
            IndexedStack(
              index: _currentIndex,
              children: [
                HomeScreen(
                  user: widget.user,
                  embeddedInShell: true,
                  onTabSelected: _selectTab,
                ),
                CategoriesScreen(
                  embeddedInShell: true,
                  onTabSelected: _selectTab,
                ),
                CartOrdersScreen(
                  embeddedInShell: true,
                  onTabSelected: _selectTab,
                ),
                ProfileScreen(
                  user: widget.user,
                  embeddedInShell: true,
                  onTabSelected: _selectTab,
                ),
              ],
            ),
            if (_showPushPrompt)
              Positioned(
                left: 16,
                right: 16,
                bottom: 92,
                child: SafeArea(
                  top: false,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE5E7EB)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.10),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: const BoxDecoration(
                            color: AppColors.splashCream,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.notifications_active_outlined,
                            color: AppColors.splashOrange,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Get notified when your order ships and arrives.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: _handleDismissPush,
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            minimumSize: const Size(0, 32),
                          ),
                          child: const Text(
                            'Not now',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: _enablingPush ? null : _handleTurnOnPush,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.splashOrange,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: _enablingPush
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.white,
                                    ),
                                  )
                                : const Text(
                                    'Turn on',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.white,
                                    ),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Positioned(
              left: 20,
              right: 20,
              bottom: 18,
              child: SafeArea(
                top: false,
                child: _ShellFloatingBottomBar(
                  selectedIndex: _currentIndex,
                  onSelect: _selectTab,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShellFloatingBottomBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _ShellFloatingBottomBar({
    required this.selectedIndex,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    const icons = [
      Icons.home_outlined,
      Icons.grid_view_rounded,
      Icons.shopping_bag_outlined,
      Icons.person_outline_rounded,
    ];

    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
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
          children: List.generate(icons.length, (i) {
            final active = i == selectedIndex;
            return GestureDetector(
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                width: 48,
                height: 48,
                margin: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: active ? AppColors.splashOrange : AppColors.white,
                  shape: BoxShape.circle,
                ),
                child: i == 2
                    ? ListenableBuilder(
                        listenable: CartStore.instance,
                        builder: (context, _) {
                          final count = CartStore.instance.totalCount;
                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              Icon(
                                icons[i],
                                size: 22,
                                color: active
                                    ? AppColors.white
                                    : AppColors.textPrimary,
                              ),
                              if (count > 0)
                                Positioned(
                                  top: 7,
                                  right: 7,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: active
                                          ? AppColors.white
                                          : AppColors.splashOrange,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '$count',
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w800,
                                        color: active
                                            ? AppColors.splashOrange
                                            : AppColors.white,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      )
                    : Icon(
                        icons[i],
                        size: 22,
                        color: active ? AppColors.white : AppColors.textPrimary,
                      ),
              ),
            );
          }),
        ),
      ),
    );
  }
}
