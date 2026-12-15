import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../config/api_config.dart';
import '../storage/auth_storage.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? data;

  ApiException(this.message, {this.statusCode, this.data});

  @override
  String toString() => message;
}

class ApiClient {
  static String get _deviceName {
    if (Platform.isAndroid) return 'Android Device';
    if (Platform.isIOS) return 'iOS Device';
    return Platform.operatingSystem;
  }

  ApiClient._() {
    dio = Dio(
      BaseOptions(
        baseUrl: ApiConfig.baseUrl,
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 20),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
          'X-Device-Name': _deviceName,
        },
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await AuthStorage.instance.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }

          final cookies = await AuthStorage.instance.getCookies();
          if (cookies.isNotEmpty) {
            options.headers['Cookie'] =
                cookies.entries.map((e) => '${e.key}=${e.value}').join('; ');
            final method = options.method.toUpperCase();
            if (method != 'GET' && method != 'HEAD' && method != 'OPTIONS') {
              final csrf = cookies['csrf_token'];
              if (csrf != null && csrf.isNotEmpty) {
                options.headers['X-CSRF-Token'] = csrf;
              }
            }
          }
          handler.next(options);
        },
        onResponse: (response, handler) async {
          await _persistSetCookies(response.headers.map['set-cookie']);
          handler.next(response);
        },
        onError: (error, handler) async {
          await _persistSetCookies(error.response?.headers.map['set-cookie']);
          final req = error.requestOptions;
          final isGet = req.method.toUpperCase() == 'GET';
          final alreadyRetried = req.extra['_retried'] == true;
          final isTransient =
              error.type == DioExceptionType.connectionError ||
              error.type == DioExceptionType.connectionTimeout ||
              error.type == DioExceptionType.receiveTimeout ||
              error.type == DioExceptionType.unknown;
          if (isGet && !alreadyRetried && isTransient) {
            req.extra['_retried'] = true;
            await Future<void>.delayed(const Duration(milliseconds: 300));
            try {
              final res = await dio.fetch<dynamic>(req);
              handler.resolve(res);
              return;
            } catch (_) {
              // Fall through to original error handler.
            }
          }
          if (error.response?.statusCode == 401) {
            final path = req.path;
            final isAuthEndpoint = path.contains('/auth/login') ||
                path.contains('/auth/register') ||
                path.contains('/auth/otp') ||
                path.contains('/auth/sessions/logout-other');
            if (!isAuthEndpoint && !_sessionExpiredInFlight) {
              _sessionExpiredInFlight = true;
              await AuthStorage.instance.clearSession();
              onSessionExpired?.call();
              Future<void>.delayed(const Duration(seconds: 2), () {
                _sessionExpiredInFlight = false;
              });
            }
          }
          handler.next(error);
        },
      ),
    );
  }

  static final ApiClient instance = ApiClient._();
  late final Dio dio;

  VoidCallback? onSessionExpired;
  bool _sessionExpiredInFlight = false;
  Future<void> _cookieWriteChain = Future.value();

  Future<void> _persistSetCookies(List<String>? setCookies) {
    if (setCookies == null || setCookies.isEmpty) return Future.value();
    _cookieWriteChain = _cookieWriteChain.then((_) async {
      final current = await AuthStorage.instance.getCookies();
      var changed = false;

      for (final raw in setCookies) {
        final parts = raw.split(';');
        final firstPart = parts.first.trim();
        final eqIdx = firstPart.indexOf('=');
        if (eqIdx <= 0) continue;
        final name = firstPart.substring(0, eqIdx).trim();
        final value = firstPart.substring(eqIdx + 1).trim();
        final isMaxAgeZero = parts.skip(1).any(
              (attr) => attr.trim().toLowerCase() == 'max-age=0',
            );
        if (value.isEmpty || isMaxAgeZero) {
          if (current.remove(name) != null) changed = true;
        } else {
          if (current[name] != value) {
            current[name] = value;
            changed = true;
          }
        }
      }

      if (changed) {
        await AuthStorage.instance.saveCookies(current);
      }
    }).catchError((_) {});
    return _cookieWriteChain;
  }

  static ApiException parseError(Object error) {
    if (error is DioException) {
      final res = error.response;
      final body = res?.data;
      if (body is Map<String, dynamic>) {
        final msg = body['message']?.toString();
        final rawData = body['data'];
        final data = (body['sessions'] != null || body['logout_token'] != null)
            ? body
            : (rawData is Map<String, dynamic> ? rawData : body);
        return ApiException(
          msg != null && msg.isNotEmpty
              ? msg
              : 'Request failed (${res?.statusCode ?? 'network error'})',
          statusCode: res?.statusCode,
          data: data,
        );
      }
      if (error.type == DioExceptionType.connectionTimeout ||
          error.type == DioExceptionType.connectionError) {
        return ApiException(
          'Unable to reach ${ApiConfig.baseUrl}. Please check your internet connection.',
          statusCode: res?.statusCode,
        );
      }
      return ApiException(
        error.message ?? 'Unexpected network error.',
        statusCode: res?.statusCode,
      );
    }
    return ApiException(error.toString());
  }
}
