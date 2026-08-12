module Reminders
  class Dispatcher
    def self.call
      new.call
    end

    def call
      ReminderOccurrence.due.find_each do |occurrence|
        Notifications::Broadcaster.new(occurrence).deliver
      end
      ReminderOccurrence.pending.find_each(&:mark_missed_if_overdue!)
    end
  end
end
