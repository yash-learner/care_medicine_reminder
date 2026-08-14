# Increment 1 — CARE patient APK + Android exact alarms

Canonical copy: this plan is also intended to live in [yash-learner/care_reminders](https://github.com/yash-learner/care_reminders) at `docs/increment-1.md` (push pending GitHub App access to that repo).

One patient APK that shows CARE (`care_fe` patient portal) and rings Android exact alarms for that patient’s prescriptions.

- CARE Django stays source of truth. The phone owns the clock.
- `care_fe` screens stay React. We do not rebuild them in Stimulus.
- This Rails app stays the independent DPG sidecar.
- iOS, email, and a second portal wait.

## Target loop

```text
Patient OTP login in care_fe (ENG-831 squashed onto fork develop)
  → GET /api/v1/otp/medication_prescription/     (care#3720)
  → Django plugin care_reminders: build ReminderOccurrence rows
  → GET /api/care_reminders/alarms/  (OTP Bearer, next 7 days)
  → Capacitor JS bridge
  → Kotlin AlarmManager (port from this Rails app)
  → full-screen Taken / Snooze / Skip
  → POST /api/care_reminders/alarms/:id/take|skip|snooze|fired
```

## What we reuse

| From this Rails app | Goes to |
| --- | --- |
| `Care::DosageParser` / timing map | `care_reminders` Django plugin |
| Occurrence calendar + snooze | Django models + OTP views |
| `AlarmScheduler`, `AlarmReceiver`, `AlarmActivity`, `AlarmStore` | Capacitor Android plugin |
| Packaging / Kotlin 2.3 lessons | Same Gradle story |

Leave behind: Hotwire Native, Stimulus `bridge--alarm`, Rails as CARE’s backend.

## Repos / branches

| Repo | Branch | Role |
| --- | --- | --- |
| [yash-learner/care_fe](https://github.com/yash-learner/care_fe) | `cursor/patient-capacitor-alarms-4f0c` | Fork **develop** + **squash** of ENG-831 ([ohcnetwork/care_fe#16612](https://github.com/ohcnetwork/care_fe/pull/16612)). Do **not** work on `ENG-831`. |
| [yash-learner/care](https://github.com/yash-learner/care) | `cursor/otp-prescriptions-3720-4f0c` | Fork **develop** + **squash** of [ohcnetwork/care#3720](https://github.com/ohcnetwork/care/pull/3720). |
| [yash-learner/care_reminders](https://github.com/yash-learner/care_reminders) | `main` (cookiecutter) | Calendar + alarm HTTP. `pip install -e`. |
| Capacitor Android | later, next to `care_fe` | WebView + alarm plugin |
| this repo | unchanged | Rails DPG sidecar |

### Cloud environments

Cursor Cloud already has environments for **care** and **care_fe**. Run Phase 0 there:

- `care_fe` on `cursor/patient-capacitor-alarms-4f0c`
- `care` on `cursor/otp-prescriptions-3720-4f0c`
- install `care_reminders` editable into the CARE env (`pip install -e` + `plug_config.py`)

Add `github.com/yash-learner/care_reminders` to the cloud environment `repos` list when the plugin needs its own agent.

## Phase 0 — run the portal

1. Run the two squash branches above.
2. Patient OTP login → Home → Records → a prescription with `1-0-1`.
3. Confirm `GET /api/v1/otp/medication_prescription/` with the Bearer token.

No Capacitor until this works.

## Phase 1 — Django plugin (`care_reminders`)

Cookiecutter package. URLs under `/api/care_reminders/`. Auth: `JWTTokenPatientAuthentication`.

Models: `ReminderSchedule`, `ReminderOccurrence`, optional `NotificationDelivery`.

Port M-A-N + CARE FHIR `text` over `BID`; `getMedicationActiveWindow`.

| Endpoint | Purpose |
| --- | --- |
| `POST /api/care_reminders/sync/` | Rebuild occurrences from live OTP prescriptions |
| `GET /api/care_reminders/alarms/` | Calendar JSON (2h ago → 7 days) |
| `POST /api/care_reminders/alarms/:id/take\|skip\|snooze\|fired/` | Same as Rails |

Out of this phase: web push, email, Celery. Sync on-demand when the app opens.

## Phase 2 — Capacitor shell (no alarm yet)

WebView loads patient `care_fe`: `http://10.0.2.2:4000/patient/login`. Success = OTP login + Records + prescription detail.

## Phase 3 — Android alarm

Port Kotlin into a Capacitor plugin. After OTP token exists: `POST /sync/` then `GET /alarms/` then `Alarm.sync`. Prefer a `window.Capacitor` hook on `PatientAppShell`.

## Phase 4 — done

Sideload APK; Rx from CARE; lock-screen Taken; Rails unused by this APK.

## Later

iOS AlarmKit, federation plugin, staff wrap, killing Rails, email/WhatsApp.
