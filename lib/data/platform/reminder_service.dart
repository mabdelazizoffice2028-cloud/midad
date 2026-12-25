import 'package:flutter/services.dart';

import '../../core/strings/app_strings.dart';
import '../repositories/midad_store.dart';

/// Reminder scheduling behind a platform adapter (PRD Phase 3).
/// Local reminders via Android AlarmManager + NotificationManager platform
/// channel (no internet, no plugin). Opt-in, off by default (BRD §13).
/// Notification text is generic unless the user explicitly enables
/// private content.
///
/// Report item 3-7: the quote reminder no longer freezes today's
/// quote at sync time. [sync] prepares the quote for each of the
/// next [quoteHorizonDays] days keyed by local date, and the
/// Android receiver picks the entry for the day it actually fires.
/// If the app is not opened within the horizon, the receiver falls
/// back to the generic body instead of repeating a stale quote.
///
/// Report item 3-6: [requestPermission] resolves with the user's
/// real answer (the Android side must complete the channel result
/// from `onRequestPermissionsResult`, not before it). [hasPermission]
/// and [openNotificationSettings] let the settings UI show the true
/// state and offer a route to system settings after a denial; both
/// degrade to `false` until the Android side implements them.
class ReminderService {
  ReminderService._();
  static const _channel = MethodChannel('midad/reminders');

  /// How many days of quotes are prepared at each sync.
  static const int quoteHorizonDays = 14;

  /// Local-date key (`yyyy-MM-dd`) shared with the Android receiver.
  static String dateKey(DateTime day) {
    final y = day.year.toString().padLeft(4, '0');
    final m = day.month.toString().padLeft(2, '0');
    final d = day.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// The schedule payload sent over the channel. Extracted from
  /// [sync] so the quote horizon and privacy rules are testable
  /// without a platform channel.
  static List<Map<String, Object>> buildItems(
    MidadStore store, {
    DateTime? today,
  }) {
    final p = store.prefs;
    final items = <Map<String, Object>>[];
    if (!p.notificationsEnabled || p.notifPaused) return items;

    void add(
      int id,
      bool on,
      String title,
      String body, {
      Map<String, String>? quotesByDate,
    }) {
      if (!on) return;
      items.add({
        'id': id,
        'title': title,
        'body': body,
        'hour': p.notifHour,
        'minute': p.notifMinute,
        'days': p.notifDays,
        if (quotesByDate != null && quotesByDate.isNotEmpty)
          'quotesByDate': quotesByDate,
      });
    }

    add(1, p.notifReading, AppStrings.appName, AppStrings.notifReadingBody);
    add(2, p.notifWriting, AppStrings.appName, AppStrings.notifWritingBody);

    // Private quote text is prepared per day only when the user
    // explicitly enabled private notification content; otherwise
    // the body stays generic and no quote text leaves the store.
    Map<String, String>? quotesByDate;
    if (p.notifQuote && p.notifPrivateContent) {
      final first = today ?? DateTime.now();
      quotesByDate = {};
      for (var offset = 0; offset < quoteHorizonDays; offset++) {
        final day = DateTime(first.year, first.month, first.day + offset);
        final quote = store.quoteOfDay(day);
        if (quote != null) quotesByDate[dateKey(day)] = '«${quote.text}»';
      }
    }
    add(
      3,
      p.notifQuote,
      AppStrings.quoteOfDay,
      // Generic fallback: used when private content is off, when no
      // quote exists, and after the prepared horizon runs out.
      AppStrings.notifQuoteBody,
      quotesByDate: quotesByDate,
    );
    add(4, p.notifData, AppStrings.appName, AppStrings.notifDataBody);
    return items;
  }

  static Future<void> sync(MidadStore store) async {
    try {
      await _channel.invokeMethod('schedule', {'items': buildItems(store)});
    } catch (_) {
      // Unsupported platform / permission denied: core app unaffected.
    }
  }

  /// Requests POST_NOTIFICATIONS and resolves with the user's real
  /// answer. Returns false on denial or unsupported platform —
  /// never a premature success (report item 3-6).
  static Future<bool> requestPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Whether notifications are currently allowed, for showing the
  /// true state in settings instead of assuming the toggle worked.
  static Future<bool> hasPermission() async {
    try {
      return await _channel.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens this app's system notification settings, the recovery
  /// route after the user denied the permission (report item 3-6).
  static Future<bool> openNotificationSettings() async {
    try {
      return await _channel.invokeMethod<bool>('openNotificationSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }
}
