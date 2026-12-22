package app.lunara.mobile

import android.annotation.SuppressLint
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.webkit.JavascriptInterface
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebResourceRequest
import android.webkit.WebResourceResponse
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * Reads the database of the original app, which ran in a WebView and kept its
 * records in IndexedDB. Only the WebView can open those files, so a hidden one
 * loads a small page under the original's address and hands the records over.
 * They stay encrypted here. Nothing is written, and nothing reaches the network.
 */
class LegacyWebData(private val context: Context) {
    private val main = Handler(Looper.getMainLooper())
    private var reader: Reader? = null

    /** Android's own name for `getDir("webview")`. Every WebView keeps its data in it. */
    private val webViewFolder = File(context.applicationInfo.dataDir, "app_webview")

    fun register(messenger: BinaryMessenger) {
        MethodChannel(messenger, "app.lunara.mobile/legacy").setMethodCallHandler { call, result ->
            when (call.method) {
                // This app opens no other WebView, so without the folder there was no original app.
                "exists" -> result.success(webViewFolder.isDirectory)
                "read" -> {
                    reader?.fail("replaced")
                    reader = Reader(result).also { it.start() }
                }
                else -> result.notImplemented()
            }
        }
    }

    fun close() {
        reader?.fail("closed")
    }

    private fun hasOriginalDatabase() = webViewFolder.walkTopDown().any {
        it.name.startsWith("https_localhost_") && it.name.endsWith(".indexeddb.leveldb")
    }

    /**
     * Looking for a missing database can create its folder. So the answer from
     * before the first attempt is kept, or a second one would report damage.
     */
    @SuppressLint("ApplySharedPref") // It has to be saved before the attempt.
    private fun hadDatabaseAtFirst(): Boolean {
        val saved = context.getSharedPreferences("selenya.legacy", Context.MODE_PRIVATE)
        if (!saved.contains("had-database")) {
            saved.edit().putBoolean("had-database", hasOriginalDatabase()).commit()
        }
        return saved.getBoolean("had-database", true)
    }

    /** One attempt. Everything here runs on the main thread. */
    private inner class Reader(private val result: MethodChannel.Result) {
        private var webView: WebView? = null
        private var finished = false
        private val hadDatabase = hadDatabaseAtFirst()
        private val rows = mutableListOf<Map<String, String>>()
        private val timeout = Runnable { fail("timeout") }

        @SuppressLint("SetJavaScriptEnabled")
        fun start() {
            keepWaiting()
            try {
                val view = WebView(context)
                webView = view
                view.settings.javaScriptEnabled = true
                view.settings.domStorageEnabled = true
                view.settings.allowFileAccess = false
                view.settings.allowContentAccess = false
                view.addJavascriptInterface(PageBridge(this), "SelenyaLegacy")
                view.webViewClient = Client(this)
                view.loadUrl(PAGE_URL)
            } catch (_: Exception) {
                fail("webview")
            }
        }

        fun keepWaiting() {
            main.removeCallbacks(timeout)
            main.postDelayed(timeout, TIMEOUT_MS)
        }

        fun addRows(table: String, json: String) {
            if (finished) return
            keepWaiting()
            rows += mapOf("table" to table, "rows" to json)
        }

        fun succeed(version: Int, counts: String) = finish {
            result.success(mapOf("version" to version, "counts" to counts, "chunks" to rows))
        }

        /** The files are there but hold no database: that is damage, not an empty app. */
        fun missing() = if (hadDatabase) fail("missing") else finish { result.success(null) }

        /** [code] is a fixed word or an error name. It never holds user data. */
        fun fail(code: String) = finish {
            result.error("LEGACY_READ_FAILED", code, null)
        }

        private fun finish(answer: () -> Unit) {
            if (finished) return
            finished = true
            main.removeCallbacks(timeout)
            webView?.destroy()
            webView = null
            if (reader === this) reader = null
            answer()
        }
    }

    /** Called by the page on a WebView thread. */
    private inner class PageBridge(private val reader: Reader) {
        @JavascriptInterface
        fun rows(table: String, json: String) = post { reader.addRows(table, json) }

        @JavascriptInterface
        fun done(version: Int, counts: String) = post { reader.succeed(version, counts) }

        @JavascriptInterface
        fun missing() = post { reader.missing() }

        @JavascriptInterface
        fun failed(code: String) = post { reader.fail(code.take(60)) }

        private fun post(action: () -> Unit) {
            main.post(action)
        }
    }

    private inner class Client(private val reader: Reader) : WebViewClient() {
        /** Answers every request itself, so nothing can reach the network. */
        override fun shouldInterceptRequest(
            view: WebView,
            request: WebResourceRequest,
        ): WebResourceResponse {
            if (request.url.toString() != PAGE_URL) {
                return WebResourceResponse(
                    "text/plain", "utf-8", 404, "Not Found", emptyMap(), "".byteInputStream(),
                )
            }
            val page = context.assets.open("legacy_reader.html")
            return WebResourceResponse("text/html", "utf-8", page)
        }

        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) = true

        override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
            reader.fail(if (Build.VERSION.SDK_INT >= 26 && detail.didCrash()) "crashed" else "stopped")
            return true
        }
    }

    private companion object {
        /** Capacitor's default address, which the original never changed. */
        const val PAGE_URL = "https://localhost/selenya-legacy-reader.html"

        /** Longest silence from the page, not the longest migration. */
        const val TIMEOUT_MS = 60_000L
    }
}
