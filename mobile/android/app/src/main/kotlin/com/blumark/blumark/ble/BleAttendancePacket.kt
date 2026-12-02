package com.blumark.blumark.ble

import java.nio.ByteBuffer
import java.util.UUID

internal data class BleAttendancePacket(val sessionCode: String, val deviceId: String) {
    fun encode(): ByteArray {
        require(sessionCode.length == 6 && sessionCode.all { it in '0'..'9' }) {
            "Bluetooth attendance requires a six-digit session code"
        }
        val uuid = UUID.fromString(deviceId)
        return ByteBuffer.allocate(SIZE)
            .putInt((VERSION shl 24) or sessionCode.toInt())
            .putLong(uuid.mostSignificantBits)
            .putLong(uuid.leastSignificantBits)
            .array()
    }

    companion object {
        // Fits one write at the default 23-byte ATT MTU.
        private const val SIZE = 20
        private const val VERSION = 1

        fun decode(bytes: ByteArray): BleAttendancePacket? {
            if (bytes.size != SIZE) return null
            val buffer = ByteBuffer.wrap(bytes)
            val header = buffer.int
            val code = header and 0xFFFFFF
            if (header ushr 24 != VERSION || code > 999999) return null
            val device = UUID(buffer.long, buffer.long)
            return BleAttendancePacket(code.toString().padStart(6, '0'), device.toString())
        }
    }
}
