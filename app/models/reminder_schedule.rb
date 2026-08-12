class ReminderSchedule < ApplicationRecord
  DAY_PARTS = %w[morning noon evening night interval stat weekly monthly alternate_day].freeze
  CHANNELS = %w[push alarm call sms whatsapp visit].freeze

  belongs_to :medication
  belongs_to :patient
  has_many :reminder_occurrences, dependent: :destroy

  enum :day_part, DAY_PARTS.index_by(&:itself), validate: true
  enum :channel, CHANNELS.index_by(&:itself), validate: true, default: "push"

  validates :dose_amount, numericality: { greater_than: 0 }
  validates :time_of_day, presence: true, unless: :stat?

  def label
    day_part.humanize
  end

  def dose_label
    medication.format_dose(dose_amount)
  end

  def clock
    time_of_day&.strftime("%H:%M")
  end
end
