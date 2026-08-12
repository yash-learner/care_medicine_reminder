class CreateMedicineReminderSchema < ActiveRecord::Migration[8.1]
  def change
    create_table :app_settings do |t|
      t.time :morning_at, null: false, default: "09:00"
      t.time :noon_at, null: false, default: "13:00"
      t.time :evening_at, null: false, default: "18:00"
      t.time :night_at, null: false, default: "21:00"
      t.string :time_zone, null: false, default: "Asia/Kolkata"
      t.timestamps
    end

    create_table :patients do |t|
      t.uuid :care_id
      t.string :name, null: false
      t.string :phone_number
      t.string :gender
      t.date :date_of_birth
      t.string :time_zone, null: false, default: "Asia/Kolkata"
      t.time :morning_at, null: false, default: "09:00"
      t.time :noon_at, null: false, default: "13:00"
      t.time :evening_at, null: false, default: "18:00"
      t.time :night_at, null: false, default: "21:00"
      t.timestamps
    end
    add_index :patients, :care_id, unique: true, where: "care_id IS NOT NULL"

    create_table :prescriptions do |t|
      t.references :patient, null: false, foreign_key: true
      t.uuid :care_id
      t.uuid :care_encounter_id
      t.uuid :care_facility_id
      t.string :care_facility_name
      t.string :status
      t.string :name
      t.text :note
      t.string :prescribed_by_name
      t.datetime :authored_on
      t.jsonb :source_json, null: false, default: {}
      t.timestamps
    end
    add_index :prescriptions, :care_id, unique: true, where: "care_id IS NOT NULL"

    create_table :medications do |t|
      t.references :prescription, null: false, foreign_key: true
      t.references :patient, null: false, foreign_key: true
      t.uuid :care_id
      t.string :name, null: false
      t.string :code
      t.string :code_system
      t.string :status
      t.string :intent
      t.string :category
      t.string :priority
      t.boolean :do_not_perform, null: false, default: false
      t.boolean :as_needed, null: false, default: false
      t.string :frequency_text
      t.string :timing_code
      t.string :timing_display
      t.decimal :dose_value, precision: 20, scale: 6
      t.string :dose_unit
      t.string :route
      t.string :method
      t.string :site
      t.text :note
      t.datetime :authored_on
      t.datetime :starts_on
      t.datetime :ends_on
      t.jsonb :source_json, null: false, default: {}
      t.timestamps
    end
    add_index :medications, :care_id, unique: true, where: "care_id IS NOT NULL"

    create_table :reminder_schedules do |t|
      t.references :medication, null: false, foreign_key: true
      t.references :patient, null: false, foreign_key: true
      t.string :day_part, null: false
      t.integer :slot_index, null: false, default: 0
      t.decimal :dose_amount, precision: 20, scale: 6, null: false, default: 1
      t.time :time_of_day
      t.integer :interval_hours
      t.boolean :enabled, null: false, default: true
      t.string :channel, null: false, default: "push"
      t.timestamps
    end
    add_index :reminder_schedules, [ :medication_id, :day_part, :slot_index ], unique: true, name: "idx_schedules_on_med_part_slot"

    create_table :reminder_occurrences do |t|
      t.references :reminder_schedule, null: false, foreign_key: true
      t.references :medication, null: false, foreign_key: true
      t.references :patient, null: false, foreign_key: true
      t.datetime :scheduled_at, null: false
      t.string :status, null: false, default: "pending"
      t.datetime :notified_at
      t.datetime :taken_at
      t.string :channel, null: false, default: "push"
      t.timestamps
    end
    add_index :reminder_occurrences, [ :reminder_schedule_id, :scheduled_at ], unique: true, name: "idx_occurrences_on_schedule_time"
    add_index :reminder_occurrences, [ :status, :scheduled_at ]

    create_table :push_subscriptions do |t|
      t.references :patient, foreign_key: true
      t.text :endpoint, null: false
      t.string :p256dh, null: false
      t.string :auth, null: false
      t.string :user_agent
      t.timestamps
    end
    add_index :push_subscriptions, :endpoint, unique: true

    create_table :notification_deliveries do |t|
      t.references :reminder_occurrence, foreign_key: true
      t.string :channel, null: false
      t.string :status, null: false, default: "queued"
      t.text :error_message
      t.datetime :sent_at
      t.jsonb :payload, null: false, default: {}
      t.timestamps
    end
    add_index :notification_deliveries, [ :channel, :status ]
  end
end
