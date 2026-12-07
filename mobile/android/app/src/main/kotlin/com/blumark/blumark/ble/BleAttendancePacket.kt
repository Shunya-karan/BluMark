package com.blumark.blumark.ble

import java.nio.ByteBuffer
import java.util.UUID

internal data class BleAttendancePacket(val sessionCode: String, val deviceId: String) {
    fun encode(): ByteArray {
        val uuid = UUID.fromString(deviceId)
        return ByteBuffer.allocate(SIZE)
            .putInt(headerFor(sessionCode))
            .putLong(uuid.mostSignificantBits)
            .putLong(uuid.leastSignificantBits)
            .array()
    }

    companion object {
        // Fits one write at the default 23-byte ATT MTU.
        private const val SIZE = 20
        private const val VERSION = 1

        private fun headerFor(code: String): Int {
            if (code.matches(Regex("[0-9]{6}"))) return (VERSION shl 24) or code.toInt()
            val digest = java.security.MessageDigest.getInstance("SHA-256").digest(code.toByteArray(Charsets.UTF_8))
            return (2 shl 24) or (ByteBuffer.wrap(digest).int ushr 8)
        }

        fun decode(bytes: ByteArray, expected: String? = null): BleAttendancePacket? {
            if (bytes.size != SIZE) return null
            val buffer = ByteBuffer.wrap(bytes)
            val header = buffer.int
            if (expected != null) {
                if (header != headerFor(expected)) return null
                return BleAttendancePacket(expected, UUID(buffer.long, buffer.long).toString())
            }
            val code = header and 0xFFFFFF
            if (header ushr 24 != VERSION || code > 999999) return null
            val device = UUID(buffer.long, buffer.long)
            return BleAttendancePacket(code.toString().padStart(6, '0'), device.toString())
        }
    }
}
