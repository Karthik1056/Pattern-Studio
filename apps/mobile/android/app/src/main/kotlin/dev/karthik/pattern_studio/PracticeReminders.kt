package dev.karthik.pattern_studio

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        Thread {
            try {
                RemotePracticeStorage(context).use { db ->
                    val scheduled = intent.getLongExtra(PracticeReminders.SCHEDULED_AT, 0)
                    PracticeReminders.refresh(context, db, scheduled, reset = scheduled == 0L)
                }
            } catch (error: Exception) {
                Log.w("PatternStudioReminders", "Could not refresh practice reminders", error)
            } finally {
                pending.finish()
            }
        }.start()
    }
}

internal object PracticeReminders {
    const val SCHEDULED_AT = "scheduled_at"
    private const val CHANNEL = "practice-reminders"
    private const val ALARM = 410
    private const val NOTIFICATION = 411

    private enum class Kind(val title: String, val message: String) {
        REVISION("Weekly revision", "Your weekly revision is ready."),
        MORNING("Daily Card", "Your daily practice is ready."),
        EVENING("Daily Card", "Your daily practice is still incomplete.")
    }

    private data class Preferences(
        val enabled: Boolean,
        val weekday: Int,
        val revision: Int,
        val evening: Int,
        val morning: Int?,
        val quietStart: Int,
        val quietEnd: Int
    ) {
        constructor(values: JSONObject) : this(
            values.optBoolean("reminders_enabled"),
            values.optInt("revision_weekday", 6),
            values.optInt("revision_minute", 9 * 60),
            values.optInt("evening_minute", 20 * 60),
            values.optInt("morning_minute", 8 * 60).takeIf { values.optBoolean("morning_enabled") },
            values.optInt("quiet_start", 22 * 60),
            values.optInt("quiet_end", 7 * 60)
        )

        fun quiet(minute: Int): Boolean = when {
            quietStart < quietEnd -> minute in quietStart until quietEnd
            quietStart > quietEnd -> minute >= quietStart || minute < quietEnd
            else -> false
        }

        fun triggers(day: Calendar): List<Pair<Kind, Long>> = buildList {
            val isoWeekday = (day.get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
            if (weekday == isoWeekday && !quiet(revision)) {
                add(Kind.REVISION to revision)
            } else if (morning != null) {
                add(Kind.MORNING to morning)
            }
            add(Kind.EVENING to evening)
        }.filterNot { (_, minute) -> quiet(minute) }
            .map { (kind, minute) ->
                val time = (day.clone() as Calendar).apply {
                    set(Calendar.HOUR_OF_DAY, minute / 60)
                    set(Calendar.MINUTE, minute % 60)
                    set(Calendar.SECOND, 0)
                    set(Calendar.MILLISECOND, 0)
                }
                kind to time.timeInMillis
            }
    }

    @Synchronized
    fun refresh(
        context: Context,
        database: RemotePracticeStorage,
        deliveredAlarm: Long = 0,
        reset: Boolean = false,
        preloadedSettings: JSONObject? = null
    ) {
        val settings = Preferences(
            preloadedSettings ?: database.record("daily_settings", "practice") ?: JSONObject()
        )
        val state = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)
        val alarms = context.getSystemService(AlarmManager::class.java)
        val previous = state.getLong(SCHEDULED_AT, 0)
        val now = Calendar.getInstance()
        val today = date(now.timeInMillis)
        val matches = state.getString("settings", null) == settings.toString()
        if (deliveredAlarm != 0L && deliveredAlarm != previous) return

        if (!settings.enabled) {
            alarms.cancel(alarm(context, 0))
            state.edit().remove(SCHEDULED_AT).apply()
            return
        }
        if (deliveredAlarm != 0L && matches && today == date(deliveredAlarm) &&
            !settings.quiet(now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)) &&
            !state.getBoolean("sent:$today", false)
        ) {
            try {
                val due = settings.triggers(now).filter { (_, at) -> at == deliveredAlarm }
                val kind = due.firstOrNull { (kind, _) ->
                    when (kind) {
                        Kind.REVISION -> !revisionComplete(database, now)
                        Kind.MORNING -> true
                        Kind.EVENING -> !cardComplete(database, today)
                    }
                }?.first
                if (kind != null && notify(context, kind)) {
                    state.edit().putBoolean("sent:$today", true).commit()
                }
            } catch (error: Exception) {
                Log.w("PatternStudioReminders", "Could not deliver practice reminder", error)
            }
        }
        val keepPrevious = deliveredAlarm == 0L && !reset && matches &&
            previous > 0 && date(previous) >= today &&
            !state.getBoolean("sent:${date(previous)}", false)
        val next = if (keepPrevious) previous else {
            val day = now.clone() as Calendar
            var nextTime: Long? = null
            for (offset in 0..7) {
                if (!state.getBoolean("sent:${date(day.timeInMillis)}", false)) {
                    nextTime = settings.triggers(day)
                        .map { (_, at) -> at }
                        .filter { it > now.timeInMillis }
                        .minOrNull()
                    if (nextTime != null) break
                }
                day.add(Calendar.DAY_OF_YEAR, 1)
            }
            nextTime
        }
        if (next == null) {
            alarms.cancel(alarm(context, 0))
            state.edit().remove(SCHEDULED_AT).apply()
            return
        }
        state.edit().putLong(SCHEDULED_AT, next).putString("settings", settings.toString()).commit()
        alarms.setAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            maxOf(next, now.timeInMillis + 1000),
            alarm(context, next)
        )
    }

    private fun date(timestamp: Long): String =
        SimpleDateFormat("yyyy-MM-dd", Locale.ROOT).format(Date(timestamp))

    private fun alarm(context: Context, timestamp: Long): PendingIntent =
        PendingIntent.getBroadcast(
            context, ALARM,
            Intent(context, ReminderReceiver::class.java).putExtra(SCHEDULED_AT, timestamp),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

    private fun cardComplete(database: RemotePracticeStorage, day: String): Boolean {
        val card = database.record("daily_cards", day) ?: return false
        val deadline = timestamp(card.optString("deadline")) ?: return false
        val items = card.getJSONObject("items")
        val attempts = database.records("attempts").filter { it.optString("daily_day") == day }
        return card.getString("goal").all { slot ->
            val item = items.getJSONObject(slot.toString())
            val problem = item.optString("problem_id", "")
            problem.isNotEmpty() && attempts.any { attempt ->
                attempt.optString("daily_slot") == slot.toString() &&
                    attempt.optString("problem_id") == problem &&
                    (timestamp(attempt.optString("created_at")) ?: Long.MAX_VALUE) < deadline &&
                    if (slot == 'C') {
                        !item.isNull("event_id") &&
                            attempt.optString("surprise_id") == item.optString("event_id")
                    } else {
                        attempt.optString("result") in setOf("solved", "solved_with_hints")
                    }
            }
        }
    }

    private fun timestamp(value: String): Long? {
        val fields = Regex("^(\\d{4}-\\d{2}-\\d{2}T\\d{2}:\\d{2}:\\d{2})(?:\\.(\\d+))?(Z|[+-]\\d{2}:\\d{2})$")
            .matchEntire(value) ?: return null
        val (seconds, fraction, zone) = fields.destructured
        val milliseconds = fraction.take(3).padEnd(3, '0')
        return runCatching {
            SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSSXXX", Locale.ROOT)
                .parse("$seconds.$milliseconds$zone")?.time
        }.getOrNull()
    }

    private fun revisionComplete(database: RemotePracticeStorage, today: Calendar): Boolean {
        val week = (today.clone() as Calendar).apply {
            val sinceMonday = (get(Calendar.DAY_OF_WEEK) + 5) % 7
            add(Calendar.DAY_OF_YEAR, -sinceMonday)
        }
        val id = date(week.timeInMillis)
        val revision = database.record("revisions", id) ?: return false
        return database.records("attempts").count { it.optString("revision_id") == id } >=
            revision.getJSONArray("items").length()
    }

    private fun notify(context: Context, kind: Kind): Boolean {
        val manager = context.getSystemService(NotificationManager::class.java)
        if (!manager.areNotificationsEnabled()) return false
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Practice reminders", NotificationManager.IMPORTANCE_DEFAULT)
            )
            if (manager.getNotificationChannel(CHANNEL)?.importance == NotificationManager.IMPORTANCE_NONE) {
                return false
            }
            Notification.Builder(context, CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val open = PendingIntent.getActivity(
            context, NOTIFICATION,
            Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP),
            PendingIntent.FLAG_IMMUTABLE
        )
        manager.notify(NOTIFICATION, builder
            .setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle(kind.title)
            .setContentText(kind.message)
            .setContentIntent(open)
            .setAutoCancel(true)
            .build())
        return true
    }
}
