package com.lumaaudio.luma_audio

import android.content.Intent
import android.provider.MediaStore
import android.app.SearchManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private var voiceChannel: MethodChannel? = null
    private var pendingVoice: Map<String, String>? = null

    private fun captureVoiceIntent(intent: Intent?) {
        if (intent?.action != MediaStore.INTENT_ACTION_MEDIA_PLAY_FROM_SEARCH) return
        val payload = mutableMapOf("query" to (intent.getStringExtra(SearchManager.QUERY) ?: ""))
        for (key in listOf(MediaStore.EXTRA_MEDIA_TITLE, MediaStore.EXTRA_MEDIA_ARTIST, MediaStore.EXTRA_MEDIA_ALBUM, MediaStore.EXTRA_MEDIA_GENRE, MediaStore.EXTRA_MEDIA_PLAYLIST)) {
            intent.getStringExtra(key)?.let { payload[key] = it }
        }
        intent.action = null
        pendingVoice = payload
        voiceChannel?.invokeMethod("voiceSearch", null)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        captureVoiceIntent(intent)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        voiceChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.lumaaudio.luma_audio/voice"
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                if (call.method == "takeSearch") {
                    val payload = pendingVoice
                    pendingVoice = null
                    result.success(payload)
                } else {
                    result.notImplemented()
                }
            }
        }
        captureVoiceIntent(intent)


        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.lumaaudio.luma_audio/potoken"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "extractAudioStream" -> {
                    val videoId = call.argument<String>("videoId")
                    if (videoId.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "videoId is required", null)
                    } else {
                        NewPipeAudioExtractor.extractAudioStream(videoId, result)
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
