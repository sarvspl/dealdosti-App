import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/auth_repository.dart';

class AuthBackButton extends StatelessWidget {
  final VoidCallback? onTap;
  final Color backgroundColor;

  const AuthBackButton({
    super.key,
    this.onTap,
    this.backgroundColor = AppColors.backButtonGrey,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap ?? () => Navigator.of(context).maybePop(),
        child: const SizedBox(
          width: 42,
          height: 42,
          child: Icon(
            Icons.chevron_left_rounded,
            color: AppColors.textPrimary,
            size: 24,
          ),
        ),
      ),
    );
  }
}

class AuthTopBar extends StatelessWidget {
  final String? title;
  final VoidCallback? onBack;
  final Color backButtonColor;

  const AuthTopBar({
    super.key,
    this.title,
    this.onBack,
    this.backButtonColor = AppColors.backButtonGrey,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        AuthBackButton(
          onTap: onBack,
          backgroundColor: backButtonColor,
        ),
        Expanded(
          child: title != null
              ? Text(
                  title!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(width: 42),
      ],
    );
  }
}

class AuthFieldLabel extends StatelessWidget {
  final String text;

  const AuthFieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(
          text,
          style: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: Color(0xFF7B7E85),
          ),
        ),
      ),
    );
  }
}

class AuthTextField extends StatefulWidget {
  final TextEditingController controller;
  final String hintText;
  final TextInputType keyboardType;
  final TextInputAction textInputAction;
  final bool isPassword;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;

  const AuthTextField({
    super.key,
    required this.controller,
    required this.hintText,
    this.keyboardType = TextInputType.text,
    this.textInputAction = TextInputAction.next,
    this.isPassword = false,
    this.validator,
    this.onFieldSubmitted,
  });

  @override
  State<AuthTextField> createState() => _AuthTextFieldState();
}

class _AuthTextFieldState extends State<AuthTextField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      obscureText: widget.isPassword ? _obscure : false,
      validator: widget.validator,
      onFieldSubmitted: widget.onFieldSubmitted,
      style: const TextStyle(
        fontSize: 14.5,
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: widget.hintText,
        hintStyle: const TextStyle(
          fontSize: 14,
          color: Color(0xFFA8ABB2),
          fontWeight: FontWeight.w400,
        ),
        filled: true,
        fillColor: AppColors.inputFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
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
            color: AppColors.darkButton,
            width: 1,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: AppColors.errorRed,
            width: 1,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: AppColors.errorRed,
            width: 1.2,
          ),
        ),
        suffixIcon: widget.isPassword
            ? IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  color: const Color(0xFF8A8D93),
                  size: 20,
                ),
              )
            : null,
      ),
    );
  }
}

class AuthPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;

  const AuthPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.darkButton,
          disabledBackgroundColor: AppColors.darkButton.withValues(alpha: 0.65),
          foregroundColor: AppColors.white,
          elevation: 0,
          shape: const StadiumBorder(),
        ),
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  valueColor: AlwaysStoppedAnimation<Color>(AppColors.white),
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
      ),
    );
  }
}

class AuthFooterLink extends StatelessWidget {
  final String prompt;
  final String actionLabel;
  final VoidCallback onTap;

  const AuthFooterLink({
    super.key,
    required this.prompt,
    required this.actionLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: RichText(
        text: TextSpan(
          text: '$prompt ',
          style: const TextStyle(
            fontSize: 13.5,
            color: Color(0xFF4A4A4A),
            fontWeight: FontWeight.w400,
          ),
          children: [
            TextSpan(
              text: actionLabel,
              style: const TextStyle(
                fontSize: 13.5,
                color: AppColors.linkOrange,
                fontWeight: FontWeight.w600,
              ),
              recognizer: TapGestureRecognizer()..onTap = onTap,
            ),
          ],
        ),
      ),
    );
  }
}

OverlayEntry? _activeToastEntry;

void showAuthSnackBar(
  BuildContext context,
  String message, {
  bool isError = true,
  String? boldSubstring,
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    return;
  }

  _activeToastEntry?.remove();
  _activeToastEntry = null;

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _AnimatedToastOverlay(
      message: message,
      isError: isError,
      boldSubstring: boldSubstring,
      onDismiss: () {
        if (_activeToastEntry == entry) {
          _activeToastEntry = null;
        }
        entry.remove();
      },
    ),
  );
  _activeToastEntry = entry;
  overlay.insert(entry);
}

class _AnimatedToastOverlay extends StatefulWidget {
  final String message;
  final bool isError;
  final String? boldSubstring;
  final VoidCallback onDismiss;

  const _AnimatedToastOverlay({
    required this.message,
    required this.isError,
    this.boldSubstring,
    required this.onDismiss,
  });

  @override
  State<_AnimatedToastOverlay> createState() => _AnimatedToastOverlayState();
}

class _AnimatedToastOverlayState extends State<_AnimatedToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  bool _dismissed = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      reverseDuration: const Duration(milliseconds: 200),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
    _ctrl.forward();

    Future.delayed(const Duration(milliseconds: 2600), () {
      if (mounted && !_dismissed) _close();
    });
  }

  Future<void> _close() async {
    if (_dismissed) return;
    _dismissed = true;
    await _ctrl.reverse();
    if (mounted) widget.onDismiss();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accent =
        widget.isError ? const Color(0xFFDC2626) : const Color(0xFF16A34A);
    final bgTint =
        widget.isError ? const Color(0xFFFEF2F2) : const Color(0xFFF0FDF4);
    final icon = widget.isError
        ? Icons.error_outline_rounded
        : Icons.check_circle_rounded;

    return Positioned(
      top: MediaQuery.of(context).padding.top + 12,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: FadeTransition(
          opacity: _fade,
          child: SlideTransition(
            position: _slide,
            child: GestureDetector(
              onTap: _close,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: AppColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: accent.withValues(alpha: 0.28),
                    width: 1.2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.10),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: bgTint,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: accent, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _buildMessageText(),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.textHint,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMessageText() {
    const baseStyle = TextStyle(
      fontSize: 13.5,
      fontWeight: FontWeight.w500,
      color: AppColors.textPrimary,
      height: 1.3,
    );
    final bold = widget.boldSubstring;
    if (bold == null || bold.isEmpty) {
      return Text(
        widget.message,
        style: baseStyle.copyWith(fontWeight: FontWeight.w600),
      );
    }
    final idx = widget.message.toLowerCase().indexOf(bold.toLowerCase());
    if (idx < 0) {
      return Text(
        widget.message,
        style: baseStyle.copyWith(fontWeight: FontWeight.w600),
      );
    }
    final before = widget.message.substring(0, idx);
    final match = widget.message.substring(idx, idx + bold.length);
    final after = widget.message.substring(idx + bold.length);
    return RichText(
      text: TextSpan(
        style: baseStyle,
        children: [
          if (before.isNotEmpty) TextSpan(text: before),
          TextSpan(
            text: match,
            style: baseStyle.copyWith(fontWeight: FontWeight.w800),
          ),
          if (after.isNotEmpty) TextSpan(text: after),
        ],
      ),
    );
  }
}

class CountryCodeOption {
  final String flag;
  final String name;
  final String dialCode;

  const CountryCodeOption({
    required this.flag,
    required this.name,
    required this.dialCode,
  });
}

const List<CountryCodeOption> kPhoneCountryCodes = [
  CountryCodeOption(flag: '🇮🇳', name: 'India', dialCode: '+91'),
  CountryCodeOption(flag: '🇺🇸', name: 'United States', dialCode: '+1'),
  CountryCodeOption(flag: '🇬🇧', name: 'United Kingdom', dialCode: '+44'),
  CountryCodeOption(flag: '🇦🇪', name: 'United Arab Emirates', dialCode: '+971'),
  CountryCodeOption(flag: '🇸🇬', name: 'Singapore', dialCode: '+65'),
  CountryCodeOption(flag: '🇦🇺', name: 'Australia', dialCode: '+61'),
  CountryCodeOption(flag: '🇨🇦', name: 'Canada', dialCode: '+1'),
  CountryCodeOption(flag: '🇩🇪', name: 'Germany', dialCode: '+49'),
  CountryCodeOption(flag: '🇸🇦', name: 'Saudi Arabia', dialCode: '+966'),
  CountryCodeOption(flag: '🇳🇵', name: 'Nepal', dialCode: '+977'),
  CountryCodeOption(flag: '🇧🇩', name: 'Bangladesh', dialCode: '+880'),
  CountryCodeOption(flag: '🇱🇰', name: 'Sri Lanka', dialCode: '+94'),
];

class CountryCodePhoneField extends StatelessWidget {
  final TextEditingController controller;
  final CountryCodeOption selectedCountry;
  final ValueChanged<CountryCodeOption> onCountryChanged;
  final String hintText;
  final TextInputAction textInputAction;
  final String? Function(String?)? validator;
  final void Function(String)? onFieldSubmitted;

  const CountryCodePhoneField({
    super.key,
    required this.controller,
    required this.selectedCountry,
    required this.onCountryChanged,
    this.hintText = '81234 56789',
    this.textInputAction = TextInputAction.next,
    this.validator,
    this.onFieldSubmitted,
  });

  Future<void> _openCountryPicker(BuildContext context) async {
    var query = '';
    final picked = await showModalBottomSheet<CountryCodeOption>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final filtered = kPhoneCountryCodes.where((c) {
            final q = query.trim().toLowerCase();
            if (q.isEmpty) return true;
            return c.name.toLowerCase().contains(q) ||
                c.dialCode.toLowerCase().contains(q);
          }).toList();

          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                16 + MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    autofocus: false,
                    decoration: InputDecoration(
                      hintText: 'Search country or code',
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      filled: true,
                      fillColor: AppColors.inputFill,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (v) => setSheetState(() => query = v),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: filtered.length,
                      itemBuilder: (_, idx) {
                        final item = filtered[idx];
                        final isSelected =
                            item.name == selectedCountry.name &&
                            item.dialCode == selectedCountry.dialCode;
                        return ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          tileColor: isSelected
                              ? AppColors.splashCream
                              : Colors.transparent,
                          leading: Text(
                            item.flag,
                            style: const TextStyle(fontSize: 22),
                          ),
                          title: Text(
                            item.name,
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: isSelected
                                  ? AppColors.splashOrange
                                  : AppColors.textPrimary,
                            ),
                          ),
                          trailing: Text(
                            item.dialCode,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          onTap: () => Navigator.pop(ctx, item),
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
    if (picked != null) {
      onCountryChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.phone,
      textInputAction: textInputAction,
      onFieldSubmitted: onFieldSubmitted,
      validator: validator,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(10),
      ],
      style: const TextStyle(
        fontSize: 15,
        color: AppColors.textPrimary,
        fontWeight: FontWeight.w500,
      ),
      decoration: InputDecoration(
        hintText: hintText,
        hintStyle: const TextStyle(
          color: AppColors.textHint,
          fontSize: 14.5,
          fontWeight: FontWeight.w400,
        ),
        filled: true,
        fillColor: AppColors.inputFill,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 16,
        ),
        prefixIcon: GestureDetector(
          onTap: () => _openCountryPicker(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            margin: const EdgeInsets.only(right: 10),
            decoration: const BoxDecoration(
              border: Border(
                right: BorderSide(color: Color(0xFFD5D8DF), width: 1),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  selectedCountry.flag,
                  style: const TextStyle(fontSize: 18),
                ),
                const SizedBox(width: 6),
                Text(
                  selectedCountry.dialCode,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 2),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
              ],
            ),
          ),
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
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: AppColors.errorRed,
            width: 1.2,
          ),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(
            color: AppColors.errorRed,
            width: 1.4,
          ),
        ),
      ),
    );
  }
}

bool isDeviceLimitError(ApiException e) {
  return e.statusCode == 409 &&
      e.data?['sessions'] is List &&
      (e.data?['logout_token']?.toString().isNotEmpty ?? false);
}

Future<bool> showDeviceLimitDialog({
  required BuildContext context,
  required ApiException error,
}) async {
  final rawSessions = error.data?['sessions'] as List? ?? const [];
  final sessions = rawSessions
      .whereType<Map<String, dynamic>>()
      .map(AppSessionItem.fromJson)
      .toList();
  final logoutToken = error.data?['logout_token']?.toString() ?? '';
  if (sessions.isEmpty || logoutToken.isEmpty) return false;

  String? busyId;
  String? modalError;

  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) => SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            20,
            20,
            20,
            20 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Device Limit Reached',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                error.message,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              if (modalError != null) ...[
                const SizedBox(height: 10),
                Text(
                  modalError!,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppColors.forgotRed,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              ...sessions.map((s) {
                final busy = busyId == s.id;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.inputFill,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE5E7EB)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.smartphone_rounded,
                        color: AppColors.splashOrange,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.device,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            if (s.formattedLoggedInAt.isNotEmpty)
                              Text(
                                'Logged in: ${s.formattedLoggedInAt}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: busyId != null
                            ? null
                            : () async {
                                setSheetState(() {
                                  busyId = s.id;
                                  modalError = null;
                                });
                                try {
                                  await AuthRepository.instance
                                      .logoutOtherDevice(
                                    logoutToken: logoutToken,
                                    sessionId: s.id,
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx, true);
                                } on ApiException catch (e) {
                                  if (!ctx.mounted) return;
                                  if (e.statusCode == 401) {
                                    Navigator.pop(ctx, false);
                                    showAuthSnackBar(
                                      context,
                                      'Session timed out. Please sign in again.',
                                    );
                                    return;
                                  }
                                  setSheetState(() {
                                    busyId = null;
                                    modalError = e.message;
                                  });
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.forgotRed,
                          foregroundColor: AppColors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: const StadiumBorder(),
                        ),
                        child: busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.white,
                                ),
                              )
                            : const Text(
                                'Log out',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    ),
  );
  return result == true;
}
