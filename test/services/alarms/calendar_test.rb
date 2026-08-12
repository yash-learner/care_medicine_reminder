require "test_helper"

class Alarms::CalendarTest < ActiveSupport::TestCase
  setup do
    AppSetting.instance
    @patient = Patient.create!(name: "Ada")
    @prescription = @patient.prescriptions.create!(source_json: { "id" => "calendar-test" })
    @medication = @patient.medications.create!(prescription: @prescription, name: "Metformin")
    @schedule = @medication.reminder_schedules.create!(patient: @patient, day_part: "morning", time_of_day: "09:00")
  end

  test "includes pending doses in the lookback-to-horizon window with signed action paths" do
    due = create_occurrence(30.minutes.ago, "pending")
    upcoming = create_occurrence(2.hours.from_now, "pending")
    create_occurrence(8.days.from_now, "pending")
    create_occurrence(3.hours.ago, "pending")
    create_occurrence(1.hour.from_now, "taken")

    payload = Alarms::Calendar.new.to_h
    ids = payload[:occurrences].map { |item| item[:id] }

    assert_includes ids, due.id
    assert_includes ids, upcoming.id
    assert_equal 2, ids.size
    assert_equal 10, payload[:snooze_minutes]

    item = payload[:occurrences].find { |entry| entry[:id] == upcoming.id }
    assert_equal "Time to take Metformin", item[:title]
    assert_match %r{\A/android/alarms/#{upcoming.id}/take\?token=}, item[:take_path]
    assert_match %r{/skip\?token=}, item[:skip_path]
    assert_match %r{/snooze\?token=}, item[:snooze_path]
    assert_match %r{/fired\?token=}, item[:fired_path]
    assert Time.iso8601(item[:scheduled_at])
  end

  test "includes recently sent doses so the phone can still ring after web push" do
    sent = create_occurrence(5.minutes.ago, "sent")

    ids = Alarms::Calendar.new.to_h[:occurrences].map { |item| item[:id] }
    assert_includes ids, sent.id
  end

  private

  def create_occurrence(at, status)
    @medication.reminder_occurrences.create!(
      reminder_schedule: @schedule,
      patient: @patient,
      scheduled_at: at,
      status: status
    )
  end
end
