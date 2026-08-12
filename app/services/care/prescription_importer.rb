module Care
  class PrescriptionImporter
    Result = Data.define(:prescription, :created, :warnings)

    def initialize(raw, start_mode: :auto)
      @raw = raw
      @start_mode = start_mode.to_sym
      @warnings = []
    end

    def self.from_upload(json_text:, file: nil, start_mode: :auto)
      payload = json_text.to_s.strip
      payload = file.read if payload.blank? && file.present?
      raise ArgumentError, "Paste or upload a CARE medication request JSON file." if payload.blank?

      parsed = JSON.parse(payload)
      new(parsed, start_mode: start_mode).import
    rescue JSON::ParserError
      raise ArgumentError, "That file is not valid JSON."
    end

    def import
      payload = normalize_payload
      ApplicationRecord.transaction do
        patient = find_or_create_patient(payload)
        prescription = find_or_create_prescription(payload, patient)
        Array(payload["medications"]).each { |item| import_medication(item, prescription, patient) }
        Result.new(prescription: prescription.reload, created: true, warnings: @warnings)
      end
    end

    private

    attr_reader :raw, :start_mode

    def normalize_payload
      data = raw.is_a?(Array) ? { "medications" => raw } : raw.deep_dup
      unless data["medications"].is_a?(Array)
        if data["dosage_instruction"].present? || data["medication"].present?
          data["medications"] = [ data.except("encounter", "patient", "medications") ]
        else
          data["medications"] = []
        end
      end
      raise ArgumentError, "No medications found in this JSON." if data["medications"].blank?

      data
    end

    def find_or_create_patient(payload)
      info = payload.dig("encounter", "patient") || payload["patient"] || {}
      care_id = info["id"]
      defaults = AppSetting.instance
      patient = Patient.find_by(care_id: care_id) if care_id.present?
      patient ||= Patient.new(care_id: care_id)
      patient.assign_day_part_times_from(defaults) if patient.new_record?
      patient.assign_attributes(
        name: info["name"].presence || patient.name || "Unknown patient",
        phone_number: info["phone_number"].presence || patient.phone_number,
        gender: info["gender"].presence || patient.gender,
        date_of_birth: info["date_of_birth"].presence || patient.date_of_birth,
        time_zone: patient.time_zone.presence || defaults.time_zone
      )
      patient.save!
      patient
    end

    def find_or_create_prescription(payload, patient)
      care_id = payload["id"]
      prescription = Prescription.find_by(care_id: care_id) if care_id.present?
      prescription ||= patient.prescriptions.build(care_id: care_id)
      encounter = payload["encounter"] || {}
      facility = encounter["facility"] || {}
      prescribed = payload["prescribed_by"] || {}
      prescription.assign_attributes(
        patient: patient,
        care_encounter_id: encounter["id"],
        care_facility_id: facility["id"],
        care_facility_name: facility["name"],
        status: payload["status"],
        name: payload["name"],
        note: payload["note"],
        prescribed_by_name: [ prescribed["first_name"], prescribed["last_name"] ].compact_blank.join(" ").presence,
        authored_on: parse_time(payload["created_date"]) || parse_time(payload.dig("medications", 0, "authored_on")),
        source_json: payload
      )
      prescription.save!
      prescription
    end

    def import_medication(item, prescription, patient)
      care_id = item["id"]
      medication = prescription.medications.find_by(care_id: care_id) if care_id.present?
      medication ||= prescription.medications.build(care_id: care_id, patient: patient)

      instruction = Array(item["dosage_instruction"]).first || {}
      dose = instruction.dig("dose_and_rate", "dose_quantity") || {}
      window = Care::ActiveWindow.new(item).call
      starts_on, ends_on = shift_window(window)
      parsed = Care::DosageParser.new(instruction, dose_quantity: dose["value"].presence || 1).parse

      medication.assign_attributes(
        patient: patient,
        name: medication_name(item),
        code: item.dig("medication", "code"),
        code_system: item.dig("medication", "system"),
        status: item["status"],
        intent: item["intent"],
        category: item["category"],
        priority: item["priority"],
        do_not_perform: ActiveModel::Type::Boolean.new.cast(item["do_not_perform"]),
        as_needed: parsed.as_needed,
        frequency_text: parsed.frequency_text,
        timing_code: parsed.timing_code,
        timing_display: parsed.timing_display,
        dose_value: dose["value"],
        dose_unit: dose.dig("unit", "display") || dose.dig("unit", "code"),
        route: instruction.dig("route", "display"),
        method: instruction.dig("method", "display"),
        site: instruction.dig("site", "display"),
        note: item["note"],
        authored_on: parse_time(item["authored_on"]),
        starts_on: starts_on,
        ends_on: ends_on,
        source_json: item
      )
      medication.save!

      sync_schedules(medication, parsed)
      Reminders::OccurrenceGenerator.new(medication).call
    end

    def medication_name(item)
      item.dig("medication", "display").presence ||
        item.dig("requested_product", "name").presence ||
        "Unnamed medicine"
    end

    def shift_window(window)
      starts_on = window.start
      ends_on = window.end
      return [ starts_on, ends_on ] unless should_start_today?(window)

      duration = ends_on && starts_on ? ends_on - starts_on : 5.days
      now = Time.current
      @warnings << "Original course had already ended, so reminders were scheduled from today for the same duration."
      [ now, now + duration ]
    end

    def should_start_today?(window)
      return true if start_mode == :today
      return false if start_mode == :prescribed

      window.end.present? && window.end < Time.current
    end

    def sync_schedules(medication, parsed)
      keep_ids = []
      parsed.slots.each do |slot|
        schedule = medication.reminder_schedules.find_or_initialize_by(day_part: slot.day_part, slot_index: slot.slot_index)
        schedule.patient = medication.patient
        schedule.dose_amount = slot.dose_amount
        schedule.interval_hours = slot.interval_hours
        schedule.time_of_day = time_of_day_for(medication.patient, slot)
        schedule.enabled = medication.schedulable?
        schedule.channel = "push"
        schedule.save!
        keep_ids << schedule.id
      end
      medication.reminder_schedules.where.not(id: keep_ids).find_each(&:destroy!)
    end

    def time_of_day_for(patient, slot)
      if DayPartTimes::DAY_PARTS.include?(slot.day_part)
        patient.time_for(slot.day_part)
      else
        patient.morning_at
      end
    end

    def parse_time(value)
      return if value.blank?

      Time.iso8601(value.to_s)
    rescue ArgumentError
      Time.zone.parse(value.to_s)
    end
  end
end
