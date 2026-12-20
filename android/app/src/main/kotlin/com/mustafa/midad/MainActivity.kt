package com.mustafa.midad

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * مداد (Midad) — personal offline library app.
 * Persistence: single JSON in SharedPreferences via "midad/prefs".
 * Reminders: local AlarmManager notifications via "midad/reminders"
 * (opt-in, generic text). No network, no INTERNET permission.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val prefs = getSharedPreferences("midad", Context.MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "midad/prefs")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "get" -> result.success(prefs.getString(call.argument<String>("key"), null))
                    "set" -> {
                        prefs.edit()
                            .putString(call.argument<String>("key"), call.argument<String>("value"))
                            .apply()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "midad/reminders")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                            PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7001)
                        }
                        result.success(true)
                    }
                    "schedule" -> {
                        val items = call.argument<List<Map<String, Any>>>("items") ?: emptyList()
                        ReminderScheduler.scheduleAll(this, items)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}

object ReminderScheduler {
    const val CHANNEL_ID = "midad_reminders"

    fun scheduleAll(context: Context, items: List<Map<String, Any>>) {
        val prefs = context.getSharedPreferences("midad", Context.MODE_PRIVATE)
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
            arr.put(obj)
        }
        prefs.edit().putString("midad_reminders", arr.toString()).apply()
        // Cancel previous alarms (ids 1..4) then schedule current set.
        for (id in 1..4) cancel(context, id)
        for (i in 0 until arr.length()) scheduleOne(context, arr.getJSONObject(i))
    }

    fun rescheduleFromPrefs(context: Context) {
        val raw = context.getSharedPreferences("midad", Context.MODE_PRIVATE)
            .getString("midad_reminders", null) ?: return
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) scheduleOne(context, arr.getJSONObject(i))
        } catch (_: Exception) {
        }
    }

    private fun pendingIntent(context: Context, obj: JSONObject): PendingIntent {
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            putExtra("id", obj.optInt("id"))
            putExtra("title", obj.optString("title"))
            putExtra("body", obj.optString("body"))
        }
        return PendingIntent.getBroadcast(
            context, obj.optInt("id"), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    private fun cancel(context: Context, id: Int) {
        val intent = Intent(context, ReminderReceiver::class.java)
        val pi = PendingIntent.getBroadcast(
            context, id, intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)
        if (pi != null) {
            (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(pi)
            pi.cancel()
        }
    }

    private fun scheduleOne(context: Context, obj: JSONObject) {
        val days = obj.optJSONArray("days") ?: JSONArray()
        val allowed = mutableSetOf<Int>()
        for (i in 0 until days.length()) allowed.add(days.optInt(i)) // 1=Mon..7=Sun
        val cal = Calendar.getInstance()
        cal.set(Calendar.HOUR_OF_DAY, obj.optInt("hour", 20))
        cal.set(Calendar.MINUTE, obj.optInt("minute", 0))
        cal.set(Calendar.SECOND, 0)
        // Advance to the next allowed day/time.
        var guard = 0
        while (guard++ < 8) {
            val dow = cal.get(Calendar.DAY_OF_WEEK) // 1=Sun..7=Sat
            val iso = if (dow == Calendar.SUNDAY) 7 else dow - 1
            if (cal.timeInMillis > System.currentTimeMillis() &&
                (allowed.isEmpty() || allowed.contains(iso))) break
            cal.add(Calendar.DAY_OF_YEAR, 1)
        }
        val am = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        // Inexact alarm: no SCHEDULE_EXACT_ALARM permission needed.
        am.setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP, cal.timeInMillis, pendingIntent(context, obj))
    }
}

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == Intent.ACTION_BOOT_COMPLETED) {
            ReminderScheduler.rescheduleFromPrefs(context)
            return
        }
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE)
            as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(
                NotificationChannel(
                    ReminderScheduler.CHANNEL_ID, "مداد",
                    NotificationManager.IMPORTANCE_DEFAULT))
        }
        val open = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pi = PendingIntent.getActivity(
            context, intent.getIntExtra("id", 0), open,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            android.app.Notification.Builder(context, ReminderScheduler.CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION") android.app.Notification.Builder(context)
        }
        val notification = builder
            .setSmallIcon(android.R.drawable.ic_dialog_info)
            .setContentTitle(intent.getStringExtra("title") ?: "مداد")
            .setContentText(intent.getStringExtra("body") ?: "")
            .setContentIntent(pi)
            .setAutoCancel(true)
            .build()
        nm.notify(intent.getIntExtra("id", 0), notification)
        // Schedule the next occurrence.
        ReminderScheduler.rescheduleFromPrefs(context)
    }
}
