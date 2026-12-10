package com.blumark.blumark

import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothManager
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import android.provider.Settings
import android.location.LocationManager
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import android.webkit.MimeTypeMap
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import com.blumark.blumark.ble.BleLifecycleManager
import com.blumark.blumark.ble.AttendanceDeviceCredential
import java.io.File
import java.io.FileOutputStream

class MainActivity : FlutterActivity() {
    private lateinit var bleManager: BleLifecycleManager
    private var pendingFilePickerResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AttendanceReportFiles.register(this, flutterEngine.dartExecutor.binaryMessenger)
        val eventSink = BleEventSink()
        bleManager = BleLifecycleManager(this, eventSink)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            logMethodCall(call)
            val loggedResult = LoggingMethodResult(call.method, methodRole(call), result)
            try {
                when (call.method) {
                    "requestPermissions" -> bleManager.requestPermissions(
                        loggedResult,
                        call.argument<String>("role") ?: "CHANNEL",
                    )
                    "getDeviceStatus" -> loggedResult.success(deviceStatus())
                    "openBluetoothSettings" -> {
                        startActivity(Intent(Settings.ACTION_BLUETOOTH_SETTINGS))
                        loggedResult.success(true)
                    }
                    "openLocationSettings" -> {
                        startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                        loggedResult.success(true)
                    }
                    "startTeacherSession" -> bleManager.startTeacherSession(
                        call.argument<String>("sessionCode"),
                        loggedResult,
                    )
                    "prepareVerifiedTeacherKey" -> {
                        check(packageName.endsWith(".teacher"))
                        result.success(AttendanceDeviceCredential.teacherPublicKey())
                    }
                    "startVerifiedTeacherSession" -> {
                        check(packageName.endsWith(".teacher"))
                        bleManager.startVerifiedTeacherSession(
                            call.argument<String>("sessionCode"), checkNotNull(call.argument<String>("credential")),
                            checkNotNull(call.argument<Number>("expiresAt")).toLong(),
                            checkNotNull(call.argument<List<Map<String, String>>>("devices")), result,
                        )
                    }
                    "confirmVerifiedAttendance" -> {
                        check(packageName.endsWith(".teacher"))
                        bleManager.confirmVerifiedAttendance(checkNotNull(call.argument<String>("nonce")),
                            call.argument<Boolean>("accepted") == true)
                        result.success(true)
                    }
                    "submitVerifiedStudentAttendance" -> {
                        check(packageName.endsWith(".student"))
                        bleManager.submitVerifiedAttendance(
                            checkNotNull(call.argument<String>("deviceAddress")),
                            checkNotNull(call.argument<String>("sessionCode")),
                            checkNotNull(call.argument<String>("registeredDeviceId")),
                            checkNotNull(call.argument<String>("studentId")),
                            checkNotNull(call.argument<String>("institutionId")),
                            checkNotNull(call.argument<List<String>>("classIds")).toSet(),
                            checkNotNull(call.argument<String>("trust")), result,
                        )
                    }
                    "stopTeacherSession" -> bleManager.stopTeacherSession(loggedResult)
                    "startStudentScan" -> bleManager.startStudentScan(loggedResult)
                    "stopStudentScan" -> bleManager.stopStudentScan(loggedResult)
                    "submitStudentAttendance" -> bleManager.submitStudentAttendance(
                        call.argument<String>("deviceAddress"),
                        call.argument<String>("sessionCode"),
                        call.argument<String>("registeredDeviceId"),
                        loggedResult,
                    )
                    else -> loggedResult.notImplemented()
                }
            } catch (error: Exception) {
                Log.e(
                    BLE_LOG_TAG,
                    "[${methodRole(call)}][CHANNEL] MethodChannel method=${call.method} " +
                        "failed: ${error.message}",
                    error,
                )
                loggedResult.error("BLE_ERROR", error.message, null)
            }
        }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "blumark/attendance_device_key").setMethodCallHandler { call, result ->
            if (call.method != "registerKey" || !packageName.endsWith(".student")) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                result.success(AttendanceDeviceCredential.registration(call.argument<String>("deviceIdentifier").orEmpty()))
            } catch (_: Exception) {
                result.error("DEVICE_KEY_UNAVAILABLE", "Could not prepare the attendance device key", null)
            }
        }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENTS).setStreamHandler(eventSink)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, APP_INFO_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "getAppInfo") {
                try {
                    val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
                    } else {
                        @Suppress("DEPRECATION")
                        packageManager.getPackageInfo(packageName, 0)
                    }
                    val versionName = pkgInfo.versionName ?: "1.0.0"
                    val buildNumber = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        pkgInfo.longVersionCode.toString()
                    } else {
                        @Suppress("DEPRECATION")
                        pkgInfo.versionCode.toString()
                    }
                    result.success(
                        mapOf(
                            "versionName" to versionName,
                            "buildNumber" to buildNumber,
                            "packageName" to packageName,
                        ),
                    )
                } catch (e: Exception) {
                    result.error("APP_INFO_ERROR", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FILES_CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "pickStudyMaterial") {
                if (pendingFilePickerResult != null) {
                    result.error("PICKER_ACTIVE", "A file picker request is already in progress.", null)
                    return@setMethodCallHandler
                }
                pendingFilePickerResult = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(
                        Intent.EXTRA_MIME_TYPES,
                        arrayOf(
                            "application/pdf",
                            "application/msword",
                            "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
                            "application/vnd.ms-powerpoint",
                            "application/vnd.openxmlformats-officedocument.presentationml.presentation",
                            "image/jpeg",
                            "image/png",
                        ),
                    )
                }
                try {
                    startActivityForResult(intent, PICK_MATERIAL_REQUEST_CODE)
                } catch (e: Exception) {
                    pendingFilePickerResult = null
                    result.error("PICKER_UNAVAILABLE", e.message ?: "Unable to open file picker.", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        if (::bleManager.isInitialized) bleManager.release()
        super.onDestroy()
    }

    private fun deviceStatus(): Map<String, Any> {
        val adapter = (getSystemService(BLUETOOTH_SERVICE) as BluetoothManager).adapter
        val locationManager = getSystemService(LOCATION_SERVICE) as LocationManager
        val bluetoothPermissionGranted = Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
            checkSelfPermission(android.Manifest.permission.BLUETOOTH_CONNECT) == PackageManager.PERMISSION_GRANTED
        val bleSupported = packageManager.hasSystemFeature(PackageManager.FEATURE_BLUETOOTH_LE)
        val adapterState = if (bluetoothPermissionGranted) {
            bluetoothStateName(adapter?.state)
        } else {
            "PERMISSION_DENIED"
        }
        val locationOn = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            locationManager.isLocationEnabled
        } else {
            locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        }
        val locationRequired = Build.VERSION.SDK_INT < Build.VERSION_CODES.S
        val locationPermission = !locationRequired || checkSelfPermission(android.Manifest.permission.ACCESS_FINE_LOCATION) == PackageManager.PERMISSION_GRANTED
        Log.i(
            BLE_LOG_TAG,
            "[CHANNEL] Device status: adapterState=$adapterState bleFeatureSupported=$bleSupported " +
                "bluetoothPermissionGranted=$bluetoothPermissionGranted locationOn=$locationOn " +
                "locationPermissionGranted=$locationPermission",
        )
        return mapOf(
            "bluetoothOn" to (bluetoothPermissionGranted && adapter?.isEnabled == true),
            "bluetoothPermissionGranted" to bluetoothPermissionGranted,
            "locationOn" to locationOn,
            "locationRequired" to locationRequired,
            "locationPermissionGranted" to locationPermission,
        )
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        Log.d(
            BLE_LOG_TAG,
            "[CHANNEL] Permission callback requestCode=$requestCode " +
                "permissions=${permissions.joinToString()} " +
                "granted=${grantResults.count { it == PackageManager.PERMISSION_GRANTED }}/${grantResults.size}",
        )
        if (::bleManager.isInitialized && bleManager.onRequestPermissionsResult(requestCode, grantResults)) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == PICK_MATERIAL_REQUEST_CODE) {
            val callback = pendingFilePickerResult
            pendingFilePickerResult = null
            if (callback != null) {
                if (resultCode != Activity.RESULT_OK || data?.data == null) {
                    callback.success(null)
                } else {
                    try {
                        callback.success(copyDocumentToCache(data.data!!))
                    } catch (e: Exception) {
                        callback.error("FILE_READ_ERROR", e.message ?: "Could not read the selected file.", null)
                    }
                }
            }
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun copyDocumentToCache(uri: Uri): Map<String, Any> {
        var displayName = "study_material"
        var reportedSize = -1L
        contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val nameIndex = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (nameIndex >= 0) {
                    val value = cursor.getString(nameIndex)
                    if (!value.isNullOrBlank()) displayName = value
                }
                val sizeIndex = cursor.getColumnIndex(OpenableColumns.SIZE)
                if (sizeIndex >= 0 && !cursor.isNull(sizeIndex)) {
                    reportedSize = cursor.getLong(sizeIndex)
                }
            }
        }
        val safeName = displayName.replace(Regex("[^A-Za-z0-9._-]"), "_")
        val cacheTarget = File(cacheDir, "picked_${System.currentTimeMillis()}_$safeName")
        var copiedBytes = 0L
        contentResolver.openInputStream(uri)?.use { input ->
            FileOutputStream(cacheTarget).use { output ->
                val buffer = ByteArray(16 * 1024)
                while (true) {
                    val read = input.read(buffer)
                    if (read <= 0) break
                    output.write(buffer, 0, read)
                    copiedBytes += read
                }
            }
        } ?: throw IllegalStateException("Unable to open the selected file stream.")

        val resolvedMime = contentResolver.getType(uri)
            ?: MimeTypeMap.getSingleton().getMimeTypeFromExtension(
                safeName.substringAfterLast('.', "").lowercase()
            )
            ?: "application/octet-stream"

        return mapOf(
            "path" to cacheTarget.absolutePath,
            "name" to displayName,
            "size" to (if (reportedSize > 0) reportedSize else copiedBytes),
            "mimeType" to resolvedMime,
        )
    }

    private fun logMethodCall(call: io.flutter.plugin.common.MethodCall) {
        val role = methodRole(call)
        val safeArguments = when (call.method) {
            "startTeacherSession" -> "sessionCode=${call.argument<String>("sessionCode") ?: "<missing>"}"
            "requestPermissions" -> "role=$role"
            "submitStudentAttendance" ->
                "sessionCode=${call.argument<String>("sessionCode") ?: "<missing>"} " +
                        "deviceAddress=<redacted>"
            else -> null
        }
        Log.d(
            BLE_LOG_TAG,
            "[$role][CHANNEL] MethodChannel call method=${call.method}" +
                (safeArguments?.let { " arguments={$it}" } ?: ""),
        )
    }

    private fun methodRole(call: io.flutter.plugin.common.MethodCall): String = when (call.method) {
        "startTeacherSession", "stopTeacherSession" -> "TEACHER"
        "requestPermissions" -> call.argument<String>("role") ?: "CHANNEL"
        "startStudentScan", "stopStudentScan", "submitStudentAttendance" -> "STUDENT"
        else -> "CHANNEL"
    }

    private fun bluetoothStateName(state: Int?): String = when (state) {
        BluetoothAdapter.STATE_OFF -> "OFF"
        BluetoothAdapter.STATE_TURNING_ON -> "TURNING_ON"
        BluetoothAdapter.STATE_ON -> "ON"
        BluetoothAdapter.STATE_TURNING_OFF -> "TURNING_OFF"
        null -> "UNAVAILABLE"
        else -> "UNKNOWN($state)"
    }

    private inner class LoggingMethodResult(
        private val method: String,
        private val role: String,
        private val delegate: MethodChannel.Result,
    ) : MethodChannel.Result {
        override fun success(value: Any?) {
            val summary = when (value) {
                is Boolean, is Number, is String, null -> value.toString()
                is Map<*, *> -> {
                    val keys = listOf(
                        "bluetoothOn",
                        "bluetoothPermissionGranted",
                        "locationOn",
                        "locationRequired",
                        "locationPermissionGranted",
                        "bleFeatureSupported",
                        "adapterState",
                    )
                    keys.filter { value.containsKey(it) }
                        .joinToString { "$it=${value[it]}" }
                }
                else -> value::class.java.simpleName
            }
            Log.d(
                BLE_LOG_TAG,
                "[$role][CHANNEL] MethodChannel response " +
                    "method=$method success value=$summary",
            )
            delegate.success(value)
        }

        override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
            Log.e(
                BLE_LOG_TAG,
                "[$role][CHANNEL] MethodChannel response " +
                    "method=$method errorCode=$errorCode " +
                    "message=${errorMessage ?: "<none>"}",
            )
            delegate.error(errorCode, errorMessage, errorDetails)
        }

        override fun notImplemented() {
            Log.e(
                BLE_LOG_TAG,
                "[$role][CHANNEL] MethodChannel response " +
                    "method=$method not implemented",
            )
            delegate.notImplemented()
        }
    }

    private class BleEventSink : EventChannel.StreamHandler, com.blumark.blumark.ble.BleEventEmitter {
        private var sink: EventChannel.EventSink? = null
        private val lastTeacherAdvertisementLog = mutableMapOf<String, Long>()
        override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
            sink = events
            Log.d(BLE_LOG_TAG, "[CHANNEL] EventChannel listener attached")
        }

        override fun onCancel(arguments: Any?) {
            sink = null
            Log.d(BLE_LOG_TAG, "[CHANNEL] EventChannel listener cancelled")
        }

        override fun emit(event: Map<String, Any?>) {
            val type = event["type"]?.toString() ?: "unknown"
            val details = when (type) {
                "teacherFound" ->
                    "sessionCode=${event["sessionCode"]} rssi=${event["rssi"]}"
                "attendanceAttempt" ->
                    "sessionCode=${event["sessionCode"]}"
                "status" -> "state=${event["state"]} errorCode=${event["errorCode"]}"
                else -> ""
            }
            val shouldLog = if (type == "teacherFound") {
                val key = event["sessionCode"]?.toString() ?: "<missing>"
                val now = System.currentTimeMillis()
                val lastLogged = lastTeacherAdvertisementLog[key]
                if (lastLogged != null && now - lastLogged < EVENT_LOG_INTERVAL_MS) {
                    false
                } else {
                    lastTeacherAdvertisementLog[key] = now
                    true
                }
            } else {
                true
            }
            if (shouldLog) {
                Log.d(BLE_LOG_TAG, "[CHANNEL] Native EventChannel event type=$type $details")
            }
            runOnMain {
                val activeSink = sink
                if (activeSink == null) {
                    Log.w(BLE_LOG_TAG, "[CHANNEL] Dropping native event; no EventChannel listener; type=$type")
                } else {
                    activeSink.success(event)
                }
            }
        }

        private fun runOnMain(block: () -> Unit) {
            android.os.Handler(android.os.Looper.getMainLooper()).post(block)
        }
    }

    companion object {
        private const val BLE_LOG_TAG = "BluMarkBLE"
        private const val EVENT_LOG_INTERVAL_MS = 10_000L
        private const val CHANNEL = "blumark/ble/methods"
        private const val EVENTS = "blumark/ble/events"
        private const val APP_INFO_CHANNEL = "blumark/app/info"
        private const val FILES_CHANNEL = "blumark/files"
        private const val PICK_MATERIAL_REQUEST_CODE = 4207
    }
}
