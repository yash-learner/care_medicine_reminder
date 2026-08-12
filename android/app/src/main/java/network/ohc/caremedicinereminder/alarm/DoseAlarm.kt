package network.ohc.caremedicinereminder.alarm

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class DoseAlarm(
    val id: Long,
    @SerialName("scheduled_at_millis") val scheduledAtMillis: Long,
    val title: String,
    val body: String,
    @SerialName("medication_name") val medicationName: String,
    @SerialName("take_path") val takePath: String,
    @SerialName("skip_path") val skipPath: String,
    @SerialName("snooze_path") val snoozePath: String,
    @SerialName("fired_path") val firedPath: String
)
