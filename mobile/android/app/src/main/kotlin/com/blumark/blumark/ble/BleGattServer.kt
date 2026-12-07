package com.blumark.blumark.ble

import android.bluetooth.*
import android.content.Context
import android.util.Log

class BleGattServer(private val context: Context, private val events: BleEventEmitter) {
    private val manager = context.getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager
    private var server: BluetoothGattServer? = null
    private var activeSessionCode: String? = null
    private var serviceReady = false
    private val connections = mutableSetOf<BluetoothDevice>()
    private val service = BluetoothGattService(BleConstants.SERVICE_UUID, BluetoothGattService.SERVICE_TYPE_PRIMARY).apply {
        addCharacteristic(BluetoothGattCharacteristic(BleConstants.ATTENDANCE_WRITE_UUID, BluetoothGattCharacteristic.PROPERTY_WRITE, BluetoothGattCharacteristic.PERMISSION_WRITE))
        addCharacteristic(BluetoothGattCharacteristic(BleConstants.ATTENDANCE_NOTIFY_UUID, BluetoothGattCharacteristic.PROPERTY_NOTIFY, BluetoothGattCharacteristic.PERMISSION_READ))
    }

    fun start(sessionCode: String) {
        Log.i(
            BleConstants.LOG_TAG,
            "[TEACHER][GATT] Opening server for sessionCode=$sessionCode " +
                "serviceUuid=${BleConstants.SERVICE_UUID}",
        )
        activeSessionCode = sessionCode
        serviceReady = false
        try {
            val openedServer = manager.openGattServer(context, callback)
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
        Log.i(BleConstants.LOG_TAG, "[TEACHER][GATT] Stopping server; connectedDevices=${connections.size}")
        connections.forEach { device ->
            Log.d(BleConstants.LOG_TAG, "[TEACHER][GATT] Cancelling connection; deviceType=${device.type}")
            server?.cancelConnection(device)
        }
        connections.clear()
        activeSessionCode = null
        serviceReady = false
        server?.clearServices()
        server?.close()
        server = null
        Log.i(BleConstants.LOG_TAG, "[TEACHER][GATT] Server stopped and closed")
    }

    private val callback = object : BluetoothGattServerCallback() {
        override fun onServiceAdded(status: Int, addedService: BluetoothGattService) {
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
        }

        override fun onConnectionStateChange(device: BluetoothDevice, status: Int, newState: Int) {
            val connected = newState == BluetoothProfile.STATE_CONNECTED
            if (connected) connections += device else connections -= device
            Log.i(
                BleConstants.LOG_TAG,
                "[TEACHER][GATT] Student device ${if (connected) "connected" else "disconnected"}; " +
                    "deviceType=${device.type} connectionState=${connectionStateName(newState)} " +
                    "gattStatus=$status (${gattStatusName(status)}) serviceReady=$serviceReady",
            )
            events.emit(mapOf("type" to BleConstants.EVENT_STATUS, "state" to if (newState == BluetoothProfile.STATE_CONNECTED) "connected" else "disconnected"))
        }

        override fun onCharacteristicReadRequest(
            device: BluetoothDevice,
            requestId: Int,
            offset: Int,
            characteristic: BluetoothGattCharacteristic,
        ) {
            Log.d(
                BleConstants.LOG_TAG,
                "[TEACHER][GATT] Characteristic read request; deviceType=${device.type} " +
                    "requestId=$requestId characteristicUuid=${characteristic.uuid} offset=$offset",
            )
        }

        override fun onCharacteristicWriteRequest(device: BluetoothDevice, requestId: Int, characteristic: BluetoothGattCharacteristic, preparedWrite: Boolean, responseNeeded: Boolean, offset: Int, value: ByteArray) {
            Log.i(
                BleConstants.LOG_TAG,
                "[TEACHER][GATT] Characteristic write request received; deviceType=${device.type} " +
                    "requestId=$requestId characteristicUuid=${characteristic.uuid} " +
                    "preparedWrite=$preparedWrite responseNeeded=$responseNeeded offset=$offset bytes=${value.size}",
            )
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
