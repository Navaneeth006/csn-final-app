package com.csnlive.csn_live

import android.content.Context
import android.net.Uri
import android.util.Log
import android.view.View
import android.widget.FrameLayout
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import org.videolan.libvlc.LibVLC
import org.videolan.libvlc.Media
import org.videolan.libvlc.MediaPlayer
import org.videolan.libvlc.util.VLCVideoLayout

internal class RtspPlayerFactory(private val messenger: BinaryMessenger) :
    PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView =
        RtspPlayerPlatformView(context, messenger, viewId)
}

private class RtspPlayerPlatformView(
    context: Context,
    messenger: BinaryMessenger,
    viewId: Int,
) : PlatformView, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val id = viewId
    private val videoLayout = VLCVideoLayout(context)
    private val root = FrameLayout(context).apply {
        setBackgroundColor(android.graphics.Color.BLACK)
        addView(videoLayout, FrameLayout.LayoutParams(-1, -1))
    }
    private val methodChannel = MethodChannel(messenger, "csn_live/player/$id")
    private val eventChannel = EventChannel(messenger, "csn_live/events/$id")
    private var eventSink: EventChannel.EventSink? = null
    private var libVlc: LibVLC? = null
    private var player: MediaPlayer? = null
    private var lastRecordPath: String? = null

    init {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
        createPlayer()
    }

    private fun createPlayer() {
        val retainedPlayer = VlcRecordingRuntime.player
        val retainedVlc = VlcRecordingRuntime.libVlc
        if (VlcRecordingRuntime.recording && retainedPlayer != null && retainedVlc != null) {
            player = retainedPlayer
            libVlc = retainedVlc
            retainedPlayer.setEventListener { event -> onVlcEvent(retainedPlayer, event) }
            retainedPlayer.attachViews(videoLayout, null, false, false)
            VlcRecordingRuntime.listener = { event -> emit(event["type"] as String, *event.filterKeys { it != "type" }.map { it.key to it.value }.toTypedArray()) }
            return
        }
        // Keep LibVLC's normal RTSP negotiation for the first attempt, as the
        // official Android player does. The Dart side may retry with TCP.
        val vlc = LibVLC(root.context, arrayListOf("--verbose=2"))
        val mediaPlayer = MediaPlayer(vlc)
        mediaPlayer.setEventListener { event -> onVlcEvent(mediaPlayer, event) }
        mediaPlayer.attachViews(videoLayout, null, false, false)
        libVlc = vlc
        player = mediaPlayer
        VlcRecordingRuntime.player = mediaPlayer
        VlcRecordingRuntime.libVlc = vlc
        VlcRecordingRuntime.listener = { event -> emit(event["type"] as String, *event.filterKeys { it != "type" }.map { it.key to it.value }.toTypedArray()) }
    }

    private fun onVlcEvent(mediaPlayer: MediaPlayer, event: MediaPlayer.Event) {
        if (event.type == MediaPlayer.Event.Vout) {
            val outputCount = event.voutCount
            Log.i(TAG, "LibVLC video outputs changed: $outputCount")
            if (outputCount <= 0) {
                dispatch(mapOf("type" to "videoOutputLost"))
            } else {
                emitVideoOutput(mediaPlayer, outputCount, 0)
            }
            return
        }

        val payload = when (event.type) {
            MediaPlayer.Event.Opening -> mapOf("type" to "opening")
            MediaPlayer.Event.Buffering -> mapOf("type" to "buffering", "percent" to event.buffering)
            MediaPlayer.Event.Playing -> {
                // Some live RTSP feeds reach Playing before a video stream is
                // selected. Tracks are available now, so select the first one
                // and let LibVLC create its video output.
                if (mediaPlayer.currentVideoTrack == null) {
                    mediaPlayer.setVideoTrackEnabled(true)
                }
                val track = mediaPlayer.currentVideoTrack
                mapOf(
                    "type" to "playing",
                    "width" to (track?.width ?: 0),
                    "height" to (track?.height ?: 0),
                    "videoTrack" to (track != null),
                    "videoTracks" to mediaPlayer.videoTracksCount,
                )
            }
            MediaPlayer.Event.EncounteredError -> {
                Log.e(TAG, "LibVLC reported an RTSP playback error")
                mapOf("type" to "error", "message" to "LibVLC could not open the RTSP stream. Check the camera address, login, and network.")
            }
            MediaPlayer.Event.RecordChanged -> {
                lastRecordPath = event.recordPath?.takeIf { it.isNotBlank() } ?: lastRecordPath
                VlcRecordingRuntime.lastPath = lastRecordPath
                VlcRecordingRuntime.recording = event.recording
                mapOf("type" to "recording", "active" to event.recording, "path" to lastRecordPath)
            }
            MediaPlayer.Event.EndReached -> mapOf("type" to "ended")
            else -> return
        }
        dispatch(payload)
    }

    private fun emitVideoOutput(mediaPlayer: MediaPlayer, outputCount: Int, attempt: Int) {
        root.postDelayed({
            if (player !== mediaPlayer) return@postDelayed
            val track = mediaPlayer.currentVideoTrack
            val width = track?.width ?: 0
            val height = track?.height ?: 0
            if (width > 0 && height > 0) {
                Log.i(TAG, "LibVLC video output ready: ${width}x$height ($outputCount output(s))")
                dispatch(
                    mapOf(
                        "type" to "videoOutput",
                        "width" to width,
                        "height" to height,
                        "outputs" to outputCount,
                    ),
                )
            } else if (attempt < 3) {
                emitVideoOutput(mediaPlayer, outputCount, attempt + 1)
            } else {
                Log.w(TAG, "LibVLC created video output but has no sized video track")
                dispatch(
                    mapOf(
                        "type" to "videoOutputPending",
                        "outputs" to outputCount,
                        "width" to width,
                        "height" to height,
                    ),
                )
            }
        }, if (attempt == 0) 250L else 500L)
    }

    private fun dispatch(payload: Map<String, Any?>) {
        val listener = VlcRecordingRuntime.listener
        if (listener != null) {
            listener.invoke(payload)
        } else {
            emit(payload["type"] as String, *payload.filterKeys { it != "type" }.map { it.key to it.value }.toTypedArray())
        }
    }

    private fun emit(type: String, vararg fields: Pair<String, Any?>) {
        val event = mutableMapOf<String, Any?>("type" to type)
        fields.forEach { (key, value) -> event[key] = value }
        root.post { eventSink?.success(event) }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val mediaPlayer = player
        when (call.method) {
            "connect" -> {
                val url = call.argument<String>("url")?.trim()
                val forceTcp = call.argument<Boolean>("forceTcp") ?: false
                val hardwareDecoder = call.argument<Boolean>("hardwareDecoder") ?: true
                if (url.isNullOrBlank() || mediaPlayer == null || libVlc == null) {
                    result.error("bad_request", "A camera address is required.", null)
                    return
                }
                try {
                    if (mediaPlayer.isPlaying) mediaPlayer.stop()
                    val media = Media(libVlc!!, Uri.parse(url))
                    media.setHWDecoderEnabled(hardwareDecoder, false)
                    media.addOption(":network-caching=1200")
                    if (forceTcp) media.addOption(":rtsp-tcp")
                    mediaPlayer.media = media
                    media.release()
                    // A stream may report Playing while LibVLC has not selected
                    // its video elementary stream. Explicitly enable the first
                    // available video track so RTSP cameras can create a Vout.
                    mediaPlayer.setVideoTrackEnabled(true)
                    Log.i(TAG, "Video track selection enabled before playback")
                    emit(
                        "connecting",
                        "transport" to if (forceTcp) "tcp" else "auto",
                        "hardwareDecoder" to hardwareDecoder,
                    )
                    mediaPlayer.play()
                    result.success(true)
                } catch (error: Throwable) {
                    Log.e(TAG, "Failed to start LibVLC stream", error)
                    emit(
                        "error",
                        "message" to (error.localizedMessage
                            ?: "LibVLC could not start this stream. Check the RTSP address and club Wi-Fi."),
                    )
                    result.success(false)
                }
            }
            "startRecording" -> {
                val directory = call.argument<String>("directory")
                if (mediaPlayer == null || directory.isNullOrBlank()) {
                    result.error("bad_request", "Recording folder is unavailable.", null)
                    return
                }
                try {
                    lastRecordPath = null
                    VlcRecordingRuntime.lastPath = null
                    val started = mediaPlayer.record(directory)
                    VlcRecordingRuntime.recording = started
                    result.success(started)
                } catch (error: Exception) {
                    result.error("record_failed", error.localizedMessage, null)
                }
            }
            "stopRecording" -> {
                if (mediaPlayer == null) {
                    result.success(lastRecordPath)
                    return
                }
                try {
                    mediaPlayer.record(null)
                    result.success(lastRecordPath)
                } catch (error: Exception) {
                    result.error("record_stop_failed", error.localizedMessage, null)
                }
            }
            "mute" -> {
                mediaPlayer?.volume = if (call.argument<Boolean>("muted") == true) 0 else 100
                result.success(true)
            }
            "disconnect" -> {
                mediaPlayer?.stop()
                emit("disconnected")
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        eventSink = events
    }

    override fun onCancel(arguments: Any?) {
        eventSink = null
    }

    override fun getView(): View = root

    override fun dispose() {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        try {
            player?.detachViews()
            if (!VlcRecordingRuntime.recording) {
                player?.record(null)
                player?.stop()
                player?.release()
                libVlc?.release()
                if (VlcRecordingRuntime.player === player) {
                    VlcRecordingRuntime.player = null
                    VlcRecordingRuntime.libVlc = null
                }
            }
            VlcRecordingRuntime.listener = null
        } catch (error: Exception) {
            Log.w(TAG, "Error while releasing player", error)
        }
        player = null
        libVlc = null
    }

    companion object {
        private const val TAG = "RtspStreamer"
    }
}

internal object VlcRecordingRuntime {
    @Volatile var player: MediaPlayer? = null
    @Volatile var libVlc: LibVLC? = null
    @Volatile var recording: Boolean = false
    @Volatile var lastPath: String? = null
    @Volatile var listener: ((Map<String, Any?>) -> Unit)? = null

    @Synchronized
    fun stopForService(): String? {
        if (recording) {
            try {
                player?.record(null)
            } catch (error: Exception) {
                Log.e("RtspV3", "Could not stop background recording", error)
            }
        }
        recording = false
        return lastPath
    }
}


