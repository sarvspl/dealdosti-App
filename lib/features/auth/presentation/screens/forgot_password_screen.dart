import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/auth_repository.dart';
import '../widgets/auth_widgets.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _phoneFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();

  final _mobileCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  final _confirmPassCtrl = TextEditingController();

  CountryCodeOption _selectedCountry = kPhoneCountryCodes.first;
  bool _otpSent = false;
  bool _isLoading = false;
  String? _verificationId;
  String? _autoIdToken;
  ValueNotifier<({String? smsCode, String idToken})?>? _autoVerifyNotifier;

  @override
  void dispose() {
    _autoVerifyNotifier?.removeListener(_onAutoVerified);
    _mobileCtrl.dispose();
    _otpCtrl.dispose();
    _newPassCtrl.dispose();
    _confirmPassCtrl.dispose();
    super.dispose();
  }

  void _onAutoVerified() {
    final payload = _autoVerifyNotifier?.value;
    if (payload == null || !mounted) return;
    setState(() {
      _autoIdToken = payload.idToken;
      if ((payload.smsCode ?? '').isNotEmpty) {
        _otpCtrl.text = payload.smsCode!;
      }
    });
  }

  Future<void> _sendOtp() async {
    if (!(_phoneFormKey.currentState?.validate() ?? false)) return;
    final mobile = _mobileCtrl.text.trim();

    setState(() => _isLoading = true);
    try {
      await AuthRepository.instance.sendResetPasswordOtp(mobile);
      final fbRes = await AuthRepository.instance.sendFirebaseSmsOtp(
        e164Phone: '${_selectedCountry.dialCode}$mobile',
      );
      if (!mounted) return;
      _autoVerifyNotifier?.removeListener(_onAutoVerified);
      _autoVerifyNotifier = fbRes.autoVerifyNotifier;
      _autoVerifyNotifier?.addListener(_onAutoVerified);

      setState(() {
        _otpSent = true;
        _verificationId = fbRes.verificationId;
        _autoIdToken = fbRes.autoIdToken;
      });
      showAuthSnackBar(
        context,
        'OTP sent to ${_selectedCountry.dialCode} $mobile',
        isError: false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      showAuthSnackBar(context, e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _submitReset() async {
    if (!(_resetFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isLoading = true);
    try {
      String idToken;
      if (_autoIdToken != null && _autoIdToken!.isNotEmpty) {
        idToken = _autoIdToken!;
      } else {
        if (_verificationId == null || _verificationId!.isEmpty) {
          throw ApiException('Verification session expired. Please resend OTP.');
        }
        idToken = await AuthRepository.instance.confirmFirebaseSmsOtp(
          verificationId: _verificationId!,
          smsCode: _otpCtrl.text.trim(),
        );
      }

      await AuthRepository.instance.resetPassword(
        mobile: _mobileCtrl.text.trim(),
        firebaseIdToken: idToken,
        newPassword: _newPassCtrl.text,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      showAuthSnackBar(
        context,
        'Password updated! Sign in with your new password.',
        isError: false,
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const AuthTopBar(title: 'Forgot Password'),
              const SizedBox(height: 28),
              const Text(
                'Reset your password',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _otpSent
                    ? 'Enter the 6-digit OTP sent to ${_selectedCountry.dialCode} ${_mobileCtrl.text.trim()} and set your new password.'
                    : 'Enter your registered mobile number to receive a verification OTP.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 28),
              if (!_otpSent)
                Form(
                  key: _phoneFormKey,
                  child: Column(
                    children: [
                      const AuthFieldLabel('Mobile Number'),
                      CountryCodePhoneField(
                        controller: _mobileCtrl,
                        selectedCountry: _selectedCountry,
                        onCountryChanged: (c) =>
                            setState(() => _selectedCountry = c),
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _sendOtp(),
                        validator: (v) {
                          if ((v?.trim() ?? '').length != 10) {
                            return 'Please enter a valid 10-digit mobile number';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 26),
                      AuthPrimaryButton(
                        label: 'Send OTP',
                        isLoading: _isLoading,
                        onPressed: _sendOtp,
                      ),
                    ],
                  ),
                )
              else
                Form(
                  key: _resetFormKey,
                  child: Column(
                    children: [
                      const AuthFieldLabel('6-Digit OTP'),
                      TextFormField(
                        controller: _otpCtrl,
                        keyboardType: TextInputType.number,
                        autofillHints: const [AutofillHints.oneTimeCode],
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(6),
                        ],
                        validator: (v) {
                          if (_autoIdToken != null &&
                              _autoIdToken!.isNotEmpty) {
                            return null;
                          }
                          if ((v?.trim() ?? '').length != 6) {
                            return 'Please enter the 6-digit OTP';
                          }
                          return null;
                        },
                        decoration: InputDecoration(
                          hintText: 'Enter 6-digit OTP',
                          hintStyle: const TextStyle(
                            color: AppColors.textHint,
                            fontSize: 14.5,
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
                        ),
                      ),
                      const SizedBox(height: 16),
                      const AuthFieldLabel('New Password'),
                      AuthTextField(
                        controller: _newPassCtrl,
                        hintText: 'Minimum 6 characters',
                        isPassword: true,
                        validator: (v) {
                          if (v == null || v.length < 6) {
                            return 'Password must be at least 6 characters';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      const AuthFieldLabel('Confirm New Password'),
                      AuthTextField(
                        controller: _confirmPassCtrl,
                        hintText: 'Re-enter new password',
                        isPassword: true,
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submitReset(),
                        validator: (v) {
                          if (v != _newPassCtrl.text) {
                            return 'Passwords do not match';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 26),
                      AuthPrimaryButton(
                        label: 'Update Password',
                        isLoading: _isLoading,
                        onPressed: _submitReset,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
