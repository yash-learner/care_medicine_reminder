class Medication < ApplicationRecord
  INACTIVE_STATUSES = %w[ended completed cancelled entered_in_error stopped].freeze

  belongs_to :prescription
  belongs_to :patient
  has_many :reminder_schedules, dependent: :destroy
  has_many :reminder_occurrences, dependent: :destroy

  validates :name, presence: true

  def inactive?
    INACTIVE_STATUSES.include?(status.to_s)
  end

  def schedulable?
    !do_not_perform? && !inactive? && !as_needed?
  end

  def dose_label
    return if dose_value.blank?

    [ format_dose(dose_value), dose_unit ].compact_blank.join(" ")
  end

  def frequency_label
    frequency_text.presence || timing_display.presence || timing_code
  end

  def format_dose(value)
    number = value.to_d
    number == number.to_i ? number.to_i.to_s : number.to_s("F")
  end
end
