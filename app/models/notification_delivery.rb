class NotificationDelivery < ApplicationRecord
  CHANNELS = %w[web_push native_ios native_android alarm call sms whatsapp visit].freeze
  STATUSES = %w[queued sent skipped failed].freeze

  belongs_to :reminder_occurrence, optional: true

  enum :channel, CHANNELS.index_by(&:itself), validate: true
  enum :status, STATUSES.index_by(&:itself), validate: true, default: "queued"
end
