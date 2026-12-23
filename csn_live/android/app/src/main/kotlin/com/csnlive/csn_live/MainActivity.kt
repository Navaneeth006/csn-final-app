package com.csnlive.csn_live

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.common.MethodChannel
import android.content.Intent
import android.os.Build

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "csn_live/native_player",
            RtspPlayerFactory(flutterEngine.dartExecutor.binaryMessenger),
        )
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "csn_live/browser_overlay",
            BrowserOverlayFactory(flutterEngine.dartExecutor.binaryMessenger),
        )
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "csn_live/recording_service")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        val directory = call.argument<String>("directory")
                        if (directory.isNullOrBlank()) {
                            result.error("bad_directory", "Recording folder is missing", null)
                        } else {
                            val intent = Intent(this, RecordingLimitService::class.java)
                                .setAction(RecordingLimitService.ACTION_START)
                                .putExtra(RecordingLimitService.EXTRA_DIRECTORY, directory)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                startForegroundService(intent)
                            } else {
                                // startForegroundService exists only from Android 8 (API 26),
                                // while this app supports API 24. The service calls
                                // startForeground() itself, so startService is correct here.
                                startService(intent)
                            }
                            result.success(true)
                        }
                    }
                    "stop" -> {
                        startService(Intent(this, RecordingLimitService::class.java)
                            .setAction(RecordingLimitService.ACTION_STOP))
                        result.success(true)
                    }
                    "status" -> {
                        val prefs = getSharedPreferences(RecordingLimitService.PREFS, MODE_PRIVATE)
                        result.success(mapOf(
                            "active" to prefs.getBoolean("active", false),
                            "startedAt" to prefs.getLong("startedAt", 0L),
                            "lastPath" to (prefs.getString("lastPath", null) ?: ""),
                        ))
                    }
                    else -> result.notImplemented()
                }
            }
    }
}


