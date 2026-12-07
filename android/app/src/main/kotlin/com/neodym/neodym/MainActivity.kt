package com.neodym.neodym

import android.app.Activity
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.AudioManager
import android.media.audiofx.AudioEffect
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : AudioServiceActivity() {
    private val audioSystemChannel = "com.neodym.neodym/audio_system"
    private var methodChannel: MethodChannel? = null
    private var initialDeepLink: String? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingExportBytes: ByteArray? = null
    private var pendingImportResult: MethodChannel.Result? = null
    private var pendingWallpaperResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (intent?.action == Intent.ACTION_VIEW) {
            initialDeepLink = intent?.dataString
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.action == Intent.ACTION_VIEW) {
            val link = intent.dataString
            if (!link.isNullOrBlank()) {
                initialDeepLink = link
                methodChannel?.invokeMethod("onIncomingLink", link)
            }
        }
    }

    companion object {
        private const val REQ_AUDIO_EQ = 9101
        private const val REQ_EXPORT_BACKUP = 9201
        private const val REQ_IMPORT_BACKUP = 9202
        private const val REQ_PICK_WALLPAPER = 9203

        // Explicit references so R8 resource shrinking always preserves notification icons
        @JvmField
        val KEEP_NOTIF_ICONS = intArrayOf(
            R.drawable.ic_stat_neodym,
            R.drawable.ic_stat_favorite,
            R.drawable.ic_stat_favorite_border,
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            audioSystemChannel
        )
        methodChannel = channel
        channel.setMethodCallHandler { call, result ->
            val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
            when (call.method) {
                "getVolume" -> {
                    val current = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                    val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC).coerceAtLeast(1)
                    result.success(current.toDouble() / max.toDouble())
                }
                "setVolume" -> {
                    val value = (call.argument<Double>("volume") ?: 0.5).coerceIn(0.0, 1.0)
                    val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                    val target = (value * max).toInt().coerceIn(0, max)
                    audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, target, 0)
                    result.success(true)
                }
                "openSystemEqualizer" -> {
                    val sessionId = call.argument<Int>("audioSessionId") ?: 0
                    val intent = Intent(AudioEffect.ACTION_DISPLAY_AUDIO_EFFECT_CONTROL_PANEL).apply {
                        putExtra(AudioEffect.EXTRA_PACKAGE_NAME, packageName)
                        putExtra(AudioEffect.EXTRA_CONTENT_TYPE, AudioEffect.CONTENT_TYPE_MUSIC)
                        if (sessionId > 0) {
                            putExtra(AudioEffect.EXTRA_AUDIO_SESSION, sessionId)
                        }
                    }
                    try {
                        startActivityForResult(intent, REQ_AUDIO_EQ)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "openBatterySettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "exportBackupDocument" -> {
                    val fileName = call.argument<String>("fileName") ?: "neodym_backup.zip"
                    val mimeType = call.argument<String>("mimeType") ?: "application/zip"
                    val bytes = call.argument<ByteArray>("bytes")
                    if (bytes == null) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    pendingExportResult = result
                    pendingExportBytes = bytes
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = mimeType
                        putExtra(Intent.EXTRA_TITLE, fileName)
                    }
                    try {
                        startActivityForResult(intent, REQ_EXPORT_BACKUP)
                    } catch (_: Exception) {
                        pendingExportResult = null
                        pendingExportBytes = null
                        result.success(null)
                    }
                }
                "importBackupDocument" -> {
                    pendingImportResult = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                        putExtra(
                            Intent.EXTRA_MIME_TYPES,
                            arrayOf("application/zip", "application/json", "application/octet-stream", "text/plain")
                        )
                    }
                    try {
                        startActivityForResult(intent, REQ_IMPORT_BACKUP)
                    } catch (_: Exception) {
                        pendingImportResult = null
                        result.success(null)
                    }
                }
                "bringToFront" -> {
                    try {
                        val intent = Intent(applicationContext, MainActivity::class.java).apply {
                            addFlags(
                                Intent.FLAG_ACTIVITY_NEW_TASK or
                                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                                    Intent.FLAG_ACTIVITY_SINGLE_TOP
                            )
                        }
                        applicationContext.startActivity(intent)
                        result.success(true)
                    } catch (_: Exception) {
                        result.success(false)
                    }
                }
                "setSecureScreen" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                    }
                    result.success(true)
                }
                "openSupportedLinksSettings" -> {
                    val opened = try {
                        val targetIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                            Intent(
                                Settings.ACTION_APP_OPEN_BY_DEFAULT_SETTINGS,
                                Uri.parse("package:$packageName")
                            )
                        } else {
                            Intent(
                                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                Uri.parse("package:$packageName")
                            )
                        }
                        startActivity(targetIntent)
                        true
                    } catch (_: Exception) {
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:$packageName")
                                )
                            )
                            true
                        } catch (_: Exception) {
                            false
                        }
                    }
                    result.success(opened)
                }
                "consumeInitialLink" -> {
                    val link = initialDeepLink
                    initialDeepLink = null
                    result.success(link)
                }
                "pickWallpaperImage" -> {
                    pendingWallpaperResult = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "image/*"
                    }
                    try {
                        startActivityForResult(intent, REQ_PICK_WALLPAPER)
                    } catch (_: Exception) {
                        try {
                            val fallback = Intent(Intent.ACTION_GET_CONTENT).apply {
                                type = "image/*"
                            }
                            startActivityForResult(fallback, REQ_PICK_WALLPAPER)
                        } catch (_: Exception) {
                            pendingWallpaperResult = null
                            result.success(null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_EXPORT_BACKUP) {
            val cb = pendingExportResult
            val payload = pendingExportBytes
            pendingExportResult = null
            pendingExportBytes = null
            if (resultCode == Activity.RESULT_OK && data?.data != null && payload != null) {
                try {
                    contentResolver.openOutputStream(data.data!!)?.use { out ->
                        out.write(payload)
                        out.flush()
                    }
                    cb?.success(data.data!!.toString())
                } catch (_: Exception) {
                    cb?.success(null)
                }
            } else {
                cb?.success(null)
            }
        } else if (requestCode == REQ_IMPORT_BACKUP) {
            val cb = pendingImportResult
            pendingImportResult = null
            if (resultCode == Activity.RESULT_OK && data?.data != null) {
                try {
                    val bytes = contentResolver.openInputStream(data.data!!)?.use { it.readBytes() }
                    cb?.success(bytes)
                } catch (_: Exception) {
                    cb?.success(null)
                }
            } else {
                cb?.success(null)
            }
        } else if (requestCode == REQ_PICK_WALLPAPER) {
            val cb = pendingWallpaperResult
            pendingWallpaperResult = null
            val uri = data?.data
            if (resultCode == Activity.RESULT_OK && uri != null) {
                try {
                    val rawBytes = contentResolver.openInputStream(uri)?.use { it.readBytes() }
                    if (rawBytes == null || rawBytes.isEmpty()) {
                        cb?.success(null)
                        return
                    }
                    // Clean up older saved custom wallpaper files
                    filesDir.listFiles { f -> f.name.startsWith("custom_wallpaper_") }
                        ?.forEach { runCatching { it.delete() } }

                    val outFile = File(filesDir, "custom_wallpaper_${System.currentTimeMillis()}.jpg")
                    val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                    BitmapFactory.decodeByteArray(rawBytes, 0, rawBytes.size, bounds)
                    var sampleSize = 1
                    val maxDim = maxOf(bounds.outWidth, bounds.outHeight)
                    while (maxDim / sampleSize > 1920) {
                        sampleSize *= 2
                    }
                    val decodeOpts = BitmapFactory.Options().apply {
                        inSampleSize = sampleSize.coerceAtLeast(1)
                    }
                    val bmp = BitmapFactory.decodeByteArray(rawBytes, 0, rawBytes.size, decodeOpts)
                    if (bmp != null) {
                        FileOutputStream(outFile).use { fos ->
                            bmp.compress(Bitmap.CompressFormat.JPEG, 90, fos)
                            fos.flush()
                        }
                        bmp.recycle()
                    } else {
                        outFile.writeBytes(rawBytes)
                    }
                    cb?.success(outFile.absolutePath)
                } catch (_: Exception) {
                    cb?.success(null)
                }
            } else {
                cb?.success(null)
            }
        }
    }
}
