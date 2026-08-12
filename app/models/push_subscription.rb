class PushSubscription < ApplicationRecord
  belongs_to :patient, optional: true

  validates :endpoint, presence: true, uniqueness: true
  validates :p256dh, :auth, presence: true
end
