module Care
  # Port of care_fe MEDICATION_REQUEST_TIMING_OPTIONS + MAN_FREQUENCY_PRESETS.
  # See care_fe/src/types/emr/medicationRequest/medicationRequest.ts
  module Timing
    MAN_SLOT_RE = /\A\d+(?:\/\d+)?\z/
    MAN_FULL_RE = /\A\d+(?:\/\d+)?(?:-\d+(?:\/\d+)?){1,3}\z/

    PRESETS = {
      "1-0-1" => { label: "Twice a day", timing_key: "BID", parts: %w[morning night] },
      "1-1-1" => { label: "Thrice a day", timing_key: "TID", parts: %w[morning noon night] },
      "1-0-0" => { label: "Morning only", timing_key: "AM", parts: %w[morning] },
      "0-0-1" => { label: "Night only", timing_key: "PM", parts: %w[night] },
      "0-1-0" => { label: "Noon only", timing_key: "NOON", parts: %w[noon] },
      "1-1-0" => { label: "Morning & Noon", timing_key: "BID_MORNING_NOON", parts: %w[morning noon] },
      "0-1-1" => { label: "Noon & Night", timing_key: "BID_NOON_NIGHT", parts: %w[noon night] },
      "1-1-1-1" => { label: "Four times a day", timing_key: "QID", parts: %w[morning noon evening night] }
    }.freeze

    SLOT_PARTS_BY_COUNT = {
      2 => %w[morning night],
      3 => %w[morning noon night],
      4 => %w[morning noon evening night]
    }.freeze

    BID_DISPLAY_PARTS = {
      "two times a day" => %w[morning night],
      "morning and noon" => %w[morning noon],
      "noon and night" => %w[noon night]
    }.freeze

    CODE_PARTS = {
      "AM" => %w[morning],
      "NOON" => %w[noon],
      "PM" => %w[night],
      "BED" => %w[night],
      "HS" => %w[night],
      "BID" => %w[morning night],
      "TID" => %w[morning noon night],
      "QID" => %w[morning noon evening night],
      "QD" => %w[morning],
      "AC" => %w[morning noon night],
      "PC" => %w[morning noon night]
    }.freeze

    INTERVAL_HOURS = {
      "Q1H" => 1,
      "Q2H" => 2,
      "Q3H" => 3,
      "Q4H" => 4,
      "Q6H" => 6,
      "Q8H" => 8,
      "Q12H" => 12
    }.freeze

    module_function

    def man?(value)
      value.to_s.match?(MAN_FULL_RE)
    end

    def eval_slot(slot)
      return 0 if slot.blank?

      if slot.include?("/")
        numerator, denominator = slot.split("/", 2).map(&:to_d)
        return 0 if denominator.zero?

        numerator / denominator
      else
        slot.to_d
      end
    end

    def parts_for_man(man_string)
      preset = PRESETS[man_string]
      return preset[:parts] if preset

      slots = man_string.split("-")
      SLOT_PARTS_BY_COUNT[slots.length]
    end
  end
end
