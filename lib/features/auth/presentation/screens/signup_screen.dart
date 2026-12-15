import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../home/presentation/screens/main_shell_screen.dart';
import '../../data/auth_repository.dart';
import '../widgets/auth_widgets.dart';
import 'otp_verification_screen.dart';
import 'welcome_back_screen.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  CountryCodeOption _selectedCountry = kPhoneCountryCodes.first;
  bool _isLoading = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _mobileCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    final mobile = _mobileCtrl.text.trim();
    final password = _passwordCtrl.text;

    setState(() => _isLoading = true);
    try {
      await AuthRepository.instance.sendMobileOtp(
        mobile: mobile,
        name: name,
        email: email,
        intent: 'signup',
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
        await AuthRepository.instance.setInitialPassword(password);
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
            name: name,
            email: email,
            password: password,
            verificationId: fbRes.verificationId,
            resendToken: fbRes.resendToken,
            autoVerifyNotifier: fbRes.autoVerifyNotifier,
            action: 'signup',
            codeLength: 6,
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const AuthTopBar(title: 'Sign Up'),
                const SizedBox(height: 24),
                const Text(
                  'Complete your account',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 23,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Create your DealDosti account to start shopping',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 24),
                const AuthFieldLabel('Full name'),
                AuthTextField(
                  controller: _nameCtrl,
                  hintText: 'Enter your Full name',
                  keyboardType: TextInputType.name,
                  validator: (v) {
                    if (v == null || v.trim().length < 2) {
                      return 'Please enter your full name';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                const AuthFieldLabel('E-mail'),
                AuthTextField(
                  controller: _emailCtrl,
                  hintText: 'Enter your email address',
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) {
                    final val = v?.trim() ?? '';
                    if (val.isEmpty ||
                        !val.contains('@') ||
                        !val.contains('.')) {
                      return 'Please enter a valid email address';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                const AuthFieldLabel('Mobile Number'),
                CountryCodePhoneField(
                  controller: _mobileCtrl,
                  selectedCountry: _selectedCountry,
                  onCountryChanged: (c) =>
                      setState(() => _selectedCountry = c),
                  validator: (v) {
                    final digits = v?.trim() ?? '';
                    if (digits.length != 10) {
                      return 'Please enter a valid 10-digit mobile number';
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
                  validator: (v) {
                    if (v == null || v.length < 6) {
                      return 'Password must be at least 6 characters';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                const AuthFieldLabel('Confirm your password'),
                AuthTextField(
                  controller: _confirmCtrl,
                  hintText: 'Enter your password',
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  validator: (v) {
                    if (v != _passwordCtrl.text) {
                      return 'Passwords do not match';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 26),
                AuthPrimaryButton(
                  label: 'Sign Up',
                  isLoading: _isLoading,
                  onPressed: _submit,
                ),
                const SizedBox(height: 18),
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
      ),
    );
  }
}
