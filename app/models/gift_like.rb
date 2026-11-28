class GiftLike < ApplicationRecord
  belongs_to :gift, counter_cache: :likes_count
  belongs_to :user

  validates :user_id, uniqueness: { scope: :gift_id }
end
