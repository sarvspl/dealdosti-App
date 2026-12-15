import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/auth_repository.dart';
import '../widgets/auth_widgets.dart';
import '../../../home/presentation/screens/main_shell_screen.dart';
import 'welcome_back_screen.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String destinationLabel;
  final String? mobile;
  final String? countryCode;
  final String? name;
  final String? email;
  final String? password;
  final String? verificationId;
  final int? resendToken;
  final ValueNotifier<({String? smsCode, String idToken})?>? autoVerifyNotifier;
  final String action;
  final int codeLength;

  const OtpVerificationScreen({
    super.key,
    required this.destinationLabel,
    this.mobile,
    this.countryCode,
    this.name,
    this.email,
    this.password,
    this.verificationId,
    this.resendToken,
    this.autoVerifyNotifier,
    this.action = 'verify',
    this.codeLength = 6,
  });

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  late final List<TextEditingController> _controllers;
  late final List<FocusNode> _focusNodes;
  bool _isLoading = false;
  bool _resending = false;
  String? _verificationId;
  int? _resendToken;
  ValueNotifier<({String? smsCode, String idToken})?>? _autoVerifyNotifier;
  int _resendSeconds = 60;
  Timer? _resendTimer;

  @override
  void initState() {
    super.initState();
    _verificationId = widget.verificationId;
    _resendToken = widget.resendToken;
    _controllers = List.generate(widget.codeLength, (_) => TextEditingController());
    _focusNodes = List.generate(widget.codeLength, (_) => FocusNode());
    _attachAutoVerify(widget.autoVerifyNotifier);
    _startResendTimer();
  }

  void _attachAutoVerify(
    ValueNotifier<({String? smsCode, String idToken})?>? notifier,
  ) {
    _autoVerifyNotifier?.removeListener(_onAutoVerified);
    _autoVerifyNotifier = notifier;
    _autoVerifyNotifier?.addListener(_onAutoVerified);
    if (_autoVerifyNotifier?.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onAutoVerified());
    }
  }

  Future<void> _onAutoVerified() async {
    final payload = _autoVerifyNotifier?.value;
    if (payload == null || !mounted || _isLoading) return;
    final sms = payload.smsCode ?? '';
    if (sms.length == widget.codeLength) {
      for (int i = 0; i < widget.codeLength; i++) {
        _controllers[i].text = sms[i];
      }
    }
    await _completeWithIdToken(payload.idToken);
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_resendSeconds <= 1) {
        t.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds -= 1);
      }
    });
  }

  @override
  void dispose() {
    _autoVerifyNotifier?.removeListener(_onAutoVerified);
    _resendTimer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  String get _otpCode => _controllers.map((c) => c.text).join();

  Future<void> _resendOtp() async {
    final mobile = widget.mobile?.trim() ?? '';
    if (mobile.isEmpty || _resending || _resendSeconds > 0) return;

    setState(() => _resending = true);
    try {
      await AuthRepository.instance.sendMobileOtp(
        mobile: mobile,
        name: widget.name,
        email: widget.email,
        intent: widget.action == 'signup' ? 'signup' : 'login',
      );
      final dial = widget.countryCode ?? '+91';
      final fbRes = await AuthRepository.instance.sendFirebaseSmsOtp(
        e164Phone: '$dial$mobile',
        forceResendingToken: _resendToken,
      );
      if (!mounted) return;
      if (fbRes.autoIdToken != null) {
        await _completeWithIdToken(fbRes.autoIdToken!);
        return;
      }
      if (fbRes.verificationId != null) {
        _verificationId = fbRes.verificationId;
      }
      if (fbRes.resendToken != null) {
        _resendToken = fbRes.resendToken;
      }
      _attachAutoVerify(fbRes.autoVerifyNotifier);
      _startResendTimer();
      showAuthSnackBar(
        context,
        'OTP resent to $dial $mobile',
        isError: false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  Future<void> _completeWithIdToken(String idToken) async {
    setState(() => _isLoading = true);
    try {
      // Always verify via /api/v1/auth/otp so mobile_verified = 1 is set in DB
      final user = await AuthRepository.instance.verifyOtp(
        mobile: widget.mobile ?? '',
        otp: idToken,
        action: 'verify',
      );
      if (widget.password != null && widget.password!.isNotEmpty) {
        await AuthRepository.instance.setInitialPassword(widget.password!);
      }
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => MainShellScreen(user: user)),
        (_) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (isDeviceLimitError(e)) {
        final retried = await showDeviceLimitDialog(
          context: context,
          error: e,
        );
        if (retried && mounted) {
          await _completeWithIdToken(idToken);
          return;
        }
      } else {
        showAuthSnackBar(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _verify() async {
    final code = _otpCode;
    if (code.length < widget.codeLength) {
      showAuthSnackBar(context, 'Please enter the complete verification code.');
      return;
    }
    if (_verificationId == null || _verificationId!.isEmpty) {
      showAuthSnackBar(
        context,
        'Verification session missing. Please tap Resend OTP.',
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final idToken = await AuthRepository.instance.confirmFirebaseSmsOtp(
        verificationId: _verificationId!,
        smsCode: code,
      );
      await _completeWithIdToken(idToken);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      showAuthSnackBar(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final boxSize = widget.codeLength > 5 ? 46.0 : 54.0;

    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            children: [
              const AuthTopBar(),
              const SizedBox(height: 28),
              const Text(
                'OTP Verification',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Enter the verification code we just sent to ${widget.destinationLabel}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.45,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 36),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(widget.codeLength, (index) {
                  return SizedBox(
                    width: boxSize,
                    height: boxSize,
                    child: TextField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      textAlign: TextAlign.center,
                      keyboardType: TextInputType.number,
                      autofillHints: index == 0 ? const [AutofillHints.oneTimeCode] : null,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        counterText: '',
                        filled: true,
                        fillColor: AppColors.otpFill,
                        contentPadding: EdgeInsets.zero,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(999),
                          borderSide: const BorderSide(
                            color: AppColors.darkButton,
                            width: 1.2,
                          ),
                        ),
                      ),
                      onChanged: (value) {
                        if (value.length >= widget.codeLength) {
                          final digits = value.replaceAll(RegExp(r'\D'), '');
                          for (int i = 0; i < widget.codeLength; i++) {
                            _controllers[i].text =
                                i < digits.length ? digits[i] : '';
                          }
                          if (digits.length >= widget.codeLength) {
                            FocusScope.of(context).unfocus();
                            _verify();
                          }
                          return;
                        }
                        if (value.length > 1) {
                          _controllers[index].text =
                              value.substring(value.length - 1);
                          _controllers[index].selection =
                              const TextSelection.collapsed(offset: 1);
                        }
                        if (value.isNotEmpty && index < widget.codeLength - 1) {
                          _focusNodes[index + 1].requestFocus();
                        } else if (value.isEmpty && index > 0) {
                          _focusNodes[index - 1].requestFocus();
                        }
                        if (_otpCode.length == widget.codeLength && !_isLoading) {
                          FocusScope.of(context).unfocus();
                          _verify();
                        }
                      },
                    ),
                  );
                }),
              ),
              const SizedBox(height: 18),
              TextButton(
                onPressed: (_resendSeconds > 0 || _resending) ? null : _resendOtp,
                child: Text(
                  _resendSeconds > 0
                      ? 'Resend OTP in ${_resendSeconds}s'
                      : (_resending ? 'Sending...' : 'Resend OTP'),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: _resendSeconds > 0
                        ? AppColors.textHint
                        : AppColors.linkOrange,
                  ),
                ),
              ),
              const Spacer(),
              AuthPrimaryButton(
                label: 'Verify',
                isLoading: _isLoading,
                onPressed: _verify,
              ),
              const SizedBox(height: 16),
              AuthFooterLink(
                prompt: 'Already have an account?',
                actionLabel: 'Sign In',
                onTap: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(
                      builder: (_) => const WelcomeBackScreen(),
                    ),
                  );
                },
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
