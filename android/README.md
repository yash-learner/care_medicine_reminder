# Android app (Hotwire Native + exact alarms)

This folder is a Hotwire Native Android shell around the Rails app. It registers **exact alarms** for upcoming doses so a medicine reminder can ring at the clock time with the app closed.

Open this directory in Android Studio (File → Open → `android/`).

## Prerequisites

- Android Studio (API 28+ / Android 9)
- The Rails app running (`bin/dev` in the repo root)
- An emulator, or a phone on the same network

## Point the app at Rails

Copy the example properties and edit the URL:

```bash
cp local.properties.example local.properties
```

Set `sdk.dir` to your Android SDK. Then set `care.baseUrl`:

| Where the app runs | `care.baseUrl` |
| --- | --- |
| Emulator | `http://10.0.2.2:3000` (this is the default) |
| Physical phone | `http://YOUR_LAN_IP:3000` (Rails already listens on all interfaces) |

Rebuild after changing `care.baseUrl` (it is baked into `BuildConfig`).

## Run

1. Start Rails: `bin/rails db:prepare && bin/dev`
2. Import a CARE prescription in the web UI (or in the Android WebView)
3. Run the `app` configuration from Android Studio
4. Grant notification / exact-alarm / full-screen permission if Android asks
5. Open **Alarms** or **Today** — the bridge syncs the next 7 days onto `AlarmManager`

A due dose should full-screen with Taken / Snooze 10 min / Skip. Those buttons POST back to Rails with a signed token (no browser cookie).

Alarms are wiped on reboot; `BootReceiver` re-arms from local storage. WorkManager also refreshes `/android/alarms.json` every 15 minutes when the phone has network.

## Project map

| File | Role |
| --- | --- |
| `CareApplication` | Register Hotwire destinations + `alarm` bridge + WorkManager |
| `MainActivity` | Hotwire Native shell |
| `alarm/AlarmComponent` | Receives `prepare` / `sync` from Stimulus |
| `alarm/AlarmScheduler` | `AlarmManager.setExactAndAllowWhileIdle` |
| `AlarmActivity` | Full-screen Taken / Snooze / Skip |
| `alarm/AlarmReceiver` | Fires the notification + records `fired` on Rails |
| `alarm/BootReceiver` | Re-arm after reboot |

## This is not FCM

Rails 8.1 Action Push Native is a later channel. This increment is a local clock on the device.
