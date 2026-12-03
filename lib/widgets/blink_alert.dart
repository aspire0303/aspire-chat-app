import 'dart:async';
import 'package:flutter/material.dart';

/// One shared clock: every blinking item in the app flips at the same moment,
/// so all alerts (notice, complaint, pending fee, notification, leave) blink
/// with the same frequency. Change [halfCycle] to speed up or slow down ALL blinks.
class BlinkClock {
  BlinkClock._();

  static const Duration halfCycle = Duration(milliseconds: 350);
  static final ValueNotifier<bool> on = ValueNotifier<bool>(true);
  static Timer? _timer;
  static int _users = 0;

  static void acquire() {
    _users++;
    _timer ??= Timer.periodic(halfCycle, (_) => on.value = !on.value);
  }

  static void release() {
    _users--;
    if (_users <= 0) {
      _users = 0;
      _timer?.cancel();
      _timer = null;
    }
  }
}

/// Wrap any card, badge or icon: BlinkAlert(active: hasNew, child: ...)
class BlinkAlert extends StatefulWidget {
  final bool active;
  final Widget child;
  final double dimOpacity;

  const BlinkAlert({
    super.key,
    required this.active,
    required this.child,
    this.dimOpacity = 0.25,
  });

  @override
  State<BlinkAlert> createState() => _BlinkAlertState();
}

class _BlinkAlertState extends State<BlinkAlert> {
  @override
  void initState() {
    super.initState();
    if (widget.active) BlinkClock.acquire();
  }

  @override
  void didUpdateWidget(covariant BlinkAlert oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      BlinkClock.acquire();
    } else if (!widget.active && oldWidget.active) {
      BlinkClock.release();
    }
  }

  @override
  void dispose() {
    if (widget.active) BlinkClock.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return ValueListenableBuilder<bool>(
      valueListenable: BlinkClock.on,
      child: widget.child,
      builder: (context, visible, child) =>
          Opacity(opacity: visible ? 1.0 : widget.dimOpacity, child: child),
    );
  }
}