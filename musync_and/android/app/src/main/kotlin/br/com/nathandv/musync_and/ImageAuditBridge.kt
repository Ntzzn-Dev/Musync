package br.com.nathandv.musync_and

import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.media.MediaMetadata
import android.media.browse.MediaBrowser
import android.media.session.MediaController
import android.media.session.MediaSession
import android.os.Build
import android.os.Handler
import android.os.Looper
import com.ryanheise.audioservice.AudioService
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/** Read-only diagnostics for the app's own media session and notification. */
class ImageAuditBridge(private val context: Context, private val messenger: BinaryMessenger) {
    private val handler = Handler(Looper.getMainLooper())
    private val worker = companionWorker

    companion object {
        private val companionWorker = Executors.newSingleThreadExecutor()
    }

    fun register() {
        MethodChannel(messenger, "musync/image_audit").setMethodCallHandler { call, result ->
            if (call.method != "inspect") {
                result.notImplemented()
            } else {
                val expected = call.argument<String>("mediaId")
                if (expected == null) result.error("INVALID_ID", "Missing media ID", null)
                else inspect(expected, result)
            }
        }
    }

    private fun inspect(expected: String, result: MethodChannel.Result) {
        val finished = AtomicBoolean(false)
        var browser: MediaBrowser? = null
        fun finish(data: Map<String, Any?>) {
            handler.post {
                if (!finished.compareAndSet(false, true)) return@post
                try { browser?.disconnect() } catch (_: Exception) {}
                result.success(data + mapOf("sdk" to Build.VERSION.SDK_INT, "model" to Build.MODEL))
            }
        }
        val deadline = Runnable { finish(mapOf("status" to "timeout")) }
        val callback = object : MediaBrowser.ConnectionCallback() {
            override fun onConnected() {
                fun sample(attempt: Int) {
                    if (finished.get()) return
                    try {
                        val token = browser!!.sessionToken
                        val controller = MediaController(context, token)
                        val metadata = controller.metadata
                        val actual = metadata?.getString(MediaMetadata.METADATA_KEY_MEDIA_ID)
                        val bitmap = metadata?.getBitmap(MediaMetadata.METADATA_KEY_ALBUM_ART)
                            ?: metadata?.getBitmap(MediaMetadata.METADATA_KEY_DISPLAY_ICON)
                        var notificationPresent = false
                        var largeIcon: Boolean? = null
                        var notificationError: String? = null
                        try {
                            val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                            val notification = manager.activeNotifications.firstOrNull {
                                @Suppress("DEPRECATION")
                                val session = it.notification.extras.getParcelable<MediaSession.Token>("android.mediaSession")
                                session == token
                            }?.notification
                            notificationPresent = notification != null
                            if (notification != null) largeIcon = notification.getLargeIcon() != null
                        } catch (e: Exception) {
                            notificationError = e.javaClass.simpleName + ": " + e.message
                        }
                        if (attempt < 2 &&
                            (actual != expected || bitmap == null ||
                                !notificationPresent || largeIcon != true)) {
                            handler.postDelayed({ worker.execute { sample(attempt + 1) } }, 700)
                            return
                        }
                        finish(mapOf(
                            "status" to if (actual == expected) "observed" else "different_media",
                            "mediaId" to actual,
                            "artUri" to metadata?.getString(MediaMetadata.METADATA_KEY_DISPLAY_ICON_URI),
                            "hasSessionBitmap" to (bitmap != null),
                            "bitmapWidth" to bitmap?.width,
                            "bitmapHeight" to bitmap?.height,
                            "notificationPresent" to notificationPresent,
                            "hasNotificationLargeIcon" to largeIcon,
                            "notificationError" to notificationError
                        ))
                        handler.removeCallbacks(deadline)
                    } catch (e: Exception) {
                        finish(mapOf("status" to "error", "error" to (e.javaClass.simpleName + ": " + e.message)))
                        handler.removeCallbacks(deadline)
                    }
                }
                handler.postDelayed({ worker.execute { sample(0) } }, 400)
            }
            override fun onConnectionFailed() {
                finish(mapOf("status" to "connection_failed"))
                handler.removeCallbacks(deadline)
            }
            override fun onConnectionSuspended() {
                finish(mapOf("status" to "connection_suspended"))
                handler.removeCallbacks(deadline)
            }
        }
        try {
            browser = MediaBrowser(context.applicationContext, ComponentName(context, AudioService::class.java), callback, null)
            handler.postDelayed(deadline, 4000)
            browser!!.connect()
        } catch (e: Exception) {
            handler.removeCallbacks(deadline)
            finish(mapOf("status" to "error", "error" to (e.javaClass.simpleName + ": " + e.message)))
        }
    }
}
