package com.blumark.blumark.ble

import android.bluetooth.*
import android.content.Context
import android.util.Log

class BleGattServer(private val context: Context, private val events: BleEventEmitter) {
    private val manager = context.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager
    private var server: BluetoothGattServer? = null
    private var activeSessionCode: String? = null
    @Volatile private var serviceReady = false
    @Volatile private var generation = 0
    private val connections = java.util.concurrent.ConcurrentHashMap.newKeySet<BluetoothDevice>()
    @Volatile private var verified: VerifiedGattSession? = null
    private fun createService(verifiedMode: Boolean) = BluetoothGattService(BleConstants.SERVICE_UUID, BluetoothGattService.SERVICE_TYPE_PRIMARY).apply {
        if (verifiedMode) {
            addCharacteristic(BluetoothGattCharacteristic(BleConstants.VERIFIED_TRANSFER_UUID,
                BluetoothGattCharacteristic.PROPERTY_READ or BluetoothGattCharacteristic.PROPERTY_WRITE,
                BluetoothGattCharacteristic.PERMISSION_READ or BluetoothGattCharacteristic.PERMISSION_WRITE))
        } else {
            addCharacteristic(BluetoothGattCharacteristic(BleConstants.ATTENDANCE_WRITE_UUID, BluetoothGattCharacteristic.PROPERTY_WRITE, BluetoothGattCharacteristic.PERMISSION_WRITE))
            addCharacteristic(BluetoothGattCharacteristic(BleConstants.ATTENDANCE_NOTIFY_UUID, BluetoothGattCharacteristic.PROPERTY_NOTIFY, BluetoothGattCharacteristic.PERMISSION_READ))
        }
    }

    internal fun confirmVerified(nonce: String, accepted: Boolean) {
        verified?.confirm(nonce, accepted)
    }

    internal fun start(sessionCode: String, verifiedSession: VerifiedGattSession?, onReady: (Boolean) -> Unit) {
        if (server != null) stop()
        val attempt = ++generation
        Log.i(
            BleConstants.LOG_TAG,
            "[TEACHER][GATT] Opening server for sessionCode=$sessionCode " +
                "serviceUuid=${BleConstants.SERVICE_UUID}",
        )
        verified = verifiedSession
        val service = createService(verifiedSession != null)
        activeSessionCode = sessionCode
        serviceReady = false
        try {
            val openedServer = manager.openGattServer(context, callback(attempt, onReady))
                ?: run {
                    Log.e(BleConstants.LOG_TAG, "[TEACHER][GATT] openGattServer returned null")
                    error("Unable to open GATT server")
                }
            server = openedServer
            Log.i(BleConstants.LOG_TAG, "[TEACHER][GATT] GATT server opened successfully")
            val serviceAccepted = openedServer.addService(service)
            if (!serviceAccepted) {
                Log.e(
                    BleConstants.LOG_TAG,
                    "[TEACHER][GATT] Service registration rejected; " +
                        "serviceUuid=${service.uuid}",
                )
                error("Unable to add attendance GATT service")
            }
            Log.d(
                BleConstants.LOG_TAG,
                "[TEACHER][GATT] Service registration submitted; awaiting onServiceAdded",
            )
        } catch (error: Exception) {
            Log.e(
                BleConstants.LOG_TAG,
                "[TEACHER][GATT] Server startup failed: ${error.message}",
                error,
            )
            server?.close()
            server = null
            throw error
        }
    }

    fun stop() {
        generation++
        Log.i(BleConstants.LOG_TAG, "[TEACHER][GATT] Stopping server; connectedDevices=${connections.size}")
        connections.forEach { device ->
            Log.d(BleConstants.LOG_TAG, "[TEACHER][GATT] Cancelling connection; deviceType=${device.type}")
            server?.cancelConnection(device)
        }
        connections.clear()
        activeSessionCode = null
        verified = null
        serviceReady = false
        server?.clearServices()
        server?.close()
        server = null
        Log.i(BleConstants.LOG_TAG, "[TEACHER][GATT] Server stopped and closed")
    }

    private fun callback(attempt: Int, onReady: (Boolean) -> Unit) = object : BluetoothGattServerCallback() {
        override fun onServiceAdded(status: Int, addedService: BluetoothGattService) {
            if (attempt != generation) return
            serviceReady = status == BluetoothGatt.GATT_SUCCESS &&
                addedService.uuid == BleConstants.SERVICE_UUID
            if (serviceReady) {
                Log.i(
                    BleConstants.LOG_TAG,
                    "[TEACHER][GATT] Attendance service added successfully; " +
                        "serviceUuid=${addedService.uuid}; server ready to accept connections",
                )
            } else {
                Log.e(
                    BleConstants.LOG_TAG,
                    "[TEACHER][GATT] Service registration failed; " +
                        "status=$status (${gattStatusName(status)}) serviceUuid=${addedService.uuid}",
                )
            }
            onReady(serviceReady)
        }

        override fun onConnectionStateChange(device: BluetoothDevice, status: Int, newState: Int) {
            if (attempt != generation) return
            val connected = newState == BluetoothProfile.STATE_CONNECTED
            if (connected) connections += device else {
                connections -= device
                verified?.disconnect(device)
            }
            Log.i(
                BleConstants.LOG_TAG,
                "[TEACHER][GATT] Student device ${if (connected) "connected" else "disconnected"}; " +
                    "deviceType=${device.type} connectionState=${connectionStateName(newState)} " +
                    "gattStatus=$status (${gattStatusName(status)}) serviceReady=$serviceReady",
            )
            events.emit(mapOf("type" to BleConstants.EVENT_STATUS, "state" to if (newState == BluetoothProfile.STATE_CONNECTED) "connected" else "disconnected"))
        }

        override fun onCharacteristicReadRequest(device: BluetoothDevice, requestId: Int, offset: Int, characteristic: BluetoothGattCharacteristic) {
            if (attempt != generation) return
            val bytes = if (serviceReady && offset == 0 && characteristic.uuid == BleConstants.VERIFIED_TRANSFER_UUID)
                verified?.read(device) else null
            server?.sendResponse(device, requestId,
                if (bytes == null) BluetoothGatt.GATT_FAILURE else BluetoothGatt.GATT_SUCCESS, 0, bytes)
        }

        override fun onCharacteristicWriteRequest(device: BluetoothDevice, requestId: Int, characteristic: BluetoothGattCharacteristic, preparedWrite: Boolean, responseNeeded: Boolean, offset: Int, value: ByteArray) {
            Log.i(
                BleConstants.LOG_TAG,
                "[TEACHER][GATT] Characteristic write request received; deviceType=${device.type} " +
                    "requestId=$requestId characteristicUuid=${characteristic.uuid} " +
                    "preparedWrite=$preparedWrite responseNeeded=$responseNeeded offset=$offset bytes=${value.size}",
            )
            if (attempt != generation) return
            val secureSession = verified
            if (secureSession != null) {
                val ok = serviceReady && responseNeeded && !preparedWrite && offset == 0 &&
                    characteristic.uuid == BleConstants.VERIFIED_TRANSFER_UUID && secureSession.write(device, value)
                if (responseNeeded) server?.sendResponse(device, requestId,
                    if (ok) BluetoothGatt.GATT_SUCCESS else BluetoothGatt.GATT_FAILURE, 0, null)
                return
            }
            val packet = if (
                characteristic.uuid == BleConstants.ATTENDANCE_WRITE_UUID && !preparedWrite && offset == 0
            ) BleAttendancePacket.decode(value, activeSessionCode) else null
            val accepted = serviceReady && packet != null && packet.sessionCode == activeSessionCode
            if (accepted && packet != null) {
                events.emit(mapOf(
                    "type" to BleConstants.EVENT_ATTEMPT,
                    "sessionCode" to packet.sessionCode,
                    "deviceId" to packet.deviceId,
                    "rssiAvailable" to false,
                ))
            }
            if (responseNeeded) {
                val status = if (accepted) BluetoothGatt.GATT_SUCCESS else BluetoothGatt.GATT_FAILURE
                server?.sendResponse(device, requestId, status, 0, null)
            }
        }

        override fun onNotificationSent(device: BluetoothDevice, status: Int) {
            if (status == BluetoothGatt.GATT_SUCCESS) {
                Log.d(
                    BleConstants.LOG_TAG,
                    "[TEACHER][GATT] Attendance response notification sent; " +
                        "deviceType=${device.type} status=$status",
                )
            } else {
                Log.e(
                    BleConstants.LOG_TAG,
                    "[TEACHER][GATT] Attendance response notification failed; " +
                        "deviceType=${device.type} status=$status (${gattStatusName(status)})",
                )
            }
        }
    }


    private fun connectionStateName(state: Int): String = when (state) {
        BluetoothProfile.STATE_DISCONNECTED -> "DISCONNECTED"
        BluetoothProfile.STATE_CONNECTING -> "CONNECTING"
        BluetoothProfile.STATE_CONNECTED -> "CONNECTED"
        BluetoothProfile.STATE_DISCONNECTING -> "DISCONNECTING"
        else -> "UNKNOWN($state)"
    }

    private fun gattStatusName(status: Int): String = when (status) {
        BluetoothGatt.GATT_SUCCESS -> "SUCCESS"
        BluetoothGatt.GATT_FAILURE -> "FAILURE"
        else -> "UNKNOWN"
    }
}
