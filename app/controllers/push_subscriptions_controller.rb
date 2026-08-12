class PushSubscriptionsController < ApplicationController
  def create
    subscription = PushSubscription.find_or_initialize_by(endpoint: subscription_params[:endpoint])
    subscription.assign_attributes(subscription_params)
    subscription.user_agent = request.user_agent
    subscription.save!
    render json: { ok: true }, status: :created
  end

  def destroy
    PushSubscription.find(params[:id]).destroy!
    redirect_back fallback_location: settings_path, notice: "Removed this browser from push notifications."
  end

  private

  def subscription_params
    params.require(:push_subscription).permit(:endpoint, :p256dh, :auth)
  end
end
