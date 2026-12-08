package com.blumark.blumark.ble

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.Signature
import java.security.spec.ECGenParameterSpec

internal object AttendanceDeviceCredential {
    private const val ALIAS = "blumark.attendance.p256.v1"

    private const val TEACHER_ALIAS = "blumark.teacher-session.p256.v2"

    @Synchronized
    internal fun teacherPublicKey(): String = Base64.encodeToString(
        keyEntry(TEACHER_ALIAS, true).certificate.publicKey.encoded, Base64.NO_WRAP,
    )

    internal fun signTeacher(statement: ByteArray): String = sign(TEACHER_ALIAS, statement)
    internal fun signStudent(statement: ByteArray): String = sign(ALIAS, statement)

    private fun sign(alias: String, statement: ByteArray): String = Base64.encodeToString(
        Signature.getInstance("SHA256withECDSA").apply {
            initSign(keyEntry(alias, false).privateKey)
            update(statement)
        }.sign(), Base64.NO_WRAP,
    )

    @Synchronized
    private fun keyEntry(alias: String, create: Boolean): KeyStore.PrivateKeyEntry {
        val store = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (create && !store.containsAlias(alias)) {
            KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, "AndroidKeyStore").apply {
                initialize(
                    KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_SIGN)
                        .setAlgorithmParameterSpec(ECGenParameterSpec("secp256r1"))
                        .setDigests(KeyProperties.DIGEST_SHA256)
                        .build()
                )
                generateKeyPair()
            }
        }
        return (store.getEntry(alias, null) as? KeyStore.PrivateKeyEntry)
            ?: error("Attendance device key is unavailable")
    }

    @Synchronized
    fun registration(identifier: String): Map<String, String> {
        require(identifier.matches(Regex("[0-9a-f]{64}")))
        val key = Base64.encodeToString(keyEntry(ALIAS, true).certificate.publicKey.encoded, Base64.NO_WRAP)
        val proof = signStudent("BluMark/device-registration/v1\n$identifier\n$key".toByteArray(Charsets.UTF_8))
        return mapOf("publicKey" to key, "keyProof" to proof)
    }
}
