module Care
  # Mirrors care_fe getMedicationActiveWindow / convertToHours.
  class ActiveWindow
    HOURS = {
      "h" => 1,
      "d" => 24,
      "wk" => 24 * 7,
      "mo" => 24 * 30,
      "a" => 24 * 365
    }.freeze

    Window = Data.define(:start, :end)

    def initialize(medication_payload)
      @payload = medication_payload || {}
    end

    def call
      authored = parse_time(payload["authored_on"]) || Time.current
      instructions = Array(payload["dosage_instruction"])
      instructions = [ nil ] if instructions.empty?

      start_at = nil
      end_at = nil
      open_ended = false

      instructions.each do |instruction|
        bounds = timing_bounds(instruction&.dig("timing", "repeat") || {})
        instruction_start = if bounds&.fetch(:type, nil) == :period && bounds[:start]
          bounds[:start]
        else
          authored
        end
        start_at = [ start_at, instruction_start ].compact.min

        instruction_end = case bounds&.fetch(:type, nil)
        when :period then bounds[:end]
        when :duration then instruction_start + hours_for(bounds[:duration]).hours
        when :range then instruction_start + hours_for(bounds[:high]).hours
        end

        if instruction_end.nil?
          open_ended = true
        else
          end_at = [ end_at, instruction_end ].compact.max
        end
      end

      start_at ||= authored
      final_end = open_ended ? nil : end_at

      if Medication::INACTIVE_STATUSES.include?(payload["status"].to_s) && payload["modified_date"]
        stopped_at = parse_time(payload["modified_date"])
        final_end = [ final_end, stopped_at ].compact.min if stopped_at
      end

      Window.new(start: start_at, end: final_end)
    end

    private

    attr_reader :payload

    def timing_bounds(repeat)
      if repeat["bounds_range"]
        { type: :range, high: repeat.dig("bounds_range", "high") }
      elsif repeat["bounds_period"]
        {
          type: :period,
          start: parse_time(repeat.dig("bounds_period", "start")),
          end: parse_time(repeat.dig("bounds_period", "end"))
        }
      elsif repeat.dig("bounds_duration", "value").to_s != "" && repeat.dig("bounds_duration", "value").to_s != "0"
        { type: :duration, duration: repeat["bounds_duration"] }
      end
    end

    def hours_for(quantity)
      return 0 if quantity.blank?

      (quantity["value"].to_d * (HOURS[quantity["unit"].to_s] || 0)).to_f
    end

    def parse_time(value)
      return if value.blank?

      Time.iso8601(value.to_s)
    rescue ArgumentError
      Time.zone.parse(value.to_s)
    end
  end
end
