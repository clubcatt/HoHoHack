class UserIdentity < ApplicationRecord
  PROVIDERS = %w[discord github].freeze

  belongs_to :user

  validates :provider, presence: true, inclusion: { in: PROVIDERS }, uniqueness: { scope: :user_id }
  validates :uid, presence: true, uniqueness: { scope: :provider }
  validates :handle, presence: true
end
