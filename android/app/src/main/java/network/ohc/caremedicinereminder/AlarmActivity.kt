package network.ohc.caremedicinereminder

import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.widget.Button
import android.widget.TextView
import android.widget.Toast
import androidx.appcompat.app.AppCompatActivity
import androidx.lifecycle.lifecycleScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import network.ohc.caremedicinereminder.alarm.AlarmNotifier
import network.ohc.caremedicinereminder.alarm.AlarmScheduler
import network.ohc.caremedicinereminder.alarm.AlarmStore
import network.ohc.caremedicinereminder.alarm.DoseActionClient
import network.ohc.caremedicinereminder.alarm.DoseAlarm
import java.text.DateFormat
import java.util.Date

class AlarmActivity : AppCompatActivity() {
    private val occurrenceId: Long
        get() = intent.getLongExtra(EXTRA_ID, -1L)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        turnScreenOn()
        setContentView(R.layout.activity_alarm)

        val alarm = AlarmStore.find(this, occurrenceId)
        if (alarm == null) {
            finish()
            return
        }

        findViewById<TextView>(R.id.alarm_title).text = alarm.medicationName
        findViewById<TextView>(R.id.alarm_body).text = alarm.body
        findViewById<TextView>(R.id.alarm_when).text =
            DateFormat.getTimeInstance(DateFormat.SHORT).format(Date(alarm.scheduledAtMillis))

        findViewById<Button>(R.id.alarm_taken).setOnClickListener { complete("take", alarm.takePath) }
        findViewById<Button>(R.id.alarm_skip).setOnClickListener { complete("skip", alarm.skipPath) }
        findViewById<Button>(R.id.alarm_snooze).setOnClickListener { snooze(alarm) }
    }

    private fun complete(action: String, path: String) {
        lifecycleScope.launch {
            val ok = withContext(Dispatchers.IO) {
                DoseActionClient.post(baseUrl(), path)
            }
            AlarmScheduler(this@AlarmActivity).cancel(occurrenceId)
            AlarmStore.remove(this@AlarmActivity, occurrenceId)
            AlarmNotifier.cancel(this@AlarmActivity, occurrenceId)
            if (!ok) {
                Toast.makeText(this@AlarmActivity, "Could not save $action on the server.", Toast.LENGTH_LONG).show()
            }
            finish()
        }
    }

    private fun snooze(alarm: DoseAlarm) {
        val minutes = AlarmStore.snoozeMinutes(this)
        lifecycleScope.launch {
            val ok = withContext(Dispatchers.IO) {
                DoseActionClient.post(baseUrl(), alarm.snoozePath, mapOf("minutes" to minutes.toString()))
            }
            AlarmNotifier.cancel(this@AlarmActivity, alarm.id)
            AlarmScheduler(this@AlarmActivity).snooze(alarm, minutes)
            if (!ok) {
                Toast.makeText(this@AlarmActivity, "Snoozed on this phone. Server update failed.", Toast.LENGTH_LONG).show()
            }
            finish()
        }
    }

    private fun baseUrl(): String = AlarmStore.baseUrl(this) ?: BuildConfig.BASE_URL

    private fun turnScreenOn() {
        setShowWhenLocked(true)
        setTurnScreenOn(true)
    }

    companion object {
        const val EXTRA_ID = AlarmScheduler.EXTRA_ID

        fun intent(context: Context, id: Long): Intent {
            return Intent(context, AlarmActivity::class.java).apply {
                putExtra(EXTRA_ID, id)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
        }
    }
}
