import 'package:dio/dio.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/auth/presentation/widgets/auth_widgets.dart';
import '../network/api_client.dart';

class PushService {
  PushService._();
  static final PushService instance = PushService._();

  static const _promptDismissedKey = 'dd_push_prompt_dismissed_v1';
  static const _pushEnabledKey = 'dd_push_enabled_v1';

  final Dio _dio = ApiClient.instance.dio;
  bool _foregroundListening = false;

  Future<bool> shouldShowPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(_pushEnabledKey) ?? false;
    final dismissed = prefs.getBool(_promptDismissedKey) ?? false;
    return !enabled && !dismissed;
  }

  Future<void> dismissPrompt() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_promptDismissedKey, true);
  }

  Future<bool> enableOrderPushNotifications(BuildContext context) async {
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final granted =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!granted) {
        if (context.mounted) {
          showAuthSnackBar(
            context,
            'Notification permission was denied. You can enable it in Settings.',
          );
        }
        return false;
      }

      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _dio.post('/api/v1/push', data: {'token': token});
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_pushEnabledKey, true);
      await prefs.setBool(_promptDismissedKey, true);

      listenForegroundMessages(context);
      return true;
    } catch (_) {
      return false;
    }
  }

  void listenForegroundMessages(BuildContext context) {
    if (_foregroundListening) return;
    _foregroundListening = true;
    FirebaseMessaging.onMessage.listen((RemoteMessage msg) {
      final title = msg.notification?.title ?? '';
      final body = msg.notification?.body ?? '';
      final text = [title, body].where((s) => s.isNotEmpty).join(': ');
      if (text.isNotEmpty && context.mounted) {
        showAuthSnackBar(context, text, isError: false);
      }
    });
  }
}
