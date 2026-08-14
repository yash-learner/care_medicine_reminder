package network.ohc.caremedicinereminder.alarm

import android.content.Context
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters
import kotlinx.serialization.json.Json
import network.ohc.caremedicinereminder.BuildConfig

class AlarmRefreshWorker(
    context: Context,
    params: WorkerParameters
) : CoroutineWorker(context, params) {
    override suspend fun doWork(): Result {
        val baseUrl = AlarmStore.baseUrl(applicationContext) ?: BuildConfig.BASE_URL
        val raw = DoseActionClient.fetchCalendar(baseUrl) ?: return Result.retry()
        val payload = json.decodeFromString(AlarmComponent.SyncMessage.serializer(), raw)
        AlarmStore.saveBaseUrl(applicationContext, baseUrl)
        AlarmStore.saveSnoozeMinutes(applicationContext, payload.snoozeMinutes)
        val alarms = payload.occurrences.mapNotNull { it.toDoseAlarm() }
        AlarmScheduler(applicationContext).replaceAll(alarms)
        return Result.success()
    }

    companion object {
        const val UNIQUE_NAME = "dose-alarm-calendar-refresh"
        private val json = Json { ignoreUnknownKeys = true }
    }
}
