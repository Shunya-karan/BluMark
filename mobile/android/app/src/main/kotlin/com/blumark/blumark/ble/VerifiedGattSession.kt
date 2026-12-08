package com.blumark.blumark.ble

import android.bluetooth.BluetoothDevice
import android.os.SystemClock
import java.io.ByteArrayOutputStream
import org.json.JSONObject

internal class VerifiedGattSession(
    private val credential: String,
    private val expiresAt: Long,
    private val devices: Map<String, Pair<String, String>>,
    private val events: BleEventEmitter,
) {
    private data class Peer(
        val opened: Long = SystemClock.elapsedRealtime(),
        val input: ByteArrayOutputStream = ByteArrayOutputStream(),
        var output: ByteArray = byteArrayOf(),
        var page: Int = 0,
        var transport: VerifiedBleCrypto.Transport? = null,
        var challenge: JSONObject? = null,
        var submitted: Boolean = false,
        var accepted: Boolean? = null,
    )
    private val expiryElapsed = SystemClock.elapsedRealtime() + (expiresAt - System.currentTimeMillis()).coerceAtLeast(0)
    private fun expired() = SystemClock.elapsedRealtime() >= expiryElapsed || System.currentTimeMillis() >= expiresAt
    private val peers = mutableMapOf<BluetoothDevice, Peer>()

    @Synchronized fun disconnect(device: BluetoothDevice) { peers.remove(device) }

    @Synchronized fun confirm(nonce: String, accepted: Boolean) {
        val peer = peers.values.firstOrNull { it.submitted && it.challenge?.optString("nonce") == nonce } ?: return
        if (peer.accepted == null) peer.accepted = accepted
    }

    @Synchronized fun write(device: BluetoothDevice, frame: ByteArray): Boolean {
        if (frame.isEmpty() || frame.size > 20 || expired()) return false
        val elapsed = SystemClock.elapsedRealtime()
        peers.entries.removeAll { elapsed - it.value.opened > 60_000 }
        if (device !in peers && peers.size >= 12) return false
        val peer = peers.getOrPut(device) { Peer() }
        return try {
            when (frame[0].toInt()) {
                0, 1 -> {
                    require(peer.input.size() + frame.size - 1 <= 1024)
                    peer.input.write(frame, 1, frame.size - 1)
                    if (frame[0].toInt() == 1) {
                        val request = JSONObject(peer.input.toString(Charsets.UTF_8.name()))
                        peer.input.reset()
                        val transport = peer.transport
                        val response = if (transport == null) handshake(peer, request)
                            else transport.seal(handle(peer, transport.open(request)))
                        peer.output = response.toString().toByteArray(Charsets.UTF_8)
                        require(peer.output.size <= 6144)
                        peer.page = 0
                    }
                }
                2 -> {
                    require(frame.size == 3 && peer.input.size() == 0)
                    val page = ((frame[1].toInt() and 255) shl 8) or (frame[2].toInt() and 255)
                    require(page * 19 < peer.output.size)
                    peer.page = page
                }
                else -> error("Unsupported attendance frame")
            }
            true
        } catch (_: Exception) {
            peers.remove(device)
            false
        }
    }

    @Synchronized fun read(device: BluetoothDevice): ByteArray? {
        val peer = peers[device] ?: return null
        if (expired() || SystemClock.elapsedRealtime() - peer.opened > 60_000) return null
        val start = peer.page * 19
        val end = minOf(start + 19, peer.output.size)
        if (start >= end) return null
        return byteArrayOf(if (end < peer.output.size) 1 else 0) + peer.output.copyOfRange(start, end)
    }

    private fun handshake(peer: Peer, request: JSONObject): JSONObject {
        require(request.getString("action") == "hello")
        val nonce = request.getString("nonce")
        require(VerifiedBleCrypto.isNonce(nonce))
        val studentEphemeral = request.getString("ephemeral")
        val keys = VerifiedBleCrypto.ephemeralKey()
        val teacherEphemeral = VerifiedBleCrypto.publicSpki(keys.public)
        peer.transport = VerifiedBleCrypto.transport(keys, studentEphemeral, credential, nonce, false)
        val signature = AttendanceDeviceCredential.signTeacher(VerifiedBleCrypto.bytes(
            VerifiedBleCrypto.HELLO, VerifiedBleCrypto.digest(credential), nonce, studentEphemeral, teacherEphemeral,
        ))
        return JSONObject().put("credential", credential).put("signature", signature).put("ephemeral", teacherEphemeral)
    }

    private fun handle(peer: Peer, request: JSONObject): JSONObject {
        return when (request.getString("action")) {
            "challenge" -> {
                require(peer.challenge == null)
                val deviceId = request.getString("deviceId")
                val studentId = request.getString("studentId")
                require(devices[deviceId]?.first == studentId)
                val fields = JSONObject().put("studentId", studentId).put("deviceId", deviceId)
                    .put("nonce", VerifiedBleCrypto.nonce()).put("issuedAt", System.currentTimeMillis() / 1000)
                fields.put("teacherSignature", AttendanceDeviceCredential.signTeacher(
                    VerifiedBleCrypto.statement(VerifiedBleCrypto.CHALLENGE, credential, fields)))
                peer.challenge = fields
                fields
            }
            "proof" -> {
                val fields = checkNotNull(peer.challenge)
                require(!peer.submitted)
                require(System.currentTimeMillis() / 1000 - fields.getLong("issuedAt") in 0..30)
                val key = checkNotNull(devices[fields.getString("deviceId")])
                val signature = request.getString("studentSignature")
                VerifiedBleCrypto.verify(VerifiedBleCrypto.publicKey(key.second),
                    VerifiedBleCrypto.statement(VerifiedBleCrypto.RESPONSE, credential, fields), signature)
                peer.submitted = true
                val proof = JSONObject(fields.toString()).put("studentSignature", signature).put("credential", credential)
                val data = proof.keys().asSequence().associateWith { proof.get(it) }
                events.emit(mapOf("type" to "verifiedAttendanceAttempt", "proof" to data))
                JSONObject().put("state", "processing")
            }
            "receipt" -> {
                require(peer.submitted)
                val nonce = checkNotNull(peer.challenge).getString("nonce")
                val state = when (peer.accepted) { true -> "stored"; false -> "rejected"; null -> "processing" }
                JSONObject().put("state", state).put("signature", AttendanceDeviceCredential.signTeacher(
                    VerifiedBleCrypto.bytes(VerifiedBleCrypto.RECEIPT, VerifiedBleCrypto.digest(credential), nonce, state)))
            }
            else -> error("Unexpected attendance operation")
        }
    }
}
