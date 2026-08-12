require "test_helper"

class DispatchDueRemindersJobTest < ActiveSupport::TestCase
  test "development and production recurring schedules run this job every minute" do
    yaml = YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)

    %w[development production].each do |environment|
      task = yaml.fetch(environment).fetch("dispatch_due_reminders")
      assert_equal "DispatchDueRemindersJob", task.fetch("class"), environment
      assert_equal "every minute", task.fetch("schedule"), environment
    end
  end

  test "perform delivers due occurrences" do
    AppSetting.instance
    patient = Patient.create!(name: "Ada")
    prescription = patient.prescriptions.create!(source_json: { "id" => "test" })
    medication = patient.medications.create!(prescription: prescription, name: "Tablet")
    schedule = medication.reminder_schedules.create!(patient: patient, day_part: "morning", time_of_day: "09:00")
    occurrence = medication.reminder_occurrences.create!(
      reminder_schedule: schedule,
      patient: patient,
      scheduled_at: 1.minute.ago,
      status: "pending"
    )

    DispatchDueRemindersJob.perform_now

    assert occurrence.reload.sent?
  end
end
