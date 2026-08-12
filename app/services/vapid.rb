module Vapid
  FILE = Rails.root.join("tmp/vapid.yml")

  module_function

  def keys
    data = load_or_generate
    {
      subject: ENV.fetch("VAPID_SUBJECT", "mailto:care-medicine-reminder@ohc.network"),
      public_key: data.fetch("public_key"),
      private_key: data.fetch("private_key")
    }
  end

  def public_key
    keys[:public_key]
  end

  def load_or_generate
    if ENV["VAPID_PUBLIC_KEY"].present? && ENV["VAPID_PRIVATE_KEY"].present?
      return { "public_key" => ENV["VAPID_PUBLIC_KEY"], "private_key" => ENV["VAPID_PRIVATE_KEY"] }
    end

    if FILE.exist?
      YAML.safe_load_file(FILE)
    else
      key = WebPush.generate_key
      data = { "public_key" => key.public_key, "private_key" => key.private_key }
      FILE.dirname.mkpath
      FILE.write(data.to_yaml) unless Rails.env.test?
      data
    end
  end
end
