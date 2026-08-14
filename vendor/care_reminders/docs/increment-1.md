# Increment 1 — CARE patient APK + Android exact alarms

One patient APK that shows CARE (`care_fe` patient portal) and rings Android exact alarms for that patient’s prescriptions.

- CARE Django stays source of truth. The phone owns the clock.
- `care_fe` screens stay React. We do not rebuild them in Stimulus.
- Rails `care_medicine_reminder` stays the independent DPG sidecar.
- iOS, email, and a second portal wait.

## Target loop

```text
Patient OTP login in care_fe (ENG-831 squashed onto fork develop)
  → GET /api/v1/otp/medication_prescription/     (care#3720)
  → Django plugin care_reminders: build ReminderOccurrence rows
  → GET /api/care_reminders/alarms/  (OTP Bearer, next 7 days)
  → Capacitor JS bridge
  → Kotlin AlarmManager (port from care_medicine_reminder)
  → full-screen Taken / Snooze / Skip
  → POST /api/care_reminders/alarms/:id/take|skip|snooze|fired
```

## What we reuse

| From Rails app | Goes to |
| --- | --- |
| `Care::DosageParser` / timing map | this plugin |
| Occurrence calendar + snooze | Django models + OTP views |
| `AlarmScheduler`, `AlarmReceiver`, `AlarmActivity`, `AlarmStore` | Capacitor Android plugin |
| Packaging / Kotlin 2.3 lessons | Same Gradle story |

Leave behind: Hotwire Native, Stimulus `bridge--alarm`, Rails as CARE’s backend.

## Repos / branches

| Repo | Branch | Role |
| --- | --- | --- |
| [yash-learner/care_fe](https://github.com/yash-learner/care_fe) | `cursor/patient-capacitor-alarms-4f0c` | Fork **develop** + **squash** of ENG-831 ([ohcnetwork/care_fe#16612](https://github.com/ohcnetwork/care_fe/pull/16612)). Do **not** work on `ENG-831`. |
| [yash-learner/care](https://github.com/yash-learner/care) | fork `develop` + squash of [ohcnetwork/care#3720](https://github.com/ohcnetwork/care/pull/3720) | OTP Rx/lab APIs. Must run locally. |
| [yash-learner/care_reminders](https://github.com/yash-learner/care_reminders) | `main` (cookiecutter) | Calendar + alarm HTTP. `pip install -e`. |
| Capacitor Android | later, next to `care_fe` or `apps/patient_android` | WebView + alarm plugin |
| [yash-learner/care_medicine_reminder](https://github.com/yash-learner/care_medicine_reminder) | unchanged | Rails DPG sidecar |

### Cloud environments

Cursor Cloud already has environments for **care** and **care_fe** (this workspace also has `care_medicine_reminder`). Run Phase 0 there:

- `care_fe` on `cursor/patient-capacitor-alarms-4f0c`
- `care` on a branch that includes #3720
- install `care_reminders` editable into the CARE env (`pip install -e` + `plug_config.py`)

`care_reminders` is not in the current environment `repos` list yet; add it when the plugin needs a dedicated agent, or keep it cloned next to `care`.

## Phase 0 — run the portal

1. Run care#3720 + care_fe `cursor/patient-capacitor-alarms-4f0c`.
2. Patient OTP login → Home → Records → a prescription with `1-0-1`.
3. Confirm `GET /api/v1/otp/medication_prescription/` with the Bearer token.

No Capacitor until this works. No Rx in the session means nothing to ring.

## Phase 1 — Django plugin (this repo)

Cookiecutter already generated the package. URLs under `/api/care_reminders/`. Auth: same `JWTTokenPatientAuthentication` as OTP viewsets.

**Models** (slim port of Rails):

- `ReminderSchedule` — per medication request / prescription line
- `ReminderOccurrence` — one clock time, `pending` / `taken` / `skipped`
- Optional `NotificationDelivery` for `alarm` / `fired`

**Logic to port first:** M-A-N + CARE FHIR `text` over `BID`; `getMedicationActiveWindow`; generate occurrences.

**OTP APIs:**

| Endpoint | Purpose |
| --- | --- |
| `POST /api/care_reminders/sync/` | From live prescriptions, (re)build upcoming occurrences |
| `GET /api/care_reminders/alarms/` | JSON calendar (2h ago → 7 days), signed action URLs |
| `POST /api/care_reminders/alarms/:id/take\|skip\|snooze\|fired/` | Same as Rails |

Scope to `request.user` patient (same as 3720). Tests for `1-0-1` vs BID display variants.

**Out of this phase:** web push, email, Celery clone. Sync on-demand when the app opens.

## Phase 2 — Capacitor shell (no alarm yet)

New Android Capacitor app whose WebView loads **patient** `care_fe`:

- Dev: `http://10.0.2.2:4000/patient/login` (or `/patient/home`)
- Not the staff EMR as the start URL

Ship as APK. Success = OTP login, Home, Records, prescription detail — same ENG-831 UI.

Do not extract routes from the React bundle. Point at the patient door.

## Phase 3 — Android alarm as the first native feature

Port the working Kotlin into a Capacitor plugin (`Alarm.sync`, `Alarm.cancel`):

- `setExactAndAllowWhileIdle` + full-screen `AlarmActivity`
- `BootReceiver` re-arm from local store
- Permissions: notifications + exact alarm

**Bridge (keep tiny):** after patient token exists (`patientToken` / Bearer in `care_fe` auth):

1. `POST /sync/` then `GET /alarms/`
2. `Alarm.sync(occurrences)`

Hook from Capacitor (injected JS) or a short `care_fe` effect on `PatientAppShell` that only runs when `window.Capacitor` is present. Prefer the shell hook first so we don’t block on a federation plugin.

Taken / Snooze / Skip = native UI, POST to this plugin with OTP token (or short-lived action tokens like Rails).

**Risk:** OTP token → native → plugin API. Solve that once here.

## Phase 4 — definition of done

- Sideload APK
- Patient OTP → see Rx from CARE
- Next dose full-screens over lock screen
- Taken writes CARE-side occurrence
- Rails app still runs as DPG, unused by this APK

## Explicitly later

- iOS AlarmKit (iOS 26)
- care_fe federation plugin / extra “Reminders” tab
- Wrapping staff `AppRouter`
- Killing Rails
- Email / WhatsApp / other EMRs

## Order of work

1. Phase 0 (portal + 3720) in CARE / care_fe cloud environments
2. Models + `1-0-1` parser tests in this plugin
3. Capacitor WebView on `cursor/patient-capacitor-alarms-4f0c`
4. Port Kotlin alarm plugin and wire `sync`
