class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  # Hotwire Native Android WebView is allowed even when it reports an older Chrome.
  allow_browser versions: :modern, unless: -> { Rails.env.test? || hotwire_native_app? }

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  helper_method :app_setting, :vapid_public_key

  private

  def app_setting
    @app_setting ||= AppSetting.instance
  end

  def vapid_public_key
    Vapid.public_key
  end
end
