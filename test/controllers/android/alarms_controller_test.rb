require "test_helper"

class Android::AlarmsControllerTest < ActionDispatch::IntegrationTest
  setup do
    AppSetting.instance
    @patient = Patient.create!(name: "Ada")
    @prescription = @patient.prescriptions.create!(source_json: { "id" => "android-test" })
    @medication = @patient.medications.create!(prescription: @prescription, name: "Paracetamol")
    @schedule = @medication.reminder_schedules.create!(patient: @patient, day_part: "night", time_of_day: "21:00")
    @occurrence = @medication.reminder_occurrences.create!(
      reminder_schedule: @schedule,
      patient: @patient,
      scheduled_at: 45.minutes.from_now,
      status: "pending"
    )
  end

  test "json index lists upcoming doses" do
    get android_alarms_path(format: :json)

    assert_response :success
    body = JSON.parse(response.body)
    assert_equal 1, body["occurrences"].size
    assert_equal @occurrence.id, body["occurrences"].first["id"]
    assert_equal "Paracetamol", body["occurrences"].first["medication_name"]
  end

  test "html index is available in the browser" do
    get android_alarms_path

    assert_response :success
    assert_match "Android dose alarms", response.body
    assert_match "Paracetamol", response.body
  end

  test "take with a signed token marks the dose taken and records an alarm delivery" do
    token = Alarms::Token.generate(@occurrence, :take)

    post take_android_alarm_path(@occurrence), params: { token: token }

    assert_response :success
    assert @occurrence.reload.taken?
    assert_not_nil @occurrence.taken_at
    assert_equal "alarm", @occurrence.notification_deliveries.last.channel
    assert_equal({ "ok" => true, "status" => "taken" }, JSON.parse(response.body))
  end

  test "skip with a signed token marks the dose skipped" do
    token = Alarms::Token.generate(@occurrence, :skip)

    post skip_android_alarm_path(@occurrence), params: { token: token }

    assert_response :success
    assert @occurrence.reload.skipped?
  end

  test "snooze with a signed token postpones the dose" do
    token = Alarms::Token.generate(@occurrence, :snooze)

    freeze_time do
      post snooze_android_alarm_path(@occurrence), params: { token: token, minutes: 15 }

      assert_response :success
      @occurrence.reload
      assert @occurrence.pending?
      assert_in_delta 15.minutes.from_now.to_i, @occurrence.scheduled_at.to_i, 1
    end
  end

  test "fired records delivery without changing pending status" do
    token = Alarms::Token.generate(@occurrence, :fired)

    post fired_android_alarm_path(@occurrence), params: { token: token }

    assert_response :success
    assert @occurrence.reload.pending?
    assert_not_nil @occurrence.notified_at
    assert_equal "alarm", @occurrence.notification_deliveries.last.channel
  end

  test "rejects a missing token" do
    post take_android_alarm_path(@occurrence)

    assert_response :unauthorized
    assert @occurrence.reload.pending?
  end

  test "take is idempotent after the dose was already taken" do
    @occurrence.update!(status: "taken", taken_at: Time.current)
    token = Alarms::Token.generate(@occurrence, :take)

    post take_android_alarm_path(@occurrence), params: { token: token }

    assert_response :success
    assert_equal "taken", JSON.parse(response.body)["status"]
  end
end
