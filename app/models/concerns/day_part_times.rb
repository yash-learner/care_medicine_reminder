module DayPartTimes
  extend ActiveSupport::Concern

  DAY_PARTS = %w[morning noon evening night].freeze
  DEFAULTS = {
    "morning" => "09:00",
    "noon" => "13:00",
    "evening" => "18:00",
    "night" => "21:00"
  }.freeze

  included do
    after_initialize :assign_default_day_part_times, if: :new_record?

    DAY_PARTS.each do |part|
      validates :"#{part}_at", presence: true
    end
  end

  def time_for(day_part)
    public_send("#{day_part}_at")
  end

  def clock_for(day_part)
    format_clock(time_for(day_part))
  end

  def assign_day_part_times_from(source)
    DAY_PARTS.each do |part|
      public_send("#{part}_at=", source.public_send("#{part}_at"))
    end
  end

  def format_clock(time)
    time&.strftime("%H:%M")
  end

  private

  def assign_default_day_part_times
    DAY_PARTS.each do |part|
      public_send("#{part}_at=", DEFAULTS[part]) if public_send("#{part}_at").blank?
    end
  end
end
