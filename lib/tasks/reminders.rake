namespace :reminders do
  desc "Dispatch due medicine reminders"
  task dispatch: :environment do
    DispatchDueRemindersJob.perform_now
  end
end
