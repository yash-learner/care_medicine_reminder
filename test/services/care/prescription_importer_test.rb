require "test_helper"

class Care::PrescriptionImporterTest < ActiveSupport::TestCase
  setup do
    AppSetting.instance
  end

  test "creates patient medications and day-part schedules from CARE prescription JSON" do
    result = Care::PrescriptionImporter.new(sample_payload, start_mode: :today).import
    prescription = result.prescription

    assert_equal "Test Patient", prescription.patient.name
    assert_equal "851c4111-c4b3-4bc6-b615-7760b33dba11", prescription.patient.care_id.to_s
    assert_equal 4, prescription.medications.count

    morning = prescription.medications.find_by(name: "Xylometazoline hydrochloride 1 mg/mL nasal spray")
    assert_equal "1-0-0", morning.frequency_text
    assert_equal [ "morning" ], morning.reminder_schedules.map(&:day_part)
    assert_equal "09:00", morning.reminder_schedules.first.time_of_day.strftime("%H:%M")
    assert morning.reminder_occurrences.any?

    tid = prescription.medications.find_by(name: "Paracetamol 500 mg oral tablet")
    assert_equal %w[morning noon night], tid.reminder_schedules.order(:slot_index).map(&:day_part)

    bid = prescription.medications.find_by(name: "Amoxicillin 500 mg oral capsule")
    assert_equal %w[morning night], bid.reminder_schedules.order(:slot_index).map(&:day_part)

    sos = prescription.medications.find_by(as_needed: true)
    assert_equal "Paracetamol", sos.name
    assert_empty sos.reminder_schedules
  end

  test "auto-starts a lapsed CARE course from today" do
    result = Care::PrescriptionImporter.new(sample_payload, start_mode: :auto).import
    medication = result.prescription.medications.find_by(frequency_text: "1-0-0")

    assert medication.starts_on >= Time.current - 1.minute
    assert_not_empty result.warnings
  end

  test "is idempotent for the same CARE prescription id" do
    Care::PrescriptionImporter.new(sample_payload, start_mode: :today).import
    Care::PrescriptionImporter.new(sample_payload, start_mode: :today).import

    assert_equal 1, Prescription.count
    assert_equal 4, Medication.count
  end

  test "rejects empty JSON" do
    error = assert_raises(ArgumentError) do
      Care::PrescriptionImporter.from_upload(json_text: "{}")
    end
    assert_match(/medications/i, error.message)
  end

  private

  def sample_payload
    JSON.parse(file_fixture("care_prescription.json").read)
  end
end
