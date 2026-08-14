# Android app (Hotwire Native + exact alarms)

This folder is a Hotwire Native Android shell around the Rails app. If you are a web developer, start with [`docs/android-learnings-for-yaswanth.md`](../docs/android-learnings-for-yaswanth.md). It registers **exact alarms** for upcoming doses so a medicine reminder can ring at the clock time with the app closed.

Open this directory in Android Studio (File → Open → `android/`). You must open the folder that contains `settings.gradle.kts`, not the Rails repo root.

## WSL (Ubuntu) + Android Studio on Windows

A Gradle Android project **inside WSL** usually will not open cleanly in **Windows** Android Studio (`\\wsl$\Ubuntu\...`). Pick one setup:

### Option A — Recommended: copy `android/` onto the Windows filesystem

In PowerShell:

```powershell
mkdir $env:USERPROFILE\src -ErrorAction SilentlyContinue
robocopy \\wsl$\Ubuntu\home\<you>\path\to\care_medicine_reminder\android $env:USERPROFILE\src\care-medicine-reminder-android /E
```

Then in Android Studio: **File → Open** → `C:\Users\<you>\src\care-medicine-reminder-android`.

Create `local.properties` (do not commit it):

```properties
sdk.dir=C:\\Users\\<you>\\AppData\\Local\\Android\\Sdk
care.baseUrl=http://10.0.2.2:3000
```

Rails can stay in WSL (`bin/dev`). The emulator’s `10.0.2.2` is the **Windows** host. From WSL, bind Rails on all interfaces so the emulator can reach it:

```bash
# in the Rails app, WSL
bin/rails s -b 0.0.0.0
```

If `bin/dev` already listens on `0.0.0.0:3000`, that is enough. If the emulator cannot load the site, from Windows browse `http://127.0.0.1:3000` first, then retry the app.

### Option B — Android Studio for Linux inside WSL (WSLg)

Install the [Linux Android Studio](https://developer.android.com/studio) inside Ubuntu, install an SDK under `$HOME/Android/Sdk`, then:

```bash
cd /path/to/care_medicine_reminder/android
cp local.properties.example local.properties
# sdk.dir=/home/<you>/Android/Sdk
# care.baseUrl=http://10.0.2.2:3000   # emulator in WSL
studio.sh .    # or open this folder from the Linux Android Studio welcome screen
```

Do **not** point Linux Gradle at `C:\Users\...\Android\Sdk`.

### If Android Studio says it is not a project

You opened the Rails root. The Gradle files live in `android/settings.gradle.kts` and `android/app/build.gradle.kts`. Open **that** `android` directory.

## Prerequisites

- Android Studio (API 28+ / Android 9) **or** a copy of `android/` on Windows as above
- The Rails app running (`bin/dev` or `bin/rails s -b 0.0.0.0` in the repo root)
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
| Physical phone over USB | `http://127.0.0.1:3000` plus `adb reverse` (recommended) |
| Physical phone over Wi‑Fi | `http://WINDOWS_WIFI_IP:3000` plus WSL portproxy (see below) |

Rebuild after changing `care.baseUrl` (it is baked into `BuildConfig`).

## Physical phone shows nothing at `http://192.168.x.x:3000`

That address is the **Windows Wi‑Fi NIC**. Rails in **WSL2** sits behind NAT, so the phone (and often even Windows itself) cannot reach Puma on that IP. `http://127.0.0.1:3000` working in a Windows browser does **not** mean `http://192.168.29.246:3000` will work.

### Check Rails first (WSL)

```bash
bin/rails s -b 0.0.0.0
```

In Windows Chrome: `http://127.0.0.1:3000` must load. If it does not, the phone cannot load anything.

### Recommended: USB + `adb reverse` (no LAN IP)

1. Enable USB debugging on the phone, plug it in, accept the prompt.
2. `adb` is not on PATH by default. In **Windows** PowerShell:

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
# If missing, open android/local.properties and use sdk.dir\platform-tools\adb.exe
& $adb devices
& $adb reverse tcp:3000 tcp:3000
```

`adb devices` must list your phone (`device`, not `unauthorized`). If it is empty, enable USB debugging and accept the RSA prompt on the phone.

3. Set `care.baseUrl=http://127.0.0.1:3000` in `local.properties`, rebuild, install.
4. On the phone Chrome, open `http://127.0.0.1:3000` — that request is tunneled to Windows, then to WSL if `127.0.0.1:3000` already works there.

Re-run `adb reverse` after unplugging or restarting `adb`.

### Wi‑Fi: forward Windows :3000 into WSL

In **Windows PowerShell as Administrator**:

```powershell
# WSL2 IP (changes after some reboots)
wsl hostname -I
# use the first IPv4, e.g. 172.28.123.45

netsh interface portproxy add v4tov4 listenaddress=0.0.0.0 listenport=3000 connectaddress=172.28.123.45 connectport=3000
netsh advfirewall firewall add rule name="Rails 3000" dir=in action=allow protocol=TCP localport=3000
```

Phone and PC must be on the **same Wi‑Fi** (not guest/AP isolation). Then `http://192.168.29.246:3000` should load in phone Chrome **before** you expect the app to load it.

List / remove the forward:

```powershell
netsh interface portproxy show all
netsh interface portproxy delete v4tov4 listenaddress=0.0.0.0 listenport=3000
```

## Compile error: Kotlin metadata 2.3.0 vs 2.0.0

Hotwire Native 1.3.1 is compiled with **Kotlin 2.3**. If the project still uses Kotlin **2.0.x**, `:app:compileDebugKotlin` fails with:

- `Module was compiled with an incompatible version of Kotlin. The binary version of its metadata is 2.3.0, expected version is 2.0.0.`
- `FileAnalysisException` on `AlarmActivity.kt` (`source must not be null`) — that is the compiler crashing on the metadata mismatch, not a bug in the activity.

The Gradle plugins in `build.gradle.kts` must be Kotlin **2.3.0** (already set in this repo). After pulling, **File → Sync Project with Gradle Files**, then **Build → Clean Project** and rebuild. If you copied `android/` onto Windows, recopy or `git pull` that copy so it picks up the plugin bump.

## Merge error: duplicate `META-INF/.../MANIFEST.MF`

`:app:mergeDebugJavaResource` can fail because OkHttp 5 and JSpecify each include `META-INF/versions/9/OSGI-INF/MANIFEST.MF`. The app packaging block excludes that OSGI metadata (Android does not use it). Pull, sync Gradle, rebuild.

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
