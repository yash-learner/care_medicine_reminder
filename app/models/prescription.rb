class Prescription < ApplicationRecord
  belongs_to :patient
  has_many :medications, dependent: :destroy

  def display_name
    name.presence || "Prescription #{care_id || id}"
  end

  def active_medications
    medications.reject { |medication| medication.do_not_perform? || medication.inactive? }
  end
end
