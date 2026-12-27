import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

typedef BackgroundCityStatus = ({
  bool enabled,
  bool authorized,
  bool available,
});

class BackgroundCityService {
  static const _channel = MethodChannel('kz.dauam/background_city');
  static const _unavailable = (
    enabled: false,
    authorized: false,
    available: false,
  );
  static final status = ValueNotifier<BackgroundCityStatus>(_unavailable);

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  static void listenForChanges(VoidCallback? onCityChanged) {
    if (!supported) return;
    _channel.setMethodCallHandler(
      onCityChanged == null
          ? null
          : (call) async {
              if (call.method == 'cityChanged') onCityChanged();
              if (call.method == 'statusChanged') await refresh();
            },
    );
  }

  static Future<BackgroundCityStatus> refresh() async {
    if (!supported) return _unavailable;
    try {
      return await _read('status');
    } on MissingPluginException {
      return _unavailable;
    } on PlatformException {
      return _unavailable;
    }
  }

  static Future<BackgroundCityStatus> _read(
    String method, [
    bool? enabled,
  ]) async {
    final data = await _channel.invokeMapMethod<String, bool>(method, enabled);
    final next = (
      enabled: data?['enabled'] == true,
      authorized: data?['authorized'] == true,
      available: data?['available'] == true,
    );
    status.value = next;
    return next;
  }

  static Future<void> setEnabled(bool enabled) async {
    if (supported) await _read('setEnabled', enabled);
  }

  static Future<void> openSettings() =>
      _channel.invokeMethod<void>('openSettings');
}
