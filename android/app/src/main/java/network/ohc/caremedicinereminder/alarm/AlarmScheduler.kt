package network.ohc.caremedicinereminder.alarm

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import android.util.Log

class AlarmScheduler(private val context: Context) {
    private val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

    fun replaceAll(alarms: List<DoseAlarm>) {
        val previous = AlarmStore.all(context)
        val nextIds = alarms.map { it.id }.toSet()
        previous.filterNot { nextIds.contains(it.id) }.forEach { cancel(it.id) }
        AlarmStore.save(context, alarms)
        alarms.forEach { arm(it) }
    }

    fun rearmAll() {
        AlarmStore.all(context).forEach { arm(it) }
    }

    fun arm(alarm: DoseAlarm) {
        val triggerAt = triggerMillis(alarm.scheduledAtMillis)
        if (triggerAt == null) {
            cancel(alarm.id)
            return
        }

        val pending = pendingIntent(alarm.id, PendingIntent.FLAG_UPDATE_CURRENT)
        try {
            when {
                canScheduleExact() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.M ->
                    alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pending)
                canScheduleExact() ->
                    alarmManager.setExact(AlarmManager.RTC_WAKEUP, triggerAt, pending)
                Build.VERSION.SDK_INT >= Build.VERSION_CODES.M ->
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, triggerAt, pending)
                else ->
                    alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAt, pending)
            }
        } catch (error: SecurityException) {
            Log.w(TAG, "Exact alarm permission missing; falling back to inexact", error)
            alarmManager.set(AlarmManager.RTC_WAKEUP, triggerAt, pending)
        }
    }

    fun cancel(id: Long) {
        val pending = pendingIntent(id, PendingIntent.FLAG_UPDATE_CURRENT)
        alarmManager.cancel(pending)
        pending.cancel()
    }

    fun snooze(alarm: DoseAlarm, minutes: Int): DoseAlarm {
        val updated = alarm.copy(scheduledAtMillis = System.currentTimeMillis() + minutes * 60_000L)
        AlarmStore.upsert(context, updated)
        arm(updated)
        return updated
    }

    private fun triggerMillis(scheduledAtMillis: Long): Long? {
        val now = System.currentTimeMillis()
        val lookback = now - TWO_HOURS_MS
        return when {
            scheduledAtMillis > now -> scheduledAtMillis
            scheduledAtMillis >= lookback -> now + 2_000L
            else -> null
        }
    }

    private fun canScheduleExact(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }
    }

    private fun pendingIntent(id: Long, extraFlags: Int): PendingIntent {
        val intent = Intent(context, AlarmReceiver::class.java).apply {
            action = ACTION_DOSE
            putExtra(EXTRA_ID, id)
        }
        return PendingIntent.getBroadcast(
            context,
            requestCode(id),
            intent,
            PendingIntent.FLAG_IMMUTABLE or extraFlags
        )
    }

    companion object {
        const val ACTION_DOSE = "network.ohc.caremedicinereminder.action.DOSE_ALARM"
        const val EXTRA_ID = "occurrence_id"
        private const val TWO_HOURS_MS = 2 * 60 * 60 * 1000L
        private const val TAG = "AlarmScheduler"

        fun requestCode(id: Long): Int = id.hashCode()
    }
}
