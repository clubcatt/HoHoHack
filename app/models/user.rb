class User < ApplicationRecord
  has_many :wishes, dependent: :destroy
  has_many :gifts, dependent: :destroy
  has_many :wish_bookmarks, dependent: :destroy
  has_many :bookmarked_wishes, through: :wish_bookmarks, source: :wish
  has_many :gift_likes, dependent: :destroy
  has_many :user_achievements, dependent: :destroy

  validates :discord_id, presence: true, uniqueness: true
  validates :handle, presence: true
end
