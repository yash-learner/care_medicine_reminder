class PatientsController < ApplicationController
  def show
    @patient = Patient.includes(prescriptions: { medications: :reminder_schedules }).find(params[:id])
  end

  def update
    @patient = Patient.find(params[:id])
    if @patient.update(patient_params)
      apply_times_to_schedules(@patient) if apply_times?
      redirect_to @patient, notice: "Updated reminder times."
    else
      render :show, status: :unprocessable_entity
    end
  end

  private

  def patient_params
    params.require(:patient).permit(:name, :phone_number, :time_zone, :morning_at, :noon_at, :evening_at, :night_at)
  end

  def apply_times?
    ActiveModel::Type::Boolean.new.cast(params[:apply_to_schedules])
  end

  def apply_times_to_schedules(patient)
    DayPartTimes::DAY_PARTS.each do |part|
      patient.reminder_schedules.where(day_part: part).update_all(time_of_day: patient.time_for(part))
    end
    patient.medications.find_each { |medication| Reminders::OccurrenceGenerator.new(medication).call }
  end
end
