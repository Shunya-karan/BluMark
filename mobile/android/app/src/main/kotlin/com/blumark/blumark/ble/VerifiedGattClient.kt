package com.blumark.blumark.ble

import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothProfile
import android.content.Context
import android.os.Handler
import android.os.Looper
import java.io.ByteArrayOutputStream
import org.json.JSONObject

@Suppress("DEPRECATION")
internal class VerifiedGattClient(
    private val context: Context,
    private val studentId: String,
    private val deviceId: String,
    private val institutionId: String,
    private val classIds: Set<String>,
    private val sessionCode: String,
    private val trustedKey: String,
    private val result: (String?) -> Unit,
) : BluetoothGattCallback() {
    private val handler = Handler(Looper.getMainLooper())
    private var gatt: BluetoothGatt? = null
    private var channel: BluetoothGattCharacteristic? = null
    private var finished = false
    private var outgoing = ArrayDeque<ByteArray>()
    private val incoming = ByteArrayOutputStream()
    private var page = 0
    private var transport: VerifiedBleCrypto.Transport? = null
    private lateinit var response: (JSONObject) -> Unit
    private val timeout = Runnable { finish("Verified attendance timed out. Scan again and retry.") }

    fun connect(device: BluetoothDevice) {
        handler.postDelayed(timeout, 35_000)
        step { gatt = checkNotNull(device.connectGatt(context, false, this, BluetoothDevice.TRANSPORT_LE)) }
    }

    fun cancel() = finish("Attendance connection was closed")

    private fun finish(message: String?) {
        if (finished) return
        finished = true
        handler.removeCallbacks(timeout)
        try { gatt?.close() } catch (_: Exception) {}
        gatt = null
        result(message)
    }

    private fun step(action: () -> Unit) {
        if (finished) return
        try { action() } catch (_: Exception) {
            finish("Could not verify the session or device. Check the session code and device approval, then try again.")
        }
    }

    override fun onConnectionStateChange(connection: BluetoothGatt, status: Int, newState: Int) {
        handler.post {
            step {
                check(status == BluetoothGatt.GATT_SUCCESS && newState == BluetoothProfile.STATE_CONNECTED)
                check(connection.discoverServices())
            }
        }
    }

    override fun onServicesDiscovered(connection: BluetoothGatt, status: Int) {
        handler.post {
            step {
                check(status == BluetoothGatt.GATT_SUCCESS)
                channel = connection.getService(BleConstants.SERVICE_UUID)
                    ?.getCharacteristic(BleConstants.VERIFIED_TRANSFER_UUID)
                if (channel == null) finish("This teacher session does not support verified Bluetooth attendance.")
                else hello()
            }
        }
    }

    private fun write(frame: ByteArray) {
        val characteristic = checkNotNull(channel)
        characteristic.writeType = BluetoothGattCharacteristic.WRITE_TYPE_DEFAULT
        characteristic.value = frame
        check(checkNotNull(gatt).writeCharacteristic(characteristic))
    }

    private fun request(message: JSONObject, receive: (JSONObject) -> Unit) {
        val channelTransport = transport
        val data = (channelTransport?.seal(message) ?: message).toString().toByteArray(Charsets.UTF_8)
        check(data.size in 1..1024)
        outgoing = ArrayDeque()
        for (start in data.indices step 19) {
            val end = minOf(start + 19, data.size)
            outgoing.add(byteArrayOf(if (end == data.size) 1 else 0) + data.copyOfRange(start, end))
        }
        incoming.reset()
        page = 0
        response = { reply -> receive(channelTransport?.open(reply) ?: reply) }
        write(outgoing.removeFirst())
    }

    override fun onCharacteristicWrite(connection: BluetoothGatt, characteristic: BluetoothGattCharacteristic, status: Int) {
        handler.post {
            step {
                check(characteristic.uuid == BleConstants.VERIFIED_TRANSFER_UUID && status == BluetoothGatt.GATT_SUCCESS)
                if (outgoing.isNotEmpty()) write(outgoing.removeFirst())
                else check(connection.readCharacteristic(characteristic))
            }
        }
    }

    override fun onCharacteristicRead(connection: BluetoothGatt, characteristic: BluetoothGattCharacteristic, status: Int) {
        val bytes = characteristic.value?.copyOf()
        handler.post { step { receivePage(characteristic, bytes, status) } }
    }

    override fun onCharacteristicRead(connection: BluetoothGatt, characteristic: BluetoothGattCharacteristic, value: ByteArray, status: Int) {
        val bytes = value.copyOf()
        handler.post { step { receivePage(characteristic, bytes, status) } }
    }

    private fun receivePage(characteristic: BluetoothGattCharacteristic, bytes: ByteArray?, status: Int) {
        check(characteristic.uuid == BleConstants.VERIFIED_TRANSFER_UUID && status == BluetoothGatt.GATT_SUCCESS)
        check(bytes != null && bytes.size in 2..20 && incoming.size() + bytes.size - 1 <= 6144)
        incoming.write(bytes, 1, bytes.size - 1)
        when (bytes[0].toInt()) {
            0 -> response(JSONObject(incoming.toString(Charsets.UTF_8.name())))
            1 -> {
                page++
                write(byteArrayOf(2, (page ushr 8).toByte(), page.toByte()))
            }
            else -> error("Unexpected attendance response")
        }
    }

    private fun hello() {
        val clientNonce = VerifiedBleCrypto.nonce()
        val ephemeral = VerifiedBleCrypto.ephemeralKey()
        val studentEphemeral = VerifiedBleCrypto.publicSpki(ephemeral.public)
        request(JSONObject().put("action", "hello").put("nonce", clientNonce).put("ephemeral", studentEphemeral)) { reply ->
            val token = reply.getString("credential")
            val key = VerifiedBleCrypto.teacherCredential(token, trustedKey, institutionId, classIds, sessionCode)
            val teacherEphemeral = reply.getString("ephemeral")
            VerifiedBleCrypto.verify(key, VerifiedBleCrypto.bytes(
                VerifiedBleCrypto.HELLO, VerifiedBleCrypto.digest(token), clientNonce,
                studentEphemeral, teacherEphemeral), reply.getString("signature"))
            transport = VerifiedBleCrypto.transport(ephemeral, teacherEphemeral, token, clientNonce, true)
            request(JSONObject().put("action", "challenge").put("studentId", studentId).put("deviceId", deviceId)) { challenge ->
                check(challenge.optString("studentId") == studentId && challenge.optString("deviceId") == deviceId &&
                    VerifiedBleCrypto.isNonce(challenge.getString("nonce")))
                val age = System.currentTimeMillis() / 1000 - challenge.getLong("issuedAt")
                check(age in -5..30)
                VerifiedBleCrypto.verify(key,
                    VerifiedBleCrypto.statement(VerifiedBleCrypto.CHALLENGE, token, challenge),
                    challenge.getString("teacherSignature"))
                val signed = AttendanceDeviceCredential.signStudent(
                    VerifiedBleCrypto.statement(VerifiedBleCrypto.RESPONSE, token, challenge))
                request(JSONObject().put("action", "proof").put("studentSignature", signed)) {
                    receipt(token, challenge.getString("nonce"), key)
                }
            }
        }
    }

    private fun receipt(token: String, nonce: String, key: java.security.PublicKey) {
        request(JSONObject().put("action", "receipt")) { reply ->
            val state = reply.getString("state")
            VerifiedBleCrypto.verify(key, VerifiedBleCrypto.bytes(
                VerifiedBleCrypto.RECEIPT, VerifiedBleCrypto.digest(token), nonce, state), reply.getString("signature"))
            when (state) {
                "stored" -> finish(null)
                "processing" -> handler.postDelayed({ step { receipt(token, nonce, key) } }, 250)
                else -> finish("The teacher could not save this attendance request.")
            }
        }
    }
}
