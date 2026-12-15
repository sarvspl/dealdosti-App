import 'dart:async';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../../../core/network/api_client.dart';
import '../../../core/storage/auth_storage.dart';

class AuthUser {
  final int id;
  final String name;
  final String? email;
  final String? mobile;
  final String? image;

  const AuthUser({
    required this.id,
    required this.name,
    this.email,
    this.mobile,
    this.image,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    return AuthUser(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? json['username']?.toString() ?? 'User',
      email: json['email']?.toString(),
      mobile: json['mobile']?.toString(),
      image: json['image']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        if (email != null) 'email': email,
        if (mobile != null) 'mobile': mobile,
        if (image != null) 'image': image,
      };
}

class AppSessionItem {
  final String id;
  final String type;
  final String device;
  final String ip;
  final String loggedInAt;
  final String? expiresAt;
  final bool current;

  const AppSessionItem({
    required this.id,
    required this.type,
    required this.device,
    required this.ip,
    required this.loggedInAt,
    this.expiresAt,
    this.current = false,
  });

  String get formattedLoggedInAt {
    if (loggedInAt.isEmpty) return '';
    final parsed = DateTime.tryParse(loggedInAt);
    if (parsed == null) return loggedInAt;
    final local = parsed.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '$d-$m-${local.year} $hh:$mm';
  }

  factory AppSessionItem.fromJson(Map<String, dynamic> json) {
    return AppSessionItem(
      id: json['id']?.toString() ?? '',
      type: json['type']?.toString() ?? 'app',
      device: json['device']?.toString() ?? 'Unknown device',
      ip: json['ip']?.toString() ?? '',
      loggedInAt: json['logged_in_at']?.toString() ?? '',
      expiresAt: json['expires_at']?.toString(),
      current: json['current'] == true,
    );
  }
}

class AuthRepository {
  AuthRepository._();
  static final AuthRepository instance = AuthRepository._();

  final Dio _dio = ApiClient.instance.dio;
  final AuthStorage _storage = AuthStorage.instance;

  Future<({AuthUser? user, bool unauthenticated})>
      fetchCurrentUserWithStatus() async {
    try {
      final res = await _dio.get('/api/v1/auth/me');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>?;
      final userJson = data?['user'] as Map<String, dynamic>?;
      if (userJson == null) {
        return (user: null, unauthenticated: true);
      }
      final user = AuthUser.fromJson(userJson);
      await _storage.saveUserJson(user.toJson());
      return (user: user, unauthenticated: false);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        return (user: null, unauthenticated: true);
      }
      return (user: null, unauthenticated: false);
    }
  }

  Future<AuthUser?> fetchCurrentUser() async {
    final res = await fetchCurrentUserWithStatus();
    return res.user;
  }

  Future<void> setInitialPassword(String password) async {
    try {
      await _dio.patch(
        '/api/v1/auth/me',
        data: {'new_password': password},
      );
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
    String? mobile,
    String? countryCode,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/app/auth/register',
        data: {
          'name': name.trim(),
          'email': email.trim(),
          'password': password,
          if (mobile != null && mobile.trim().isNotEmpty) 'mobile': mobile.trim(),
          if (countryCode != null && countryCode.trim().isNotEmpty)
            'country_code': countryCode.trim(),
        },
      );
      return _handleAuthResponse(res.data as Map<String, dynamic>);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Map<String, dynamic>> sendMobileOtp({
    required String mobile,
    String? name,
    String? email,
    String intent = 'signup',
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/app/auth/otp',
        data: {
          'action': 'send',
          'mobile': mobile.trim(),
          'intent': intent,
          if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
          if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
        },
      );
      final body = res.data as Map<String, dynamic>;
      if (body['error'] == true) {
        throw ApiException(body['message']?.toString() ?? 'Failed to send OTP.');
      }
      return body['data'] as Map<String, dynamic>? ?? {};
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<Map<String, dynamic>> sendResetPasswordOtp(String mobile) async {
    try {
      final res = await _dio.post(
        '/api/v1/app/auth/otp',
        data: {
          'action': 'reset_send',
          'mobile': mobile.trim(),
        },
      );
      final body = res.data as Map<String, dynamic>;
      if (body['error'] == true) {
        throw ApiException(body['message']?.toString() ?? 'Failed to send OTP.');
      }
      return body['data'] as Map<String, dynamic>? ?? {};
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<void> resetPassword({
    required String mobile,
    required String firebaseIdToken,
    required String newPassword,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/app/auth/otp',
        data: {
          'action': 'reset_verify',
          'mobile': mobile.trim(),
          'otp': firebaseIdToken,
          'new_password': newPassword,
        },
      );
      final body = res.data as Map<String, dynamic>;
      if (body['error'] == true) {
        throw ApiException(
          body['message']?.toString() ?? 'Could not reset password.',
        );
      }
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<
      ({
        String? verificationId,
        int? resendToken,
        String? autoIdToken,
        ValueNotifier<({String? smsCode, String idToken})?> autoVerifyNotifier,
      })> sendFirebaseSmsOtp({
    required String e164Phone,
    int? forceResendingToken,
  }) async {
    final notifier =
        ValueNotifier<({String? smsCode, String idToken})?>(null);
    final completer = Completer<
        ({
          String? verificationId,
          int? resendToken,
          String? autoIdToken,
          ValueNotifier<({String? smsCode, String idToken})?> autoVerifyNotifier,
        })>();

    await FirebaseAuth.instance.verifyPhoneNumber(
      phoneNumber: e164Phone,
      forceResendingToken: forceResendingToken,
      timeout: const Duration(seconds: 60),
      verificationCompleted: (PhoneAuthCredential cred) async {
        try {
          final smsCode = cred.smsCode;
          final userCred =
              await FirebaseAuth.instance.signInWithCredential(cred);
          final idToken = await userCred.user?.getIdToken();
          await FirebaseAuth.instance.signOut();
          if (idToken != null && idToken.isNotEmpty) {
            notifier.value = (smsCode: smsCode, idToken: idToken);
            if (!completer.isCompleted) {
              completer.complete(
                (
                  verificationId: null,
                  resendToken: null,
                  autoIdToken: idToken,
                  autoVerifyNotifier: notifier,
                ),
              );
            }
          }
        } catch (_) {}
      },
      verificationFailed: (FirebaseAuthException e) {
        if (!completer.isCompleted) {
          completer.completeError(
            ApiException(_friendlyFirebasePhoneError(e)),
          );
        }
      },
      codeSent: (String verificationId, int? resendToken) {
        if (!completer.isCompleted) {
          completer.complete(
            (
              verificationId: verificationId,
              resendToken: resendToken,
              autoIdToken: null,
              autoVerifyNotifier: notifier,
            ),
          );
        }
      },
      codeAutoRetrievalTimeout: (String verificationId) {
        if (!completer.isCompleted) {
          completer.complete(
            (
              verificationId: verificationId,
              resendToken: null,
              autoIdToken: null,
              autoVerifyNotifier: notifier,
            ),
          );
        }
      },
    );

    return completer.future;
  }

  Future<String> confirmFirebaseSmsOtp({
    required String verificationId,
    required String smsCode,
  }) async {
    try {
      final cred = PhoneAuthProvider.credential(
        verificationId: verificationId,
        smsCode: smsCode.trim(),
      );
      final userCred = await FirebaseAuth.instance.signInWithCredential(cred);
      final idToken = await userCred.user?.getIdToken();
      await FirebaseAuth.instance.signOut();
      if (idToken == null || idToken.isEmpty) {
        throw ApiException('Could not verify OTP token. Please try again.');
      }
      return idToken;
    } on FirebaseAuthException catch (e) {
      throw ApiException(_friendlyFirebasePhoneError(e));
    }
  }

  String _friendlyFirebasePhoneError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-phone-number':
        return 'Please enter a valid phone number.';
      case 'invalid-verification-code':
        return 'Invalid OTP code. Please check and try again.';
      case 'session-expired':
        return 'OTP has expired. Please tap Resend.';
      case 'too-many-requests':
        return 'Too many OTP attempts. Please wait a bit and try again.';
      case 'quota-exceeded':
        return 'SMS quota exceeded. Please try again later.';
      default:
        return e.message ?? 'Phone verification failed (${e.code}).';
    }
  }

  Future<AuthUser> login({
    required String identity,
    required String password,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/app/auth/login',
        data: {
          'identity': identity.trim(),
          'password': password,
        },
      );
      return _handleAuthResponse(res.data as Map<String, dynamic>);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<AuthUser> verifyOtp({
    required String mobile,
    required String otp,
    required String action,
    String? newPassword,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/app/auth/otp',
        data: {
          'action': action,
          'mobile': mobile.trim(),
          'otp': otp.trim(),
          'new_password': ?newPassword,
        },
      );
      return _handleAuthResponse(res.data as Map<String, dynamic>);
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<void> logoutOtherDevice({
    required String logoutToken,
    required String sessionId,
  }) async {
    try {
      final res = await _dio.post(
        '/api/v1/app/auth/sessions/logout-other',
        data: {
          'logout_token': logoutToken,
          'id': sessionId,
        },
      );
      final body = res.data as Map<String, dynamic>;
      if (body['error'] == true) {
        throw ApiException(
          body['message']?.toString() ?? 'Could not log out device.',
        );
      }
    } on DioException catch (e) {
      // 404 means that device was already logged out — safe to retry login.
      if (e.response?.statusCode == 404) return;
      throw ApiClient.parseError(e);
    }
  }

  Future<List<AppSessionItem>> fetchSessions() async {
    try {
      final res = await _dio.get('/api/v1/app/auth/sessions');
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      final raw = data['sessions'] as List? ?? const [];
      return raw
          .whereType<Map<String, dynamic>>()
          .map(AppSessionItem.fromJson)
          .toList();
    } catch (e) {
      throw ApiClient.parseError(e);
    }
  }

  Future<bool> logoutSession(String sessionId) async {
    try {
      final res = await _dio.post(
        '/api/v1/app/auth/sessions/logout',
        data: {'id': sessionId},
      );
      final body = res.data as Map<String, dynamic>;
      final data = body['data'] as Map<String, dynamic>? ?? {};
      return data['current'] == true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return false;
      throw ApiClient.parseError(e);
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post('/api/v1/app/auth/logout');
    } catch (_) {
      // Clear local credentials even if the network call fails.
    } finally {
      await _storage.clearSession();
    }
  }

  Future<AuthUser> _handleAuthResponse(Map<String, dynamic> body) async {
    if (body['error'] == true) {
      throw ApiException(body['message']?.toString() ?? 'Authentication failed.');
    }
    final data = body['data'] as Map<String, dynamic>? ?? {};
    final token = data['token']?.toString();
    if (token != null && token.isNotEmpty) {
      await _storage.saveToken(token);
    } else {
      await _storage.clearToken();
      await _storage.markExistingUser();
    }
    final userJson = data['user'] as Map<String, dynamic>? ?? {};
    final user = AuthUser.fromJson(userJson);
    await _storage.saveUserJson(user.toJson());
    return user;
  }
}
