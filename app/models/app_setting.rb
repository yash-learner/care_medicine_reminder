class AppSetting < ApplicationRecord
  include DayPartTimes

  validates :time_zone, presence: true

  def self.instance
    first_or_create!
  end
end
