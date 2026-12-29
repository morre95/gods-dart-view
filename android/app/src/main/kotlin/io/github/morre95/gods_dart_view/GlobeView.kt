package io.github.morre95.gods_dart_view

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Color
import android.view.View
import android.webkit.*
import androidx.webkit.JavaScriptReplyProxy
import androidx.webkit.WebViewAssetLoader
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.platform.PlatformView

private const val ORIGIN = "https://appassets.androidplatform.net"
private const val PAGE = "$ORIGIN/assets/globe/index.html"

@SuppressLint("SetJavaScriptEnabled")
internal class GlobeView(context: Context, id: Int, messenger: BinaryMessenger) : PlatformView {
    private val channel = MethodChannel(messenger, "gdv/globe/$id")
    private val web = WebView(context)
    private var port: JavaScriptReplyProxy? = null
    private var closed = false
    private var crashed = false

    init {
        val assets = WebViewAssetLoader.Builder()
            .addPathHandler("/assets/", WebViewAssetLoader.AssetsPathHandler(context))
            .build()

        web.setBackgroundColor(Color.rgb(6, 15, 25))
        web.settings.apply {
            allowFileAccess = false
            allowContentAccess = false
            javaScriptEnabled = true
            mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
        }
        web.webViewClient = object : WebViewClient() {
            override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest) = true

            override fun shouldInterceptRequest(view: WebView, request: WebResourceRequest): WebResourceResponse {
                val url = request.url
                if (url.toString().startsWith("$ORIGIN/assets/globe/") && request.method == "GET") {
                    assets.shouldInterceptRequest(url)?.let { return it }
                }
                // A missing file must never fall through to the network.
                return WebResourceResponse("text/plain", "utf-8", 403, "Blocked", emptyMap(), null)
            }

            override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
                crashed = true
                port = null
                if (!closed) channel.invokeMethod("failure", null)
                return true
            }
        }

        val supported = WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)
        if (supported) {
            WebViewCompat.addWebMessageListener(web, "GlobeHost", setOf(ORIGIN)) {
                view, message, origin, mainFrame, reply ->
                if (!closed && !crashed && view === web && mainFrame && origin.toString() == ORIGIN) {
                    val text = message.data
                    if (text != null && text.length <= 2048) {
                        port = reply
                        channel.invokeMethod("event", text)
                    }
                }
            }
        }
        channel.setMethodCallHandler { call, result ->
            if (!supported || closed || crashed) {
                result.error("unavailable", "WebView messaging unavailable", null)
                return@setMethodCallHandler
            }
            when (call.method) {
                "open" -> web.loadUrl("$PAGE#$id")
                "send" -> port?.postMessage(call.arguments as String)
                "pause" -> web.onPause()
                "resume" -> web.onResume()
                else -> return@setMethodCallHandler result.notImplemented()
            }
            result.success(null)
        }
    }

    override fun getView(): View = web
    override fun dispose() {
        closed = true
        port = null
        channel.setMethodCallHandler(null)
        web.destroy()
    }
}
