package network.ohc.caremedicinereminder.alarm

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.util.Log
import network.ohc.caremedicinereminder.AlarmActivity
import network.ohc.caremedicinereminder.BuildConfig

class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val id = intent.getLongExtra(AlarmScheduler.EXTRA_ID, -1L)
        if (id < 0) return
        val alarm = AlarmStore.find(context, id) ?: return

        AlarmNotifier.show(context, alarm)

        val screen = AlarmActivity.intent(context, id).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        }
        try {
            context.startActivity(screen)
        } catch (error: Exception) {
            Log.w(TAG, "Could not start alarm activity from background; relying on full-screen intent", error)
        }

        val pending = goAsync()
        Thread {
            try {
                val baseUrl = AlarmStore.baseUrl(context) ?: BuildConfig.BASE_URL
                DoseActionClient.post(baseUrl, alarm.firedPath)
            } catch (error: Exception) {
                Log.w(TAG, "Could not record alarm fire", error)
            } finally {
                pending.finish()
            }
        }.start()
    }

    companion object {
        private const val TAG = "AlarmReceiver"
    }
}
