package com.blumark.blumark.ble

import android.util.Base64
import com.google.crypto.tink.subtle.Ed25519Verify
import java.nio.charset.StandardCharsets.UTF_8
import java.nio.ByteBuffer
import java.security.KeyFactory
import java.security.KeyPair
import java.security.KeyPairGenerator
import java.security.spec.ECGenParameterSpec
import javax.crypto.Cipher
import javax.crypto.KeyAgreement
import javax.crypto.Mac
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec
import java.security.MessageDigest
import java.security.PublicKey
import java.security.SecureRandom
import java.security.Signature
import java.security.spec.X509EncodedKeySpec
import org.json.JSONObject

internal object VerifiedBleCrypto {
    private val random = SecureRandom()
    private val noncePattern = Regex("[0-9a-f]{32}")
    const val CHALLENGE = "BluMark/attendance-challenge/v2"
    const val RESPONSE = "BluMark/attendance-response/v2"
    const val HELLO = "BluMark/teacher-handshake/v2"
    const val RECEIPT = "BluMark/attendance-receipt/v2"

    fun nonce(): String = ByteArray(16).also(random::nextBytes).hex()
    fun isNonce(value: String): Boolean = noncePattern.matches(value)
    fun digest(text: String): String = MessageDigest.getInstance("SHA-256").digest(text.toByteArray(UTF_8)).hex()
    private fun ByteArray.hex() = joinToString("") { "%02x".format(it.toInt() and 255) }
    fun publicKey(encoded: String, algorithm: String = "EC"): PublicKey {
        require(encoded.length in 32..256)
        return KeyFactory.getInstance(algorithm).generatePublic(X509EncodedKeySpec(Base64.decode(encoded, Base64.NO_WRAP)))
    }

    fun bytes(vararg fields: Any): ByteArray = fields.joinToString(",", "[", "]") { field ->
        when (field) {
            is String -> {
                require(field.matches(Regex("[A-Za-z0-9./_+=-]+")))
                buildString { append('"'); append(field); append('"') }
            }
            is Long -> field.toString()
            else -> error("Unsupported attendance statement field")
        }
    }.toByteArray(UTF_8)
    fun statement(domain: String, credential: String, fields: JSONObject): ByteArray = bytes(
        domain, digest(credential), fields.getString("studentId"), fields.getString("deviceId"),
        fields.getString("nonce"), fields.getLong("issuedAt"),
    )

    fun verify(key: PublicKey, bytes: ByteArray, encoded: String, algorithm: String = "SHA256withECDSA") {
        require(encoded.length in 32..128)
        val signature = Base64.decode(encoded, Base64.NO_WRAP)
        require(Signature.getInstance(algorithm).apply { initVerify(key); update(bytes) }.verify(signature))
    }

    fun ephemeralKey(): KeyPair = KeyPairGenerator.getInstance("EC").apply {
        initialize(ECGenParameterSpec("secp256r1"))
    }.generateKeyPair()

    fun publicSpki(key: PublicKey): String = Base64.encodeToString(key.encoded, Base64.NO_WRAP)

    fun transport(local: KeyPair, remote: String, token: String, helloNonce: String, student: Boolean): Transport {
        val secret = KeyAgreement.getInstance("ECDH").apply {
            init(local.private)
            doPhase(publicKey(remote), true)
        }.generateSecret()
        // HKDF-SHA256 (RFC 5869), with separate directional AES-256-GCM keys.
        val salt = MessageDigest.getInstance("SHA-256").digest(bytes(digest(token), helloNonce))
        val extracted = Mac.getInstance("HmacSHA256").apply {
            init(SecretKeySpec(salt, "HmacSHA256"))
        }.doFinal(secret)
        secret.fill(0)
        fun expand(info: String): SecretKeySpec {
            val key = Mac.getInstance("HmacSHA256").apply {
                init(SecretKeySpec(extracted, "HmacSHA256"))
            }.doFinal(info.toByteArray(UTF_8) + byteArrayOf(1))
            return SecretKeySpec(key, "AES").also { key.fill(0) }
        }
        val toTeacher = expand("BluMark/ble/v2/student-to-teacher")
        val toStudent = expand("BluMark/ble/v2/teacher-to-student")
        extracted.fill(0)
        return if (student) Transport(toTeacher, toStudent) else Transport(toStudent, toTeacher)
    }

    internal class Transport(private val outgoing: SecretKeySpec, private val incoming: SecretKeySpec) {
        private var sendSequence = 0L
        private var receiveSequence = 0L

        fun seal(value: JSONObject): JSONObject {
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, outgoing, parameters(sendSequence++))
            return JSONObject().put("sealed", Base64.encodeToString(
                cipher.doFinal(value.toString().toByteArray(UTF_8)), Base64.NO_WRAP,
            ))
        }

        fun open(value: JSONObject): JSONObject {
            require(value.length() == 1)
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, incoming, parameters(receiveSequence))
            val bytes = cipher.doFinal(Base64.decode(value.getString("sealed"), Base64.NO_WRAP))
            val decoded = JSONObject(String(bytes, UTF_8))
            receiveSequence++
            return decoded
        }

        private fun parameters(sequence: Long) =
            GCMParameterSpec(128, ByteBuffer.allocate(12).putInt(0).putLong(sequence).array())
    }

    fun teacherCredential(token: String, trustedKey: String, institutionId: String,
                          classIds: Set<String>, sessionCode: String): PublicKey {
        require(token.length <= 4096)
        val parts = token.split('.')
        require(parts.size == 3)
        val header = JSONObject(String(Base64.decode(parts[0], Base64.URL_SAFE), UTF_8))
        val claims = JSONObject(String(Base64.decode(parts[1], Base64.URL_SAFE), UTF_8))
        val now = System.currentTimeMillis() / 1000
        require(header.optString("alg") == "EdDSA" && header.optString("typ") == "blumark-ble-session+jwt")
        require(claims.optInt("v") == 2 && claims.optString("iss") == "blumark-ble" &&
            claims.optString("aud") == "blumark-attendance-v2" &&
            claims.optString("institutionId") == institutionId && claims.optString("classId") in classIds &&
            claims.optString("sessionCode") == sessionCode && claims.getLong("iat") <= now + 5 &&
            claims.getLong("exp") > now)
        val pins = trustedKey.split(',').map(String::trim)
        require(pins.size in 1..2)
        val kid = header.getString("kid")
        val chosen = pins.firstOrNull {
            val der = Base64.decode(it, Base64.NO_WRAP)
            MessageDigest.getInstance("SHA-256").digest(der).hex().take(32) == kid
        } ?: error("Untrusted teacher credential signing key")
        val spki = Base64.decode(chosen, Base64.NO_WRAP)
        val prefix = byteArrayOf(0x30, 0x2a, 0x30, 0x05, 0x06, 0x03, 0x2b, 0x65, 0x70, 0x03, 0x21, 0x00)
        require(spki.size == prefix.size + 32 && spki.copyOfRange(0, prefix.size).contentEquals(prefix))
        val signature = Base64.decode(parts[2], Base64.URL_SAFE)
        require(signature.size == 64)
        Ed25519Verify(spki.copyOfRange(prefix.size, spki.size)).verify(
            signature, "${parts[0]}.${parts[1]}".toByteArray(UTF_8),
        )
        return publicKey(claims.getString("teacherKey"))
    }
}
