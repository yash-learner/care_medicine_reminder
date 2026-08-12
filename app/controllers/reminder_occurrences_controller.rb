class ReminderOccurrencesController < ApplicationController
  def update
    occurrence = ReminderOccurrence.find(params[:id])
    case params[:occurrence_action]
    when "taken"
      occurrence.update!(status: "taken", taken_at: Time.current)
    when "skipped"
      occurrence.update!(status: "skipped")
    when "snoozed"
      Alarms::Snoozer.new(occurrence).call
    when "pending"
      occurrence.update!(status: "pending", taken_at: nil, notified_at: nil)
    end
    redirect_back fallback_location: root_path, notice: "Marked #{occurrence.medication.name} as #{occurrence.status}."
  rescue ArgumentError => error
    redirect_back fallback_location: root_path, alert: error.message
  end

  def dispatch_due
    DispatchDueRemindersJob.perform_now
    redirect_back fallback_location: root_path, notice: "Checked due reminders and sent any pending push notifications."
  end
end
