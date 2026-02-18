import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:delivery_common/delivery_common.dart';
import 'package:delivery_ui/delivery_ui.dart';

/// Top-level background message handler (must be top-level, not a closure).
/// Called by FCM when the app is in background or terminated.
@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  debugPrint('FcmService: background message: ${message.messageId}');
}

/// Firebase Cloud Messaging service for the partner app.
///
/// All Firebase calls are wrapped in try/catch so the app compiles and runs
/// gracefully when Firebase is not yet configured (no google-services.json /
/// GoogleService-Info.plist). Once Firebase is configured the service becomes
/// fully functional.
class FcmService {
  FcmService._();

  /// Initialise FCM. Call after [DeliverySupabase.init] in main().
  static Future<void> init() async {
    try {
      // Register background handler first (required before any other FM call).
      FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);

      // Request permission (iOS prompt; Android 13+ prompt).
      final settings = await FirebaseMessaging.instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      debugPrint(
        'FcmService: permission status = ${settings.authorizationStatus}',
      );

      // Retrieve the FCM token and persist it to the profiles table.
      final token = await FirebaseMessaging.instance.getToken();
      debugPrint('FcmService: token = $token');
      if (token != null) {
        await _saveToken(token);
      }

      // Listen for token refreshes.
      FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
        debugPrint('FcmService: token refreshed');
        await _saveToken(newToken);
      });

      // Foreground messages are surfaced to UI via [handleForegroundMessages].
      debugPrint('FcmService: initialized successfully.');
    } catch (e) {
      // Firebase not configured (e.g. missing google-services.json).
      debugPrint('FcmService: init skipped — Firebase not configured: $e');
    }
  }

  /// Call this once from the root widget to handle foreground messages.
  /// Displays a [SnackBar] overlay when a message arrives while the app is open.
  static void handleForegroundMessages(BuildContext context) {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (!context.mounted) {
        return;
      }
      final title =
          message.notification?.title ??
          globalTranslationService.tr('partner.newOrderNotification');
      final body = message.notification?.body ?? '';
      showCustomSnackBar(
        context,
        message: body.isNotEmpty ? '$title\n$body' : title,
        variant: SnackBarVariant.info,
        icon: Icons.notifications_outlined,
      );
    });
  }

  // ---------------------------------------------------------------------------
  // Private helpers
  // ---------------------------------------------------------------------------

  static Future<void> _saveToken(String token) async {
    try {
      final uid = currentUserId;
      if (uid == null) {
        debugPrint('FcmService: no authenticated user — skipping token save.');
        return;
      }
      await DeliverySupabase.client
          .from('profiles')
          .update({'fcm_token': token})
          .eq('id', uid);
      debugPrint('FcmService: FCM token saved to profiles.');
    } catch (e) {
      debugPrint('FcmService: failed to save FCM token: $e');
    }
  }
}
