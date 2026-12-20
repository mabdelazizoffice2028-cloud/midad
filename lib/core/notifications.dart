import 'package:flutter/services.dart';

import '../core/strings/app_strings.dart';
import '../data/repositories/midad_store.dart';

/// Local reminders via Android AlarmManager + NotificationManager platform
/// channel (no internet, no plugin). Opt-in, off by default (BRD §13).
/// Notification text is generic unless the user explicitly enables
/// private content.
class ReminderService {
  ReminderService._();
  static const _channel = MethodChannel('midad/reminders');

  static Future<void> sync(MidadStore store) async {
    final p = store.prefs;
    final items = <Map<String, Object>>[];
    if (p.notificationsEnabled && !p.notifPaused) {
      void add(int id, bool on, String title, String body) {
        if (!on) return;
        items.add({
          'id': id,
          'title': title,
          'body': body,
          'hour': p.notifHour,
          'minute': p.notifMinute,
          'days': p.notifDays,
        });
      }

      final quote = store.quoteOfDay();
      add(1, p.notifReading, AppStrings.appName, AppStrings.notifReadingBody);
      add(2, p.notifWriting, AppStrings.appName, AppStrings.notifWritingBody);
      add(
        3,
        p.notifQuote,
        AppStrings.quoteOfDay,
        (p.notifPrivateContent && quote != null)
            ? '«${quote.text}»'
            : AppStrings.notifQuoteBody,
      );
      add(4, p.notifData, AppStrings.appName, AppStrings.notifDataBody);
    }
    try {
      await _channel.invokeMethod('schedule', {'items': items});
    } catch (_) {
      // Unsupported platform / permission denied: core app unaffected.
    }
  }

  static Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }
}
