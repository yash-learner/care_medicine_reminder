require "test_helper"

class Reminders::OccurrenceGeneratorTest < ActiveSupport::TestCase
  setup do
    AppSetting.instance
    @patient = Patient.create!(name: "Ada", time_zone: "Asia/Kolkata")
    @prescription = @patient.prescriptions.create!(source_json: { "medications" => [] })
  end

  test "creates one morning occurrence per day inside the window" do
    medication = @patient.medications.create!(
      prescription: @prescription,
      name: "Tablet",
      frequency_text: "1-0-0",
      starts_on: Time.zone.parse("2026-08-12 08:00"),
      ends_on: Time.zone.parse("2026-08-17 08:00")
    )
    medication.reminder_schedules.create!(
      patient: @patient,
      day_part: "morning",
      time_of_day: "09:00",
      dose_amount: 1
    )

    created = Reminders::OccurrenceGenerator.new(medication).call
    times = created.map { |occurrence| occurrence.scheduled_at.in_time_zone("Asia/Kolkata").strftime("%F %H:%M") }

    assert_includes times, "2026-08-12 09:00"
    assert_includes times, "2026-08-16 09:00"
    assert_not_includes times, "2026-08-17 09:00"
  end
end
