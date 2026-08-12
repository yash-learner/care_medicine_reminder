class DispatchDueRemindersJob < ApplicationJob
  queue_as :default

  def perform
    Reminders::Dispatcher.call
  end
end
