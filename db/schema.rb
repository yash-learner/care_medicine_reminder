# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_08_12_190000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "app_settings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.time "evening_at", default: "2000-01-01 18:00:00", null: false
    t.time "morning_at", default: "2000-01-01 09:00:00", null: false
    t.time "night_at", default: "2000-01-01 21:00:00", null: false
    t.time "noon_at", default: "2000-01-01 13:00:00", null: false
    t.string "time_zone", default: "Asia/Kolkata", null: false
    t.datetime "updated_at", null: false
  end

  create_table "medications", force: :cascade do |t|
    t.boolean "as_needed", default: false, null: false
    t.datetime "authored_on"
    t.uuid "care_id"
    t.string "category"
    t.string "code"
    t.string "code_system"
    t.datetime "created_at", null: false
    t.boolean "do_not_perform", default: false, null: false
    t.string "dose_unit"
    t.decimal "dose_value", precision: 20, scale: 6
    t.datetime "ends_on"
    t.string "frequency_text"
    t.string "intent"
    t.string "method"
    t.string "name", null: false
    t.text "note"
    t.bigint "patient_id", null: false
    t.bigint "prescription_id", null: false
    t.string "priority"
    t.string "route"
    t.string "site"
    t.jsonb "source_json", default: {}, null: false
    t.datetime "starts_on"
    t.string "status"
    t.string "timing_code"
    t.string "timing_display"
    t.datetime "updated_at", null: false
    t.index ["care_id"], name: "index_medications_on_care_id", unique: true, where: "(care_id IS NOT NULL)"
    t.index ["patient_id"], name: "index_medications_on_patient_id"
    t.index ["prescription_id"], name: "index_medications_on_prescription_id"
  end

  create_table "notification_deliveries", force: :cascade do |t|
    t.string "channel", null: false
    t.datetime "created_at", null: false
    t.text "error_message"
    t.jsonb "payload", default: {}, null: false
    t.bigint "reminder_occurrence_id"
    t.datetime "sent_at"
    t.string "status", default: "queued", null: false
    t.datetime "updated_at", null: false
    t.index ["channel", "status"], name: "index_notification_deliveries_on_channel_and_status"
    t.index ["reminder_occurrence_id"], name: "index_notification_deliveries_on_reminder_occurrence_id"
  end

  create_table "patients", force: :cascade do |t|
    t.uuid "care_id"
    t.datetime "created_at", null: false
    t.date "date_of_birth"
    t.time "evening_at", default: "2000-01-01 18:00:00", null: false
    t.string "gender"
    t.time "morning_at", default: "2000-01-01 09:00:00", null: false
    t.string "name", null: false
    t.time "night_at", default: "2000-01-01 21:00:00", null: false
    t.time "noon_at", default: "2000-01-01 13:00:00", null: false
    t.string "phone_number"
    t.string "time_zone", default: "Asia/Kolkata", null: false
    t.datetime "updated_at", null: false
    t.index ["care_id"], name: "index_patients_on_care_id", unique: true, where: "(care_id IS NOT NULL)"
  end

  create_table "prescriptions", force: :cascade do |t|
    t.datetime "authored_on"
    t.uuid "care_encounter_id"
    t.uuid "care_facility_id"
    t.string "care_facility_name"
    t.uuid "care_id"
    t.datetime "created_at", null: false
    t.string "name"
    t.text "note"
    t.bigint "patient_id", null: false
    t.string "prescribed_by_name"
    t.jsonb "source_json", default: {}, null: false
    t.string "status"
    t.datetime "updated_at", null: false
    t.index ["care_id"], name: "index_prescriptions_on_care_id", unique: true, where: "(care_id IS NOT NULL)"
    t.index ["patient_id"], name: "index_prescriptions_on_patient_id"
  end

  create_table "push_subscriptions", force: :cascade do |t|
    t.string "auth", null: false
    t.datetime "created_at", null: false
    t.text "endpoint", null: false
    t.string "p256dh", null: false
    t.bigint "patient_id"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true
    t.index ["patient_id"], name: "index_push_subscriptions_on_patient_id"
  end

  create_table "reminder_occurrences", force: :cascade do |t|
    t.string "channel", default: "push", null: false
    t.datetime "created_at", null: false
    t.bigint "medication_id", null: false
    t.datetime "notified_at"
    t.bigint "patient_id", null: false
    t.bigint "reminder_schedule_id", null: false
    t.datetime "scheduled_at", null: false
    t.string "status", default: "pending", null: false
    t.datetime "taken_at"
    t.datetime "updated_at", null: false
    t.index ["medication_id"], name: "index_reminder_occurrences_on_medication_id"
    t.index ["patient_id"], name: "index_reminder_occurrences_on_patient_id"
    t.index ["reminder_schedule_id", "scheduled_at"], name: "idx_occurrences_on_schedule_time", unique: true
    t.index ["reminder_schedule_id"], name: "index_reminder_occurrences_on_reminder_schedule_id"
    t.index ["status", "scheduled_at"], name: "index_reminder_occurrences_on_status_and_scheduled_at"
  end

  create_table "reminder_schedules", force: :cascade do |t|
    t.string "channel", default: "push", null: false
    t.datetime "created_at", null: false
    t.string "day_part", null: false
    t.decimal "dose_amount", precision: 20, scale: 6, default: "1.0", null: false
    t.boolean "enabled", default: true, null: false
    t.integer "interval_hours"
    t.bigint "medication_id", null: false
    t.bigint "patient_id", null: false
    t.integer "slot_index", default: 0, null: false
    t.time "time_of_day"
    t.datetime "updated_at", null: false
    t.index ["medication_id", "day_part", "slot_index"], name: "idx_schedules_on_med_part_slot", unique: true
    t.index ["medication_id"], name: "index_reminder_schedules_on_medication_id"
    t.index ["patient_id"], name: "index_reminder_schedules_on_patient_id"
  end

  add_foreign_key "medications", "patients"
  add_foreign_key "medications", "prescriptions"
  add_foreign_key "notification_deliveries", "reminder_occurrences"
  add_foreign_key "prescriptions", "patients"
  add_foreign_key "push_subscriptions", "patients"
  add_foreign_key "reminder_occurrences", "medications"
  add_foreign_key "reminder_occurrences", "patients"
  add_foreign_key "reminder_occurrences", "reminder_schedules"
  add_foreign_key "reminder_schedules", "medications"
  add_foreign_key "reminder_schedules", "patients"
end
