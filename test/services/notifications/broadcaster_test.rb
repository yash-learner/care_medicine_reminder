require "test_helper"

class Notifications::BroadcasterTest < ActiveSupport::TestCase
  setup do
    AppSetting.instance
    @patient = Patient.create!(name: "Ada")
    @prescription = @patient.prescriptions.create!(source_json: { "id" => "test" })
    @medication = @patient.medications.create!(prescription: @prescription, name: "Tablet")
    @schedule = @medication.reminder_schedules.create!(patient: @patient, day_part: "morning", time_of_day: "09:00")
    @occurrence = @medication.reminder_occurrences.create!(
      reminder_schedule: @schedule,
      patient: @patient,
      scheduled_at: 1.minute.ago,
      status: "pending"
    )
  end

  test "marks due reminders sent even when no browser is registered" do
    Notifications::Broadcaster.new(@occurrence).deliver

    assert @occurrence.reload.sent?
    assert_equal "skipped", NotificationDelivery.last.status
  end

  test "sends web push when a subscription exists" do
    PushSubscription.create!(endpoint: "https://push.example/sub", p256dh: "p", auth: "a")
    fake = Class.new do
      def self.payload_send(**)
        true
      end
    end
    Notifications::WebPush.client = fake

    Notifications::Broadcaster.new(@occurrence).deliver

    assert @occurrence.reload.sent?
    assert_equal "sent", NotificationDelivery.last.status
  ensure
    Notifications::WebPush.client = nil
  end
end
