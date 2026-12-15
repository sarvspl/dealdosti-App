import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/storage/auth_storage.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../home/presentation/screens/main_shell_screen.dart';
import '../../data/auth_repository.dart';
import '../widgets/auth_widgets.dart';
import 'forgot_password_screen.dart';
import 'otp_verification_screen.dart';
import 'signup_screen.dart';
import 'welcome_landing_screen.dart';

class WelcomeBackScreen extends StatefulWidget {
  const WelcomeBackScreen({super.key});

  @override
  State<WelcomeBackScreen> createState() => _WelcomeBackScreenState();
}

class _WelcomeBackScreenState extends State<WelcomeBackScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identityCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();

  CountryCodeOption _selectedCountry = kPhoneCountryCodes.first;
  bool _otpLoginMode = false;
  bool _rememberMe = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadRemembered();
  }

  Future<void> _loadRemembered() async {
    final saved = await AuthStorage.instance.getRememberedCredentials();
    if (!mounted) return;
    setState(() {
      _rememberMe = saved.remember;
      if (_identityCtrl.text.isEmpty && saved.email != null) {
        _identityCtrl.text = saved.email!;
      }
    });
  }

  @override
  void dispose() {
    _identityCtrl.dispose();
    _passwordCtrl.dispose();
    _mobileCtrl.dispose();
    super.dispose();
  }

  void _handleBack() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const WelcomeLandingScreen()),
      );
    }
  }

  Future<void> _signInWithPassword() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    try {
      final user = await AuthRepository.instance.login(
        identity: _identityCtrl.text.trim(),
        password: _passwordCtrl.text,
      );
      await AuthStorage.instance.setRememberMe(
        remember: _rememberMe,
        email: _identityCtrl.text.trim(),
      );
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
          await _signInWithPassword();
          return;
        }
      } else if (e.message.toLowerCase().contains('verify your mobile number')) {
        showAuthSnackBar(
          context,
          'Please verify your mobile number using logging with otp instead',
          boldSubstring: 'logging with otp instead',
        );
      } else {
        showAuthSnackBar(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendLoginOtp() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final mobile = _mobileCtrl.text.trim();

    setState(() => _isLoading = true);
    try {
      await AuthRepository.instance.sendMobileOtp(
        mobile: mobile,
        intent: 'login',
      );
      final fbRes = await AuthRepository.instance.sendFirebaseSmsOtp(
        e164Phone: '${_selectedCountry.dialCode}$mobile',
      );
      if (!mounted) return;
      if (fbRes.autoIdToken != null) {
        final user = await AuthRepository.instance.verifyOtp(
          mobile: mobile,
          otp: fbRes.autoIdToken!,
          action: 'verify',
        );
        if (!mounted) return;
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => MainShellScreen(user: user)),
          (_) => false,
        );
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OtpVerificationScreen(
            destinationLabel:
                'your mobile ${_selectedCountry.dialCode} $mobile',
            mobile: mobile,
            countryCode: _selectedCountry.dialCode,
            verificationId: fbRes.verificationId,
            resendToken: fbRes.resendToken,
            autoVerifyNotifier: fbRes.autoVerifyNotifier,
            action: 'verify',
            codeLength: 6,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      if (isDeviceLimitError(e)) {
        final retried = await showDeviceLimitDialog(
          context: context,
          error: e,
        );
        if (retried && mounted) {
          await _sendLoginOtp();
          return;
        }
      } else if (e.message.toLowerCase().contains('verify your mobile number')) {
        showAuthSnackBar(
          context,
          'Please verify your mobile number using logging with otp instead',
          boldSubstring: 'logging with otp instead',
        );
      } else {
        showAuthSnackBar(context, e.message);
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.welcomeHeaderBg,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 34),
              child: Column(
                children: [
                  AuthTopBar(
                    backButtonColor: AppColors.white,
                    onBack: _handleBack,
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Hi welcome back! 👋',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sign in to continue shopping with DealDosti',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: Color(0xFF6B6259),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: AppColors.white,
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (!_otpLoginMode) ...[
                        const AuthFieldLabel('Email / Phone number'),
                        AuthTextField(
                          controller: _identityCtrl,
                          hintText: 'Enter your email or phone number',
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            final val = v?.trim() ?? '';
                            if (val.isEmpty) {
                              return 'Please enter your email or phone number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        const AuthFieldLabel('Password'),
                        AuthTextField(
                          controller: _passwordCtrl,
                          hintText: 'Enter your password',
                          isPassword: true,
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _signInWithPassword(),
                          validator: (v) {
                            if (v == null || v.isEmpty) {
                              return 'Please enter your password';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: Checkbox(
                                    value: _rememberMe,
                                    activeColor: AppColors.splashOrange,
                                    onChanged: (v) => setState(
                                      () => _rememberMe = v ?? false,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                const Text(
                                  'Remember Me',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            GestureDetector(
                              onTap: () => setState(() {
                                _otpLoginMode = true;
                              }),
                              child: const Text(
                                'Login with OTP instead',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.linkOrange,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: GestureDetector(
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => const ForgotPasswordScreen(),
                                ),
                              );
                            },
                            child: const Text(
                              'Forgot password?',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.forgotRed,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        AuthPrimaryButton(
                          label: 'Sign In',
                          isLoading: _isLoading,
                          onPressed: _signInWithPassword,
                        ),
                      ] else ...[
                        const AuthFieldLabel('Mobile Number'),
                        CountryCodePhoneField(
                          controller: _mobileCtrl,
                          selectedCountry: _selectedCountry,
                          onCountryChanged: (c) =>
                              setState(() => _selectedCountry = c),
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _sendLoginOtp(),
                          validator: (v) {
                            final digits = v?.trim() ?? '';
                            if (digits.length != 10) {
                              return 'Please enter a valid 10-digit mobile number';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Expanded(
                              child: Text(
                                "We'll send a one-time code to your mobile.",
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                            GestureDetector(
                              onTap: () => setState(() {
                                _otpLoginMode = false;
                              }),
                              child: const Text(
                                'Use password',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.linkOrange,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),
                        GestureDetector(
                          onTap: _isLoading ? null : _sendLoginOtp,
                          child: Container(
                            height: 54,
                            decoration: BoxDecoration(
                              gradient: AppColors.splashButtonGradient,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: Alignment.center,
                            child: _isLoading
                                ? const SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        AppColors.white,
                                      ),
                                    ),
                                  )
                                : const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        'SEND OTP',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.white,
                                          letterSpacing: 0.4,
                                        ),
                                      ),
                                      SizedBox(width: 8),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 18,
                                        color: AppColors.white,
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 26),
                      AuthFooterLink(
                        prompt: "Don't have an account?",
                        actionLabel: 'Sign Up',
                        onTap: () {
                          Navigator.of(context).pushReplacement(
                            MaterialPageRoute(
                              builder: (_) => const SignUpScreen(),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
