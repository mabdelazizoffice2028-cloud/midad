import 'package:flutter/services.dart';

/// FLAG_SECURE adapter (PRD Phase 3). Called on state transitions only,
/// never from build().
class PrivacyScreenAdapter {
  const PrivacyScreenAdapter([
    this._channel = const MethodChannel('midad/prefs'),
  ]);
  final MethodChannel _channel;
  Future<void> setSecure(bool secure) async {
    try {
      await _channel.invokeMethod('setSecure', {'secure': secure});
    } catch (_) {
      // Platform without the channel (tests/desktop): no-op, as before.
    }
  }
}
