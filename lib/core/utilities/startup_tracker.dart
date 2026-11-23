import 'dart:developer' as dev;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class StartupTracker {
  static final Stopwatch stopwatch = Stopwatch()..start();
  static const MethodChannel _channel = MethodChannel(
    'com.dulmina.moneymanager/reminders',
  );
  static final Set<String> _markedEvents = {};

  static void mark(String event) {
    if (_markedEvents.contains(event)) return;
    _markedEvents.add(event);
    final ms = stopwatch.elapsedMilliseconds;
    dev.log('[PERF_TIMING] $event: ${ms}ms');
    debugPrint('[PERF_TIMING] $event: ${ms}ms');
    try {
      _channel.invokeMethod('recordTiming', {
        'event': event,
        'elapsed': ms,
      }).ignore();
    } catch (_) {}
  }
}
