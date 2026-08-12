module Notifications
  class WebPush
    class << self
      attr_writer :client

      def client
        @client ||= ::WebPush
      end
    end

    def self.deliver(occurrence, payload)
      subscriptions = PushSubscription.all
      return :skipped if subscriptions.empty?

      sent = false
      subscriptions.find_each do |subscription|
        delivery = NotificationDelivery.create!(
          reminder_occurrence: occurrence,
          channel: "web_push",
          status: "queued",
          payload: payload
        )
        client.payload_send(
          message: payload.to_json,
          endpoint: subscription.endpoint,
          p256dh: subscription.p256dh,
          auth: subscription.auth,
          vapid: Vapid.keys
        )
        delivery.update!(status: "sent", sent_at: Time.current)
        sent = true
      rescue ::WebPush::ExpiredSubscription, ::WebPush::InvalidSubscription
        delivery.update!(status: "failed", error_message: "Subscription expired")
        subscription.destroy!
      rescue StandardError => error
        delivery.update!(status: "failed", error_message: error.message)
      end
      sent ? :sent : :failed
    end
  end
end
