package app.lunara.mobile

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.view.View
import android.widget.RemoteViews
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONException
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * The home screen widget. The class name, the preferences file and its key come
 * from the original app and must not change, or widgets already on a home screen
 * stop working.
 */
class LunaraCycleWidgetProvider : AppWidgetProvider() {
    override fun onEnabled(context: Context) = WidgetRefreshJobService.schedule(context)

    override fun onDisabled(context: Context) = WidgetRefreshJobService.cancel(context)

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        render(context, manager, ids)

    companion object {
        const val FROM_WIDGET = "fromWidget"
        private const val PREFERENCES = "lunara.widget.v1"
        private const val SNAPSHOT = "cycle-widget-snapshot-v1"

        fun register(context: Context, messenger: BinaryMessenger) {
            MethodChannel(messenger, "app.lunara.mobile/widget").setMethodCallHandler { call, result ->
                when (call.method) {
                    "publish" -> save(context, call.argument<String>("snapshot"))
                    "clear" -> save(context, null)
                    else -> return@setMethodCallHandler result.notImplemented()
                }
                result.success(null)
            }
        }

        private fun save(context: Context, snapshot: String?) {
            context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit()
                .putString(SNAPSHOT, snapshot).apply()
            updateAll(context)
        }

        fun updateAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val provider = ComponentName(context, LunaraCycleWidgetProvider::class.java)
            render(context, manager, manager.getAppWidgetIds(provider))
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val (headline, detail) = read(context)
            // MainActivity and not a launcher alias, which an icon change disables.
            val open = PendingIntent.getActivity(
                context,
                0,
                Intent(context, MainActivity::class.java)
                    .setAction(Intent.ACTION_MAIN)
                    .putExtra(FROM_WIDGET, true)
                    .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.lunara_cycle_widget)
                views.setTextViewText(R.id.widget_headline, headline)
                views.setTextViewText(R.id.widget_detail, detail)
                views.setViewVisibility(R.id.widget_detail, if (detail.isEmpty()) View.GONE else View.VISIBLE)
                views.setOnClickPendingIntent(R.id.widget_root, open)
                manager.updateAppWidget(id, views)
            }
        }

        private fun read(context: Context): Pair<String, String> {
            val empty = "Open Selenya" to "Log today to see your cycle at a glance."
            val json = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
                .getString(SNAPSHOT, null) ?: return empty
            return try {
                val snapshot = JSONObject(json)
                // With a PIN the home screen says nothing about the cycle.
                if (snapshot.optBoolean("locked")) return "Open Selenya" to ""
                // The text of an earlier day would be wrong today. An older app
                // wrote one text without days, which the next start replaces.
                val today = snapshot.optJSONObject("days")?.optJSONArray(SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date()))
                val headline = today?.optString(0)?.trim().orEmpty()
                if (headline.isEmpty()) empty else headline to today!!.optString(1).trim().ifEmpty { "Tap to check in" }
            } catch (_: JSONException) {
                empty
            }
        }
    }
}
