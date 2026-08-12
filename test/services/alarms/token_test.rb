require "test_helper"

class Alarms::TokenTest < ActiveSupport::TestCase
  setup do
    AppSetting.instance
    @patient = Patient.create!(name: "Ada")
    @prescription = @patient.prescriptions.create!(source_json: { "id" => "token-test" })
    @medication = @patient.medications.create!(prescription: @prescription, name: "Tablet")
    @schedule = @medication.reminder_schedules.create!(patient: @patient, day_part: "morning", time_of_day: "09:00")
    @occurrence = @medication.reminder_occurrences.create!(
      reminder_schedule: @schedule,
      patient: @patient,
      scheduled_at: 1.hour.from_now,
      status: "pending"
    )
  end

  test "round-trips a take token for the same occurrence" do
    token = Alarms::Token.generate(@occurrence, :take)

    assert Alarms::Token.verify!(token, occurrence_id: @occurrence.id, action: "take")
  end

  test "rejects a token for a different action" do
    token = Alarms::Token.generate(@occurrence, :take)

    error = assert_raises(Alarms::Token::InvalidToken) do
      Alarms::Token.verify!(token, occurrence_id: @occurrence.id, action: "skip")
    end
    assert_match "action", error.message
  end

  test "rejects a token for a different occurrence" do
    token = Alarms::Token.generate(@occurrence, :take)

    error = assert_raises(Alarms::Token::InvalidToken) do
      Alarms::Token.verify!(token, occurrence_id: @occurrence.id + 1, action: "take")
    end
    assert_match "dose", error.message
  end

  test "rejects a blank token" do
    assert_raises(Alarms::Token::InvalidToken) do
      Alarms::Token.verify!("", occurrence_id: @occurrence.id, action: "take")
    end
  end
end
