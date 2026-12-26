import 'dart:io';

import 'package:flutter/services.dart';

/// Communicates with the native Linux GTK3 runner to drive frameless
/// integrated window dragging and window buttons (minimize, maximize, close).
class DesktopWindowChannel {
  static const MethodChannel _channel =
      MethodChannel('com.lumaaudio.luma_audio/window');

  static bool get isSupported => Platform.isLinux;

  static Future<void> startDrag() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('startDrag');
    } catch (_) {}
  }

  static Future<void> minimize() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('minimize');
    } catch (_) {}
  }

  static Future<void> toggleMaximize() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('toggleMaximize');
    } catch (_) {}
  }

  static Future<void> close() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('close');
    } catch (_) {}
  }
}
