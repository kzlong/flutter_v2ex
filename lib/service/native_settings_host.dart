import 'dart:io';
import 'package:flutter/services.dart';

class NativeSettingsHost {
  const NativeSettingsHost();
  static const _channel = MethodChannel('vvex/coui_settings_host');
  bool get isAvailable => Platform.isAndroid;
  Future<String?> open(int id, Map<String, dynamic> state) =>
      _channel.invokeMethod<String>('open', {'id': id, 'state': state});
  Future<void> close(int id) =>
      _channel.invokeMethod<void>('close', {'id': id});
}
