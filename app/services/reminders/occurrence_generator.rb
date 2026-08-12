module Reminders
  class OccurrenceGenerator
    HORIZON = 14.days

    def initialize(medication)
      @medication = medication
    end

    def call
      medication.reminder_occurrences.pending.delete_all
      return [] unless medication.schedulable?

      created = []
      medication.reminder_schedules.where(enabled: true).find_each do |schedule|
        timestamps_for(schedule).each do |timestamp|
          created << medication.reminder_occurrences.create!(
            reminder_schedule: schedule,
            patient: medication.patient,
            scheduled_at: timestamp,
            channel: schedule.channel,
            status: timestamp < Time.current ? "missed" : "pending"
          )
        rescue ActiveRecord::RecordNotUnique
          next
        end
      end
      created
    end

    private

    attr_reader :medication

    def timestamps_for(schedule)
      zone = medication.patient.zone
      start_at = (medication.starts_on || Time.current).in_time_zone(zone)
      finish_at = medication.ends_on&.in_time_zone(zone)
      finish_at ||= start_at + HORIZON
      clock = schedule.time_of_day || medication.patient.morning_at

      case schedule.day_part
      when "stat"
        [ [ start_at, Time.current ].max ]
      when "interval"
        interval_times(start_at, finish_at, clock, schedule.interval_hours.to_i, zone)
      when "weekly"
        step_days(start_at, finish_at, clock, 7, zone)
      when "monthly"
        step_days(start_at, finish_at, clock, 30, zone)
      when "alternate_day"
        step_days(start_at, finish_at, clock, 2, zone)
      else
        step_days(start_at, finish_at, clock, 1, zone)
      end
    end

    def step_days(start_at, finish_at, clock, step, zone)
      date = start_at.to_date
      last = finish_at.to_date
      times = []
      while date <= last
        timestamp = zone.local(date.year, date.month, date.day, clock.hour, clock.min, clock.sec)
        times << timestamp if timestamp >= start_at && timestamp < finish_at
        date += step
      end
      times
    end

    def interval_times(start_at, finish_at, clock, hours, zone)
      return [] unless hours.positive?

      cursor = zone.local(start_at.year, start_at.month, start_at.day, clock.hour, clock.min, clock.sec)
      cursor += hours.hours while cursor < start_at
      times = []
      while cursor < finish_at
        times << cursor
        cursor += hours.hours
      end
      times
    end
  end
end
