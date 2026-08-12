module Notifications
  class Broadcaster
    def initialize(occurrence)
      @occurrence = occurrence
    end

    def deliver
      payload = {
        title: occurrence.title,
        options: {
          body: occurrence.body,
          data: { path: Rails.application.routes.url_helpers.root_path }
        }
      }

      web = WebPush.deliver(occurrence, payload)
      native = NativePush.deliver(occurrence, payload)

      if web == :sent || native == :sent
        occurrence.update!(status: "sent", notified_at: Time.current) if occurrence.pending?
      elsif occurrence.pending?
        NotificationDelivery.create!(
          reminder_occurrence: occurrence,
          channel: "web_push",
          status: "skipped",
          payload: payload,
          error_message: "No push devices registered yet."
        )
        occurrence.update!(status: "sent", notified_at: Time.current)
      end
    end

    private

    attr_reader :occurrence
  end
end
