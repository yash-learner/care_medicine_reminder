class ReminderOccurrence < ApplicationRecord
  STATUSES = %w[pending sent taken skipped missed].freeze

  belongs_to :reminder_schedule
  belongs_to :medication
  belongs_to :patient
  has_many :notification_deliveries, dependent: :destroy

  enum :status, STATUSES.index_by(&:itself), validate: true, default: "pending"

  scope :due, -> { pending.where(scheduled_at: ..Time.current) }
  scope :upcoming, -> { pending.where(scheduled_at: Time.current..).order(:scheduled_at) }
  scope :for_day, ->(range) { where(scheduled_at: range) }
  scope :today_in, ->(zone) {
    now = Time.current.in_time_zone(zone)
    where(scheduled_at: now.beginning_of_day..now.end_of_day).order(:scheduled_at)
  }

  def title
    "Time to take #{medication.name}"
  end

  def body
    parts = []
    parts << "#{reminder_schedule.dose_label} #{medication.dose_unit}".strip if reminder_schedule.dose_amount.present?
    parts << reminder_schedule.label
    parts << medication.frequency_label
    parts.compact_blank.join(" · ")
  end

  def mark_missed_if_overdue!
    return unless pending?
    return if scheduled_at > 2.hours.ago

    missed!
  end
end
