package com.amolplanner.hasan

import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.content.ContentValues
import android.net.Uri
import android.os.Environment
import android.provider.MediaStore
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import java.util.TimeZone
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var mediaPlayer: MediaPlayer? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        applyLockScreenFlags(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        applyLockScreenFlags(intent)
    }

    private fun applyLockScreenFlags(intent: Intent?) {
        val fromNotification = intent?.action == "SELECT_NOTIFICATION" ||
            intent?.extras?.containsKey("notification_id") == true ||
            intent?.extras?.containsKey("payload") == true
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(fromNotification)
            setTurnScreenOn(fromNotification)
        } else {
            @Suppress("DEPRECATION")
            if (fromNotification) {
                window.addFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                )
            } else {
                window.clearFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                        WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
                )
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.amolplanner.hasan/audio"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "playSound" -> {
                    val soundId = call.argument<String>("soundId") ?: "default"
                    val audioStream = call.argument<String>("audioStream") ?: "notification"
                    val soundUri = call.argument<String>("soundUri")
                    playPresetSound(soundId, audioStream, soundUri)
                    result.success(null)
                }
                "stopSound" -> {
                    stopCurrentSound()
                    result.success(null)
                }
                "getLocalTimezone" -> {
                    result.success(TimeZone.getDefault().id)
                }
                "setReminders" -> {
                    try {
                        ReminderScheduler.setAll(applicationContext, call.arguments as? String ?: "[]")
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("reminders", e.message, null)
                    }
                }
                "clearReminders" -> {
                    ReminderScheduler.clearAll(applicationContext)
                    result.success(true)
                }
                "getReminderStatus" -> {
                    val list = ReminderScheduler.nextTimes(applicationContext)
                        .map { mapOf("id" to it.first, "next" to it.second) }
                    result.success(list)
                }
                "importSound" -> {
                    val path = call.argument<String>("path")
                    val name = call.argument<String>("name") ?: "sound.mp3"
                    Thread {
                        val uri = try {
                            if (path == null) null else importSoundToMediaStore(path, name)
                        } catch (e: Exception) {
                            null
                        }
                        runOnUiThread { result.success(uri) }
                    }.start()
                }
                "isIgnoringBatteryOptimizations" -> {
                    val pm = getSystemService(POWER_SERVICE) as PowerManager
                    result.success(pm.isIgnoringBatteryOptimizations(packageName))
                }
                "openBatteryOptimizationSettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                    } catch (_: Exception) {
                        try {
                            startActivity(
                                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                                    .setData(Uri.parse("package:$packageName"))
                            )
                        } catch (_: Exception) {
                        }
                    }
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun playPresetSound(soundId: String, audioStream: String, soundUri: String? = null) {
        stopCurrentSound()
        val usage = if (audioStream == "ring") {
            AudioAttributes.USAGE_NOTIFICATION_RINGTONE
        } else {
            AudioAttributes.USAGE_NOTIFICATION
        }
        val attrs = AudioAttributes.Builder()
            .setUsage(usage)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()

        try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(attrs)
            val resId = when (soundId) {
                "darud_ar" -> R.raw.darud_ar
                "darud_bn" -> R.raw.darud_bn
                "darud_swa" -> R.raw.darud_swa
                "istigfar_ar" -> R.raw.istigfar_ar
                "istigfar_ar2" -> R.raw.istigfar_ar2
                "allahu_akbar_ar" -> R.raw.allahu_akbar_ar
                "alhamdulillah_ar" -> R.raw.alhamdulillah_ar
                "lailaha_illallah_ar" -> R.raw.lailaha_illallah_ar
                "subhanallah_ar" -> R.raw.subhanallah_ar
                else -> 0
            }
            if (soundId == "custom" && !soundUri.isNullOrEmpty()) {
                mp.setDataSource(applicationContext, Uri.parse(soundUri))
            } else if (resId != 0) {
                val afd = resources.openRawResourceFd(resId)
                mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                afd.close()
            } else {
                val uri = RingtoneManager.getDefaultUri(
                    if (audioStream == "ring") {
                        RingtoneManager.TYPE_RINGTONE
                    } else {
                        RingtoneManager.TYPE_NOTIFICATION
                    }
                )
                mp.setDataSource(applicationContext, uri)
            }
            mp.setOnCompletionListener { player ->
                player.release()
                if (mediaPlayer === player) {
                    mediaPlayer = null
                }
            }
            mp.setOnPreparedListener { player -> player.start() }
            mp.prepareAsync()
            mediaPlayer = mp
        } catch (_: Exception) {
            stopCurrentSound()
        }
    }

    private fun stopCurrentSound() {
        try {
            mediaPlayer?.stop()
        } catch (_: Exception) {
        }
        try {
            mediaPlayer?.release()
        } catch (_: Exception) {
        }
        mediaPlayer = null
    }

    override fun onDestroy() {
        stopCurrentSound()
        super.onDestroy()
    }

    /** Copies a picked audio file into MediaStore (Notifications/AmolPlanner)
     *  so the system notification service can read it. Android 10+ only. */
    private fun importSoundToMediaStore(path: String, name: String): String? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return null
        val src = java.io.File(path)
        if (!src.exists()) return null
        val ext = name.substringAfterLast('.', "mp3").lowercase()
        val mime = when (ext) {
            "mp3" -> "audio/mpeg"
            "m4a" -> "audio/mp4"
            "aac" -> "audio/aac"
            "wav" -> "audio/x-wav"
            "ogg", "oga" -> "audio/ogg"
            "opus" -> "audio/ogg"
            else -> "audio/mpeg"
        }
        val safe = name.replace(Regex("[^A-Za-z0-9._-]"), "_")
        val display = "amol_${System.currentTimeMillis()}_$safe"
        val values = ContentValues().apply {
            put(MediaStore.Audio.Media.DISPLAY_NAME, display)
            put(MediaStore.Audio.Media.MIME_TYPE, mime)
            put(MediaStore.Audio.Media.RELATIVE_PATH, Environment.DIRECTORY_NOTIFICATIONS + "/AmolPlanner")
            put(MediaStore.Audio.Media.IS_NOTIFICATION, 1)
            put(MediaStore.Audio.Media.IS_PENDING, 1)
        }
        val resolver = contentResolver
        val uri = resolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, values) ?: return null
        resolver.openOutputStream(uri)?.use { out ->
            src.inputStream().use { it.copyTo(out) }
        } ?: return null
        val done = ContentValues().apply { put(MediaStore.Audio.Media.IS_PENDING, 0) }
        resolver.update(uri, done, null, null)
        return uri.toString()
    }
}
