package com.lumaaudio.luma_audio

import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.plugin.common.MethodChannel
import okhttp3.MediaType.Companion.toMediaTypeOrNull
import okhttp3.OkHttpClient
import okhttp3.RequestBody.Companion.toRequestBody
import org.schabi.newpipe.extractor.NewPipe
import org.schabi.newpipe.extractor.ServiceList
import org.schabi.newpipe.extractor.downloader.Downloader
import org.schabi.newpipe.extractor.downloader.Request
import org.schabi.newpipe.extractor.downloader.Response
import org.schabi.newpipe.extractor.exceptions.ReCaptchaException
import org.schabi.newpipe.extractor.stream.StreamInfo
import java.io.IOException
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit

class OkHttpNewPipeDownloader : Downloader() {
    companion object {
        const val USER_AGENT =
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36"
    }

    private val client: OkHttpClient = OkHttpClient.Builder()
        .connectTimeout(15, TimeUnit.SECONDS)
        .readTimeout(30, TimeUnit.SECONDS)
        .build()

    @Throws(IOException::class, ReCaptchaException::class)
    override fun execute(request: Request): Response {
        val httpMethod = request.httpMethod()
        val url = request.url()
        val headers = request.headers()
        val dataToSend = request.dataToSend()

        val body = if (dataToSend != null) {
            dataToSend.toRequestBody(
                headers["Content-Type"]?.firstOrNull()?.toMediaTypeOrNull()
            )
        } else if (httpMethod == "POST") {
            ByteArray(0).toRequestBody(null)
        } else {
            null
        }

        val reqBuilder = okhttp3.Request.Builder()
            .method(httpMethod, body)
            .url(url)
            .addHeader("User-Agent", USER_AGENT)

        for ((name, values) in headers) {
            if (name.equals("User-Agent", ignoreCase = true)) continue
            if (values.size > 1) {
                reqBuilder.removeHeader(name)
                for (v in values) reqBuilder.addHeader(name, v)
            } else if (values.size == 1) {
                reqBuilder.header(name, values[0])
            }
        }

        client.newCall(reqBuilder.build()).execute().use { res ->
            if (res.code == 429) {
                throw ReCaptchaException("reCaptcha Challenge requested", url)
            }
            val bodyString = res.body?.string()
            val latestUrl = res.request.url.toString()
            return Response(
                res.code,
                res.message,
                res.headers.toMultimap(),
                bodyString,
                latestUrl
            )
        }
    }
}

object NewPipeAudioExtractor {
    private val executor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var initialized = false

    @Synchronized
    private fun ensureInit() {
        if (!initialized) {
            NewPipe.init(OkHttpNewPipeDownloader())
            initialized = true
        }
    }

    fun extractAudioStream(videoId: String, result: MethodChannel.Result) {
        executor.execute {
            try {
                ensureInit()
                val watchUrl = "https://www.youtube.com/watch?v=$videoId"
                Log.i("LumaNewPipe", "Extracting $watchUrl")
                val info = StreamInfo.getInfo(ServiceList.YouTube, watchUrl)
                val audioStreams = info.audioStreams
                if (audioStreams.isNullOrEmpty()) {
                    Log.w("LumaNewPipe", "No audio streams for $videoId")
                    mainHandler.post { result.success(null) }
                    return@execute
                }

                // Prefer the highest average bitrate across all valid audio streams
                // (ExoPlayer on Android supports Opus/WebM, OGG, and AAC/M4A natively).
                val validStreams = audioStreams.filter { !it.content.isNullOrBlank() }
                val chosen = validStreams.maxWithOrNull(
                    compareBy<org.schabi.newpipe.extractor.stream.AudioStream>(
                        { it.averageBitrate },
                        {
                            val mime = it.format?.mimeType?.lowercase() ?: ""
                            val name = it.format?.name?.lowercase() ?: ""
                            when {
                                mime.contains("opus") || mime.contains("webm") || name.contains("opus") -> 2
                                mime.contains("mp4") || name.contains("m4a") -> 1
                                else -> 0
                            }
                        }
                    )
                )
                if (chosen == null || chosen.content.isNullOrBlank()) {
                    mainHandler.post { result.success(null) }
                    return@execute
                }

                val streamUrl = chosen.content
                val mimeType = chosen.format?.mimeType ?: "audio/mp4"
                val bitrateBps = if (chosen.averageBitrate > 0) chosen.averageBitrate * 1000 else 0
                val contentLength = chosen.itagItem?.contentLength ?: 0L
                val approxBytes = if (contentLength > 0L) {
                    contentLength
                } else {
                    val uri = android.net.Uri.parse(streamUrl)
                    uri.getQueryParameter("clen")?.toLongOrNull() ?: 0L
                }

                Log.i(
                    "LumaNewPipe",
                    "OK $videoId mime=$mimeType br=${chosen.averageBitrate}kbps clen=$approxBytes"
                )

                val payload = mapOf<String, Any?>(
                    "url" to streamUrl,
                    "mimeType" to mimeType,
                    "bitrate" to bitrateBps,
                    "totalBytes" to approxBytes,
                    "userAgent" to OkHttpNewPipeDownloader.USER_AGENT,
                    "cookie" to "",
                    "hasPoToken" to false
                )
                mainHandler.post { result.success(payload) }
            } catch (t: Throwable) {
                Log.e("LumaNewPipe", "FAILED $videoId: ${t.message}", t)
                mainHandler.post { result.success(null) }
            }
        }
    }
}
