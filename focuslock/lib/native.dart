import 'package:flutter/services.dart';

class AppInfo {
  final String package, label;
  final Uint8List icon;
  AppInfo(this.package, this.label, this.icon);
}

class Native {
  static const _c = MethodChannel('focuslock');

  static Future<bool> isDeviceOwner() async =>
      await _c.invokeMethod<bool>('isDeviceOwner') ?? false;

  static Future<List<AppInfo>> listApps() async {
    final l = await _c.invokeListMethod<Map>('listApps') ?? [];
    return l
        .map(
          (m) => AppInfo(
            m['package'] as String,
            m['label'] as String,
            m['icon'] as Uint8List,
          ),
        )
        .toList();
  }

  static Future<void> start(int durationMs, List<String> packages) => _c
      .invokeMethod('start', {'durationMs': durationMs, 'packages': packages});

  static Future<Map> state() async => await _c.invokeMapMethod('state') ?? {};
  static Future<void> ack() => _c.invokeMethod('ack');
  static Future<void> launch(String p) =>
      _c.invokeMethod('launch', {'package': p});
  static Future<void> dial() => _c.invokeMethod('dial');
  static Future<void> permsSeen() => _c.invokeMethod('permsSeen');
  static Future<Map> fallbackStatus() async =>
      await _c.invokeMapMethod('fallbackStatus') ?? {};
  static Future<void> requestFallback(String kind) =>
      _c.invokeMethod('requestFallbackPermissions', {'kind': kind});
}
