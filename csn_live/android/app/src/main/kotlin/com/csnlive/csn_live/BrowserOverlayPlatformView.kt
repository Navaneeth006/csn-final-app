package com.csnlive.csn_live

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.os.Handler
import android.os.Looper
import android.view.View
import android.webkit.WebChromeClient
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.io.File
import java.io.FileOutputStream

internal class BrowserOverlayFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        BrowserOverlayPlatformView(context, messenger, viewId)
}

private class BrowserOverlayPlatformView(
    context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
) : PlatformView, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val id = viewId
    private val handler = Handler(Looper.getMainLooper())
    private val root = WebView(context)
    private val methodChannel = MethodChannel(messenger, "csn_live/overlay/$id")
    private val eventChannel = EventChannel(messenger, "csn_live/overlay_events/$id")
    private var eventSink: EventChannel.EventSink? = null
    private var captureDirectory: File? = null
    private var framesWritten = 0
    private var pageLoaded = false
    private var captureActive = false

    private val captureFrame = object : Runnable {
        override fun run() {
            if (!captureActive) return
            snapshot()
            handler.postDelayed(this, CAPTURE_INTERVAL_MS)
        }
    }

    init {
        root.setBackgroundColor(Color.TRANSPARENT)
        root.setLayerType(View.LAYER_TYPE_SOFTWARE, null)
        root.settings.javaScriptEnabled = true
        root.settings.domStorageEnabled = true
        root.settings.mediaPlaybackRequiresUserGesture = false
        root.webChromeClient = WebChromeClient()
        root.webViewClient = object : WebViewClient() {
            override fun onPageFinished(view: WebView, url: String) {
                pageLoaded = true
                view.evaluateJavascript(
                    "document.documentElement.style.background='transparent';" +
                        "document.body.style.background='transparent';" +
                        "document.body.style.margin='0';" +
                        "document.body.style.overflow='hidden';",
                    null,
                )
                emit(mapOf("type" to "loaded"))
                if (captureActive) handler.post(captureFrame)
            }
        }
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "load" -> {
                val url = call.argument<String>("url")
                if (url.isNullOrBlank()) {
                    result.error("bad_url", "Overlay link is missing.", null)
                } else {
                    root.loadUrl(url)
                    result.success(true)
                }
            }
            "startCapture" -> {
                val path = call.argument<String>("directory")
                if (path.isNullOrBlank()) {
                    result.error("bad_directory", "Overlay capture folder is missing.", null)
                } else if (!pageLoaded) {
                    result.success(false)
                } else {
                    try {
                        val dir = File(path)
                        dir.mkdirs()
                        dir.listFiles()?.filter { it.name.startsWith("frame_") }?.forEach { it.delete() }
                        captureDirectory = dir
                        framesWritten = 0
                        captureActive = true
                        handler.removeCallbacks(captureFrame)
                        if (pageLoaded) handler.post(captureFrame)
                        result.success(true)
                    } catch (error: Exception) {
                        result.error("capture_start_failed", error.localizedMessage, null)
                    }
                }
            }
            "stopCapture" -> {
                captureActive = false
                handler.removeCallbacks(captureFrame)
                result.success(mapOf("count" to framesWritten, "directory" to captureDirectory?.absolutePath))
            }
            else -> result.notImplemented()
        }
    }

    private fun snapshot() {
        if (!pageLoaded) return
        val width = root.width.coerceAtMost(MAX_CAPTURE_WIDTH)
        val height = root.height.coerceAtMost(MAX_CAPTURE_HEIGHT)
        val directory = captureDirectory ?: return
        if (width < 2 || height < 2) return
        var bitmap: Bitmap? = null
        try {
            bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)
            canvas.drawColor(Color.TRANSPARENT, android.graphics.PorterDuff.Mode.CLEAR)
            root.draw(canvas)
            FileOutputStream(File(directory, "frame_%06d.png".format(framesWritten))).use { out ->
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)
            }
            framesWritten++
        } catch (error: Exception) {
            emit(mapOf("type" to "captureError", "message" to (error.localizedMessage ?: "Overlay frame capture failed")))
        } finally {
            bitmap?.recycle()
        }
    }

    private fun emit(event: Map<String, Any?>) {
        handler.post { eventSink?.success(event) }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun getView(): View = root

    override fun dispose() {
        captureActive = false
        handler.removeCallbacks(captureFrame)
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        root.stopLoading()
        root.destroy()
    }

    companion object {
        private const val CAPTURE_INTERVAL_MS = 200L
        private const val MAX_CAPTURE_WIDTH = 1280
        private const val MAX_CAPTURE_HEIGHT = 1280
    }
}


