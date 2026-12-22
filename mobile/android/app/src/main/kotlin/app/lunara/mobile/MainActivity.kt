package app.lunara.mobile

import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var legacyWebData: LegacyWebData? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        // The app switcher would show the last page, even with a PIN set.
        if (Build.VERSION.SDK_INT >= 33) setRecentsScreenshotEnabled(false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        SecureVault(applicationContext).register(messenger)
        AppIcon(applicationContext).register(messenger)
        Biometrics(this).register(messenger)
        LunaraCycleWidgetProvider.register(applicationContext, messenger)
        legacyWebData = LegacyWebData(this).also { it.register(messenger) }
        MethodChannel(messenger, "app.lunara.mobile/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "timeZone" -> result.success(TimeZone.getDefault().id)
                "hidePages" -> {
                    hidePages(call.arguments == true)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /**
     * Before Android 13 only this empties the app switcher. It blocks screenshots
     * too, so it is on only while a PIN is set.
     */
    private fun hidePages(hide: Boolean) {
        if (Build.VERSION.SDK_INT >= 33) return // onCreate has done it.
        if (hide) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        legacyWebData?.close()
        legacyWebData = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
