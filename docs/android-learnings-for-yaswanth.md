# Android learnings for Yaswanth

You are a fullstack web developer. This app is not a “learn Android from zero” project. It is a **website in a WebView**, plus a **clock** on the phone.

Pair with [`android-alarm.md`](android-alarm.md) (why this shape) and [`android/README.md`](../android/README.md) (how to run). This file is only: **what concepts we used**, mapped to web, and **what to learn next**.

---

## 1. Mental model (read this first)

```text
Browser tab          →  Hotwire Native WebView (MainActivity)
Stimulus controller  →  Bridge → Kotlin AlarmComponent
setTimeout / cron    →  AlarmManager (OS clock, works with app closed)
localStorage         →  SharedPreferences (AlarmStore)
fetch POST           →  DoseActionClient
service worker push  →  NOT used. That is FCM / web push. Different channel.
```

Rails still owns the calendar. The phone owns the ring.

You do **not** need Jetpack Compose, Room, or “a full native app” to understand this folder.

---

## 2. Web → Android dictionary

| You already know | In this app | File |
| --- | --- | --- |
| `package.json` + npm | Gradle + `.kts` files | `android/build.gradle.kts`, `android/app/build.gradle.kts` |
| `Gemfile.lock` versions | Kotlin / AGP / library versions | same Gradle files |
| `index.html` routes | `AndroidManifest.xml` (screens + permissions) | `android/app/src/main/AndroidManifest.xml` |
| A page / route | **Activity** | `MainActivity` (site), `AlarmActivity` (full-screen ring) |
| A reusable view inside a page | **Fragment** | `WebFragment` (the WebView) |
| `document.addEventListener` | **BroadcastReceiver** | `AlarmReceiver`, `BootReceiver` |
| Background job (Sidekiq / Solid Queue) | **WorkManager** | `AlarmRefreshWorker` (refresh calendar every 15 min) |
| `localStorage` | **SharedPreferences** | `AlarmStore` |
| `fetch` | `HttpURLConnection` | `DoseActionClient` |
| `process.env.API_URL` | `BuildConfig.BASE_URL` from `local.properties` | baked in at **compile** time |
| HTTPS / CSP | `network_security_config.xml` (we allow HTTP for local Rails) | |
| Permission prompt in the browser | Runtime + special permissions | `AlarmPermissions` |
| `app.js` boot | `Application` class | `CareApplication` |

Kotlin is the language (like TypeScript for Android). You can read most of our files if you map:

- `fun` → `function`
- `val` → `const`
- `var` → `let`
- `class Foo : Bar()` → `class Foo extends Bar`
- `object Foo` → a singleton (one shared instance)
- `?.` → optional chaining
- `?:` → `||` default (`x ?: y` is `x ?? y`)

---

## 3. Concepts this app actually uses

Skip a row if it already makes sense. Learn from the file, not from a random tutorial.

### 3.1 Hotwire Native (the shell)

Not “Android UI.” The Today / Import / Alarms **pages are still Rails HTML**.

- `MainActivity` starts a navigator at `BuildConfig.BASE_URL + "/"`
- `WebFragment` is the WebView
- `path-configuration.json` says “every URL is a web fragment”

If Rails is down, this shell has nothing to show (spinner). That is expected.

**Learn:** “native wrapper around a website,” not Activity layouts for every screen.

### 3.2 Bridge (Stimulus → Kotlin)

Same idea as `window.webkit.messageHandlers` or a Chrome extension talking to a page.

1. Stimulus `bridge--alarm` runs only inside the Android WebView
2. It sends `prepare` and `sync` with the JSON calendar
3. `AlarmComponent.onReceive` handles those events

**Learn:** one named component (`"alarm"`), JSON in, Kotlin out. You already know the JS half.

### 3.3 AlarmManager (the reason this folder exists)

This is the OS clock. It is **not** `setTimeout`. The process can be dead. The phone can be asleep. At 9:00 the OS still runs `AlarmReceiver`.

We use:

- `RTC_WAKEUP` — wall-clock time, wake the CPU
- `setExactAndAllowWhileIdle` — try to fire at that minute even in battery saver

**Not used (yet):** `setAlarmClock` (Clock-app style, status-bar icon, even harder for the OS to delay).

**Learn:** exact vs inexact; why a 9:00 pill cannot be WorkManager or FCM.

### 3.4 BroadcastReceiver

A tiny class the OS can start **without opening the app UI**.

| Receiver | Event |
| --- | --- |
| `AlarmReceiver` | “this dose’s time was reached” |
| `BootReceiver` | “phone finished booting” (AlarmManager list is wiped on reboot; we re-arm from `AlarmStore`) |

Web analog: a webhook handler that is not a page.

### 3.5 Activity + full-screen intent

`AlarmActivity` is a real native screen (Taken / Snooze / Skip). It is **not** the WebView.

`AlarmNotifier` posts a notification with `setFullScreenIntent`. That is how the teal screen appeared **over the lock screen**.

**Learn:** notification vs full-screen activity; `CATEGORY_ALARM`; why notification permission and alarm permission are different.

### 3.6 Permissions (three different buckets)

| Permission | Kind | What you saw |
| --- | --- | --- |
| `POST_NOTIFICATIONS` | Runtime dialog (Android 13+) | The popup you accepted |
| `USE_EXACT_ALARM` / `SCHEDULE_EXACT_ALARM` | Special app access | Often **auto-granted** for alarm-style apps; no popup |
| `USE_FULL_SCREEN_INTENT` | Special (Android 14+) | Lets the lock-screen UI appear |

`canScheduleExactAlarms()` is only: “may we use a real clock time?” If true, we do not open Settings.

### 3.7 SharedPreferences (`AlarmStore`)

A small JSON list of upcoming doses + base URL + snooze minutes. **Not** a copy of the Rails DB. About 7 days of alarm rows.

Web analog: `localStorage.setItem("alarms", JSON.stringify(...))`.

### 3.8 WorkManager

A scheduled job: every 15 minutes, if the phone has network, `GET /android/alarms.json` and replace the local list.

This is **not** the 9:00 ring. It is “refresh the calendar.” Like a cron that only runs when online. If Rails is down it retries and **does not wipe** local alarms.

### 3.9 PendingIntent

A token the OS holds: “later, start this Activity / Receiver.” Needed because AlarmManager and notifications run when our code is not on screen.

Web analog: there isn’t a close one. Think “a signed callback URL the OS will invoke.”

### 3.10 Gradle / Kotlin versions (you already hit this)

Libraries are compiled with a Kotlin **metadata** version. Hotwire Native 1.3.1 is Kotlin 2.3. Our compiler must be ≥ that, or you get `source must not be null`.

OkHttp 5 ships duplicate `META-INF/.../MANIFEST.MF` files; AGP refuses to merge them unless we `excludes` that path.

**Learn:** Android builds are picky about compiler vs library versions. Same family of pain as npm peer deps, louder.

### 3.11 Cleartext HTTP + `care.baseUrl`

The phone is not `localhost`. Emulator `10.0.2.2` = the Windows host. A physical phone cannot use that. USB `adb reverse` makes `127.0.0.1:3000` on the phone tunnel to the PC.

`care.baseUrl` is compiled into `BuildConfig`. Change it → rebuild.

### 3.12 Kotlin coroutines (light use)

`AlarmActivity` uses `lifecycleScope.launch` + `Dispatchers.IO` so Taken/Skip POST does not freeze the UI. Same idea as `async`/`await` off the main thread.

You do not need to master coroutines to read this app.

---

## 4. What you do **not** need yet

Do not start these until a feature requires them:

| Topic | Why skip |
| --- | --- |
| Jetpack Compose | We use XML layouts + Hotwire HTML |
| Room / SQLite | We use SharedPreferences for a tiny list |
| Navigation Component graphs | Hotwire navigator + path config |
| FCM / Action Push Native | Explicitly later; not the clock |
| Dagger / Hilt | No DI framework here |
| Offline-first / sync engine | Rails stays source of truth; maybe a POST queue later |
| Play Store / signing | Local debug install is enough |
| iOS | Different OS; no third-party exact alarm like this |

---

## 5. What to learn (order)

### This week (enough to change this app)

1. **Manifest + Activity + Receiver** — who the OS is allowed to start. Read `AndroidManifest.xml` top to bottom.
2. **AlarmManager exact alarms** — `AlarmScheduler` + `AlarmReceiver`. One dose, one `PendingIntent`.
3. **Notifications + full-screen intent** — `AlarmNotifier` → `AlarmActivity`.
4. **Permissions** — dialog vs Settings vs auto-grant (`AlarmPermissions`).
5. **Hotwire bridge** — Stimulus `alarm_controller.js` and `AlarmComponent.kt` side by side.

Practice: change snooze from 10 to 5 minutes on the phone only (`AlarmStore.snoozeMinutes`) and see what Rails still thinks.

### Next (when you touch the code again)

6. **Gradle** — where versions live; why Kotlin 2.3 and packaging excludes matter.
7. **WorkManager** vs AlarmManager (calendar refresh vs ring).
8. **Doze / battery** — why a pocket overnight can still delay a hidden exact timer; what `setAlarmClock` would change.
9. **adb** — `devices`, `reverse`, Logcat. This is `tail -f log/development.log` for the phone.

### Later (product, not homework)

10. Queue Taken/Skip when Rails is offline (small; not a second database).
11. `setAlarmClock` if a dose is late after a full night in a pocket.
12. FCM only if you want a server poke in addition to the clock.

---

## 6. How to read the `android/` folder

Start here, in this order:

1. `AndroidManifest.xml` — screens, receivers, permissions
2. `CareApplication.kt` — boot: Hotwire + WorkManager
3. `MainActivity.kt` — opens the website
4. `alarm/AlarmComponent.kt` — JSON calendar in
5. `alarm/AlarmScheduler.kt` — talks to the OS clock
6. `alarm/AlarmReceiver.kt` — time reached
7. `AlarmActivity.kt` + `res/layout/activity_alarm.xml` — the teal screen
8. `alarm/AlarmStore.kt` — what “local” actually means
9. `alarm/DoseActionClient.kt` — POST back to Rails

If you can explain that loop in your own words, you understand this Android increment.

---

## 7. Closing

The hard domain is still CARE (M-A-N, occurrences). Android here is a **delivery mechanism**: wrap the site, copy a 7-day alarm list, ring at clock time, POST taken/skip.

You do not need to become an Android specialist to own this. You need the OS clock, the lock-screen Activity, and the bridge. The rest is Gradle and device networking (WSL / `adb reverse`).
