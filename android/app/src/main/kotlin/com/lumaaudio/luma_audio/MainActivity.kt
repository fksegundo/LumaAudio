package com.lumaaudio.luma_audio

import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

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
