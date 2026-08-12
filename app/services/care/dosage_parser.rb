module Care
  class DosageParser
    Slot = Data.define(:kind, :day_part, :slot_index, :dose_amount, :interval_hours, :label)

    Result = Data.define(
      :as_needed,
      :frequency_text,
      :timing_code,
      :timing_display,
      :label,
      :slots
    )

    def initialize(instruction, dose_quantity: 1)
      @instruction = instruction || {}
      @dose_quantity = dose_quantity.to_d
      @dose_quantity = 1.to_d if @dose_quantity <= 0
    end

    def parse
      return prn_result if as_needed?

      text = instruction["text"].to_s.strip
      code = timing_code
      display = timing_display

      if text.upcase == "SOS"
        return prn_result
      end

      if text.upcase == "STAT" || code == "STAT"
        return result_for(kind: "stat", parts: %w[stat], text: text.presence || "STAT", code: "STAT", display: display.presence || "Immediately")
      end

      if Care::Timing.man?(text)
        return parse_man(text, code:, display:)
      end

      if (hours = Care::Timing::INTERVAL_HOURS[code])
        return interval_result(hours, text:, code:, display:)
      end

      case code
      when "WK"
        return special_result("weekly", text:, code:, display: display.presence || "Weekly")
      when "MO"
        return special_result("monthly", text:, code:, display: display.presence || "Monthly")
      when "QOD"
        return special_result("alternate_day", text:, code:, display: display.presence || "Alternate days")
      end

      parts = parts_from_code(code, display)
      if parts.present?
        return result_for(kind: "daily", parts:, text: text.presence, code:, display:)
      end

      if (parts = parts_from_frequency)
        inferred = text.presence || "#{parts.size}x daily"
        return result_for(kind: "daily", parts:, text: inferred, code:, display:)
      end

      Result.new(
        as_needed: false,
        frequency_text: text.presence,
        timing_code: code,
        timing_display: display,
        label: display.presence || text.presence || "Unscheduled",
        slots: []
      )
    end

    private

    attr_reader :instruction, :dose_quantity

    def as_needed?
      ActiveModel::Type::Boolean.new.cast(instruction["as_needed_boolean"])
    end

    def timing
      instruction["timing"] || {}
    end

    def timing_code
      timing.dig("code", "code").presence
    end

    def timing_display
      timing.dig("code", "display").presence
    end

    def repeat
      timing["repeat"] || {}
    end

    def prn_result
      Result.new(
        as_needed: true,
        frequency_text: "SOS",
        timing_code: nil,
        timing_display: nil,
        label: "SOS (as needed)",
        slots: []
      )
    end

    def parse_man(text, code:, display:)
      preset = Care::Timing::PRESETS[text]
      slots_values = text.split("-").map { |slot| Care::Timing.eval_slot(slot) }
      parts = Care::Timing::SLOT_PARTS_BY_COUNT[slots_values.length] || []
      built = []

      parts.each_with_index do |part, index|
        amount = slots_values[index].to_d
        next unless amount.positive?

        built << Slot.new(
          kind: "daily",
          day_part: part,
          slot_index: index,
          dose_amount: amount * dose_quantity,
          interval_hours: nil,
          label: part.humanize
        )
      end

      Result.new(
        as_needed: false,
        frequency_text: text,
        timing_code: code.presence || preset&.dig(:timing_key),
        timing_display: display.presence || preset&.dig(:label),
        label: preset ? "#{text} (#{preset[:label]})" : text,
        slots: built
      )
    end

    def result_for(kind:, parts:, text:, code:, display:)
      slots = parts.each_with_index.map do |part, index|
        Slot.new(
          kind: kind,
          day_part: part,
          slot_index: index,
          dose_amount: dose_quantity,
          interval_hours: nil,
          label: part.humanize
        )
      end

      Result.new(
        as_needed: false,
        frequency_text: text,
        timing_code: code,
        timing_display: display,
        label: display.presence || text.presence || parts.map(&:humanize).join(", "),
        slots: slots
      )
    end

    def interval_result(hours, text:, code:, display:)
      Result.new(
        as_needed: false,
        frequency_text: text.presence || code,
        timing_code: code,
        timing_display: display,
        label: display.presence || "Every #{hours} #{"hour".pluralize(hours)}",
        slots: [
          Slot.new(
            kind: "interval",
            day_part: "interval",
            slot_index: 0,
            dose_amount: dose_quantity,
            interval_hours: hours,
            label: "Every #{hours}h"
          )
        ]
      )
    end

    def special_result(kind, text:, code:, display:)
      Result.new(
        as_needed: false,
        frequency_text: text.presence || code,
        timing_code: code,
        timing_display: display,
        label: display,
        slots: [
          Slot.new(
            kind: kind,
            day_part: kind,
            slot_index: 0,
            dose_amount: dose_quantity,
            interval_hours: nil,
            label: display
          )
        ]
      )
    end

    def parts_from_code(code, display)
      if code == "BID"
        mapped = Care::Timing::BID_DISPLAY_PARTS[display.to_s.downcase]
        return mapped if mapped
      end

      Care::Timing::CODE_PARTS[code]
    end

    def parts_from_frequency
      return unless repeat["period_unit"].to_s == "d"
      return unless repeat["period"].to_d == 1

      case repeat["frequency"].to_i
      when 1 then %w[morning]
      when 2 then %w[morning night]
      when 3 then %w[morning noon night]
      when 4 then %w[morning noon evening night]
      end
    end
  end
end
