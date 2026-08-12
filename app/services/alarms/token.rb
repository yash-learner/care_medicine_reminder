module Alarms
  class Token
    PURPOSE = :android_alarm
    TTL = 14.days

    def self.generate(occurrence, action)
      Rails.application.message_verifier(PURPOSE).generate(
        { "occurrence_id" => occurrence.id, "action" => action.to_s },
        expires_in: TTL
      )
    end

    def self.verify!(token, occurrence_id:, action:)
      data = Rails.application.message_verifier(PURPOSE).verified(token)
      raise InvalidToken, "Missing or expired alarm token." if data.blank?
      raise InvalidToken, "Alarm token does not match this dose." unless data["occurrence_id"].to_i == occurrence_id.to_i
      raise InvalidToken, "Alarm token does not match this action." unless data["action"].to_s == action.to_s

      data
    end

    class InvalidToken < StandardError; end
  end
end
