package app.lunara.mobile

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyInfo
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.security.KeyStore
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec

/**
 * Secrets sealed by a Keystore key. Port of the vault in the original app's
 * LunaraNativePlugin.java. The alias, preferences file, "iv.ciphertext" format
 * and use of the secret's name as associated data must not change, or secrets
 * saved by the original app can no longer be read.
 */
class SecureVault(private val context: Context) {
    private val preferences
        get() = context.getSharedPreferences("lunara.secure.v1", Context.MODE_PRIVATE)

    fun register(messenger: BinaryMessenger) {
        // Keystore calls can take a while, so keep them off the main thread.
        val queue = messenger.makeBackgroundTaskQueue()
        MethodChannel(messenger, "app.lunara.mobile/vault", StandardMethodCodec.INSTANCE, queue)
            .setMethodCallHandler(::handle)
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "status" -> result.success(
                    mapOf(
                        "available" to true,
                        "persistence" to "keystore",
                        "hardwareBacked" to isHardwareBacked(vaultKey()),
                    ),
                )
                "read" -> result.success(read(keyOf(call)))
                "write" -> {
                    write(keyOf(call), requireNotNull(call.argument<String>("value")))
                    result.success(null)
                }
                "delete" -> {
                    commit { remove(keyOf(call)) }
                    result.success(null)
                }
                "clear" -> {
                    commit { clear() }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (error: IllegalArgumentException) {
            result.error("INVALID_ARGUMENT", "A valid key and value are required.", null)
        } catch (error: Exception) {
            // The exception text is left out: it must never carry a secret.
            result.error("KEYSTORE_FAILED", "The device vault could not complete the request.", null)
        }
    }

    private fun keyOf(call: MethodCall): String {
        val key = call.argument<String>("key")
        require(key != null && Regex("[A-Za-z0-9._-]{1,128}").matches(key))
        return key
    }

    private fun read(key: String): String? {
        val stored = preferences.getString(key, null) ?: return null
        val parts = stored.split(".", limit = 2)
        check(parts.size == 2)
        val cipher = Cipher.getInstance(TRANSFORMATION)
        val iv = Base64.decode(parts[0], Base64.NO_WRAP)
        cipher.init(Cipher.DECRYPT_MODE, vaultKey(), GCMParameterSpec(128, iv))
        cipher.updateAAD(key.toByteArray())
        return String(cipher.doFinal(Base64.decode(parts[1], Base64.NO_WRAP)))
    }

    private fun write(key: String, value: String) {
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, vaultKey(), SecureRandom())
        cipher.updateAAD(key.toByteArray())
        val sealed = cipher.doFinal(value.toByteArray())
        val stored = Base64.encodeToString(cipher.iv, Base64.NO_WRAP) +
            "." + Base64.encodeToString(sealed, Base64.NO_WRAP)
        commit { putString(key, stored) }
    }

    /** Waits for the write: losing the database key would lose the database. */
    private fun commit(edit: android.content.SharedPreferences.Editor.() -> Unit) {
        val editor = preferences.edit()
        editor.edit()
        check(editor.commit())
    }

    @Synchronized
    private fun vaultKey(): SecretKey {
        val keyStore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        if (keyStore.containsAlias(ALIAS)) return keyStore.getKey(ALIAS, null) as SecretKey
        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        generator.init(
            KeyGenParameterSpec.Builder(
                ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build(),
        )
        return generator.generateKey()
    }

    @Suppress("DEPRECATION") // The replacement needs API 31; minSdk is 24.
    private fun isHardwareBacked(key: SecretKey): Boolean = try {
        val factory = SecretKeyFactory.getInstance(key.algorithm, KEYSTORE)
        (factory.getKeySpec(key, KeyInfo::class.java) as KeyInfo).isInsideSecureHardware
    } catch (_: Exception) {
        false
    }

    private companion object {
        const val KEYSTORE = "AndroidKeyStore"
        const val ALIAS = "lunara-vault-key-v1"
        const val TRANSFORMATION = "AES/GCM/NoPadding"
    }
}
