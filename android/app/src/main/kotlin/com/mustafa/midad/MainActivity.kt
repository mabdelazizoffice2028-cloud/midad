package com.mustafa.midad

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * مداد (Midad) — personal offline library app.
 * Owner: مصطفى أبو العيون عبد الودود (see lib/app_config.dart).
 *
 * Persistence is a single JSON document in SharedPreferences, exposed to
 * Dart over the "midad/prefs" channel. No network, no INTERNET permission.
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
    }
}
