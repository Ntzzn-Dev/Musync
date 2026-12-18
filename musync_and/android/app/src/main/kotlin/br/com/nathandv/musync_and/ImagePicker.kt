package br.com.nathandv.musync_and

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.plugin.common.MethodChannel

class ImagePicker(private val activity: Activity) {
    private var pendingResult: MethodChannel.Result? = null
    private val requestCode = 7194

    fun pickImage(result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("PICKER_BUSY", "Já existe uma seleção em andamento.", null)
            return
        }

        pendingResult = result
        try {
            activity.startActivityForResult(
                Intent(Intent.ACTION_GET_CONTENT).apply { type = "image/*" },
                requestCode
            )
        } catch (error: Exception) {
            pendingResult = null
            result.error("PICKER_FAILED", error.message, null)
        }
    }

    fun openGoogleImages(query: String, result: MethodChannel.Result) {
        try {
            val url = Uri.parse(
                "https://www.google.com/search?tbm=isch&q=${Uri.encode(query)}"
            )
            activity.startActivity(Intent(Intent.ACTION_VIEW, url))
            result.success(null)
        } catch (error: Exception) {
            result.error("SEARCH_FAILED", error.message, null)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != this.requestCode) return

        val result = pendingResult ?: return
        pendingResult = null
        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(null)
            return
        }

        try {
            val uri = data.data!!
            val bytes = activity.contentResolver.openInputStream(uri)?.use { it.readBytes() }
            if (bytes == null) {
                result.error("IMAGE_READ_FAILED", "Não foi possível ler a imagem.", null)
            } else {
                result.success(
                    mapOf(
                        "bytes" to bytes,
                        "mimeType" to activity.contentResolver.getType(uri)
                    )
                )
            }
        } catch (error: Exception) {
            result.error("IMAGE_READ_FAILED", error.message, null)
        }
    }
}
