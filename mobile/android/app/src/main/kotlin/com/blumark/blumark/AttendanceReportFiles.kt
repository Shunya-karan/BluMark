package com.blumark.blumark

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.UUID

internal object AttendanceReportFiles {
    private const val MAX_BYTES = 20 * 1024 * 1024
    private const val LIFETIME_MS = 60 * 60 * 1000L
    private val safeName = Regex("[0-9a-f-]{36}\\.(xlsx|pdf)")

    fun register(activity: Activity, messenger: BinaryMessenger) {
        MethodChannel(messenger, "blumark/attendance_reports").setMethodCallHandler { call, result ->
            val folder = File(activity.cacheDir, "attendance_reports")
            try {
                when (call.method) {
                    "save" -> {
                        val format = call.argument<String>("format")
                        val bytes = call.argument<ByteArray>("bytes")
                        require(format == "xlsx" || format == "pdf")
                        require(bytes != null && bytes.isNotEmpty() && bytes.size <= MAX_BYTES)
                        check(folder.isDirectory || folder.mkdirs())
                        val cutoff = System.currentTimeMillis() - LIFETIME_MS
                        folder.listFiles()?.filter { safeName.matches(it.name) && it.lastModified() < cutoff }
                            ?.forEach { it.delete() }
                        val file = File(folder, UUID.randomUUID().toString() + "." + format)
                        try {
                            file.writeBytes(bytes)
                        } catch (error: Exception) {
                            file.delete()
                            throw error
                        }
                        result.success(file.name)
                    }
                    "open", "share" -> {
                        val name = call.argument<String>("id")
                        require(name != null && safeName.matches(name))
                        val file = File(folder, name)
                        require(file.isFile && file.lastModified() >= System.currentTimeMillis() - LIFETIME_MS)
                        val mime = if (file.extension == "pdf") "application/pdf"
                            else "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
                        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".reports", file)
                        val intent = if (call.method == "share") {
                            Intent(Intent.ACTION_SEND).setType(mime).putExtra(Intent.EXTRA_STREAM, uri)
                        } else {
                            Intent(Intent.ACTION_VIEW).setDataAndType(uri, mime)
                        }
                        val title = if (call.argument<Boolean>("feeReceipt") == true) "Fee receipt" else "Attendance report"
                        intent.clipData = ClipData.newRawUri(title, uri)
                        intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        activity.startActivity(Intent.createChooser(intent, title))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            } catch (_: Exception) {
                result.error("REPORT_FILE", "Unable to complete the report file action.", null)
            }
        }
    }
}
