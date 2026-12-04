class User < ApplicationRecord
  has_many :user_identities, dependent: :destroy
  has_many :wishes, dependent: :destroy
  has_many :gifts, dependent: :destroy
  has_many :wish_favorites, dependent: :destroy
  has_many :favorited_wishes, through: :wish_favorites, source: :wish
  has_many :gift_likes, dependent: :destroy
  has_many :user_achievements, dependent: :destroy

  validates :discord_id, uniqueness: true, allow_nil: true
  validates :handle, presence: true

  def discord_linked?
    discord_id.present?
  end

  def primary_identity
    user_identities.order(:id).first
  end

  def primary_provider
    primary_identity&.provider || (discord_id.present? ? "discord" : nil)
  end

  def self.unique_handle_for(raw_handle, fallback: "user")
    base = raw_handle.to_s.strip
    base = fallback if base.blank?

    candidate = base
    suffix = 2
    while where("LOWER(handle) = ?", candidate.downcase).exists?
      candidate = "#{base}#{suffix}"
      suffix += 1
    end
    candidate
  end
end
