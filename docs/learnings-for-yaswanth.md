# Learnings for Yaswanth

Notes from building CARE Medicine Reminder v1. Not a Rails tutorial and not a second copy of [`design.md`](design.md). This is how the work was approached, which Rails ideas actually mattered, which product calls were made, and what is worth stealing for the next feature you ship — in CARE, this app, or anywhere else.

Read it after you have imported a prescription and seen a web push fire. The code will make more sense than the headings.

---

## 1. How to start when the request is a roadmap

The original ask mixed three time horizons:

- **Now:** upload CARE JSON, create reminders, push
- **Soon:** native Android/iOS push
- **Later:** alarm, call, SMS, WhatsApp, a person or robot at the door

A common failure mode is to model the robot on day one, or to hard-code “web push” so deeply that SMS cannot reuse the calendar. The useful move is:

1. Write down the **job to be done** in one sentence: *remind this patient to take this dose at this local clock time.*
2. Split **what must be true forever** from **what we deliver this week**.
3. Build the forever part as data. Build this week as one adapter.

Forever: patient, medicine, schedule (morning 9:00), occurrence (2026-08-13 09:00, pending/taken).

This week: import JSON, web push.

Later: `Notifications::NativePush`, then SMS, then a visit — same occurrence, new delivery row.

That is product engineering: you are not “writing a notifier.” You are defining a **dose calendar** that many channels can fire.

If you remember one sentence: **shape the domain for the roadmap, implement only the first channel.**

---

## 2. Research before code — especially when CARE already decided

This app does not invent frequency. CARE clinicians already type `1-0-1`. The frontend already maps that to FHIR `BID`. The backend already stores `dosage_instruction` JSON.

So the first hour was not Rails generators. It was:

- `care/emr/models/medication_request.py` — what is a prescription vs a request
- `care/emr/resources/medication/request/spec.py` — `Timing`, `DosageInstruction`, bounds
- `care_fe/.../medicationRequest.ts` — `MAN_FREQUENCY_PRESETS`, `MEDICATION_REQUEST_TIMING_OPTIONS`, `getMedicationActiveWindow`

Copying the map is not laziness. **Diverging from CARE’s map would be a product bug.** A nurse who prescribed `1-0-1` must get morning + night here, not “twice a day starting at noon.”

When you build anything that sits beside CARE (or any existing system):

- Find the **canonical helper**, not a screenshot of one JSON blob
- One example payload is a test fixture, not the spec (`AM` / `1-0-0` is not all of M-A-N)
- Port the tricky functions (`getMedicationActiveWindow`, slot fractions) with tests that quote the original behaviour

---

## 3. Rails concepts this app actually used

Skip anything you already know. The rest is “why it showed up here.”

### 3.1 MVC is not where the business logic goes

Controllers in this app are thin: parse params, call a service, redirect.

`PrescriptionsController#create` does not know what `1-1-1` means. `Care::PrescriptionImporter` does.

Rails will let you put 200 lines in a controller. That is how apps become untestable. The habit:

| Layer | Allowed to know |
| --- | --- |
| Controller | HTTP, params, flash, which service to call |
| Model | Persistence, validations, simple queries, enums |
| Service (`app/services`) | Multi-step business operations |
| Job | “Run this service later / on a schedule” |
| View | Render state. No FHIR parsing |

If you cannot unit-test it without a request, it is probably in the wrong layer.

### 3.2 Fat models vs service objects

`Patient` and `ReminderSchedule` hold data and small helpers (`clock`, `dose_label`). They do not import JSON.

Import is a **transaction across many tables**. That is a service, not `Patient.from_care_json`.

Rule of thumb: if the method name is an **operation** (`import`, `dispatch`, `generate occurrences`), it is a service. If it is a **question about one record** (`schedulable?`, `inactive?`), it can live on the model.

### 3.3 Active Record associations and dependent destroys

```text
Patient has_many prescriptions, medications, schedules, occurrences
Prescription has_many medications
Medication has_many schedules, occurrences
Schedule has_many occurrences
```

`dependent: :destroy` means deleting a prescription removes its doses. That is correct for “this import was a mistake.” It would be wrong if occurrences were a legal audit log you must never delete — then you would nullify or use a separate archive. **Know which world you are in.**

### 3.4 Enums as the roadmap hook

```ruby
enum :channel, %w[push alarm call sms whatsapp visit].index_by(&:itself)
enum :status, %w[pending sent taken skipped missed].index_by(&:itself)
```

v1 only writes `push` and `pending/sent/taken/...`. The extra enum values are documentation the database will enforce. Adding WhatsApp later should not require a new `whatsapp_at` column on the medicine.

Do not invent a parallel `is_push` boolean. You will regret it on the third channel.

### 3.5 `jsonb` for the source of truth you do not fully understand yet

CARE payloads are huge (encounter, tags, identifiers). We extract reminder fields and keep `source_json`.

That is a standard integration pattern:

- **Projected columns** for queries and UI
- **Raw document** for re-parse, debugging, and the next CARE field you forgot

Do not query inside `source_json` for hot paths. Postgres can, but you will fight indexes and shape changes.

### 3.6 Idempotent imports and unique indexes

`care_id` is unique where present. Re-uploading the same prescription updates in place.

Without that unique index, every test click creates duplicate patients. Unique constraints are product rules: “this CARE UUID is the same human.”

Partial unique indexes (`WHERE care_id IS NOT NULL`) matter because local-only patients may not have a CARE id yet.

### 3.7 Time vs datetime (this one bit us)

PostgreSQL `time` = clock on a wall (`09:00`). `timestamptz` / Rails `datetime` = an instant (`2026-08-13 09:00 IST` stored as UTC).

Reminders need **both**:

- Schedule: `time_of_day` (naive clock)
- Occurrence: `scheduled_at` (absolute instant in the patient’s zone)

Rails 8.1 also treats `:time` as timezone-aware by default. Saving `09:00` then formatting in IST became `14:30`. The fix:

```ruby
config.active_record.time_zone_aware_types = [:datetime]
```

**Lesson:** if a value is “nine in the morning in Kerala,” it is not a UTC instant until you combine it with a date and a zone. Keep those types separate. Write a test that asserts `"09:00"`, not “whatever Time.current thinks.”

`config.time_zone = "Asia/Kolkata"` is the **display/default** zone, not a substitute for `patient.time_zone`.

### 3.8 Active Job vs “a button that does the thing”

Two ways to send reminders:

| Path | When it runs |
| --- | --- |
| `perform_now` (the button) | Inside the HTTP request, immediately |
| Recurring Solid Queue job | Every minute, if a worker/scheduler is alive |

If the button works and the clock does not, you do not have a push bug. You have **no process polling the schedule**.

Mental model of Rails 8.1 jobs:

- **Adapter** (`:async`, `:test`, `:solid_queue`) — where jobs go
- **Worker** — who executes them
- **Scheduler** — who enqueues recurring tasks from `config/recurring.yml`
- **Puma plugin** — run worker+scheduler inside the web process (dev / single server)
- **`bin/jobs`** — dedicated process (production-shaped)

`recurring.yml` keys are **environments**. A task under `production:` only is invisible in development. That was the local-dev surprise.

### 3.9 Multi-database in Rails 8

Production already had `primary` / `cache` / `queue` / `cable`. Solid Queue tables live on `queue`.

Development originally had one database. Turning on Solid Queue without a queue DB (or without loading those tables) fails in confusing ways.

`db:prepare` is the habit: it creates DBs and loads schemas. After a `database.yml` change, run it. Do not assume `db:migrate` on primary is enough.

### 3.10 Hotwire (Turbo + Stimulus) instead of a SPA

This app does not need React. Forms POST, Turbo follows the redirect, the page updates.

Stimulus is for **browser APIs Rails cannot do**:

- `notifications_controller.js` — Notification permission, `pushManager.subscribe`, VAPID key
- `json_import_controller.js` — read a file into the textarea

If you can do it with a form and a redirect, skip JavaScript. If you need the Push API, you cannot skip it. That boundary is the whole framework.

### 3.11 PWA + Web Push

Rails 8 already had a commented service worker. Web Push is:

1. Service worker registered
2. Permission granted (user gesture)
3. Subscription (`endpoint`, `p256dh`, `auth`) stored
4. Server sends with VAPID
5. Service worker `push` event shows the notification

HTTPS (or localhost) is required. That is a platform rule, not a Rails bug.

We used the `web-push` gem instead of `action_push_native` (needs Apple/Google apps) and instead of `action_push_web` (two competing gems). **Pick the smallest library that matches the increment.** Native gets a stub with the same `deliver(occurrence, payload)` shape.

### 3.12 Concerns

`DayPartTimes` is shared by `AppSetting` and `Patient` (four clocks + timezone). A concern is for **shared persistence behaviour**, not a junk drawer. If only one model needs it, keep it on the model.

### 3.13 Tests as a specification of CARE

Minitest was already in the generated app. We did not add RSpec for taste.

The valuable tests are the ones that lock CARE behaviour:

- `1-0-1` → morning + night
- `1/2-0-1` with dose 2 → 1 tablet morning, 2 night
- BID display `"Morning and noon"` ≠ default BID
- 5-day `bounds_duration` from `authored_on`
- Lapsed course + `start_mode: auto` starts today

If CARE changes the map, these tests should fail loudly. That is the point.

System tests (Capybara) prove the happy path a human cares about: paste JSON, see the medicine name. One is enough for v1.

### 3.14 Zeitwerk and `app/services/care/dosage_parser.rb`

File path maps to `Care::DosageParser`. No extra `care.rb` file. If you name it wrong, production eager load will fail even if development “worked.” `config.eager_load = true` in CI (when `CI` is set) is there for that.

---

## 4. Business logic worth internalising

### 4.1 Prescription language is not the same as a clock

`1-0-1` is a **pattern of parts of day**, not “two notifications 12 hours apart.” Indian practice maps those parts onto morning / noon / night. QID needs a fourth bucket (evening).

SOS is not “notify every hour until they take it.” It is “no clock; take if needed.” Scheduling SOS would be medically wrong.

STAT is one fire, soon. Q6H is an interval from a first clock, not M-A-N.

**Product rule:** parse intent, then assign clocks. Do not smash everything into `frequency: 2`.

### 4.2 The same FHIR code can mean different slots

`BID` in CARE is used for `1-0-1`, `1-1-0`, and `0-1-1`, distinguished by **display text**. If you only switch on `timing.code`, you will wake someone at night for a morning+noon order.

When a code is overloaded, look for a second discriminator (display, or the M-A-N `text` field). Prefer `text` when it is a valid M-A-N string — that is what the clinician typed.

### 4.3 Duration has a start, and it is not `created_date`

CARE’s window starts at `authored_on` (when the order was placed), unless `bounds_period` has an explicit start. `created_date` is “when the row was saved.” Using the wrong one shifts a 5-day course.

End is duration / range high / period end / open. Inactive status clamps to stop time.

Port this. Do not invent “today + 5 days” unless the user asked to restart the course.

### 4.4 Historical JSON vs a reminder app

The sample prescription was from March; we built this in August. Honouring the window exactly meant **zero doses today**.

That is a product fork:

- EMR: never rewrite history
- Reminder app: the user wants to take tablets **now**

`start_mode: auto` keeps the duration but shifts a fully lapsed course to today, and tells the user. `prescribed` keeps CARE’s dates. `today` always shifts.

Honesty in the UI matters more than a clever default. Silent rescheduling of an active course would be bad. Shifting an expired demo payload with a flash message is good.

### 4.5 Taken / skipped / missed / sent

A dose is not a boolean `notified`. People miss doses, skip them, take them late.

v1 statuses: `pending → sent → taken | skipped`, and `pending → missed` after two hours without action.

The two-hour miss is a **product guess**, not a clinical protocol. When a doctor or programme manager appears, this number should become a setting. Put magic numbers in one method (`mark_missed_if_overdue!`) so they are easy to change.

### 4.6 Defaults vs overrides

Three layers: app defaults → patient → this medicine’s morning slot.

Copy downward at create time. Editing the patient can optionally rewrite schedules. Editing one row does not change the whole household.

This is the same pattern as CSS (cascade) and CARE itself (instance defaults vs facility vs encounter). Users understand “change my morning time” vs “change only this antibiotic.”

### 4.7 Do not notify forever if nobody is listening

If there is no push subscription, we still mark the occurrence `sent` and record `skipped` / “no device.” Otherwise the minute job retries forever.

That is a tradeoff: Today’s UI moves on; a later increment might leave them `pending` until a device exists. Either is valid. **Retry without a terminal state is how you melt a worker.**

### 4.8 Channels are deliveries, not medicines

A medicine is not “a WhatsApp medicine.” A **schedule** has a preferred channel; an **occurrence** can be attempted on several channels over time (push, then call, then visit).

`NotificationDelivery` is the audit: what we tried, whether it failed, the payload. When someone asks “did the patient get the 9am dose?” you answer from occurrences + deliveries, not from application logs.

---

## 5. How decisions were actually made

A pattern you can reuse on CARE tickets:

### Step A — Restate the smallest shippable story

“Paste CARE JSON, see morning/noon/night times, get a browser notification.”

If a sentence needs “and native iOS and WhatsApp,” it is two stories.

### Step B — Find the existing language

Do not design a new frequency widget. CARE already has one. Align.

### Step C — Draw the objects that survive the roadmap

Schedule vs occurrence vs delivery. If those three are right, channels are plugins.

### Step D — Choose boring Rails

Generated Rails 8.1 app, Hotwire, PostgreSQL, Minitest, Solid Queue. No extra SPA, no Redis requirement for v1, no Devise until there is a second user.

New infrastructure must pay rent this week. Action Push Native did not (no apps, no keys).

### Step E — Make the demo work without lying

Expired sample JSON → `start_mode: auto`. Empty Today with a correct engine is a failed demo. Rewriting an active course without asking is a failed product. Distinguish those.

### Step F — When something “doesn’t work,” name the layer

| Symptom | Layer |
| --- | --- |
| Wrong slots for `1-0-1` | Parser (we zipped compact preset parts against `[1,0,1]` and dropped night) |
| Morning shows 2:30 PM | Timezone / `time` column awareness |
| Button works, clock does not | Job adapter + recurring.yml environment + worker |
| No banner in the browser | Permission, VAPID, HTTPS, service worker |

Debugging is classifying. If you treat every failure as “push is broken,” you will rewrite the wrong file.

### Step G — Write the decision down

`docs/design.md` exists so the next session does not re-litigate v1. Future you is a teammate with amnesia. Be kind to them.

---

## 6. Mistakes that are useful to remember

1. **Preset parts vs M-A-N slots.** `1-0-1` presets to `[morning, night]` but the string is three slots. Index 1 is `0` (noon), so night never got a schedule. Always expand by slot count, then drop zeros. Tests on `1-0-1` would have caught this before UI.

2. **Timezone-aware `time` columns.** Rails will helpfully convert clocks into UTC. Naive clocks must stay naive. Assert formatted `"09:00"` in tests.

3. **Recurring jobs are per-environment.** Shipping a production-only schedule means your own demo will not tick. If the feature is “notify at 9am,” development must tick too — or you will only ever test the button.

4. **`enabled` is a boolean, not an enum.** `schedules.enabled` is not a scope unless you define one. `where(enabled: true)` is honest. Do not assume Rails invented a scope because the column is named like one.

5. **Empty `{}` fails `validates :presence`.** In Rails, `{}` is blank. Do not presence-validate jsonb you default to `{}`.

6. **Stubbing gem modules.** `WebPush.stub` may not exist on a module. Inject a `client` in tests. Adapters should be replaceable anyway — that is the same seam native push will use.

---

## 7. Product-engineer habits this project rewards

**Talk in user outcomes, then in objects.** “Remind me at 9” → occurrence at 9 in my zone → then push. Not “we need FCM.”

**Increment is a skill, not a compromise.** v1 without native push is still a complete loop: import → calendar → notify. A half-built APNs integration is not a loop.

**Stubs are promises.** `Notifications::NativePush` returning `:skipped` is a contract. The next increment should fill it in, not invent `AndroidNotifier2`.

**Magic numbers need owners.** 9:00, 13:00, 18:00, 21:00, 2-hour miss, 14-day horizon, 30-day month (CARE’s `mo`). When a clinician disagrees, you know where to change them.

**UX copy is part of the domain.** “Start course today” vs “As prescribed” is a clinical choice. Do not hide it in code comments only.

**Your first user is you.** If automatic dispatch does not work on `bin/dev`, you will not dogfood it, and you will not find parser bugs. Dev/prod parity for the **core loop** is a product requirement.

**Read the system you extend.** CARE’s frontend helpers are the spec. Building a parallel frequency language would split the universe in two.

**Leave seams, not skeletons.** A `channel` enum and a `deliver` method are seams. An empty `RobotVisit` model with no caller is a skeleton. We did the first, not the second.

---

## 8. Rails 8.1 map for this repo

When you are lost, this is the map:

```text
HTTP          config/routes.rb → controllers
HTML          app/views + Tailwind + Turbo
Browser JS    Stimulus (push subscribe, file read)
Domain write  app/services/care/* (import, parse)
Domain time   app/services/reminders/* (occurrences, dispatch)
Notify        app/services/notifications/* (web now, native later)
Later         app/jobs/dispatch_due_reminders_job.rb
Clock         config/recurring.yml + Solid Queue + Puma plugin
Data          app/models/* + db/migrate
CARE lock     test/services/care/*
```

If you add SMS, you should add `Notifications::Sms`, a `NotificationDelivery` row, maybe a credential in encrypted credentials — not a new `Medication#sms_time`.

---

## 9. What to practise next (concrete)

1. **Add a second channel in a spike** (log “would SMS this occurrence” to the logger). If you have to change `Medication` columns, the domain is still wrong.
2. **Write one failing test before a parser change.** Example: `0-1-1` must not create a morning slot.
3. **Trace one request** with `tail -f log/development.log`: import POST → SQL inserts → later Solid Queue enqueue of `DispatchDueRemindersJob`.
4. **Explain `scheduled_at` vs `time_of_day` to someone else.** If you can, you understand the product.
5. **When you add auth,** hang `PushSubscription` and `Patient` off `User` without breaking schedules. That will tell you if v1 boundaries were right.

---

## 10. Closing

The CARE work you already know (FHIR, M-A-N, encounters) is the hard domain. Rails here is a delivery mechanism: persist a calendar, fire it on a clock, talk to a browser.

The upgrade from “I can write a Rails scaffold” to “I can ship a product” is mostly:

- finding the existing language (CARE helpers)
- modelling the thing that lasts (occurrence)
- keeping the first channel small (web push)
- making the loop run on your machine (Solid Queue in development)
- writing down why (this file, and `design.md`)

Next increment — native push, CARE API import, or accounts — should feel like filling in a box that already exists, not starting over.

The Android shell is a different stack. Concepts used there (AlarmManager, WebView, permissions), mapped to web, are in [`android-learnings-for-yaswanth.md`](android-learnings-for-yaswanth.md).
