module Alarms
  class Calendar
    LOOKBACK = 2.hours
    HORIZON = 7.days
    SNOOZE_MINUTES = 10

    def initialize(now: Time.current)
      @now = now
    end

    def to_h
      {
        generated_at: now.iso8601,
        snooze_minutes: SNOOZE_MINUTES,
        calendar_path: "/android/alarms.json",
        occurrences: occurrences.map { |occurrence| serialize(occurrence) }
      }
    end

    def occurrences
      ReminderOccurrence
        .where(status: %w[pending sent])
        .where(scheduled_at: (now - LOOKBACK)..(now + HORIZON))
        .includes(:medication, :reminder_schedule, :patient)
        .order(:scheduled_at)
    end

    private

    attr_reader :now

    def serialize(occurrence)
      {
        id: occurrence.id,
        scheduled_at: occurrence.scheduled_at.utc.iso8601,
        title: occurrence.title,
        body: occurrence.body,
        medication_name: occurrence.medication.name,
        patient_name: occurrence.patient.name,
        day_part: occurrence.reminder_schedule.day_part,
        take_path: action_path(occurrence, :take),
        skip_path: action_path(occurrence, :skip),
        snooze_path: action_path(occurrence, :snooze),
        fired_path: action_path(occurrence, :fired)
      }
    end

    def action_path(occurrence, action)
      "/android/alarms/#{occurrence.id}/#{action}?token=#{CGI.escape(Token.generate(occurrence, action))}"
    end
  end
end
