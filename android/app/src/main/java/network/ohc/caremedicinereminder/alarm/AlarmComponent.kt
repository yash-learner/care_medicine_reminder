package network.ohc.caremedicinereminder.alarm

import android.util.Log
import dev.hotwire.core.bridge.BridgeComponent
import dev.hotwire.core.bridge.BridgeDelegate
import dev.hotwire.core.bridge.Message
import dev.hotwire.navigation.destinations.HotwireDestination
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import network.ohc.caremedicinereminder.BuildConfig
import java.time.Instant

class AlarmComponent(
    name: String,
    private val delegate: BridgeDelegate<HotwireDestination>
) : BridgeComponent<HotwireDestination>(name, delegate) {

    override fun onReceive(message: Message) {
        when (message.event) {
            "prepare" -> handlePrepare()
            "sync" -> handleSync(message)
            else -> Log.w(TAG, "Unknown event: ${message.event}")
        }
    }

    private fun handlePrepare() {
        val activity = delegate.destination.fragment.activity ?: return
        AlarmPermissions.request(activity)
        replyTo("prepare")
    }

    private fun handleSync(message: Message) {
        val data = message.data<SyncMessage>() ?: return
        val context = delegate.destination.fragment.requireContext().applicationContext
        AlarmStore.saveBaseUrl(context, BuildConfig.BASE_URL)
        AlarmStore.saveSnoozeMinutes(context, data.snoozeMinutes)
        val alarms = data.occurrences.mapNotNull { it.toDoseAlarm() }
        AlarmScheduler(context).replaceAll(alarms)
        replyTo("sync")
    }

    @Serializable
    data class Metadata(val url: String? = null)

    @Serializable
    data class SyncMessage(
        val occurrences: List<OccurrenceMessage> = emptyList(),
        @SerialName("snooze_minutes") val snoozeMinutes: Int = 10,
        @SerialName("generated_at") val generatedAt: String? = null,
        @SerialName("calendar_path") val calendarPath: String? = null,
        val metadata: Metadata? = null
    )

    @Serializable
    data class OccurrenceMessage(
        val id: Long,
        @SerialName("scheduled_at") val scheduledAt: String,
        val title: String,
        val body: String,
        @SerialName("medication_name") val medicationName: String,
        @SerialName("patient_name") val patientName: String? = null,
        @SerialName("day_part") val dayPart: String? = null,
        @SerialName("take_path") val takePath: String,
        @SerialName("skip_path") val skipPath: String,
        @SerialName("snooze_path") val snoozePath: String,
        @SerialName("fired_path") val firedPath: String
    ) {
        fun toDoseAlarm(): DoseAlarm? {
            val millis = runCatching { Instant.parse(scheduledAt).toEpochMilli() }.getOrNull() ?: return null
            return DoseAlarm(
                id = id,
                scheduledAtMillis = millis,
                title = title,
                body = body,
                medicationName = medicationName,
                takePath = takePath,
                skipPath = skipPath,
                snoozePath = snoozePath,
                firedPath = firedPath
            )
        }
    }

    companion object {
        private const val TAG = "AlarmComponent"
    }
}
