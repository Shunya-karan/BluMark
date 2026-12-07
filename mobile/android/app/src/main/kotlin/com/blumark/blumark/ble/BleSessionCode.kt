package com.blumark.blumark.ble

import java.nio.ByteBuffer

internal object BleSessionCode {
    private val legacy = Regex("[0-9]{6}")

    fun encode(code: String): ByteArray {
        if (legacy.matches(code)) return code.toByteArray(Charsets.US_ASCII)
        val prefix = code.dropLast(5)
        val points = prefix.codePoints().toArray()
        require(points.size in 1..5 && code.takeLast(5).matches(Regex("[1-9][0-9]{4}")))
        val suffix = code.takeLast(5).toInt()
        val utf8 = prefix.toByteArray(Charsets.UTF_8)
        val wide = utf8.size > 15
        val data = if (wide) points.flatMap {
            listOf((it ushr 16).toByte(), (it ushr 8).toByte(), it.toByte())
        }.toByteArray() else utf8
        val tag = (if (wide) 0x90 else 0x80) or data.size
        return ByteBuffer.allocate(4 + data.size).putInt((tag shl 24) or suffix).put(data).array()
    }

    fun decode(primary: ByteArray, extension: ByteArray?): String? {
        if (primary.size == 6 && primary.all { it.toInt() in 48..57 }) return primary.toString(Charsets.US_ASCII)
        if (primary.size !in 5..10) return null
        val tag = primary[0].toInt() and 255
        if (tag ushr 4 !in 8..9) return null
        val length = tag and 15
        val total = 4 + length
        if (primary.size != minOf(total, 10) || (extension?.size ?: 0) != total - primary.size) return null
        val bytes = primary + (extension ?: byteArrayOf())
        val suffix = ByteBuffer.wrap(bytes).int and 0xffffff
        if (suffix !in 10000..99999) return null
        val prefix = if (tag ushr 4 == 8) {
            val text = bytes.copyOfRange(4, total).toString(Charsets.UTF_8)
            if (!text.toByteArray(Charsets.UTF_8).contentEquals(bytes.copyOfRange(4, total))) return null
            text
        } else {
            if (length % 3 != 0) return null
            val text = StringBuilder()
            for (i in 4 until total step 3) {
                val point = ((bytes[i].toInt() and 255) shl 16) or ((bytes[i+1].toInt() and 255) shl 8) or (bytes[i+2].toInt() and 255)
                if (!Character.isValidCodePoint(point) || point in 0xd800..0xdfff) return null
                text.appendCodePoint(point)
            }
            text.toString()
        }
        if (prefix.codePointCount(0, prefix.length) !in 1..5) return null
        return prefix + suffix
    }
}
