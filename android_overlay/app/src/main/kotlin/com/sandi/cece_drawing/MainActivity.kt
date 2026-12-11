package com.sandi.cece_drawing

import android.Manifest
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.File

class MainActivity : FlutterActivity() {
    private val channelName = "cece/native"
    private val pickRequest = 4401
    private var pendingPick: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "saveJpg" -> {
                    val png = call.argument<ByteArray>("png")
                    val name = call.argument<String>("name") ?: ("CeceDrawing_" + System.currentTimeMillis())
                    val quality = call.argument<Int>("quality") ?: 92
                    if (png == null) {
                        result.error("ARG", "Data gambar kosong", null)
                    } else if (Build.VERSION.SDK_INT >= 23 && Build.VERSION.SDK_INT < 29 &&
                        checkSelfPermission(Manifest.permission.WRITE_EXTERNAL_STORAGE) != PackageManager.PERMISSION_GRANTED
                    ) {
                        requestPermissions(arrayOf(Manifest.permission.WRITE_EXTERNAL_STORAGE), 4402)
                        result.error("PERM", "Izin penyimpanan diperlukan", null)
                    } else {
                        Thread {
                            try {
                                val uri = saveJpg(png, name, quality)
                                runOnUiThread { result.success(uri.toString()) }
                            } catch (e: Exception) {
                                runOnUiThread { result.error("SAVE", e.message, null) }
                            }
                        }.start()
                    }
                }
                "share" -> {
                    try {
                        val uri = Uri.parse(call.argument<String>("uri"))
                        val send = Intent(Intent.ACTION_SEND)
                        send.type = "image/jpeg"
                        send.putExtra(Intent.EXTRA_STREAM, uri)
                        send.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                        startActivity(Intent.createChooser(send, "Bagikan gambar"))
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("SHARE", e.message, null)
                    }
                }
                "pickImage" -> {
                    pendingPick?.success(null)
                    pendingPick = result
                    val intent = Intent(Intent.ACTION_GET_CONTENT)
                    intent.type = "image/*"
                    intent.addCategory(Intent.CATEGORY_OPENABLE)
                    try {
                        startActivityForResult(Intent.createChooser(intent, "Pilih foto"), pickRequest)
                    } catch (e: Exception) {
                        pendingPick = null
                        result.error("PICK", e.message, null)
                    }
                }
                "getPref" -> {
                    val key = call.argument<String>("key") ?: ""
                    result.success(getSharedPreferences("cece", Context.MODE_PRIVATE).getString(key, null))
                }
                "setPref" -> {
                    val key = call.argument<String>("key") ?: ""
                    val value = call.argument<String>("value") ?: ""
                    getSharedPreferences("cece", Context.MODE_PRIVATE).edit().putString(key, value).apply()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun saveJpg(png: ByteArray, name: String, quality: Int): Uri {
        val bmp = BitmapFactory.decodeByteArray(png, 0, png.size) ?: throw Exception("Gambar tidak bisa dibaca")
        val values = ContentValues()
        values.put(MediaStore.Images.Media.DISPLAY_NAME, "$name.jpg")
        values.put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
        if (Build.VERSION.SDK_INT >= 29) {
            values.put(MediaStore.Images.Media.RELATIVE_PATH, Environment.DIRECTORY_PICTURES + "/Cece Drawing")
            values.put(MediaStore.Images.Media.IS_PENDING, 1)
        } else {
            val dir = File(Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_PICTURES), "Cece Drawing")
            if (!dir.exists()) dir.mkdirs()
            values.put(MediaStore.Images.Media.DATA, File(dir, "$name.jpg").absolutePath)
        }
        val resolver = contentResolver
        val uri = resolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
            ?: throw Exception("Tidak bisa membuat file di galeri")
        val out = resolver.openOutputStream(uri) ?: throw Exception("Tidak bisa menulis file")
        out.use { bmp.compress(Bitmap.CompressFormat.JPEG, quality, it) }
        if (Build.VERSION.SDK_INT >= 29) {
            val done = ContentValues()
            done.put(MediaStore.Images.Media.IS_PENDING, 0)
            resolver.update(uri, done, null, null)
        }
        bmp.recycle()
        return uri
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickRequest) return
        val r = pendingPick ?: return
        pendingPick = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) {
            r.success(null)
            return
        }
        Thread {
            try {
                val bytes = loadPhoto(uri)
                runOnUiThread { r.success(bytes) }
            } catch (e: Exception) {
                runOnUiThread { r.error("PICK", e.message, null) }
            }
        }.start()
    }

    /** Baca foto, perkecil (maks 2048 px) dan putar sesuai EXIF. */
    private fun loadPhoto(uri: Uri): ByteArray {
        val opts = BitmapFactory.Options()
        opts.inJustDecodeBounds = true
        contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, opts) }
        var sample = 1
        while (opts.outWidth / sample > 2048 || opts.outHeight / sample > 2048) sample *= 2
        val opts2 = BitmapFactory.Options()
        opts2.inSampleSize = sample
        var bmp = contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it, null, opts2) }
            ?: throw Exception("Foto tidak bisa dibuka")
        if (Build.VERSION.SDK_INT >= 24) {
            try {
                val orientation = contentResolver.openInputStream(uri)?.use {
                    android.media.ExifInterface(it).getAttributeInt(
                        android.media.ExifInterface.TAG_ORIENTATION,
                        android.media.ExifInterface.ORIENTATION_NORMAL
                    )
                } ?: android.media.ExifInterface.ORIENTATION_NORMAL
                val deg = when (orientation) {
                    android.media.ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                    android.media.ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                    android.media.ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                    else -> 0f
                }
                if (deg != 0f) {
                    val m = Matrix()
                    m.postRotate(deg)
                    bmp = Bitmap.createBitmap(bmp, 0, 0, bmp.width, bmp.height, m, true)
                }
            } catch (e: Exception) {
                // abaikan, pakai foto apa adanya
            }
        }
        val out = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.JPEG, 92, out)
        return out.toByteArray()
    }
}
