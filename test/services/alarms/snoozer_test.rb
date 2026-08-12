require "test_helper"

class Alarms::SnoozerTest < ActiveSupport::TestCase
  setup do
    AppSetting.instance
    @patient = Patient.create!(name: "Ada")
    @prescription = @patient.prescriptions.create!(source_json: { "id" => "snooze-test" })
    @medication = @patient.medications.create!(prescription: @prescription, name: "Tablet")
    @schedule = @medication.reminder_schedules.create!(patient: @patient, day_part: "morning", time_of_day: "09:00")
    @occurrence = @medication.reminder_occurrences.create!(
      reminder_schedule: @schedule,
      patient: @patient,
      scheduled_at: 1.minute.ago,
      status: "sent",
      notified_at: 1.minute.ago
    )
  end

  test "moves a sent dose back to pending ten minutes from now" do
    freeze_time do
      Alarms::Snoozer.new(@occurrence).call

      @occurrence.reload
      assert @occurrence.pending?
      assert_in_delta 10.minutes.from_now.to_i, @occurrence.scheduled_at.to_i, 1
      assert_nil @occurrence.notified_at
    end
  end

  test "rejects snoozing a taken dose" do
    @occurrence.update!(status: "taken", taken_at: Time.current)

    error = assert_raises(ArgumentError) { Alarms::Snoozer.new(@occurrence).call }
    assert_match "taken", error.message
  end
end
