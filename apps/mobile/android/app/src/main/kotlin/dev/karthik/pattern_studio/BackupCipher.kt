package dev.karthik.pattern_studio

import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

internal object BackupCipher {
    private const val iterations = 600_000
    private const val maxPlaintextSize = 47 * 1024 * 1024
    private val random = SecureRandom()
    private val context = "Pattern Studio backup v1".toByteArray(Charsets.UTF_8)

    fun encrypt(passphrase: String, plaintext: ByteArray): Map<String, ByteArray> {
        require(plaintext.size <= maxPlaintextSize) { "Backup is too large to protect." }
        val salt = ByteArray(16).also(random::nextBytes)
        val nonce = ByteArray(12).also(random::nextBytes)
        val cipher = cipher(Cipher.ENCRYPT_MODE, passphrase, salt, nonce)
        return mapOf("salt" to salt, "nonce" to nonce, "ciphertext" to cipher.doFinal(plaintext))
    }

    fun decrypt(passphrase: String, salt: ByteArray, nonce: ByteArray, ciphertext: ByteArray): ByteArray {
        require(ciphertext.size in 16..(maxPlaintextSize + 16)) { "Invalid protected backup size." }
        val cipher = cipher(Cipher.DECRYPT_MODE, passphrase, salt, nonce)
        return cipher.doFinal(ciphertext)
    }

    private fun cipher(mode: Int, passphrase: String, salt: ByteArray, nonce: ByteArray): Cipher {
        require(passphrase.length in 1..1024 && salt.size == 16 && nonce.size == 12) {
            "Invalid passphrase or backup parameters."
        }
        val chars = passphrase.toCharArray()
        val spec = PBEKeySpec(chars, salt, iterations, 256)
        chars.fill('\u0000')
        val key = try {
            SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256").generateSecret(spec).encoded
        } finally {
            spec.clearPassword()
        }
        return try {
            Cipher.getInstance("AES/GCM/NoPadding").apply {
                init(mode, SecretKeySpec(key, "AES"), GCMParameterSpec(128, nonce))
                updateAAD(context)
            }
        } finally {
            key.fill(0)
        }
    }
}
