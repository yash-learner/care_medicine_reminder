class PrescriptionsController < ApplicationController
  def index
    @prescriptions = Prescription.includes(:patient, :medications).order(created_at: :desc)
  end

  def show
    @prescription = Prescription.includes(medications: :reminder_schedules, patient: []).find(params[:id])
  end

  def new
  end

  def create
    result = Care::PrescriptionImporter.from_upload(
      json_text: params[:json_text],
      file: params[:json_file],
      start_mode: params[:start_mode].presence || :auto
    )
    notice = "Created reminders from the CARE prescription."
    notice = "#{notice} #{result.warnings.join(" ")}" if result.warnings.any?
    redirect_to result.prescription, notice: notice
  rescue ArgumentError => error
    flash.now[:alert] = error.message
    render :new, status: :unprocessable_entity
  end

  def destroy
    prescription = Prescription.find(params[:id])
    prescription.destroy!
    redirect_to prescriptions_path, notice: "Removed #{prescription.display_name}."
  end

  def restart
    prescription = Prescription.find(params[:id])
    duration = prescription.medications.filter_map { |medication|
      medication.ends_on && medication.starts_on && (medication.ends_on - medication.starts_on)
    }.max || 5.days
    now = Time.current
    prescription.medications.find_each do |medication|
      medication.update!(starts_on: now, ends_on: now + duration)
      Reminders::OccurrenceGenerator.new(medication).call
    end
    redirect_to prescription, notice: "Rescheduled this course to start today."
  end
end
