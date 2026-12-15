import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/data/auth_repository.dart';
import '../../../auth/presentation/screens/welcome_back_screen.dart';
import '../../../auth/presentation/widgets/auth_widgets.dart';

class MyDevicesScreen extends StatefulWidget {
  const MyDevicesScreen({super.key});

  @override
  State<MyDevicesScreen> createState() => _MyDevicesScreenState();
}

class _MyDevicesScreenState extends State<MyDevicesScreen> {
  List<AppSessionItem> _sessions = const [];
  bool _loading = true;
  String? _busyId;

  @override
  void initState() {
    super.initState();
    _loadSessions();
  }

  Future<void> _loadSessions() async {
    setState(() => _loading = true);
    try {
      final list = await AuthRepository.instance.fetchSessions();
      if (!mounted) return;
      setState(() {
        _sessions = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      showAuthSnackBar(context, e.message);
    }
  }

  Future<void> _logoutDevice(AppSessionItem s) async {
    setState(() => _busyId = s.id);
    try {
      final isCurrent = await AuthRepository.instance.logoutSession(s.id);
      if (!mounted) return;
      if (isCurrent || s.current) {
        await AuthStorage.instance.clearSession();
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const WelcomeBackScreen()),
          (_) => false,
        );
        return;
      }
      await _loadSessions();
      if (!mounted) return;
      showAuthSnackBar(
        context,
        'Logged out ${s.device}.',
        isError: false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  Expanded(
                    child: Text(
                      'My Devices',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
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
                  : _sessions.isEmpty
                      ? RefreshIndicator(
                          color: AppColors.splashOrange,
                          onRefresh: _loadSessions,
                          child: ListView(
                            padding: const EdgeInsets.all(32),
                            children: const [
                              SizedBox(height: 80),
                              Icon(
                                Icons.devices_outlined,
                                size: 52,
                                color: AppColors.textHint,
                              ),
                              SizedBox(height: 12),
                              Text(
                                'No active devices found.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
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
                          onRefresh: _loadSessions,
                          child: ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                            itemCount: _sessions.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (_, idx) {
                              final s = _sessions[idx];
                              final isWeb = s.type.toLowerCase() == 'web';
                              final busy = _busyId == s.id;
                              return Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: s.current
                                      ? AppColors.splashCream
                                      : AppColors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: s.current
                                        ? AppColors.splashOrange
                                        : const Color(0xFFE5E7EB),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      isWeb
                                          ? Icons.language_rounded
                                          : Icons.smartphone_rounded,
                                      color: s.current
                                          ? AppColors.splashOrange
                                          : AppColors.textPrimary,
                                      size: 24,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Flexible(
                                                child: Text(
                                                  s.device,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    fontSize: 14,
                                                    fontWeight: FontWeight.w700,
                                                    color:
                                                        AppColors.textPrimary,
                                                  ),
                                                ),
                                              ),
                                              if (s.current) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 7,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        const Color(0xFFDCFCE7),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            6),
                                                  ),
                                                  child: const Text(
                                                    'This device',
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color: Color(0xFF15803D),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            '${isWeb ? 'Web' : 'App'}${s.formattedLoggedInAt.isNotEmpty ? ' • ${s.formattedLoggedInAt}' : ''}${s.ip.isNotEmpty ? ' • ${s.ip}' : ''}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton(
                                      onPressed: _busyId != null
                                          ? null
                                          : () => _logoutDevice(s),
                                      child: busy
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                                color: AppColors.forgotRed,
                                              ),
                                            )
                                          : const Text(
                                              'Log out',
                                              style: TextStyle(
                                                color: AppColors.forgotRed,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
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
}
