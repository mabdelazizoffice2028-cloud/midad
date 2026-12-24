package com.mustafa.midad

import android.Manifest
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream

/**
 * مداد (Midad) — personal offline library app.
 * Persistence: single JSON in SharedPreferences via "midad/prefs".
 * Reminders: local AlarmManager notifications via "midad/reminders"
 * (opt-in, generic text). No network, no INTERNET permission.
 * Export (FIX-04): "midad/saf_export" opens the Storage Access
 * Framework ACTION_CREATE_DOCUMENT picker and streams the chosen
 * source file to the created document through a fixed-size buffer on
 * a background thread, so a large attachment or ZIP package is never
 * loaded into memory. Cancellation and failure are reported
 * distinctly; a partially written document is deleted best-effort.
 */
class MainActivity : FlutterActivity() {
    private var pendingExport: PendingSafExport? = null
    private var pendingNotificationPermissionResult: MethodChannel.Result? = null

    private class PendingSafExport(
        val source: File,
        val sourceLength: Long,
        val result: MethodChannel.Result
    )
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val prefs = getSharedPreferences("midad", Context.MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "midad/prefs")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "get" -> result.success(prefs.getString(call.argument<String>("key"), null))
                    "set" -> {
                        val ok = prefs.edit()
                            .putString(call.argument<String>("key"), call.argument<String>("value"))
                            .commit()
                        result.success(ok)
                    }
                    "remove" -> {
                        // Used by corrupt-copy rotation (review item 2-4)
                        // to drop copies beyond the newest three.
                        val ok = prefs.edit()
                            .remove(call.argument<String>("key"))
                            .commit()
                        result.success(ok)
                    }
                    "setSecure" -> {
                        val secure = call.argument<Boolean>("secure") == true
                        runOnUiThread {
                            if (secure) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                            else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "midad/reminders")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> {
                        if (Build.VERSION.SDK_INT < 33 ||
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                            PackageManager.PERMISSION_GRANTED) {
                            result.success(true)
                        } else {
                            pendingNotificationPermissionResult?.success(false)
                            pendingNotificationPermissionResult = result
                            requestPermissions(
                                arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7001)
                        }
                    }
                    "hasPermission" -> result.success(
                        Build.VERSION.SDK_INT < 33 ||
                        checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) ==
                        PackageManager.PERMISSION_GRANTED)
                    "openNotificationSettings" -> {
                        try {
                            startActivity(Intent(
                                android.provider.Settings.ACTION_APP_NOTIFICATION_SETTINGS
                            ).putExtra(
                                android.provider.Settings.EXTRA_APP_PACKAGE, packageName))
                            result.success(true)
                        } catch (_: Exception) { result.success(false) }
                    }
                    "schedule" -> {
                        val items = call.argument<List<Map<String, Any>>>("items") ?: emptyList()
                        MidadReminderScheduler.scheduleAll(this, items)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "midad/saf_export")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveFileStreaming" -> startSafExport(
                        call.argument<String>("sourcePath"),
                        call.argument<String>("fileName"),
                        call.argument<String>("mimeType"),
                        result
                    )
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 7001) return
        val granted = grantResults.isNotEmpty() &&
            grantResults[0] == PackageManager.PERMISSION_GRANTED
        pendingNotificationPermissionResult?.success(granted)
        pendingNotificationPermissionResult = null
    }

    /**
     * Validates the source before any document is created, then opens
     * the system CreateDocument picker. Only one export may be pending
     * at a time; a second request fails honestly instead of queueing
     * behind a picker the user cannot see.
     */
    private fun startSafExport(
        sourcePath: String?,
        fileName: String?,
        mimeType: String?,
        result: MethodChannel.Result
    ) {
        if (pendingExport != null) {
            result.error("busy", "Another export is already in progress.", null)
            return
        }
        val source = sourcePath?.let { File(it) }
        if (source == null || !source.isFile || !source.canRead()) {
            result.error("source_missing", "Source file is missing or unreadable.", null)
            return
        }
        val safeName = (fileName ?: source.name)
            .substringAfterLast('/')
            .substringAfterLast('\\')
            .trim()
            .ifEmpty { source.name }
        val safeMime = mimeType?.trim()?.takeIf { it.contains('/') }
            ?: "application/octet-stream"
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = safeMime
            putExtra(Intent.EXTRA_TITLE, safeName)
        }
        pendingExport = PendingSafExport(source, source.length(), result)
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(intent, SAF_EXPORT_REQUEST_CODE)
        } catch (_: Exception) {
            pendingExport = null
            result.error("picker_unavailable", "No document picker is available.", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != SAF_EXPORT_REQUEST_CODE) return
        val pending = pendingExport ?: return
        pendingExport = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            // The user dismissed the picker: nothing was created or
            // written, and the source is untouched.
            pending.result.success(mapOf("status" to "cancelled"))
            return
        }
        // Copy off the UI thread through a fixed 64 KiB buffer: memory
        // use is bounded no matter how large the source is.
        Thread { copyToDocument(pending, uri) }.start()
    }

    private fun copyToDocument(pending: PendingSafExport, uri: Uri) {
        var copied = 0L
        try {
            val output = try {
                contentResolver.openOutputStream(uri, "wt")
            } catch (_: Exception) {
                contentResolver.openOutputStream(uri, "w")
            } ?: throw IllegalStateException("Destination is not writable.")
            FileInputStream(pending.source).use { input ->
                output.use { out ->
                    val buffer = ByteArray(SAF_COPY_BUFFER_BYTES)
                    while (true) {
                        val read = input.read(buffer)
                        if (read < 0) break
                        out.write(buffer, 0, read)
                        copied += read
                    }
                    out.flush()
                }
            }
            if (copied != pending.sourceLength ||
                pending.source.length() != pending.sourceLength) {
                throw IllegalStateException("Source changed during export.")
            }
            val displayName = queryDisplayName(uri) ?: pending.source.name
            runOnUiThread {
                pending.result.success(
                    mapOf(
                        "status" to "saved",
                        "displayName" to displayName,
                        "bytesCopied" to copied
                    )
                )
            }
        } catch (e: Exception) {
            // Never leave a truncated document behind pretending to be
            // the export: delete it best-effort and say honestly
            // whether that cleanup succeeded.
            val deleted = try {
                DocumentsContract.deleteDocument(contentResolver, uri)
            } catch (_: Exception) {
                false
            }
            runOnUiThread {
                pending.result.error(
                    "copy_failed",
                    e.message ?: "Export copy failed.",
                    mapOf("partialMayRemain" to !deleted)
                )
            }
        }
    }

    private fun queryDisplayName(uri: Uri): String? {
        return try {
            contentResolver.query(
                uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null
            )?.use { cursor ->
                if (cursor.moveToFirst()) {
                    cursor.getString(0)?.takeIf { it.isNotBlank() }
                } else {
                    null
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    companion object {
        private const val SAF_EXPORT_REQUEST_CODE = 7101
        private const val SAF_COPY_BUFFER_BYTES = 64 * 1024
    }
}

