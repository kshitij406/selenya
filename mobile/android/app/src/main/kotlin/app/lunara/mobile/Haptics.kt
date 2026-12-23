package app.lunara.mobile

import android.app.Activity
import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.VibrationEffect.Composition
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.view.HapticFeedbackConstants
import androidx.annotation.RequiresApi
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Plays the effects that haptics.dart describes. The values live there. This
 * picks the best the phone can do: primitives, then the system's own effects,
 * and on a basic motor one short click for main actions and nothing else.
 */
class Haptics(private val activity: Activity) {
    private val vibrator: Vibrator? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            activity.getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            activity.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "app.lunara.mobile/haptics").setMethodCallHandler { call, result ->
            when (call.method) {
                "prepare" -> result.success(null)
                "stop" -> {
                    if (vibrator?.hasVibrator() == true) vibrator.cancel()
                    result.success(null)
                }
                "play" -> {
                    play(
                        system = call.argument<String>("system"),
                        fallback = call.argument<String>("fallback") ?: "none",
                        main = call.argument<Boolean>("main") ?: false,
                        beats = call.argument<List<Map<String, Any>>>("beats") ?: emptyList(),
                    )
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun play(system: String?, fallback: String, main: Boolean, beats: List<Map<String, Any>>) {
        val vibrator = vibrator ?: return
        if (!vibrator.hasVibrator()) return
        // The system's own refusal follows the touch feedback setting by itself.
        if (system != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R && refuse()) return
        if (!touchFeedbackOn()) return
        val sdk = Build.VERSION.SDK_INT
        when {
            sdk >= Build.VERSION_CODES.R && compose(vibrator, beats)?.also { send(vibrator, it) } != null -> {}
            sdk >= Build.VERSION_CODES.Q && vibrator.hasAmplitudeControl() ->
                predefined(fallback)?.let { send(vibrator, it) }
            main -> click()
        }
    }

    private fun refuse() =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.R &&
            activity.window.decorView.performHapticFeedback(HapticFeedbackConstants.REJECT)

    private fun click() =
        activity.window.decorView.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)

    /** From Android 13 the system checks this for USAGE_TOUCH. */
    private fun touchFeedbackOn(): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) return true
        @Suppress("DEPRECATION")
        return Settings.System.getInt(
            activity.contentResolver,
            Settings.System.HAPTIC_FEEDBACK_ENABLED,
            1,
        ) != 0
    }

    /** Null when the phone lacks one of the primitives: then none would play. */
    @RequiresApi(Build.VERSION_CODES.R)
    private fun compose(vibrator: Vibrator, beats: List<Map<String, Any>>): VibrationEffect? {
        if (beats.isEmpty()) return null
        val ids = beats.map { primitive(it["primitive"] as String) ?: return null }.toIntArray()
        if (!vibrator.areAllPrimitivesSupported(*ids)) return null
        val lengths =
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) vibrator.getPrimitiveDurations(*ids)
            else IntArray(ids.size)
        val effect = VibrationEffect.startComposition()
        var end = 0
        beats.forEachIndexed { i, beat ->
            // A pause counts from the end of the one before, and `at` from the start.
            val pause = maxOf(0, (beat["at"] as Int) - end)
            effect.addPrimitive(ids[i], (beat["scale"] as Double).toFloat().coerceIn(0f, 1f), pause)
            end += pause + lengths[i]
        }
        return effect.compose()
    }

    private fun primitive(name: String): Int? {
        val twelve = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S
        return when (name) {
            "click" -> Composition.PRIMITIVE_CLICK
            "tick" -> Composition.PRIMITIVE_TICK
            "quickRise" -> Composition.PRIMITIVE_QUICK_RISE
            // Before Android 12 the light tick is the closest.
            "lowTick" -> if (twelve) Composition.PRIMITIVE_LOW_TICK else Composition.PRIMITIVE_TICK
            "thud" -> if (twelve) Composition.PRIMITIVE_THUD else Composition.PRIMITIVE_CLICK
            else -> null
        }
    }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun predefined(name: String): VibrationEffect? = when (name) {
        "tick" -> VibrationEffect.EFFECT_TICK
        "click" -> VibrationEffect.EFFECT_CLICK
        "heavy" -> VibrationEffect.EFFECT_HEAVY_CLICK
        "doubleClick", "reject" -> VibrationEffect.EFFECT_DOUBLE_CLICK
        else -> null
    }?.let { VibrationEffect.createPredefined(it) }

    @RequiresApi(Build.VERSION_CODES.Q)
    private fun send(vibrator: Vibrator, effect: VibrationEffect) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            vibrator.vibrate(effect, VibrationAttributes.createForUsage(VibrationAttributes.USAGE_TOUCH))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(
                effect,
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
        }
    }
}
