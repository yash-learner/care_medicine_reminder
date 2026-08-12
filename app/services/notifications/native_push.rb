module Notifications
  # Rails 8.1 Action Push Native (APNs + FCM) will plug in here once we add
  # native iOS/Android apps. This increment only delivers web push.
  class NativePush
    def self.deliver(_occurrence, _payload)
      :skipped
    end
  end
end
