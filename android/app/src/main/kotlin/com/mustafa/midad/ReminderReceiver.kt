package com.mustafa.midad

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * Local reminder scheduling + delivery (report items 3-6..3-8 and
 * the MY_PACKAGE_REPLACED note).
 *
 * This file is the notifications-owned replacement for the
 * ReminderScheduler/ReminderReceiver classes that used to live
 * inside MainActivity.kt. The class names carry a Midad prefix so
 * the project compiles while MainActivity still contains the old
 * classes; MainActivity only needs its "schedule" channel handler
 * pointed at [MidadReminderScheduler.scheduleAll] (and the old
 * classes deleted) for fresh syncs to use this implementation.
 * Boot and package-replaced broadcasts already land here via the
 * manifest, so rescheduling after reboot/update uses this code
 * either way. Both implementations share the same
 * SharedPreferences key and alarm request codes (ids 1..4), so
 * switching over never duplicates alarms.
 *
 * Fixes over the old implementation:
 *  - 3-8: when a reminder fires, ONLY that reminder is
 *    rescheduled, to its next allowed day strictly after the
 *    occurrence that just fired. The other reminders keep today's
 *    alarm, so same-time reminders no longer cancel each other.
 *  - 3-7: the quote reminder carries a per-date map prepared by
 *    Dart; the body is chosen for the day the notification is
 *    actually delivered, with a generic fallback once the prepared
 *    horizon runs out instead of a stale repeated quote.
 *  - MY_PACKAGE_REPLACED: reminders are rescheduled after the app
 *    is updated, not only after reboot.
 */
object MidadReminderScheduler {
    const val CHANNEL_ID = "midad_reminders"
    private const val PREFS_NAME = "midad"
    private const val PREFS_KEY = "midad_reminders"
    private const val EXTRA_ID = "id"
    private const val EXTRA_TITLE = "title"
    private const val EXTRA_BODY = "body"
    private const val EXTRA_SCHEDULED_FOR = "scheduledFor"

    /** Persists [items] and (re)schedules every reminder. */
    fun scheduleAll(context: Context, items: List<Map<String, Any>>) {
        val arr = JSONArray()
        for (item in items) {
            val obj = JSONObject()
            obj.put("id", (item["id"] as? Number)?.toInt() ?: 0)
            obj.put("title", item["title"] as? String ?: "")
            obj.put("body", item["body"] as? String ?: "")
            obj.put("hour", (item["hour"] as? Number)?.toInt() ?: 20)
            obj.put("minute", (item["minute"] as? Number)?.toInt() ?: 0)
            val days = JSONArray()
            (item["days"] as? List<*>)?.forEach {
                days.put((it as? Number)?.toInt() ?: 1)
            }
            obj.put("days", days)
            val quotes = item["quotesByDate"] as? Map<*, *>
            if (!quotes.isNullOrEmpty()) {
                val byDate = JSONObject()
                for ((date, text) in quotes) {
                    if (date is String && text is String) byDate.put(date, text)
                }
                if (byDate.length() > 0) obj.put("quotesByDate", byDate)
            }
            arr.put(obj)
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit().putString(PREFS_KEY, arr.toString()).apply()
        // Cancel previous alarms (ids 1..4) then schedule current set.
        for (id in 1..4) cancel(context, id)
        for (i in 0 until arr.length()) scheduleOne(context, arr.getJSONObject(i))
    }

    /** Reschedules every stored reminder (boot / package replaced). */
    fun rescheduleAll(context: Context) {
        val arr = storedItems(context) ?: return
        for (i in 0 until arr.length()) scheduleOne(context, arr.getJSONObject(i))
    }

    /**
     * Reschedules only reminder [id], to its next allowed occurrence
     * strictly after [firedForMillis] (the occurrence that just
     * fired) and strictly in the future. Other reminders' alarms
     * for today are untouched (report item 3-8).
     */
    fun rescheduleOne(context: Context, id: Int, firedForMillis: Long) {
        val item = storedItem(context, id) ?: return
        scheduleOne(context, item, notBeforeMillis = firedForMillis)
    }

    /** The stored reminder definition for [id], if it still exists. */
    fun storedItem(context: Context, id: Int): JSONObject? {
        val arr = storedItems(context) ?: return null
        for (i in 0 until arr.length()) {
            val obj = arr.getJSONObject(i)
            if (obj.optInt("id") == id) return obj
        }
        return null
    }

    private fun storedItems(context: Context): JSONArray? {
        val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .getString(PREFS_KEY, null) ?: return null
        return try {
            JSONArray(raw)
        } catch (_: Exception) {
            null
        }
    }

    /**
     * Body to show for [item] on [day]: the prepared quote for that
     * local date when present, otherwise the stored (generic) body.
     */
    fun bodyForDay(item: JSONObject, day: Calendar): String {
        val quotes = item.optJSONObject("quotesByDate")
        if (quotes != null) {
            val key = "%04d-%02d-%02d".format(
                day.get(Calendar.YEAR),
                day.get(Calendar.MONTH) + 1,
                day.get(Calendar.DAY_OF_MONTH)
            )
            val quote = quotes.optString(key)
            if (quote.isNotEmpty()) return quote
        }
        return item.optString("body")
    }

    private fun pendingIntent(
        context: Context,
        obj: JSONObject,
        triggerAtMillis: Long
    ): PendingIntent {
        val intent = Intent(context, MidadReminderReceiver::class.java).apply {
            putExtra(EXTRA_ID, obj.optInt("id"))
            putExtra(EXTRA_TITLE, obj.optString("title"))
            putExtra(EXTRA_BODY, obj.optString("body"))
            putExtra(EXTRA_SCHEDULED_FOR, triggerAtMillis)
        }
        return PendingIntent.getBroadcast(
            context, obj.optInt("id"), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun cancel(context: Context, id: Int) {
        // Alarms left by the old MainActivity implementation point
        // at its receiver component; once that class is removed
        // (see the MainActivity patch) they are inert, and the
        // same request codes here replace them going forward.
        val intent = Intent(context, MidadReminderReceiver::class.java)
        val pi = PendingIntent.getBroadcast(
            context, id, intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pi != null) {
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager)
                .cancel(pi)
            pi.cancel()
        }
    }

    private fun scheduleOne(
        context: Context,
        obj: JSONObject,
        notBeforeMillis: Long = 0L
    ) {
        val days = obj.optJSONArray("days") ?: JSONArray()
        val allowed = mutableSetOf<Int>()
        for (i in 0 until days.length()) allowed.add(days.optInt(i)) // 1=Mon..7=Sun
        val threshold = maxOf(System.currentTimeMillis(), notBeforeMillis)
        val cal = Calendar.getInstance()
        cal.set(Calendar.HOUR_OF_DAY, obj.optInt("hour", 20))
        cal.set(Calendar.MINUTE, obj.optInt("minute", 0))
        cal.set(Calendar.SECOND, 0)
        cal.set(Calendar.MILLISECOND, 0)
        // Advance to the next allowed day/time strictly after the
        // threshold. Starting from today and stepping a day at a
        // time covers the weekly pattern within 8 steps.
        var guard = 0
        while (guard++ < 8) {
            val dow = cal.get(Calendar.DAY_OF_WEEK) // 1=Sun..7=Sat
            val iso = if (dow == Calendar.SUNDAY) 7 else dow - 1
            if (cal.timeInMillis > threshold &&
                (allowed.isEmpty() || allowed.contains(iso))
            ) break
            cal.add(Calendar.DAY_OF_YEAR, 1)
        }
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        // Inexact alarm: no SCHEDULE_EXACT_ALARM permission needed.
        am.setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP, cal.timeInMillis,
            pendingIntent(context, obj, cal.timeInMillis)
        )
    }
}

class MidadReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
        ) {
            MidadReminderScheduler.rescheduleAll(context)
            return
        }
        val id = intent.getIntExtra("id", 0)
        val firedFor = intent.getLongExtra("scheduledFor", 0L)
        // The stored definition is authoritative (freshest title,
        // quote map and on/off state); intent extras are only a
        // fallback if the stored copy is unreadable.
        val stored = MidadReminderScheduler.storedItem(context, id)
        if (stored != null) {
            val title = stored.optString("title").ifEmpty { "مداد" }
            val body = MidadReminderScheduler.bodyForDay(
                stored, Calendar.getInstance()
            )
            notify(context, id, title, body)
        } else if (intent.hasExtra("title")) {
            // No stored definition for this id: either reminders
            // were turned off (a stored list exists without this
            // id -> stay silent) or storage is unreadable (no list
            // at all -> fall back to the intent extras).
            val raw = context.getSharedPreferences("midad", Context.MODE_PRIVATE)
                .getString("midad_reminders", null)
            if (raw == null) {
                notify(
                    context, id,
                    intent.getStringExtra("title") ?: "مداد",
                    intent.getStringExtra("body") ?: ""
                )
            }
        }
        // Reschedule only the reminder that fired (report item 3-8);
        // same-time reminders still pending today keep their alarms.
        MidadReminderScheduler.rescheduleOne(context, id, firedFor)
    }

    private fun notify(context: Context, id: Int, title: String, body: String) {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            // Permission denied: the system would drop the
            // notification anyway. Scheduling continues so reminders
            // resume if the user grants it later.
            return
        }
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(
                    MidadReminderScheduler.CHANNEL_ID, "مداد",
                    NotificationManager.IMPORTANCE_DEFAULT
                )
            )
        }
        val open = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pi = PendingIntent.getActivity(
            context, id, open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            Notification.Builder(context, MidadReminderScheduler.CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION") Notification.Builder(context)
        }
        val notification = builder
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setContentIntent(pi)
            .setAutoCancel(true)
            .build()
        nm.notify(id, notification)
    }
}
