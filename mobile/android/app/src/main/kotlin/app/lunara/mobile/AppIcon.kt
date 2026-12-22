package app.lunara.mobile

import android.content.ComponentName
import android.content.Context
import android.content.pm.PackageManager
import android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_DEFAULT
import android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_DISABLED
import android.content.pm.PackageManager.COMPONENT_ENABLED_STATE_ENABLED
import android.content.pm.PackageManager.DONT_KILL_APP
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * The app icon the user picked. Android itself remembers it, as the enabled
 * launcher entry, so the choice is in no setting, export or backup.
 */
class AppIcon(private val context: Context) {
    private val packages: PackageManager get() = context.packageManager

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "app.lunara.mobile/icon").setMethodCallHandler { call, result ->
            when (call.method) {
                "current" -> result.success(current())
                "set" -> {
                    val name = call.argument<String>("name")
                    if (name in ALIASES) {
                        set(name!!)
                        result.success(null)
                    } else {
                        result.error("INVALID_ARGUMENT", "Unknown icon.", null)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun component(name: String) =
        ComponentName(context.packageName, "app.lunara.mobile.${ALIASES.getValue(name)}")

    private fun current() = ALIASES.keys.firstOrNull {
        when (packages.getComponentEnabledSetting(component(it))) {
            COMPONENT_ENABLED_STATE_ENABLED -> true
            COMPONENT_ENABLED_STATE_DEFAULT -> it == DEFAULT
            else -> false
        }
    } ?: DEFAULT

    private fun set(name: String) {
        // The new entry comes first, so there is never a moment without one.
        val states = ALIASES.keys.sortedByDescending { it == name }.map {
            component(it) to
                if (it == name) COMPONENT_ENABLED_STATE_ENABLED else COMPONENT_ENABLED_STATE_DISABLED
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            packages.setComponentEnabledSettings(
                states.map { (component, state) ->
                    PackageManager.ComponentEnabledSetting(component, state, DONT_KILL_APP)
                },
            )
        } else {
            for ((component, state) in states) {
                packages.setComponentEnabledSetting(component, state, DONT_KILL_APP)
            }
        }
    }

    private companion object {
        const val DEFAULT = "selenya"

        /** Names match AppIconChoice in Dart, aliases match the manifest. */
        val ALIASES = mapOf("selenya" to "IconSelenya", "pride" to "IconPride", "trans" to "IconTrans")
    }
}
