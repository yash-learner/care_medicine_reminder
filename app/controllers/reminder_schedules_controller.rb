class ReminderSchedulesController < ApplicationController
  def update
    schedule = ReminderSchedule.find(params[:id])
    if schedule.update(schedule_params)
      Reminders::OccurrenceGenerator.new(schedule.medication).call
      redirect_back fallback_location: schedule.medication.prescription, notice: "Updated #{schedule.label} time."
    else
      redirect_back fallback_location: schedule.medication.prescription, alert: schedule.errors.full_messages.to_sentence
    end
  end

  private

  def schedule_params
    params.require(:reminder_schedule).permit(:time_of_day, :enabled)
  end
end
