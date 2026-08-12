module Android
  class AlarmsController < ApplicationController
    skip_before_action :verify_authenticity_token, only: %i[take skip snooze fired]

    def index
      @calendar = Alarms::Calendar.new.to_h
      respond_to do |format|
        format.html
        format.json { render json: @calendar }
      end
    end

    def take
      occurrence = load_occurrence(:take) or return
      unless occurrence.taken? || occurrence.skipped? || occurrence.missed?
        occurrence.update!(status: "taken", taken_at: Time.current)
      end
      record_delivery!(occurrence)
      render json: { ok: true, status: occurrence.status }
    end

    def skip
      occurrence = load_occurrence(:skip) or return
      unless occurrence.taken? || occurrence.skipped? || occurrence.missed?
        occurrence.update!(status: "skipped")
      end
      record_delivery!(occurrence)
      render json: { ok: true, status: occurrence.status }
    end

    def snooze
      occurrence = load_occurrence(:snooze) or return
      Alarms::Snoozer.new(occurrence).call(minutes: params[:minutes])
      render json: { ok: true, status: occurrence.status, scheduled_at: occurrence.scheduled_at.utc.iso8601 }
    rescue ArgumentError => error
      render json: { ok: false, error: error.message }, status: :unprocessable_entity
    end

    def fired
      occurrence = load_occurrence(:fired) or return
      record_delivery!(occurrence)
      occurrence.update!(notified_at: Time.current) if occurrence.notified_at.blank?
      render json: { ok: true, status: occurrence.status }
    end

    private

    def load_occurrence(action)
      Alarms::Token.verify!(params[:token], occurrence_id: params[:id], action: action)
      ReminderOccurrence.find(params[:id])
    rescue Alarms::Token::InvalidToken => error
      render json: { ok: false, error: error.message }, status: :unauthorized
      nil
    end

    def record_delivery!(occurrence)
      NotificationDelivery.create!(
        reminder_occurrence: occurrence,
        channel: "alarm",
        status: "sent",
        sent_at: Time.current,
        payload: { source: "android_alarm", action: action_name }
      )
    end
  end
end
