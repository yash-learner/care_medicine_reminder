require "test_helper"

class Care::DosageParserTest < ActiveSupport::TestCase
  test "maps 1-0-0 morning only from CARE AM example" do
    result = parse({ "text" => "1-0-0", "as_needed_boolean" => false, "timing" => { "code" => { "code" => "AM", "display" => "Every morning" } } })

    assert_not result.as_needed
    assert_equal [ "morning" ], result.slots.map(&:day_part)
    assert_equal 1, result.slots.first.dose_amount
  end

  test "maps 1-1-1 to morning noon night" do
    result = parse({ "text" => "1-1-1", "as_needed_boolean" => false })

    assert_equal %w[morning noon night], result.slots.map(&:day_part)
  end

  test "maps 1-0-1 to morning and night" do
    result = parse({ "text" => "1-0-1", "as_needed_boolean" => false })

    assert_equal %w[morning night], result.slots.map(&:day_part)
  end

  test "maps 1-1-1-1 to four day parts" do
    result = parse({ "text" => "1-1-1-1", "as_needed_boolean" => false })

    assert_equal %w[morning noon evening night], result.slots.map(&:day_part)
  end

  test "applies fractional M-A-N slot values to the dose quantity" do
    result = parse({ "text" => "1/2-0-1", "as_needed_boolean" => false }, dose_quantity: 2)

    assert_equal %w[morning night], result.slots.map(&:day_part)
    assert_equal 1, result.slots.first.dose_amount
    assert_equal 2, result.slots.last.dose_amount
  end

  test "treats SOS and as_needed as PRN with no slots" do
    sos = parse({ "text" => "SOS", "as_needed_boolean" => false })
    prn = parse({ "as_needed_boolean" => true })

    assert sos.as_needed
    assert_empty sos.slots
    assert prn.as_needed
    assert_empty prn.slots
  end

  test "maps BID display variants" do
    morning_noon = parse({
      "as_needed_boolean" => false,
      "timing" => { "code" => { "code" => "BID", "display" => "Morning and noon" } }
    })
    noon_night = parse({
      "as_needed_boolean" => false,
      "timing" => { "code" => { "code" => "BID", "display" => "Noon and night" } }
    })

    assert_equal %w[morning noon], morning_noon.slots.map(&:day_part)
    assert_equal %w[noon night], noon_night.slots.map(&:day_part)
  end

  test "maps hourly FHIR codes to interval slots" do
    result = parse({
      "as_needed_boolean" => false,
      "timing" => { "code" => { "code" => "Q6H", "display" => "Every 6 hours" } }
    })

    assert_equal [ "interval" ], result.slots.map(&:day_part)
    assert_equal 6, result.slots.first.interval_hours
  end

  test "maps STAT to a one-off slot" do
    result = parse({ "text" => "STAT", "as_needed_boolean" => false })

    assert_equal [ "stat" ], result.slots.map(&:day_part)
  end

  private

  def parse(instruction, dose_quantity: 1)
    Care::DosageParser.new(instruction, dose_quantity: dose_quantity).parse
  end
end
