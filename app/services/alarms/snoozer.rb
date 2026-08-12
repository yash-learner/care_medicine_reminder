module Alarms
  class Snoozer
    MIN_MINUTES = 1
    MAX_MINUTES = 120
    DEFAULT_MINUTES = Calendar::SNOOZE_MINUTES

    def initialize(occurrence)
      @occurrence = occurrence
    end

    def call(minutes: DEFAULT_MINUTES)
      raise ArgumentError, "This dose is already #{occurrence.status}." unless occurrence.pending? || occurrence.sent?

      delay = minutes.to_i
      delay = DEFAULT_MINUTES unless delay.between?(MIN_MINUTES, MAX_MINUTES)
      next_at = Time.current + delay.minutes

      5.times do
        begin
          occurrence.update!(
            status: "pending",
            scheduled_at: next_at,
            notified_at: nil,
            taken_at: nil
          )
          return occurrence
        rescue ActiveRecord::RecordNotUnique
          next_at += 1.minute
        end
      end

      raise ArgumentError, "Could not snooze this dose; another reminder already uses that time."
    end

    private

    attr_reader :occurrence
  end
end
