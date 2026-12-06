package com.amolplanner.hasan

import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.os.Build
import android.net.Uri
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
                    playPresetSound(soundId, audioStream)
                    result.success(null)
                }
                "stopSound" -> {
                    stopCurrentSound()
                    result.success(null)
                }
                "getLocalTimezone" -> {
                    result.success(TimeZone.getDefault().id)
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

    private fun playPresetSound(soundId: String, audioStream: String) {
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
                else -> 0
            }
            if (resId != 0) {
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
}
