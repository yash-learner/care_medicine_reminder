require "application_system_test_case"

class ImportPrescriptionTest < ApplicationSystemTestCase
  setup do
    AppSetting.instance
  end

  test "importing CARE JSON creates visible reminders" do
    visit new_prescription_path
    fill_in "json_text", with: file_fixture("care_prescription.json").read
    click_on "Create reminders"

    assert_text "Xylometazoline hydrochloride 1 mg/mL nasal spray"
    assert_text "Morning"
    assert_text "Paracetamol 500 mg oral tablet"
  end
end
