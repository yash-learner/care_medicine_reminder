# CARE Medicine Reminder — thinking, planning, and design

This document records the research, product plan, and design decisions behind the first increment of `care_medicine_reminder`. It is the working memory for later sessions (native push, SMS, calls, visits) so we do not re-litigate v1 choices.

Related code lives in this Rails 8.1 app. CARE sources of truth:

- Backend models: `care/emr/models/medication_request.py`
- Backend FHIR spec: `care/emr/resources/medication/request/spec.py` and `request_prescription/spec.py`
- Frontend mapping: `care_fe/src/types/emr/medicationRequest/medicationRequest.ts`
- Frontend frequency UI: `care_fe/src/components/Medicine/DosageFrequencyInput.tsx`

---

## 1. Product intent

CARE already stores prescriptions as FHIR-shaped medication requests. Clinicians type Indian M-A-N shorthand (`1-1-1`, `1-0-1`, `1-0-0`) and the frontend maps that onto FHIR `Timing` codes (`TID`, `BID`, `AM`, …).

This app sits **beside** CARE. It does not replace the EMR. A patient (or caregiver) brings a CARE prescription JSON here so the phone can remind them to take each dose.

The long-term reminder channel is not just a notification. The roadmap, in order of ambition:

1. Push (web, then native Android, then native iOS)
2. Clock / alarm
3. Phone call
4. SMS
5. WhatsApp
6. A robot or human arriving at dose time

v1 only builds (1) for **web push**, and shapes the data model so (2)–(6) can attach to the same schedules later.

---

## 2. What “first session / v1” means

Explicitly in scope:

- Upload or paste a CARE medication request / prescription JSON
- Create reminder schedules from dosage frequency
- Default clock times per part of day, editable by the user
- Deliver due doses with web push

Explicitly out of scope (documented so later work can plug in):

- Auth / multi-user accounts
- Live CARE API sync (no OAuth against `careapi.ohc.network` yet)
- Native APNs / FCM credentials and device tokens
- Alarm, call, SMS, WhatsApp, visit dispatch
- Adherence analytics, refill reminders, pharmacy integration

The sample payload in the original request was a **prescription retrieve** resource (`MedicationRequestPrescriptionRetrieveMedicationsSpec`), not a bare `MedicationRequest`. v1 accepts both.

---

## 3. Research: how CARE represents a dose

### 3.1 Backend

`MedicationRequestPrescription` is the sheet. `MedicationRequest` is one medicine on that sheet.

Important fields on `MedicationRequest`:

| Field | Role for reminders |
| --- | --- |
| `medication` | SNOMED coding (`code`, `system`, `display`) |
| `requested_product` | Inventory product when there is no SNOMED code |
| `dosage_instruction` | JSON list of FHIR `DosageInstruction` |
| `do_not_perform` | Skip scheduling if true |
| `status` | Inactive statuses do not get future occurrences |
| `authored_on` | Anchor for duration bounds |
| `as_needed_boolean` (on instruction) | SOS / PRN — no clock times |

`DosageInstruction.timing` is:

```text
timing.repeat.frequency + period + period_unit
timing.repeat.bounds_duration | bounds_range | bounds_period   (exactly one)
timing.code   (optional FHIR GTS abbreviation: AM, BID, TID, …)
text          (optional M-A-N string such as "1-0-0")
```

The example medicine was `1-0-0` / `AM` / 1 tablet / 5 days, authored 2026-03-17.

### 3.2 Frontend M-A-N map

`MAN_FREQUENCY_PRESETS` and `MEDICATION_REQUEST_TIMING_OPTIONS` are the canonical map. We ported them rather than inventing a new frequency language.

Priority when reading an instruction (mirrors `fhirDosageToFrequencyValue`):

1. `as_needed_boolean` → SOS, no slots
2. `text` if it is an M-A-N pattern → parse slots
3. `timing.code` (+ BID display variants)
4. `repeat.frequency` on a 1-day period
5. Unscheduled (import the medicine, create no clocks)

`BID` is overloaded in CARE:

- display `"Two times a day"` → morning + night (`1-0-1`)
- display `"Morning and noon"` → morning + noon (`1-1-0`)
- display `"Noon and night"` → noon + night (`0-1-1`)

Code alone is not enough; display must be consulted.

### 3.3 Active window

`getMedicationActiveWindow` in care_fe:

- Start = `bounds_period.start` if present, else `authored_on` (not `created_date`)
- End = period end, or start + duration, or start + range.high, or open-ended
- Inactive records clamp end to `modified_date`

We ported that as `Care::ActiveWindow`. Duration units match CARE: `h`, `d`, `wk`, `mo` (30 days), `a` (365 days).

---

## 4. Domain model

The reminder domain is **not** a copy of CARE’s EMR schema. CARE JSON is an import artifact. The live objects are patients, schedules, and occurrences.

```text
AppSetting          global default clocks + timezone
Patient             CARE patient snapshot + per-person clocks
  Prescription      imported CARE sheet (source_json kept)
    Medication      one CARE MedicationRequest
      ReminderSchedule     one clock slot (morning / noon / …)
        ReminderOccurrence one concrete fire time
PushSubscription    browser Push API endpoint
NotificationDelivery  audit of each send attempt
```

### Why schedules and occurrences are separate

A schedule is “take this tablet every morning at 9:00 for this course.” An occurrence is “2026-08-13 09:00 — pending / sent / taken / skipped / missed.”

That split is what lets later channels fire the same occurrence as push, then SMS, then a visit, without duplicating the dose calendar.

`ReminderSchedule.channel` is already an enum: `push`, `alarm`, `call`, `sms`, `whatsapp`, `visit`. v1 only writes `push`.

### Why we keep `source_json`

CARE payloads are large and nested (encounter, tags, identifiers). We extract what reminders need, and keep the original JSON so a later CARE-sync increment can re-parse without another upload.

### Identity

CARE uses UUIDs (`external_id`). We use bigint PKs plus nullable unique `care_id` UUIDs. Re-importing the same prescription id updates in place (idempotent).

### No auth in v1

This is a local/single-household app for now. Push subscriptions are global, not per login. Adding users later should hang `PushSubscription` and `Patient` off a `User` without changing schedules.

---

## 5. Clock times and parts of day

Indian outpatient practice treats M-A-N as morning / afternoon-or-noon / night. CARE’s 4-slot pattern (`1-1-1-1`) needs a fourth bucket.

| Slot count | Mapping |
| --- | --- |
| 2 | morning, night |
| 3 | morning, noon, night |
| 4 | morning, noon, evening, night |

Defaults (chosen as typical, not clinical policy):

| Part | Default |
| --- | --- |
| Morning | 09:00 |
| Noon | 13:00 |
| Evening | 18:00 |
| Night | 21:00 |

Three layers, copied downward at create time:

1. `AppSetting` — used for new patients
2. `Patient` — used for new schedules
3. `ReminderSchedule.time_of_day` — what actually fires

Editing a patient time can optionally rewrite that patient’s schedules (`apply_to_schedules`). Editing one row on the prescription page only changes that medicine slot.

Timezone default is `Asia/Kolkata` because CARE deployments in this project are India-first. Each patient can override. Occurrences are stored as UTC instants; the wall clock is interpreted in the patient’s zone.

### Rails time-column trap

Rails 8.1 treats columns named `morning_at` / `time_of_day` as `time` types and, by default, makes `:time` timezone-aware. Saving `09:00` then `strftime` in IST produced `14:30` (09:00 UTC).

Decision: keep PostgreSQL `time` columns (they are the right type for a clock), but disable TZ conversion for them:

```ruby
config.active_record.time_zone_aware_types = [:datetime]
```

Datetimes (`scheduled_at`, `authored_on`) stay zone-aware. Clocks stay naive HH:MM.

---

## 6. Import behaviour

`Care::PrescriptionImporter` is the only write path from JSON.

Accepted shapes:

- Prescription retrieve: `{ id, medications: [...], encounter: { patient, facility } }`
- `{ medications: [...] }`
- A single object with `dosage_instruction` / `medication`
- An array of medication requests

`start_mode`:

| Mode | Behaviour |
| --- | --- |
| `auto` (default) | Use CARE window; if it already ended, shift the same duration to start now |
| `today` | Always start now, keep duration |
| `prescribed` | Honour `authored_on` / bounds exactly |

`auto` exists because the example prescription from March 2026 is expired in August 2026. Without the shift, Today would be empty and the first demo would look broken. Original timestamps remain on the medication record.

Skipped for scheduling, still imported:

- `do_not_perform`
- inactive statuses (`ended`, `completed`, `cancelled`, `entered_in_error`, `stopped`)
- SOS / PRN (`as_needed`) — shown as “take as needed”, no occurrences

---

## 7. Occurrence generation

`Reminders::OccurrenceGenerator` walks each enabled schedule inside `[starts_on, ends_on)`.

| `day_part` | Rule |
| --- | --- |
| morning/noon/evening/night | Once per day at that clock |
| interval | Every N hours from the morning clock |
| weekly / monthly / alternate_day | Step 7 / 30 / 2 days at morning clock |
| stat | One fire at max(start, now) |

Open-ended courses generate 14 days ahead (`HORIZON`). Bounded courses (the common 5-day tablet) generate the full window at import.

Past timestamps are stored as `missed` so history is visible; future ones are `pending`.

Re-import deletes **pending** occurrences and rebuilds. Taken / skipped / sent rows are left alone (unique on `[schedule, scheduled_at]`).

“Start course today” on the prescription page shifts `starts_on`/`ends_on` and regenerates.

---

## 8. Notifications — incremental by design

### 8.1 Why web first

Rails 8.1 already scaffolds a PWA service worker that expects:

```js
{ title, options: { body, data: { path } } }
```

`action_push_native` covers APNs + FCM but needs Apple/Google credentials and real apps. Adding that gem in v1 would fail CI and local demo. Web push works on localhost/HTTPS with generated VAPID keys.

There are two competing `action_push_web` gems. v1 uses the `web-push` gem directly plus our own `PushSubscription` model so we are not locked to either.

### 8.2 Delivery pipeline

```text
DispatchDueRemindersJob  (every minute in development and production)
  → Reminders::Dispatcher
      → due pending occurrences (scheduled_at <= now)
      → Notifications::Broadcaster
          → Notifications::WebPush     (implemented)
          → Notifications::NativePush  (returns :skipped)
      → mark leftover pending older than 2 hours as missed
```

The "Send due notifications now" button runs this job **in the web request**. That is why it worked locally even when nothing fired at the clock time.

Automatic send needs Solid Queue's recurring scheduler. v1 originally registered the minute job only under `production:` in `config/recurring.yml`, and development used the in-process `:async` adapter with no worker. That was a **development configuration gap**, not a bug in dosage parsing or web push.

Fix: development now uses Solid Queue (queue database `care_medicine_reminder_development_queue`), `config/recurring.yml` has the same `every minute` task for development, and Puma starts the Solid Queue supervisor in development (`plugin :solid_queue`). `bin/dev` / `bin/rails s` is enough; a separate `bin/jobs` process is optional. Set `SOLID_QUEUE_IN_PUMA=false` if you run `bin/jobs` yourself.

If no browser is registered, we still mark the occurrence `sent` and write a `skipped` `NotificationDelivery`. That avoids retrying forever and makes the Today UI usable without push permission. A later increment can change this to “leave pending until a device exists.”

`Notifications::NativePush` is an intentional empty class. When Action Push Native lands, it should implement the same `deliver(occurrence, payload)` API and return `:sent` / `:skipped` / `:failed`.

### 8.3 VAPID keys

Production: `VAPID_PUBLIC_KEY`, `VAPID_PRIVATE_KEY`, `VAPID_SUBJECT`.

Development: generate once into `tmp/vapid.yml` (gitignored). Regenerating keys silently invalidates existing browser subscriptions.

### 8.4 What we will not do in the dispatcher yet

Do not encode SMS/WhatsApp/call providers here. Those need credentials, opt-in, and quiet hours. The `channel` column and `NotificationDelivery` table are the extension points.

---

## 9. UI

Hotwire + Tailwind, one layout, no SPA. Screens:

| Route | Purpose |
| --- | --- |
| `/` | Today’s doses, take/skip, dispatch-due button |
| `/prescriptions/new` | Paste or upload JSON + start mode |
| `/prescriptions/:id` | Medicines, per-slot time editors, restart/remove |
| `/patients/:id` | Patient clocks + apply-to-schedules |
| `/settings` | Global clocks, enable web push, test notification |

Visual language: teal medical header, slate body, status pills (pending / sent / taken / skipped / missed). Not a CARE clone; this is a patient-facing reminder surface.

PWA manifest and service worker are enabled so “Add to Home Screen” + web push work on phones without a native app.

No authentication chrome. CSRF still applies.

---

## 10. Code layout

Services, not fat models:

| Object | Responsibility |
| --- | --- |
| `Care::Timing` | Port of CARE presets / slot math |
| `Care::DosageParser` | Instruction → slots |
| `Care::ActiveWindow` | Port of `getMedicationActiveWindow` |
| `Care::PrescriptionImporter` | JSON → AR graph |
| `Reminders::OccurrenceGenerator` | Slots + window → occurrences |
| `Reminders::Dispatcher` | Due work |
| `Notifications::Broadcaster` | Fan-out to channels |
| `Vapid` | Key loading |

M-A-N parsing detail that bit us in tests: preset `parts` for `1-0-1` is `[morning, night]` (compacted), but the string slots are `[1, 0, 1]`. Zipping those skipped night because index 1 is `0`. Parser now always expands by slot count (`SLOT_PARTS_BY_COUNT`) and drops zero-valued slots.

---

## 11. Testing stance

v1 is covered by Minitest (no RSpec in the generated app):

- Parser: M-A-N, BID variants, Q6H, STAT, SOS, fractions
- Active window: 5-day `bounds_duration` from `authored_on`
- Importer: sample CARE JSON, idempotency, auto-start of lapsed courses
- Occurrence generator: inclusive start, exclusive end
- Broadcaster: skip without device, send with injectable client
- Request + system: paste JSON, see medicine names

The sample fixture is an anonymized CARE retrieve payload plus extra medicines (`1-1-1`, `1-0-1`, SOS) so mapping is tested beyond the original `1-0-0` spray.

---

## 12. Decisions we considered and rejected

| Idea | Why not in v1 |
| --- | --- |
| Pull live from `careapi.ohc.network` | Needs auth; the ask was upload JSON |
| Copy CARE models 1:1 into Rails | Reminder domain is clocks + delivery, not an EMR |
| `action_push_native` gem now | No iOS/Android apps or credentials yet |
| `action_push_web` gem | Two competing implementations; `web-push` is enough |
| Store clocks as strings `"09:00"` | Rails 8.1 still inferred `time` columns; better to own `time` + disable TZ |
| Generate occurrences only from “now” | Would hide prescribed history; we generate the window and mark past as missed |
| Auth / Devise | Single-household demo; would slow the first slice |
| Celery-style always-on worker in development | UI “Send due notifications” is enough locally; Solid Queue recurring is production |

---

## 13. Suggested next increments

Keep this order unless product says otherwise:

1. **Android exact alarm** — Hotwire Native app + `AlarmManager`. Same occurrence calendar, client-side clock. See [`android-alarm.md`](android-alarm.md).
2. **CARE API import** — paste a URL + token instead of JSON; still parse with `Care::PrescriptionImporter`.
3. **Accounts** — a user owns patients and devices.
4. **Native push** — add `action_push_native`, `ApplicationPushDevice`, fill in `Notifications::NativePush`. Same occurrence, extra channel rows. Needs an Android/iOS app (the alarm app is that shell).
5. **SMS / WhatsApp / voice** — provider adapters behind `Notifications::*`, quiet hours, opt-in.
6. **Visit dispatch** — occurrence becomes a task for a human or robot; do not model the robot in v1.
7. **iOS alarm-equivalent** — local notifications + Apple critical-alert entitlement; there is no Android-style exact alarm API.

When adding a channel, do not fork `ReminderSchedule`. Add a delivery adapter and a `NotificationDelivery` row.

---

## 14. How to run v1

See the root `README.md`. Short path: `bin/rails db:prepare && bin/dev`, Import → paste `examples/care_prescription.json`, Settings → enable notifications.
