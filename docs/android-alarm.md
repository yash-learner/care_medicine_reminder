# Android exact alarms

This increment adds a **Hotwire Native Android** shell that rings a clock alarm for each upcoming CARE dose. Rails stays the source of truth. The phone owns the clock.

It is not Action Push Native (FCM). It is not web push. Those can still run as a quieter backup.

## Why this shape

A 09:00 dose is a clock event. Web push can be delayed, batched, or silenced. Android `AlarmManager` exact alarms can fire with the app closed, including after reboot (we re-arm on `BOOT_COMPLETED`).

Hotwire Native does **not** ship AlarmManager. It is a WebView shell plus a bridge. The `alarm` bridge component sends the calendar to Kotlin; Kotlin calls `setExactAndAllowWhileIdle`.

## Loop

```text
Import CARE JSON (existing)
  → ReminderOccurrence rows (existing calendar)
      → GET /android/alarms.json  (pending + recently sent, 2h ago → 7 days ahead)
          → Stimulus bridge--alarm  (only loads in the Android app)
              → AlarmComponent.sync
                  → AlarmScheduler + SharedPreferences
                      → AlarmManager exact alarm
                          → AlarmReceiver
                              → full-screen AlarmActivity + CATEGORY_ALARM notification
                                  → POST /android/alarms/:id/take|skip|snooze|fired  (signed token, no cookie)
```

Taken / skip / snooze write back to the same `ReminderOccurrence`. Snooze moves `scheduled_at` and returns the row to `pending`. The phone also re-arms locally if the server call fails.

## What Rails added

| Piece | Role |
| --- | --- |
| `Alarms::Calendar` | JSON payload of upcoming doses |
| `Alarms::Token` | Signed, expiring action tokens (14 days) |
| `Alarms::Snoozer` | Move a dose 1–120 minutes forward |
| `Android::AlarmsController` | HTML explainer + JSON + take/skip/snooze/fired |
| `bridge/alarm_controller.js` | Hotwire Native Bridge `alarm` component |

The dispatcher and web push are unchanged. If a browser is registered, a due dose can still get a web push. The Android alarm is independent and uses `NotificationDelivery` channel `alarm` when the phone reports `fired` / take / skip.

## What the Android app added

Path: [`android/`](../android/README.md). Concepts for a web developer: [`android-learnings-for-yaswanth.md`](android-learnings-for-yaswanth.md).

- Hotwire Native 1.3.1 wrapping `http://10.0.2.2:3000` (emulator) or a LAN URL
- Kotlin **2.3.0** (Hotwire Native 1.3.1 ships 2.3 metadata; Kotlin 2.0.x cannot compile against it)
- Exact alarms, full-screen intent, reboot re-arm
- WorkManager refresh every 15 minutes while the device has network
- No FCM / Action Push Native in this increment

## Permissions the user must grant

1. Notifications (Android 13+)
2. Exact alarms (Android 12+), if the system did not grant `USE_EXACT_ALARM`
3. Full-screen intents (Android 14+), so the alarm UI can appear over the lock screen

## Out of scope

- iOS (no equivalent third-party exact alarm API; later: local notifications + critical alerts)
- Native FCM push
- Auth / per-user devices (tokens are app-wide, same as v1)
- Changing `ReminderSchedule.channel` to `alarm` (the calendar is shared; alarm is a client overlay)
