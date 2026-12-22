package app.lunara.mobile

import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.hardware.fingerprint.FingerprintManager
import android.os.Build
import android.os.CancellationSignal
import androidx.annotation.RequiresApi
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** App unlock with the system's own prompt. Port of LunaraNativePlugin.java. */
@Suppress("DEPRECATION") // The replacements need API 30; minSdk is 24.
class Biometrics(private val activity: Activity) {
    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "app.lunara.mobile/biometrics").setMethodCallHandler { call, result ->
            when (call.method) {
                "status" -> result.success(status())
                "authenticate" -> {
                    val reason = call.argument<String>("reason")?.trim()
                    when {
                        reason.isNullOrEmpty() ->
                            result.error("INVALID_ARGUMENT", "A reason is required.", null)
                        Build.VERSION.SDK_INT < Build.VERSION_CODES.P -> result.success("UNSUPPORTED")
                        else -> prompt(reason, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun status(): Map<String, Any> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) {
            return mapOf(
                "available" to false,
                "enrolled" to false,
                "kind" to "none",
                "reason" to "Biometric unlock needs Android 9 or newer.",
            )
        }
        val state = canAuthenticate()
        val ready = state == BiometricManager.BIOMETRIC_SUCCESS
        return mapOf(
            "available" to ready,
            "enrolled" to ready,
            "kind" to kind(),
            "reason" to when (state) {
                BiometricManager.BIOMETRIC_SUCCESS -> ""
                BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED -> "No fingerprint or face is set up on this phone."
                BiometricManager.BIOMETRIC_ERROR_NO_HARDWARE -> "This phone has no biometric hardware."
                BiometricManager.BIOMETRIC_ERROR_HW_UNAVAILABLE ->
                    "Biometric hardware is temporarily unavailable."
                else -> "Biometric unlock is unavailable."
            },
        )
    }

    private fun canAuthenticate(): Int {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return activity.getSystemService(BiometricManager::class.java)?.canAuthenticate()
                ?: BiometricManager.BIOMETRIC_ERROR_HW_UNAVAILABLE
        }
        val fingerprints = activity.getSystemService(Context.FINGERPRINT_SERVICE) as FingerprintManager?
        return when {
            fingerprints == null || !fingerprints.isHardwareDetected ->
                BiometricManager.BIOMETRIC_ERROR_NO_HARDWARE
            !fingerprints.hasEnrolledFingerprints() -> BiometricManager.BIOMETRIC_ERROR_NONE_ENROLLED
            else -> BiometricManager.BIOMETRIC_SUCCESS
        }
    }

    private fun kind(): String {
        fun has(feature: String) = activity.packageManager.hasSystemFeature(feature)
        return when {
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && has(PackageManager.FEATURE_FACE) -> "face"
            has(PackageManager.FEATURE_FINGERPRINT) -> "fingerprint"
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q && has(PackageManager.FEATURE_IRIS) -> "iris"
            else -> "biometric"
        }
    }

    /** Answers with null when unlocked, otherwise with a code. */
    @RequiresApi(Build.VERSION_CODES.P)
    private fun prompt(reason: String, result: MethodChannel.Result) {
        var answered = false
        // Every callback runs on the main thread. Only the first one counts.
        fun answer(code: String?) {
            if (answered) return
            answered = true
            result.success(code)
        }
        BiometricPrompt.Builder(activity)
            .setTitle("Unlock Selenya")
            .setDescription(reason)
            .setNegativeButton("Cancel", activity.mainExecutor) { _, _ -> answer("USER_CANCELLED") }
            .build()
            .authenticate(
                CancellationSignal(),
                activity.mainExecutor,
                object : BiometricPrompt.AuthenticationCallback() {
                    override fun onAuthenticationSucceeded(success: BiometricPrompt.AuthenticationResult) =
                        answer(null)

                    override fun onAuthenticationError(code: Int, message: CharSequence) =
                        answer(errorCode(code))
                },
            )
    }

    private fun errorCode(code: Int) = when (code) {
        BiometricPrompt.BIOMETRIC_ERROR_USER_CANCELED, BiometricPrompt.BIOMETRIC_ERROR_CANCELED -> "USER_CANCELLED"
        BiometricPrompt.BIOMETRIC_ERROR_NO_BIOMETRICS -> "NOT_ENROLLED"
        BiometricPrompt.BIOMETRIC_ERROR_LOCKOUT, BiometricPrompt.BIOMETRIC_ERROR_LOCKOUT_PERMANENT -> "LOCKED_OUT"
        BiometricPrompt.BIOMETRIC_ERROR_HW_NOT_PRESENT, BiometricPrompt.BIOMETRIC_ERROR_HW_UNAVAILABLE ->
            "BIOMETRIC_UNAVAILABLE"
        else -> "AUTHENTICATION_FAILED"
    }
}
