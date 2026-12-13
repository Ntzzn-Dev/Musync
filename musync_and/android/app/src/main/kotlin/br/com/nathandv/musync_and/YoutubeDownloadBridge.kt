package br.com.nathandv.musync_and

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors

/** Owns the native yt-dlp bridge used by the Flutter download flow. */
class YoutubeDownloadBridge(
    context: Context,
    private val messenger: BinaryMessenger,
) {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val downloadExecutor = Executors.newSingleThreadExecutor()
    private val cancelledDownloads = ConcurrentHashMap.newKeySet<String>()

    @Volatile
    private var downloadEvents: EventChannel.EventSink? = null

    fun register() {
        EventChannel(messenger, PROGRESS_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    downloadEvents = events
                }

                override fun onCancel(arguments: Any?) {
                    downloadEvents = null
                }
            },
        )

        MethodChannel(messenger, DOWNLOAD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "downloadAudio" -> startDownload(
                    call.argument("url"),
                    call.argument("directory"),
                    call.argument("processId"),
                    result,
                )
                "fetchVideos" -> fetchVideos(
                    call.argument("url"),
                    call.argument("processId"),
                    result,
                )
                "cancelDownload" -> cancelDownload(call.argument("processId"), result)
                else -> result.notImplemented()
            }
        }
    }

    private fun fetchVideos(
        url: String?,
        processId: String?,
        result: MethodChannel.Result,
    ) {
        if (url.isNullOrBlank() || processId.isNullOrBlank()) {
            result.error("INVALID_ARGUMENT", "URL ou identificador inválido.", null)
            return
        }

        downloadExecutor.execute {
            try {
                check(!cancelledDownloads.contains(processId)) { "Busca cancelada." }
                YoutubeDL.getInstance().init(appContext)
                updateExtractorIfDue()

                val request = YoutubeDLRequest(url).apply {
                    addOption("--dump-single-json")
                    addOption("--flat-playlist")
                    addOption("--skip-download")
                    addOption("--playlist-end", "200")
                    addOption("--ignore-errors")
                    addOption("--no-warnings")
                }
                val response = YoutubeDL.getInstance().execute(
                    request,
                    processId,
                    false,
                    null,
                )
                mainHandler.post { result.success(response.out) }
            } catch (error: Exception) {
                mainHandler.post {
                    result.error(
                        "YTDLP_METADATA_FAILED",
                        error.message ?: error.javaClass.simpleName,
                        null,
                    )
                }
            } finally {
                cancelledDownloads.remove(processId)
            }
        }
    }

    private fun startDownload(
        url: String?,
        directory: String?,
        processId: String?,
        result: MethodChannel.Result,
    ) {
        if (url.isNullOrBlank() || directory.isNullOrBlank() || processId.isNullOrBlank()) {
            result.error("INVALID_ARGUMENT", "URL, pasta ou identificador inválido.", null)
            return
        }

        downloadExecutor.execute {
            try {
                check(!cancelledDownloads.contains(processId)) { "Download cancelado." }
                YoutubeDL.getInstance().init(appContext)
                updateExtractorIfDue()
                check(!cancelledDownloads.contains(processId)) { "Download cancelado." }

                val outputDir = File(directory).absoluteFile
                check(outputDir.canonicalFile != File(File.separator).canonicalFile) {
                    "A raiz do dispositivo não pode ser usada para downloads."
                }
                if (!outputDir.exists() && !outputDir.mkdirs()) {
                    error("Não foi possível criar a pasta de download.")
                }
                check(outputDir.isDirectory && outputDir.canWrite()) {
                    "A pasta de download não permite gravação."
                }

                val prefix = ".musync_$processId"
                val request = YoutubeDLRequest(url).apply {
                    addOption("--no-playlist")
                    addOption("--format", "bestaudio/best")
                    // Let the installed yt-dlp release choose its maintained client set.
                    addOption("--no-warnings")
                    addOption("--output", File(outputDir, "$prefix.%(ext)s").absolutePath)
                    addOption("--no-part")
                }

                YoutubeDL.getInstance().execute(request, processId) { progress, eta, line ->
                    mainHandler.post {
                        downloadEvents?.success(
                            mapOf(
                                "processId" to processId,
                                "progress" to progress.toDouble().coerceIn(0.0, 100.0),
                                "eta" to eta,
                                "line" to line,
                            ),
                        )
                    }
                }

                val audioFile = outputDir.listFiles()
                    ?.firstOrNull { it.name.startsWith("$prefix.") && it.isFile }
                    ?: error("yt-dlp terminou sem gerar arquivo de áudio.")
                mainHandler.post { result.success(audioFile.absolutePath) }
            } catch (error: Exception) {
                mainHandler.post {
                    result.error("YTDLP_FAILED", error.message ?: error.javaClass.simpleName, null)
                }
            } finally {
                cancelledDownloads.remove(processId)
            }
        }
    }

    private fun updateExtractorIfDue() {
        val preferences = appContext.getSharedPreferences(PREFERENCES_NAME, Context.MODE_PRIVATE)
        val lastUpdateCheck = preferences.getLong(LAST_UPDATE_CHECK, 0L)
        val now = System.currentTimeMillis()
        if (now - lastUpdateCheck < UPDATE_CHECK_INTERVAL_MS) return

        try {
            YoutubeDL.getInstance().updateYoutubeDL(
                appContext,
                YoutubeDL.UpdateChannel.STABLE,
            )
            preferences.edit().putLong(LAST_UPDATE_CHECK, now).apply()
        } catch (error: Exception) {
            Log.w(TAG, "Could not refresh yt-dlp; using bundled version", error)
        }
    }

    private fun cancelDownload(processId: String?, result: MethodChannel.Result) {
        if (processId == null) {
            result.success(false)
            return
        }

        Thread {
            cancelledDownloads.add(processId)
            var stopped = false
            val deadline = System.currentTimeMillis() + CANCEL_WAIT_MS
            while (!stopped && System.currentTimeMillis() < deadline) {
                stopped = YoutubeDL.getInstance().destroyProcessById(processId)
                if (!stopped) Thread.sleep(CANCEL_RETRY_INTERVAL_MS)
            }
            mainHandler.post { result.success(stopped) }
        }.start()
    }

    private companion object {
        const val DOWNLOAD_CHANNEL = "br.com.nathandv.musync_and/youtube_download"
        const val PROGRESS_CHANNEL = "br.com.nathandv.musync_and/youtube_progress"
        const val PREFERENCES_NAME = "youtube_dl"
        const val LAST_UPDATE_CHECK = "last_stable_check"
        const val UPDATE_CHECK_INTERVAL_MS = 24L * 60L * 60L * 1000L
        const val CANCEL_WAIT_MS = 5_000L
        const val CANCEL_RETRY_INTERVAL_MS = 100L
        const val TAG = "MusyncYtDlp"
    }
}
