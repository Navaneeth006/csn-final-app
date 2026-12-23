package com.csnlive.csn_live

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.net.wifi.WifiManager
import androidx.core.app.NotificationCompat

class RecordingLimitService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var wakeLock: PowerManager.WakeLock? = null
    private var wifiLock: WifiManager.WifiLock? = null
    private val stopAtLimit = Runnable { finishRecording() }

    override fun onCreate() {
        super.onCreate()
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_START -> begin(intent.getStringExtra(EXTRA_DIRECTORY).orEmpty())
            ACTION_STOP -> finishRecording()
        }
        return START_NOT_STICKY
    }

    private fun begin(directory: String) {
        if (directory.isBlank()) {
            stopSelf()
            return
        }
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        val startedAt = prefs.getLong("startedAt", 0L).takeIf { prefs.getBoolean("active", false) }
            ?: System.currentTimeMillis()
        prefs.edit()
            .putBoolean("active", true)
            .putLong("startedAt", startedAt)
            .putString("directory", directory)
            .apply()
        startForeground(NOTIFICATION_ID, notification())
        acquireLocks()
        handler.removeCallbacks(stopAtLimit)
        val remaining = (MAX_DURATION_MS - (System.currentTimeMillis() - startedAt)).coerceAtLeast(0L)
        handler.postDelayed(stopAtLimit, remaining)
    }

    private fun finishRecording() {
        handler.removeCallbacks(stopAtLimit)
        val finalPath = VlcRecordingRuntime.stopForService()
        val prefs = getSharedPreferences(PREFS, MODE_PRIVATE)
        prefs.edit()
            .putBoolean("active", false)
            .putLong("stoppedAt", System.currentTimeMillis())
            .putString("lastPath", finalPath ?: prefs.getString("lastPath", ""))
            .apply()
        releaseLocks()
        stopForeground(STOP_FOREGROUND_REMOVE)
        stopSelf()
    }

    private fun acquireLocks() {
        if (wakeLock?.isHeld != true) {
            wakeLock = (getSystemService(POWER_SERVICE) as PowerManager)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "CSNLive:Recording")
                .also { it.acquire(MAX_DURATION_MS + 30_000L) }
        }
        if (wifiLock?.isHeld != true) {
            @Suppress("DEPRECATION")
            wifiLock = (applicationContext.getSystemService(WIFI_SERVICE) as WifiManager)
                .createWifiLock(WifiManager.WIFI_MODE_FULL_HIGH_PERF, "CSNLive:Recording")
                .also { it.acquire() }
        }
    }

    private fun releaseLocks() {
        wakeLock?.takeIf { it.isHeld }?.release()
        wifiLock?.takeIf { it.isHeld }?.release()
        wakeLock = null
        wifiLock = null
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Camera recording",
                NotificationManager.IMPORTANCE_LOW,
            ).apply { description = "Keeps the CSN.Live camera recording active while minimized." }
            getSystemService(NotificationManager::class.java).createNotificationChannel(channel)
        }
    }

    private fun notification(): Notification {
        val stop = PendingIntent.getService(
            this,
            45,
            Intent(this, RecordingLimitService::class.java).setAction(ACTION_STOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(android.R.drawable.presence_video_online)
            .setContentTitle("CSN.Live is recording")
            .setContentText("Camera and overlay · stops automatically at 60 minutes")
            .setOngoing(true)
            .addAction(android.R.drawable.ic_media_pause, "Stop", stop)
            .build()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onDestroy() {
        handler.removeCallbacks(stopAtLimit)
        releaseLocks()
        super.onDestroy()
    }

    companion object {
        const val ACTION_START = "com.csnlive.csn_live.START_RECORDING"
        const val ACTION_STOP = "com.csnlive.csn_live.STOP_RECORDING"
        const val EXTRA_DIRECTORY = "recordingDirectory"
        const val PREFS = "rtspv3_recording"
        private const val CHANNEL_ID = "rtspv3_recording"
        private const val NOTIFICATION_ID = 2407
        private const val MAX_DURATION_MS = 60L * 60L * 1000L
    }
}



