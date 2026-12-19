import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'erp_api.dart';
import 'push_config.dart';

// Push notifications. Registers this phone with the school server after sign-in.
// App closed or in the background: Android shows the notification with sound by itself.
// App open: a banner is shown by the caller, plus a short vibration and alert tone.
// Whenever the app is opened, the server is told, which stops the 10-minute reminders.
class _SeenObserver with WidgetsBindingObserver {
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) PushService.markSeen();
  }
}

class PushService {
  static bool _started = false;
  static bool _observing = false;
  static final ValueNotifier<int> tick = ValueNotifier<int>(0);
  static void Function(String title, String body)? _onMessage;
  static const MethodChannel _native = MethodChannel('aspire/notify');

  // Plays the phone's notification tone when a push arrives while the app is open.
  static Future<void> _tone() async {
    try {
      await _native.invokeMethod('tone');
    } catch (_) {
      SystemSound.play(SystemSoundType.alert);
    }
  }

  // Opens this app's notification settings, so a user who refused can turn them on.
  static Future<void> openSettings() async {
    try {
      await _native.invokeMethod('settings');
    } catch (_) {}
  }

  static Future<void> start({required void Function(String title, String body) onMessage, void Function()? onDenied}) async {
    _onMessage = onMessage;
    if (!_observing) {
      _observing = true;
      WidgetsBinding.instance.addObserver(_SeenObserver());
    }
    markSeen();
    if (_started) {
      await _sync();
      return;
    }
    _started = true;
    try {
      if (Firebase.apps.isEmpty) await Firebase.initializeApp(options: aspireFirebaseOptions);
      final fm = FirebaseMessaging.instance;
      final perm = await fm.requestPermission(alert: true, badge: true, sound: true);
      if (perm.authorizationStatus == AuthorizationStatus.denied) onDenied?.call();
      FirebaseMessaging.onMessage.listen((m) {
        final n = m.notification;
        if (n == null) return;
        _tone();
        HapticFeedback.mediumImpact();
        tick.value++;
        _onMessage?.call(n.title ?? 'Aspire', n.body ?? '');
        markSeen();
      });
      fm.onTokenRefresh.listen(_register);
      await _sync();
    } catch (_) {
      _started = false;
    }
  }

  static Future<void> markSeen() async {
    try {
      await ErpApi.postAuth('/api/mobile/push', {'seen': true});
    } catch (_) {}
  }

  static Future<void> _sync() async {
    try {
      final t = await FirebaseMessaging.instance.getToken();
      if (t != null) await _register(t);
    } catch (_) {}
  }

  static Future<void> _register(String token) async {
    try {
      await ErpApi.postAuth('/api/mobile/push', {'token': token, 'platform': 'android'});
    } catch (_) {}
  }
}
