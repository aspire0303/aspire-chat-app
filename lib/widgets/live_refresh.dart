import 'dart:async';
import 'package:flutter/widgets.dart';

/// Calls [onTick] every few seconds while the app is open, and once more
/// whenever the app comes back to the foreground. Skips a tick if the
/// previous one is still running, so slow networks never pile up requests.
class LiveRefresh with WidgetsBindingObserver {
  LiveRefresh(this.onTick, {this.every = const Duration(seconds: 15)});

  final Future<void> Function() onTick;
  final Duration every;
  Timer? _timer;
  bool _busy = false;
  bool _foreground = true;

  void start() {
    stop();
    WidgetsBinding.instance.addObserver(this);
    _timer = Timer.periodic(every, (_) => _go());
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
    WidgetsBinding.instance.removeObserver(this);
  }

  Future<void> _go() async {
    if (_busy || !_foreground) return;
    _busy = true;
    try {
      await onTick();
    } catch (_) {
      // a failed background refresh is silent; the next tick tries again
    } finally {
      _busy = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) _go();
  }
}