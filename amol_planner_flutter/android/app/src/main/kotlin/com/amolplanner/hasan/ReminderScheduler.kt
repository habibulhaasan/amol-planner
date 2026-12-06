package com.amolplanner.hasan

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/**
 * Native, self-chaining reminder alarms.
 *
 * Every reminder owns exactly ONE pending exact alarm: the next slot. When it
 * fires, [onFire] schedules the following slot first and then posts the
 * notification. This works with the app closed, offline, and survives reboot,
 * and avoids the alarm-count limits of pre-registering hundreds of alarms.
 */
object ReminderScheduler {
    private const val PREFS = "amol_native_reminders"
    private const val KEY = "reminders"
    const val ACTION_FIRE = "com.amolplanner.hasan.REMINDER_FIRE"

    private fun load(ctx: Context): JSONArray {
        val raw = ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
        return try { if (raw == null) JSONArray() else JSONArray(raw) } catch (_: Exception) { JSONArray() }
    }

    private fun store(ctx: Context, json: String) {
        ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, json).apply()
    }

    /** Replace all reminder definitions and (re)arm their alarms. */
    fun setAll(ctx: Context, json: String) {
        cancelAll(ctx) // alarms of previously stored definitions
        store(ctx, json)
        scheduleAll(ctx)
    }

    fun clearAll(ctx: Context) {
        cancelAll(ctx)
        store(ctx, "[]")
    }

    fun cancelAll(ctx: Context) {
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val arr = load(ctx)
        for (i in 0 until arr.length()) {
            val id = arr.getJSONObject(i).optString("id")
            try { am.cancel(pendingFor(ctx, id)) } catch (_: Exception) {}
        }
    }

    fun scheduleAll(ctx: Context) {
        val arr = load(ctx)
        val now = System.currentTimeMillis()
        for (i in 0 until arr.length()) {
            try { scheduleOne(ctx, arr.getJSONObject(i), now) } catch (_: Exception) {}
        }
    }

    /** Pairs of (reminder id, next trigger millis) for the status card. */
    fun nextTimes(ctx: Context): List<Pair<String, Long>> {
        val arr = load(ctx)
        val now = System.currentTimeMillis()
        val out = mutableListOf<Pair<String, Long>>()
        for (i in 0 until arr.length()) {
            val r = arr.getJSONObject(i)
            val t = nextTrigger(r, now) ?: continue
            out.add(Pair(r.optString("id"), t))
        }
        return out
    }

    fun onFire(ctx: Context, rid: String) {
        val arr = load(ctx)
        for (i in 0 until arr.length()) {
            val r = arr.getJSONObject(i)
            if (r.optString("id") != rid) continue
            // 1) chain the next alarm FIRST so a failure below never breaks it
            try { scheduleOne(ctx, r, System.currentTimeMillis()) } catch (_: Exception) {}
            // 2) show the notification
            try { post(ctx, r) } catch (_: Exception) {}
            return
        }
    }

    private fun pendingFor(ctx: Context, id: String): PendingIntent {
        val intent = Intent(ctx, ReminderReceiver::class.java)
            .setAction(ACTION_FIRE)
            .setData(Uri.parse("amol://reminder/$id"))
            .putExtra("rid", id)
        return PendingIntent.getBroadcast(
            ctx, id.hashCode(), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun scheduleOne(ctx: Context, r: JSONObject, from: Long) {
        val id = r.optString("id")
        val at = nextTrigger(r, from) ?: return
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pendingFor(ctx, id)
        val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || am.canScheduleExactAlarms()
        if (!canExact) {
            am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
            return
        }
        if (r.optBoolean("alarmClock", false)) {
            val show = PendingIntent.getActivity(
                ctx, 0,
                ctx.packageManager.getLaunchIntentForPackage(ctx.packageName),
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            am.setAlarmClock(AlarmManager.AlarmClockInfo(at, show), pi)
        } else {
            am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pi)
        }
    }

    private fun parseMin(s: String?): Int? {
        if (s == null || !Regex("^\\d{2}:\\d{2}$").matches(s)) return null
        val p = s.split(":")
        return p[0].toInt() * 60 + p[1].toInt()
    }

    private fun inQuiet(m: Int, from: Int?, to: Int?): Boolean {
        if (from == null || to == null || from == to) return false
        return if (from < to) (m >= from && m < to) else (m >= from || m < to)
    }

    private fun slots(r: JSONObject): List<Int> {
        val step = r.optInt("intervalMin", 60).coerceIn(5, 720)
        val stopFrom = parseMin(r.optString("stopFrom", null))
        val stopTo = parseMin(r.optString("stopTo", null))
        val anchor = parseMin(r.optString("startAt", null)) ?: stopTo ?: 0
        val set = sortedSetOf<Int>()
        var k = 0
        while (k * step < 1440) {
            val m = (anchor + k * step) % 1440
            if (!inQuiet(m, stopFrom, stopTo)) set.add(m)
            k++
        }
        return set.toList()
    }

    private fun nextTrigger(r: JSONObject, now: Long): Long? {
        val s = slots(r)
        if (s.isEmpty()) return null
        for (day in 0..2) {
            for (m in s) {
                val c = Calendar.getInstance()
                c.timeInMillis = now
                c.add(Calendar.DAY_OF_YEAR, day)
                c.set(Calendar.HOUR_OF_DAY, m / 60)
                c.set(Calendar.MINUTE, m % 60)
                c.set(Calendar.SECOND, 0)
                c.set(Calendar.MILLISECOND, 0)
                if (c.timeInMillis > now + 1000) return c.timeInMillis
            }
        }
        return null
    }

    private fun post(ctx: Context, r: JSONObject) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val channelId = r.optString("channelId", "amol_reminders_fallback")
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && nm.getNotificationChannel(channelId) == null) {
            // Normally created by the Dart side with the chosen sound; fallback only.
            nm.createNotificationChannel(
                NotificationChannel(channelId, "রিমাইন্ডার", NotificationManager.IMPORTANCE_HIGH)
            )
        }
        val id = r.optString("id")
        val launch = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
        val content = PendingIntent.getActivity(
            ctx, id.hashCode(), launch,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val b = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            Notification.Builder(ctx, channelId) else Notification.Builder(ctx)
        b.setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(r.optString("title"))
            .setContentText(r.optString("body"))
            .setAutoCancel(true)
            .setContentIntent(content)
            .setCategory(Notification.CATEGORY_REMINDER)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            @Suppress("DEPRECATION")
            b.setPriority(Notification.PRIORITY_HIGH).setDefaults(Notification.DEFAULT_ALL)
        }
        nm.notify(20000 + (id.hashCode() and 0xFFFF), b.build())
    }
}
