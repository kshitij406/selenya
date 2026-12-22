package app.lunara.mobile

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var legacyWebData: LegacyWebData? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        SecureVault(applicationContext).register(messenger)
        AppIcon(applicationContext).register(messenger)
        Biometrics(this).register(messenger)
        LunaraCycleWidgetProvider.register(applicationContext, messenger)
        legacyWebData = LegacyWebData(this).also { it.register(messenger) }
        MethodChannel(messenger, "app.lunara.mobile/device").setMethodCallHandler { call, result ->
            if (call.method == "timeZone") result.success(TimeZone.getDefault().id)
            else result.notImplemented()
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        legacyWebData?.close()
        legacyWebData = null
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
