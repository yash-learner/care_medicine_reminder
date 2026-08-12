require "test_helper"

class Care::ActiveWindowTest < ActiveSupport::TestCase
  test "uses authored_on plus bounds_duration like care_fe getMedicationActiveWindow" do
    authored = Time.iso8601("2026-03-17T18:03:10.434000Z")
    window = Care::ActiveWindow.new(
      "authored_on" => authored.iso8601(3),
      "status" => "active",
      "dosage_instruction" => [
        {
          "timing" => {
            "repeat" => {
              "frequency" => 1,
              "period" => "1",
              "period_unit" => "d",
              "bounds_duration" => { "value" => "5", "unit" => "d" }
            }
          }
        }
      ]
    ).call

    assert_in_delta authored, window.start, 1
    assert_in_delta authored + 5.days, window.end, 1
  end
end
