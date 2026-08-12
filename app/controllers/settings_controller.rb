class SettingsController < ApplicationController
  def show
    @setting = app_setting
    @subscriptions = PushSubscription.order(created_at: :desc)
  end

  def update
    @setting = app_setting
    if @setting.update(setting_params)
      redirect_to settings_path, notice: "Saved default reminder times."
    else
      @subscriptions = PushSubscription.order(created_at: :desc)
      render :show, status: :unprocessable_entity
    end
  end

  def test_notification
    payload = {
      title: "CARE medicine reminder",
      options: {
        body: "Push notifications are working. We will use this for dose reminders.",
        data: { path: root_path }
      }
    }

    if PushSubscription.exists?
      PushSubscription.find_each do |subscription|
        WebPush.payload_send(
          message: payload.to_json,
          endpoint: subscription.endpoint,
          p256dh: subscription.p256dh,
          auth: subscription.auth,
          vapid: Vapid.keys
        )
      end
      redirect_to settings_path, notice: "Sent a test notification to this browser."
    else
      redirect_to settings_path, alert: "Enable notifications in this browser first."
    end
  rescue StandardError => error
    redirect_to settings_path, alert: "Could not send a test notification: #{error.message}"
  end

  private

  def setting_params
    params.require(:app_setting).permit(:time_zone, :morning_at, :noon_at, :evening_at, :night_at)
  end
end
