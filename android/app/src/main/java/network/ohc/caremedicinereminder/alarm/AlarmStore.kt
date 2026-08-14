package network.ohc.caremedicinereminder.alarm

import android.content.Context
import kotlinx.serialization.builtins.ListSerializer
import kotlinx.serialization.json.Json

object AlarmStore {
    private const val PREFS = "dose_alarms"
    private const val KEY_ALARMS = "alarms"
    private const val KEY_BASE_URL = "base_url"
    private const val KEY_SNOOZE_MINUTES = "snooze_minutes"

    private val json = Json { ignoreUnknownKeys = true }

    fun save(context: Context, alarms: List<DoseAlarm>) {
        prefs(context).edit()
            .putString(KEY_ALARMS, json.encodeToString(ListSerializer(DoseAlarm.serializer()), alarms))
            .apply()
    }

    fun all(context: Context): List<DoseAlarm> {
        val raw = prefs(context).getString(KEY_ALARMS, null) ?: return emptyList()
        return runCatching {
            json.decodeFromString(ListSerializer(DoseAlarm.serializer()), raw)
        }.getOrDefault(emptyList())
    }

    fun find(context: Context, id: Long): DoseAlarm? = all(context).find { it.id == id }

    fun remove(context: Context, id: Long) {
        save(context, all(context).filterNot { it.id == id })
    }

    fun upsert(context: Context, alarm: DoseAlarm) {
        save(context, all(context).filterNot { it.id == alarm.id } + alarm)
    }

    fun saveBaseUrl(context: Context, baseUrl: String) {
        prefs(context).edit().putString(KEY_BASE_URL, baseUrl.trimEnd('/')).apply()
    }

    fun baseUrl(context: Context): String? = prefs(context).getString(KEY_BASE_URL, null)

    fun saveSnoozeMinutes(context: Context, minutes: Int) {
        prefs(context).edit().putInt(KEY_SNOOZE_MINUTES, minutes).apply()
    }

    fun snoozeMinutes(context: Context): Int = prefs(context).getInt(KEY_SNOOZE_MINUTES, 10)

    private fun prefs(context: Context) =
        context.applicationContext.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
}
