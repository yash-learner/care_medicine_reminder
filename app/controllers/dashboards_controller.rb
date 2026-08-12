class DashboardsController < ApplicationController
  def show
    zone = app_setting.time_zone
    @today = ReminderOccurrence.today_in(zone).includes(:medication, :reminder_schedule, :patient)
    @upcoming = ReminderOccurrence.upcoming.includes(:medication, :reminder_schedule).limit(10)
    @prescriptions = Prescription.includes(:patient, :medications).order(created_at: :desc).limit(8)
    @push_enabled = PushSubscription.exists?
  end
end
