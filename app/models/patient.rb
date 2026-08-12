class Patient < ApplicationRecord
  include DayPartTimes

  has_many :prescriptions, dependent: :destroy
  has_many :medications, dependent: :destroy
  has_many :reminder_schedules, dependent: :destroy
  has_many :reminder_occurrences, dependent: :destroy
  has_many :push_subscriptions, dependent: :nullify

  validates :name, presence: true
  validates :time_zone, presence: true

  def zone
    Time.find_zone(time_zone) || Time.find_zone!("Asia/Kolkata")
  end
end
