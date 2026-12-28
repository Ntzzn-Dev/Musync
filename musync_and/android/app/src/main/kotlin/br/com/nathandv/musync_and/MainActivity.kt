package br.com.nathandv.musync_and

import com.ryanheise.audioservice.AudioServiceActivity

import android.media.MediaScannerConnection
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat
import java.io.File
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
    private val CHANNEL = "br.com.nathandv.musync_and/scanfile"
    private val UPDATER_CHANNEL = "br.com.nathandv.musync_and/updater"
    private lateinit var imageAuditBridge: ImageAuditBridge
    private lateinit var youtubeDownloadBridge: YoutubeDownloadBridge
    private lateinit var imagePicker: ImagePicker

    override fun onPostResume() {
        super.onPostResume()
        hideNavigationBar()
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) hideNavigationBar()
    }

    private fun hideNavigationBar() {
        val controller = WindowInsetsControllerCompat(window, window.decorView)
        controller.systemBarsBehavior =
            WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
        controller.hide(WindowInsetsCompat.Type.navigationBars())
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        imageAuditBridge = ImageAuditBridge(
            applicationContext,
            flutterEngine.dartExecutor.binaryMessenger
        )
        imageAuditBridge.register()

        youtubeDownloadBridge = YoutubeDownloadBridge(
            applicationContext,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        youtubeDownloadBridge.register()

        imagePicker = ImagePicker(this)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "pickImage") {
                imagePicker.pickImage(result)
            } else if (call.method == "openGoogleImages") {
                imagePicker.openGoogleImages(call.argument<String>("query").orEmpty(), result)
            } else if (call.method == "scanFile") {
                val path = call.argument<String>("path")
                if (!path.isNullOrBlank()) {
                    MediaScannerConnection.scanFile(
                        applicationContext,
                        arrayOf(path),
                        null
                    ) { scannedPath, uri ->
                        runOnUiThread {
                            if (uri != null) {
                                result.success(uri.toString())
                            } else {
                                result.error(
                                    "SCAN_FAILED",
                                    "O Android não conseguiu indexar o arquivo.",
                                    scannedPath
                                )
                            }
                        }
                    }
                } else {
                    result.error("INVALID_PATH", "Path é nulo ou inválido", null)
                }
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            UPDATER_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getInstalledVersion" -> {
                    val packageInfo = packageManager.getPackageInfo(packageName, 0)
                    @Suppress("DEPRECATION")
                    val buildNumber = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                        packageInfo.longVersionCode.toInt()
                    } else {
                        packageInfo.versionCode
                    }
                    result.success(mapOf(
                        "version" to packageInfo.versionName.orEmpty(),
                        "buildNumber" to buildNumber,
                        "installedAt" to packageInfo.lastUpdateTime
                    ))
                }
                "installApk" -> {
                    val path = call.argument<String>("path")
                    if (path.isNullOrBlank()) {
                        result.error("INVALID_PATH", "Caminho do APK inválido.", null)
                    } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        !packageManager.canRequestPackageInstalls()
                    ) {
                        startActivity(Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName")
                        ))
                        result.success("permission_required")
                    } else {
                        try {
                            val apk = File(path)
                            val apkUri = FileProvider.getUriForFile(
                                this,
                                "$packageName.fileprovider",
                                apk
                            )
                            startActivity(Intent(Intent.ACTION_INSTALL_PACKAGE).apply {
                                setDataAndType(apkUri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            })
                            result.success("installer_opened")
                        } catch (error: Exception) {
                            result.error("INSTALLER_FAILED", error.message, null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    @Deprecated("Deprecated in Android, retained for the system image picker result")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        imagePicker.onActivityResult(requestCode, resultCode, data)
    }
}
