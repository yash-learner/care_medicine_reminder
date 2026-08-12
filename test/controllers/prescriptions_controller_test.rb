require "test_helper"

class PrescriptionsControllerTest < ActionDispatch::IntegrationTest
  setup do
    AppSetting.instance
  end

  test "imports CARE JSON and redirects to the prescription" do
    post prescriptions_path, params: {
      json_text: file_fixture("care_prescription.json").read,
      start_mode: "today"
    }

    assert_response :redirect
    follow_redirect!
    assert_response :success
    assert_match "Xylometazoline", response.body
    assert_match "1-0-0", response.body
    assert_match "Morning", response.body
  end

  test "shows an error for invalid JSON" do
    post prescriptions_path, params: { json_text: "{not-json" }

    assert_response :unprocessable_entity
    assert_match "not valid JSON", response.body
  end
end
